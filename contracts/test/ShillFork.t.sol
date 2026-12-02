// SPDX-License-Identifier: MIT
pragma solidity 0.8.26;

import {Test} from "forge-std/Test.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {IPoolManager} from "@uniswap/v4-core/src/interfaces/IPoolManager.sol";
import {IHooks} from "@uniswap/v4-core/src/interfaces/IHooks.sol";
import {ShillFeeVault} from "../src/ShillFeeVault.sol";
import {Shill} from "../src/Shill.sol";

/// Referred buys and sells of a real Montra coin on a fork of Elysium. Skipped unless ELYSIUM_RPC_URL is set.
///   ELYSIUM_RPC_URL=https://rpc.elysium.kinetiq.xyz forge test --match-contract ShillFork -vv
contract ShillForkTest is Test {
    address constant ROOM = 0x431387f7f22370553B15cC561cD325CFd0b70ac1;
    address constant ROOM_CREATOR = 0xB08Abe37b9Dd68cc6916061f05b8e75C4c5B5f31;

    function setUp() public {
        string memory url = vm.envOr("ELYSIUM_RPC_URL", string(""));
        if (bytes(url).length == 0) vm.skip(true);
        vm.createSelectFork(url);
    }

    function test_referredRoundTripOnARealPool() public {
        ShillFeeVault vault = new ShillFeeVault(address(this), address(this));
        Shill shill = new Shill(
            address(this),
            IPoolManager(0xE2e105d3F7209A9DA11f83cCf3E7398a753823F1),
            payable(address(vault)),
            IHooks(0x6b1216A40B65c83e9c9e18a562C446697B8cf8EC),
            8388608,
            200,
            100,
            5000,
            2500
        );
        address fan = makeAddr("fan");
        address kol = makeAddr("kol");
        vm.deal(fan, 1 ether);
        vm.prank(fan);
        uint256 got = shill.buy{value: 1 ether}(ROOM, kol, 1, block.timestamp);
        vm.startPrank(fan);
        IERC20(ROOM).approve(address(shill), got);
        uint256 back = shill.sell(ROOM, kol, got, 1, block.timestamp);
        vm.stopPrank();
        emit log_named_decimal_uint("HYPE back after the round trip", back, 18);
        emit log_named_decimal_uint("referrer earned", shill.owed(kol), 18);
        emit log_named_decimal_uint("creator earned", shill.owed(ROOM_CREATOR), 18);
        assertGt(shill.owed(kol), 0);
        assertEq(shill.owed(kol), 2 * shill.owed(ROOM_CREATOR) + (shill.owed(kol) % 2)); // 50% vs 25% (rounding aside)
        assertEq(address(shill).balance, shill.owed(kol) + shill.owed(ROOM_CREATOR));
    }
}
