// SPDX-License-Identifier: MIT
pragma solidity ^0.8.18;

import "forge-std/Test.sol";
import "../contracts/Escrow.sol";
import "../contracts/mocks/MockERC20.sol";

contract EscrowTest is Test {
    Escrow escrow;
    MockERC20 token;
    address buyer = address(0xB0);
    address seller = address(0x5E11);
    address arbiter = address(0xA11);
    uint256 initialBalance = 1_000 ether;

    function setUp() public {
        // deploy mock token and mint to buyer
        token = new MockERC20("Test", "TST");
        token.mint(buyer, initialBalance);

        // deploy escrow with arbiter
        vm.prank(arbiter);
        escrow = new Escrow(arbiter);
    }

    function testCreateAndConfirmFlow() public {
        // buyer approves contract
        vm.prank(buyer);
        token.approve(address(escrow), 100 ether);

        // create escrow (called by anyone; pass buyer param)
        uint256 escrowId = escrow.createEscrow(buyer, seller, address(token), 100 ether);

        // assert contract balance increased
        assertEq(token.balanceOf(address(escrow)), 100 ether);
        // buyer balance decreased
        assertEq(token.balanceOf(buyer), initialBalance - 100 ether);

        // buyer confirms receipt -> funds to seller
        vm.prank(buyer);
        escrow.confirmReceipt(escrowId);

        assertEq(token.balanceOf(seller), 100 ether);
        assertEq(token.balanceOf(address(escrow)), 0);
    }

    function testRaiseDisputeAndArbiterRelease() public {
        // setup
        vm.prank(buyer);
        token.approve(address(escrow), 50 ether);
        uint256 escrowId = escrow.createEscrow(buyer, seller, address(token), 50 ether);

        // seller raises dispute (seller can raise)
        vm.prank(seller);
        escrow.raiseDispute(escrowId);

        // arbiter releases funds to seller
        vm.prank(arbiter);
        escrow.releaseFunds(escrowId);

        assertEq(token.balanceOf(seller), 50 ether);
        assertEq(token.balanceOf(address(escrow)), 0);
    }

    function testRaiseDisputeAndArbiterRefund() public {
        vm.prank(buyer);
        token.approve(address(escrow), 25 ether);
        uint256 escrowId = escrow.createEscrow(buyer, seller, address(token), 25 ether);

        // buyer raises dispute
        vm.prank(buyer);
        escrow.raiseDispute(escrowId);

        // arbiter refunds
        vm.prank(arbiter);
        escrow.refundBuyer(escrowId);

        assertEq(token.balanceOf(buyer), initialBalance - 25 ether + 25 ether); // minted initialBalance then withdrew 25 then refunded 25 -> back to initialBalance
        assertEq(token.balanceOf(address(escrow)), 0);
    }

    function testOnlyBuyerOnlySellerOnlyArbiterModifiers() public {
        // prepare
        vm.prank(buyer);
        token.approve(address(escrow), 10 ether);
        uint256 escrowId = escrow.createEscrow(buyer, seller, address(token), 10 ether);

        // try confirmReceipt as someone else -> should revert
        vm.prank(seller);
        vm.expectRevert("Only buyer");
        escrow.confirmReceipt(escrowId);

        // try releaseFunds as non-arbiter -> revert
        vm.prank(buyer);
        vm.expectRevert("Only arbiter");
        escrow.releaseFunds(escrowId);
    }
}
