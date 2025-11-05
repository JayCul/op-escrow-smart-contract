// SPDX-License-Identifier: MIT
pragma solidity ^0.8.18;

import "forge-std/Script.sol";
import "../contracts/Escrow.sol";
import "../contracts/mocks/MockERC20.sol";

contract DeployAll is Script {
    function run() external returns (address, address) {
        uint256 deployerKey = vm.envUint("PRIVATE_KEY");
        vm.startBroadcast(deployerKey);

        // Deploy MockERC20
        MockERC20 token = new MockERC20("TestToken", "TEST");
        
        // Mint tokens to deployer
        token.mint(vm.addr(deployerKey), 1000000 * 10**18);

        // Deploy Escrow
        address arbiter = vm.envAddress("ARBITER_ADDRESS");
        if (arbiter == address(0)) {
            arbiter = vm.addr(deployerKey);
        }
        Escrow escrow = new Escrow(arbiter);

        vm.stopBroadcast();
        
        console.log("MockERC20 deployed at:", address(token));
        console.log("Escrow deployed at:", address(escrow));
        
        return (address(token), address(escrow));
    }
}