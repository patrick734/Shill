// SPDX-License-Identifier: MIT
pragma solidity 0.8.26;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {Ownable, Ownable2Step} from "@openzeppelin/contracts/access/Ownable2Step.sol";
import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import {SafeCast} from "@openzeppelin/contracts/utils/math/SafeCast.sol";
import {IPoolManager} from "@uniswap/v4-core/src/interfaces/IPoolManager.sol";
import {IUnlockCallback} from "@uniswap/v4-core/src/interfaces/callback/IUnlockCallback.sol";
import {IHooks} from "@uniswap/v4-core/src/interfaces/IHooks.sol";
import {PoolKey} from "@uniswap/v4-core/src/types/PoolKey.sol";
import {Currency} from "@uniswap/v4-core/src/types/Currency.sol";
import {BalanceDelta} from "@uniswap/v4-core/src/types/BalanceDelta.sol";
import {SwapParams} from "@uniswap/v4-core/src/types/PoolOperation.sol";
import {TickMath} from "@uniswap/v4-core/src/libraries/TickMath.sol";

/// @notice Montra coins expose the wallet that launched them.
interface ICreatorToken {
    function creator() external view returns (address);
}

/**
 * @title Shill
 * @notice Referral links for any coin launched on Montra. Anyone can share a link to buy a coin; swaps made through it
 *         pay the person who shared it a cut of the fee, and the coin's creator another.
 *
 *         Swaps go straight through the coin's Montra pool on the Uniswap v4 PoolManager (HYPE against the coin, with
 *         Montra's hook, fee setting and tick spacing). A fee (`feeBps`, at most `MAX_FEE_BPS`) is taken in HYPE: from
 *         the input on a buy, from the output on a sell. Of it, `referrerShareBps` is credited to the referrer and
 *         `creatorShareBps` to the coin's creator (read from the coin); the rest goes to the fee vault. With no
 *         referrer, or when a wallet names itself, the referrer's share goes to the vault too, so nobody can use their
 *         own link as a discount. Earnings are claimed with `claim` (anyone may call it for anyone; it always pays
 *         that wallet), so a wallet that can't take HYPE never blocks a swap.
 *
 *         Every referral is recorded per coin and per referrer, for leaderboards. The owner can change the fee within
 *         its cap and the shares within their bounds, nothing else.
 */
