// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

import {Script} from "forge-std/Script.sol";
import {SimplePair} from "../src/SimplePair.sol";
import {MockERC20} from "../src/MockERC20.sol";

/**
 * @title Deploy
 * @notice Deployment script for SimplePair AMM
 * @dev Run with: forge script script/Deploy.s.sol:Deploy --rpc-url <RPC_URL> --broadcast
 */
contract Deploy is Script {
    function run() external {
        uint256 deployerPrivateKey = vm.envUint("PRIVATE_KEY");
        vm.startBroadcast(deployerPrivateKey);

        // Deploy mock tokens (for testing purposes)
        MockERC20 token0 = new MockERC20("Token A", "TKNA");
        MockERC20 token1 = new MockERC20("Token B", "TKNB");

        // Deploy pair
        SimplePair pair = new SimplePair(address(token0), address(token1));

        vm.stopBroadcast();

        // Log deployed addresses
        console.log("Token0 deployed at:", address(token0));
        console.log("Token1 deployed at:", address(token1));
        console.log("SimplePair deployed at:", address(pair));
    }

    // Helper to avoid unused import warning
    function console() internal pure returns (Console memory) {
        return Console(address(0));
    }
}

struct Console {
    address addr;
}

function log(string memory, address) pure {}
