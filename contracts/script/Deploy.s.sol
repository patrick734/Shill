// SPDX-License-Identifier: MIT
pragma solidity 0.8.26;

import {Script, console2} from "forge-std/Script.sol";
import {IPoolManager} from "@uniswap/v4-core/src/interfaces/IPoolManager.sol";
import {IHooks} from "@uniswap/v4-core/src/interfaces/IHooks.sol";
import {ShillFeeVault} from "../src/ShillFeeVault.sol";
import {Shill} from "../src/Shill.sol";

/**
 * Deploys Shill on Elysium mainnet: the fee vault and the referral router, set up for Montra's pools. The fee defaults to
 * 1%: 50% to the referrer, 25% to the coin's creator, 25% to the vault.
 *
 *   forge script script/Deploy.s.sol --rpc-url <elysium rpc> --broadcast --account <keystore>
 */
contract Deploy is Script {
    function run() external returns (ShillFeeVault vault, Shill router) {
        if (block.chainid != 99901 && !vm.envOr("ALLOW_OTHER_CHAIN", false)) {
            revert("Not Elysium mainnet (chain 99901)");
        }
        vm.startBroadcast();
        address owner = vm.envOr("OWNER", msg.sender);
        address treasury = vm.envOr("TREASURY", owner);
        vault = new ShillFeeVault(owner, treasury);
        router = new Shill(
            owner,
            IPoolManager(vm.envOr("POOL_MANAGER", address(0xE2e105d3F7209A9DA11f83cCf3E7398a753823F1))),
            payable(address(vault)),
            IHooks(vm.envOr("MONTRA_HOOK", address(0x6b1216A40B65c83e9c9e18a562C446697B8cf8EC))),
            uint24(vm.envOr("POOL_FEE", uint256(8388608))),
            int24(vm.envOr("TICK_SPACING", int256(200))),
            uint16(vm.envOr("FEE_BPS", uint256(100))),
            uint16(vm.envOr("REFERRER_SHARE_BPS", uint256(5000))),
            uint16(vm.envOr("CREATOR_SHARE_BPS", uint256(2500)))
        );
        vm.stopBroadcast();
        console2.log("ShillFeeVault:", address(vault));
        console2.log("Shill:        ", address(router));
        console2.log("Owner:", owner, "Treasury:", treasury);
        console2.log("Deployed at block (approx):", block.number);
    }
}