contract Shill is IUnlockCallback, Ownable2Step, ReentrancyGuard {
    using SafeERC20 for IERC20;

    uint256 public constant BPS = 10_000;
    uint16 public constant MAX_FEE_BPS = 150;
    uint16 public constant MIN_REFERRER_SHARE_BPS = 3_000;

    IPoolManager public immutable poolManager;
    address payable public immutable feeVault;
    IHooks public immutable hooks;
    uint24 public immutable poolFee;
    int24 public immutable tickSpacing;

    uint16 public feeBps;
    uint16 public referrerShareBps;
    uint16 public creatorShareBps;

    struct Shiller {
        /// @notice HYPE swapped through this wallet's links for the coin.
        uint256 volume;
        /// @notice HYPE this wallet earned from those swaps.
        uint256 earned;
        uint32 swaps;
    }

    /// @notice HYPE each wallet (referrer or creator) can claim, and has earned in all.
    mapping(address => uint256) public owed;
    mapping(address => uint256) public earned;
    mapping(address coin => mapping(address referrer => Shiller)) public shillerOf;
    mapping(address coin => address[]) private _shillers;
    mapping(address referrer => address[]) private _coinsOf;
    /// @notice HYPE swapped through Shill per coin, and with a referrer.
    mapping(address coin => uint256) public volume;
    mapping(address coin => uint256) public referredVolume;
    address[] private _coins;
    uint256 public totalVolume;
    uint256 public swapCount;

    event Swapped(
        address indexed user,
        address indexed coin,
        address indexed referrer,
        bool buy,
        uint256 hypeAmount,
        uint256 coinAmount,
        uint256 fee,
        uint256 referrerCut,
        uint256 creatorCut
    );
    event Claimed(address indexed wallet, uint256 amount);
    event SettingsSet(uint16 feeBps, uint16 referrerShareBps, uint16 creatorShareBps);

    error InvalidConfig();
    error QuoteResult(uint256 amountOut);
    error NotPoolManager();
    error ZeroAmount();
    error Expired();
    error Slippage(uint256 amountOut, uint256 minOut);
    error Overpaid(uint256 paid, uint256 budget);
    error NothingOwed();
    error TransferFailed();

    struct Job {
        address coin;
        bool buy;
        uint256 amountIn;
        address recipient;
        bool quoting;
    }

    constructor(
        address owner_,
        IPoolManager poolManager_,
        address payable feeVault_,
        IHooks hooks_,
        uint24 poolFee_,
        int24 tickSpacing_,
        uint16 feeBps_,
        uint16 referrerShareBps_,
        uint16 creatorShareBps_
    ) Ownable(owner_) {
        if (address(poolManager_) == address(0) || feeVault_ == address(0) || tickSpacing_ <= 0) revert InvalidConfig();
        poolManager = poolManager_;
        feeVault = feeVault_;
        hooks = hooks_;
        poolFee = poolFee_;
        tickSpacing = tickSpacing_;
        _set(feeBps_, referrerShareBps_, creatorShareBps_);
    }

    receive() external payable {
        if (msg.sender != address(poolManager)) revert TransferFailed();
    }

    // ------------------------------------------------------------------ swaps

    /// @notice Buys `coin` with the HYPE sent, crediting `referrer` (address(0) for none). Reverts below `minOut`.
    function buy(address coin, address referrer, uint256 minOut, uint256 deadline)
        external
        payable
        nonReentrant
        returns (uint256 got)
    {
        if (block.timestamp > deadline) revert Expired();
        if (msg.value == 0) revert ZeroAmount();
        uint256 fee = (msg.value * feeBps) / BPS;
        uint256 spend = msg.value - fee;
        uint256 paid;
        (paid, got) = _swap(Job({coin: coin, buy: true, amountIn: spend, recipient: msg.sender, quoting: false}));
        if (paid < spend) fee = (paid * feeBps) / (BPS - feeBps);
        if (got < minOut) revert Slippage(got, minOut);
        uint256 refund = msg.value - paid - fee;
        if (refund != 0) _sendHype(msg.sender, refund);
        _settle(coin, referrer, true, paid + fee, got, fee);
    }

    /// @notice Sells `amountIn` of `coin` for HYPE (approve first), crediting `referrer`. Reverts below `minOut`.
    function sell(address coin, address referrer, uint256 amountIn, uint256 minOut, uint256 deadline)
        external
        nonReentrant
        returns (uint256 out)
    {
        if (block.timestamp > deadline) revert Expired();
        if (amountIn == 0) revert ZeroAmount();
        IERC20(coin).safeTransferFrom(msg.sender, address(this), amountIn);
        (uint256 paid, uint256 got) =
            _swap(Job({coin: coin, buy: false, amountIn: amountIn, recipient: address(this), quoting: false}));
        if (paid < amountIn) IERC20(coin).safeTransfer(msg.sender, amountIn - paid);
        uint256 fee = (got * feeBps) / BPS;
        out = got - fee;
        if (out < minOut) revert Slippage(out, minOut);
        _sendHype(msg.sender, out);
        _settle(coin, referrer, false, got, paid, fee);
    }

    /// @notice Tokens a buy of `hypeIn` would get right now. Always reverts with QuoteResult; call it with eth_call.
    function quoteBuy(address coin, uint256 hypeIn) external returns (uint256) {
        if (hypeIn == 0) revert ZeroAmount();
        _swap(
            Job({
                coin: coin,
                buy: true,
                amountIn: hypeIn - (hypeIn * feeBps) / BPS,
                recipient: address(this),
                quoting: true
            })
        );
        return 0; // unreachable
    }

    /// @notice HYPE (after the fee) a sell of `amountIn` would get right now. Always reverts with QuoteResult.
    function quoteSell(address coin, uint256 amountIn) external returns (uint256) {
        if (amountIn == 0) revert ZeroAmount();
        _swap(Job({coin: coin, buy: false, amountIn: amountIn, recipient: address(this), quoting: true}));
        return 0; // unreachable
    }

    /// @notice Sends a wallet everything it has earned. Anyone may call it for any wallet.
    function claim(address wallet) external nonReentrant returns (uint256 amount) {
        amount = owed[wallet];
        if (amount == 0) revert NothingOwed();
        owed[wallet] = 0;
        _sendHype(wallet, amount);
        emit Claimed(wallet, amount);
    }

    // ------------------------------------------------------------------ views

    function keyFor(address coin) public view returns (PoolKey memory) {
        return PoolKey({
            currency0: Currency.wrap(address(0)),
            currency1: Currency.wrap(coin),
            fee: poolFee,
            tickSpacing: tickSpacing,
            hooks: hooks
        });
    }

    function creatorOf(address coin) external view returns (address) {
        return _creatorOf(coin);
    }

    function coinCount() external view returns (uint256) {
        return _coins.length;
    }

    /// @notice Coins swapped through Shill, `limit` from `start`, with their total and referred volume.
    function coins(uint256 start, uint256 limit)
        external
        view
        returns (address[] memory list, uint256[] memory vols, uint256[] memory referred)
    {
        uint256 end = start + limit > _coins.length ? _coins.length : start + limit;
        if (start >= end) return (list, vols, referred);
        list = new address[](end - start);
        vols = new uint256[](end - start);
        referred = new uint256[](end - start);
        for (uint256 i = start; i < end; ++i) {
            list[i - start] = _coins[i];
            vols[i - start] = volume[_coins[i]];
            referred[i - start] = referredVolume[_coins[i]];
        }
    }

    function shillerCount(address coin) external view returns (uint256) {
        return _shillers[coin].length;
    }

    /// @notice A coin's shillers, `limit` from `start` (in the order of their first referral), with their stats.
    function shillers(address coin, uint256 start, uint256 limit)
        external
        view
        returns (address[] memory list, Shiller[] memory stats)
    {
        address[] storage all = _shillers[coin];
        uint256 end = start + limit > all.length ? all.length : start + limit;
        if (start >= end) return (list, stats);
        list = new address[](end - start);
        stats = new Shiller[](end - start);
        for (uint256 i = start; i < end; ++i) {
            list[i - start] = all[i];
            stats[i - start] = shillerOf[coin][all[i]];
        }
    }

    /// @notice Coins a wallet has referred swaps for.
    function coinsOf(address referrer) external view returns (address[] memory) {
        return _coinsOf[referrer];
    }

    // ------------------------------------------------------------------ owner

    function setSettings(uint16 feeBps_, uint16 referrerShareBps_, uint16 creatorShareBps_) external onlyOwner {
        _set(feeBps_, referrerShareBps_, creatorShareBps_);
    }

    // --------------------------------------------------------------- v4 swap

    function _swap(Job memory job) private returns (uint256 paid, uint256 out) {
        if (job.coin == address(0)) revert InvalidConfig();
        return abi.decode(poolManager.unlock(abi.encode(job)), (uint256, uint256));
    }

    /// @inheritdoc IUnlockCallback
    function unlockCallback(bytes calldata data) external returns (bytes memory) {
        if (msg.sender != address(poolManager)) revert NotPoolManager();
        Job memory j = abi.decode(data, (Job));
        PoolKey memory key = keyFor(j.coin);
        bool zeroForOne = j.buy; // HYPE is currency0
        BalanceDelta delta = poolManager.swap(
            key,
            SwapParams({
                zeroForOne: zeroForOne,
                amountSpecified: -SafeCast.toInt256(j.amountIn),
                sqrtPriceLimitX96: zeroForOne ? TickMath.MIN_SQRT_PRICE + 1 : TickMath.MAX_SQRT_PRICE - 1
            }),
            ""
        );
        (int128 inDelta, int128 outDelta) =
            zeroForOne ? (delta.amount0(), delta.amount1()) : (delta.amount1(), delta.amount0());
        // forge-lint: disable-next-line(unsafe-typecast)
        uint256 paid = inDelta < 0 ? uint256(uint128(-inDelta)) : 0;
        // forge-lint: disable-next-line(unsafe-typecast)
        uint256 out = outDelta > 0 ? uint256(uint128(outDelta)) : 0;
        if (paid > j.amountIn) revert Overpaid(paid, j.amountIn);
        if (j.quoting) revert QuoteResult(j.buy ? out : out - (out * feeBps) / BPS);
        if (paid != 0) {
            if (zeroForOne) {
                poolManager.settle{value: paid}();
            } else {
                poolManager.sync(key.currency1);
                IERC20(j.coin).safeTransfer(address(poolManager), paid);
                poolManager.settle();
            }
        }
        if (out != 0) poolManager.take(zeroForOne ? key.currency1 : key.currency0, j.recipient, out);
        return abi.encode(paid, out);
    }

    // --------------------------------------------------------------- internal

    function _set(uint16 feeBps_, uint16 referrerShareBps_, uint16 creatorShareBps_) private {
        if (
            feeBps_ > MAX_FEE_BPS || referrerShareBps_ < MIN_REFERRER_SHARE_BPS
                || uint256(referrerShareBps_) + creatorShareBps_ > BPS
        ) revert InvalidConfig();
        feeBps = feeBps_;
        referrerShareBps = referrerShareBps_;
        creatorShareBps = creatorShareBps_;
        emit SettingsSet(feeBps_, referrerShareBps_, creatorShareBps_);
    }

    /// @dev Splits the fee, records the swap and emits it.
    function _settle(address coin, address referrer, bool isBuy, uint256 hype, uint256 coinAmount, uint256 fee)
        private
    {
        if (referrer == msg.sender) referrer = address(0);
        address creator = _creatorOf(coin);
        uint256 refCut = referrer == address(0) ? 0 : (fee * referrerShareBps) / BPS;
        uint256 creatorCut = creator == address(0) ? 0 : (fee * creatorShareBps) / BPS;
        if (refCut != 0) _credit(referrer, refCut);
        if (creatorCut != 0) _credit(creator, creatorCut);
        uint256 rest = fee - refCut - creatorCut;
        if (rest != 0) _sendHype(feeVault, rest);

        if (volume[coin] == 0) _coins.push(coin);
        volume[coin] += hype;
        totalVolume += hype;
        ++swapCount;
        if (referrer != address(0)) {
            Shiller storage s = shillerOf[coin][referrer];
            if (s.swaps == 0) {
                _shillers[coin].push(referrer);
                _coinsOf[referrer].push(coin);
            }
            s.volume += hype;
            s.earned += refCut;
            ++s.swaps;
            referredVolume[coin] += hype;
        }
        emit Swapped(msg.sender, coin, referrer, isBuy, hype, coinAmount, fee, refCut, creatorCut);
    }

    function _credit(address wallet, uint256 amount) private {
        owed[wallet] += amount;
        earned[wallet] += amount;
    }

    function _creatorOf(address coin) private view returns (address) {
        if (coin.code.length == 0) return address(0);
        try ICreatorToken(coin).creator() returns (address c) {
            return c;
        } catch {
            return address(0);
        }
    }

    function _sendHype(address to, uint256 amount) private {
        (bool ok,) = to.call{value: amount}("");
        if (!ok) revert TransferFailed();
    }
}
