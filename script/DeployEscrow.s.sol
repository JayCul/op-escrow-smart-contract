// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import "forge-std/Script.sol";
import "../contracts/Escrow.sol";

contract DeployEscrow is Script {
    function run() external {
        // This uses the private key from the --private-key flag directly
        vm.startBroadcast();
        
        // Use the transaction sender as arbiter
        address arbiter = msg.sender;
        Escrow escrow = new Escrow(arbiter);

        vm.stopBroadcast();
        
        console.log("==========================================");
        console.log("Escrow deployed successfully!");
        console.log("Contract address:", address(escrow));
        console.log("Arbiter address:", arbiter);
        console.log("==========================================");
    }
}