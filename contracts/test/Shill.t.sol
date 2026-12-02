// SPDX-License-Identifier: MIT
pragma solidity 0.8.26;

import {Test} from "forge-std/Test.sol";
import {ERC20} from "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import {SafeCast} from "@openzeppelin/contracts/utils/math/SafeCast.sol";
import {PoolManager} from "@uniswap/v4-core/src/PoolManager.sol";
import {IHooks} from "@uniswap/v4-core/src/interfaces/IHooks.sol";
import {PoolKey} from "@uniswap/v4-core/src/types/PoolKey.sol";
import {ModifyLiquidityParams} from "@uniswap/v4-core/src/types/PoolOperation.sol";
import {PoolModifyLiquidityTest} from "@uniswap/v4-core/src/test/PoolModifyLiquidityTest.sol";
import {ShillFeeVault} from "../src/ShillFeeVault.sol";
import {Shill} from "../src/Shill.sol";

/// Like a Montra coin: an ERC-20 that names the wallet that launched it.
contract Coin is ERC20 {
    address public creator;

    constructor(address creator_) ERC20("Coin", "COIN") {
        creator = creator_;
    }

    function mint(address to, uint256 amount) external {
        _mint(to, amount);
    }
}

contract ShillTest is Test {
    uint160 constant SQRT_PRICE_1_1 = 79228162514264337593543950336;

    PoolManager manager;
    PoolModifyLiquidityTest lp;
    ShillFeeVault vault;
    Shill shill;
    Coin coin;
    address dev = makeAddr("dev");
    address user = makeAddr("user");
    address kol = makeAddr("kol");
    address kol2 = makeAddr("kol2");

    function setUp() public {
        manager = new PoolManager(address(this));
        lp = new PoolModifyLiquidityTest(manager);
        vault = new ShillFeeVault(address(this), makeAddr("treasury"));
        shill = new Shill(
            address(this), manager, payable(address(vault)), IHooks(address(0)), 20_000, 200, 100, 5000, 2500
        );
        coin = new Coin(dev);
        PoolKey memory k = shill.keyFor(address(coin));
        manager.initialize(k, SQRT_PRICE_1_1);
        coin.mint(address(this), 1e30);
        coin.approve(address(lp), type(uint256).max);
        vm.deal(address(this), 1e23);
        lp.modifyLiquidity{value: 2e22}(
            k,
            ModifyLiquidityParams({
                tickLower: -887_200, tickUpper: 887_200, liquidityDelta: SafeCast.toInt256(1e22), salt: 0
            }),
            ""
        );
        vm.deal(user, 100 ether);
    }

    receive() external payable {}

    function _quote(bytes memory call) internal returns (uint256 out) {
        (bool ok, bytes memory err) = address(shill).call(call);
        require(!ok, "quote should revert");
        bytes4 sel;
        assembly {
            sel := mload(add(err, 32))
            out := mload(add(err, 36))
        }
        require(sel == Shill.QuoteResult.selector, "unexpected quote error");
    }

    function test_buyThroughALinkPaysTheReferrerAndCreator() public {
        uint256 q = _quote(abi.encodeCall(shill.quoteBuy, (address(coin), 1 ether)));
        vm.prank(user);
        uint256 got = shill.buy{value: 1 ether}(address(coin), kol, q, block.timestamp);
        assertEq(got, q);
        // 1% fee = 0.01 HYPE: 50% referrer, 25% creator, 25% vault.
        assertEq(shill.owed(kol), 0.005 ether);
        assertEq(shill.owed(dev), 0.0025 ether);
        assertEq(address(vault).balance, 0.0025 ether);
        (uint256 vol, uint256 earned, uint32 swaps) = shill.shillerOf(address(coin), kol);
        assertEq(vol, 1 ether);
        assertEq(earned, 0.005 ether);
        assertEq(swaps, 1);
        assertEq(shill.referredVolume(address(coin)), 1 ether);
        assertEq(shill.coinsOf(kol)[0], address(coin));
        shill.claim(kol);
        assertEq(kol.balance, 0.005 ether);
    }

    function test_noReferrerOrSelfReferralGoesToTheVault() public {
        vm.prank(user);
        shill.buy{value: 1 ether}(address(coin), address(0), 0, block.timestamp);
        assertEq(address(vault).balance, 0.0075 ether);
        vm.prank(user);
        shill.buy{value: 1 ether}(address(coin), user, 0, block.timestamp); // naming yourself earns nothing
        assertEq(shill.owed(user), 0);
        assertEq(address(vault).balance, 0.015 ether);
        assertEq(shill.shillerCount(address(coin)), 0);
        assertEq(shill.referredVolume(address(coin)), 0);
        assertEq(shill.volume(address(coin)), 2 ether);
    }

    function test_sellThroughALinkAndLeaderboard() public {
        vm.prank(user);
        uint256 got = shill.buy{value: 2 ether}(address(coin), kol, 0, block.timestamp);
        vm.startPrank(user);
        coin.approve(address(shill), got);
        uint256 q = _quote(abi.encodeCall(shill.quoteSell, (address(coin), got / 2)));
        uint256 out = shill.sell(address(coin), kol2, got / 2, q, block.timestamp);
        vm.stopPrank();
        assertEq(out, q);
        (address[] memory list, Shill.Shiller[] memory stats) = shill.shillers(address(coin), 0, 10);
        assertEq(list.length, 2);
        assertEq(list[0], kol);
        assertEq(list[1], kol2);
        assertEq(stats[0].volume, 2 ether);
        assertGt(stats[1].earned, 0);
        (address[] memory cs, uint256[] memory vols, uint256[] memory refd) = shill.coins(0, 5);
        assertEq(cs[0], address(coin));
        assertEq(vols[0], refd[0]);
        assertEq(coin.balanceOf(address(shill)), 0);
    }

    function test_reverts() public {
        vm.startPrank(user);
        vm.expectRevert(Shill.Expired.selector);
        shill.buy{value: 1 ether}(address(coin), kol, 0, block.timestamp - 1);
        vm.expectRevert(Shill.ZeroAmount.selector);
        shill.buy(address(coin), kol, 0, block.timestamp);
        vm.stopPrank();
        uint256 q = _quote(abi.encodeCall(shill.quoteBuy, (address(coin), 1 ether)));
        vm.prank(user);
        vm.expectRevert(abi.encodeWithSelector(Shill.Slippage.selector, q, q + 1));
        shill.buy{value: 1 ether}(address(coin), kol, q + 1, block.timestamp);
        vm.expectRevert(Shill.NothingOwed.selector);
        shill.claim(kol);
        vm.expectRevert(Shill.NotPoolManager.selector);
        shill.unlockCallback("");
    }

    function test_settings() public {
        vm.expectRevert(Shill.InvalidConfig.selector);
        shill.setSettings(151, 5000, 2500);
        vm.expectRevert(Shill.InvalidConfig.selector);
        shill.setSettings(100, 2999, 2500);
        vm.expectRevert(Shill.InvalidConfig.selector);
        shill.setSettings(100, 8000, 2001);
        vm.prank(user);
        vm.expectRevert();
        shill.setSettings(100, 5000, 2500);
        shill.setSettings(0, 5000, 2500);
        vm.prank(user);
        shill.buy{value: 1 ether}(address(coin), kol, 0, block.timestamp);
        assertEq(shill.owed(kol), 0);
    }

    /// Whatever the amount: the shares add up to the fee, and the router keeps only what's owed.
    function testFuzz_sharesAddUp(uint96 raw) public {
        uint256 amt = bound(raw, 1e12, 50 ether);
        vm.deal(user, amt);
        uint256 v0 = address(vault).balance;
        vm.prank(user);
        shill.buy{value: amt}(address(coin), kol, 0, block.timestamp);
        uint256 fee = (amt * 100) / 10_000;
        assertEq(shill.owed(kol) + shill.owed(dev) + (address(vault).balance - v0), fee);
        assertEq(address(shill).balance, shill.owed(kol) + shill.owed(dev));
    }
}
