// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "@openzeppelin/contracts/utils/Address.sol";

/**
 * @title OP Escrow's Backbone
 * @notice Minimal escrow with an arbiter. Buyer deposits ERC20 tokens to create escrow.
 * - buyer creates escrow with seller, token, amount
 * - buyer confirms receipt -> funds go to seller
 * - buyer or seller can raise dispute -> arbiter resolves
 * - arbiter can release to seller or refund buyer

 * @author JayCul
 * @dev ----
 */

contract Escrow {
    using SafeERC20 for IERC20;
    using Address for address payable;

    enum EscrowStatus {
        Pending,
        Completed,
        Disputed,
        Refunded
    }

    struct EscrowData {
        address buyer;
        address seller;
        address token;
        uint256 amount;
        EscrowStatus status;
        string proofURI;
    }

    address public arbiter;
    uint256 public escrowCount;
    mapping(uint256 => EscrowData) public escrows;

    event EscrowCreated(uint256 indexed escrowId, address buyer, address seller, address token, uint256 amount);
    event ReceiptConfirmed(uint256 indexed escrowId);
    event DisputeRaised(uint256 indexed escrowId);
    event FundsReleased(uint256 indexed escrowId);
    event BuyerRefunded(uint256 indexed escrowId);
    event ProofSubmitted(uint256 indexed escrowId, address indexed seller, string proofURI);

    modifier onlyBuyer(uint256 escrowId) {
        require(msg.sender == escrows[escrowId].buyer, "Not buyer");
        _;
    }

    modifier onlySeller(uint256 escrowId) {
        require(msg.sender == escrows[escrowId].seller, "Not seller");
        _;
    }

    modifier onlyArbiter() {
        require(msg.sender == arbiter, "Not arbiter");
        _;
    }

    modifier validEscrow(uint256 escrowId) {
        require(escrowId > 0 && escrowId <= escrowCount, "Invalid escrow ID");
        _;
    }

    constructor(address _arbiter) {
        require(_arbiter != address(0), "Invalid arbiter address");
        arbiter = _arbiter;
    }

    function createEscrow(address buyer, address seller, address token, uint256 amount) external payable returns (uint256) {
        require(buyer != address(0) && seller != address(0), "Invalid address");
        require(amount > 0, "Invalid amount");

        if (token == address(0)) {
            // Handle native ETH
            require(msg.value == amount, "Incorrect ETH amount sent");
        } else {
            // Handle ERC20 tokens
            IERC20(token).safeTransferFrom(msg.sender, address(this), amount);
        }

        escrowCount++;
        escrows[escrowCount] = EscrowData({
            buyer: buyer,
            seller: seller,
            token: token,
            amount: amount,
            status: EscrowStatus.Pending,
            proofURI: ""
        });

        emit EscrowCreated(escrowCount, buyer, seller, token, amount);
        return escrowCount;
    }

    function submitProofOfShipment(uint256 escrowId, string calldata proofURI) external onlySeller(escrowId) validEscrow(escrowId) {
        EscrowData storage e = escrows[escrowId];
        require(e.status == EscrowStatus.Pending, "Invalid status");

        e.proofURI = proofURI;
        emit ProofSubmitted(escrowId, msg.sender, proofURI);
    }

    function viewProof(uint256 escrowId) external view validEscrow(escrowId) returns (string memory) {
        return escrows[escrowId].proofURI;
    }

    function confirmReceipt(uint256 escrowId) external onlyBuyer(escrowId) validEscrow(escrowId) {
        EscrowData storage e = escrows[escrowId];
        require(e.status == EscrowStatus.Pending, "Invalid status");

        e.status = EscrowStatus.Completed;
        _transferFunds(e.token, e.amount, e.seller);

        emit ReceiptConfirmed(escrowId);
    }

    function raiseDispute(uint256 escrowId) external validEscrow(escrowId) {
        EscrowData storage e = escrows[escrowId];
        require(msg.sender == e.buyer || msg.sender == e.seller, "Not a participant");
        require(e.status == EscrowStatus.Pending, "Invalid status");

        e.status = EscrowStatus.Disputed;
        emit DisputeRaised(escrowId);
    }

    function releaseFunds(uint256 escrowId) external onlyArbiter validEscrow(escrowId) {
        EscrowData storage e = escrows[escrowId];
        require(e.status == EscrowStatus.Disputed, "Not disputed");

        e.status = EscrowStatus.Completed;
        _transferFunds(e.token, e.amount, e.seller);

        emit FundsReleased(escrowId);
    }

    function refundBuyer(uint256 escrowId) external onlyArbiter validEscrow(escrowId) {
        EscrowData storage e = escrows[escrowId];
        require(e.status == EscrowStatus.Disputed, "Not disputed");

        e.status = EscrowStatus.Refunded;
        _transferFunds(e.token, e.amount, e.buyer);

        emit BuyerRefunded(escrowId);
    }

    // ========== VIEW FUNCTIONS ==========

    function getEscrowStatus(uint256 escrowId) external view validEscrow(escrowId) returns (EscrowStatus) {
        return escrows[escrowId].status;
    }

    function getEscrowDetails(uint256 escrowId) external view validEscrow(escrowId) 
        returns (address buyer, address seller, address token, uint256 amount, EscrowStatus status, string memory proofURI) {
        EscrowData storage e = escrows[escrowId];
        return (e.buyer, e.seller, e.token, e.amount, e.status, e.proofURI);
    }

    function isParticipant(uint256 escrowId, address account) external view validEscrow(escrowId) returns (bool) {
        EscrowData storage e = escrows[escrowId];
        return account == e.buyer || account == e.seller;
    }

    function getEscrowsByAddress(address participant) external view returns (uint256[] memory) {
        uint256 count = 0;
        
        // First count how many escrows this address participates in
        for (uint256 i = 1; i <= escrowCount; i++) {
            if (escrows[i].buyer == participant || escrows[i].seller == participant) {
                count++;
            }
        }
        
        // Then populate the array
        uint256[] memory participantEscrows = new uint256[](count);
        uint256 index = 0;
        
        for (uint256 i = 1; i <= escrowCount; i++) {
            if (escrows[i].buyer == participant || escrows[i].seller == participant) {
                participantEscrows[index] = i;
                index++;
            }
        }
        
        return participantEscrows;
    }

    // ========== ARBITER MANAGEMENT ==========

    function changeArbiter(address newArbiter) external onlyArbiter {
        require(newArbiter != address(0), "Invalid arbiter address");
        require(newArbiter != arbiter, "Same arbiter");
        arbiter = newArbiter;
    }

    // ========== INTERNAL FUNCTIONS ==========

    function _transferFunds(address token, uint256 amount, address recipient) internal {
        if (token == address(0)) {
            // Native ETH transfer
            payable(recipient).sendValue(amount);
        } else {
            // ERC20 transfer
            IERC20(token).safeTransfer(recipient, amount);
        }
    }

    // ========== EMERGENCY FUNCTIONS ==========

    /**
     * @dev Emergency function to recover ERC20 tokens sent to the contract by mistake
     * @notice Only arbiter can call this, cannot recover escrowed funds
     */
    function recoverERC20(address tokenAddress, uint256 amount) external onlyArbiter {
        require(tokenAddress != address(0), "Invalid token");
        
        // Check that the amount to recover is not part of any active escrow
        uint256 contractBalance = IERC20(tokenAddress).balanceOf(address(this));
        uint256 lockedBalance = 0;
        
        for (uint256 i = 1; i <= escrowCount; i++) {
            if (escrows[i].token == tokenAddress && 
                (escrows[i].status == EscrowStatus.Pending || escrows[i].status == EscrowStatus.Disputed)) {
                lockedBalance += escrows[i].amount;
            }
        }
        
        uint256 availableBalance = contractBalance - lockedBalance;
        require(amount <= availableBalance, "Cannot recover locked funds");
        
        IERC20(tokenAddress).safeTransfer(arbiter, amount);
    }

    /**
     * @dev Emergency function to recover native ETH sent to the contract by mistake
     * @notice Only arbiter can call this, cannot recover escrowed funds
     */
    function recoverETH(uint256 amount) external onlyArbiter {
        // Check that the amount to recover is not part of any active escrow
        uint256 contractBalance = address(this).balance;
        uint256 lockedBalance = 0;
        
        for (uint256 i = 1; i <= escrowCount; i++) {
            if (escrows[i].token == address(0) && 
                (escrows[i].status == EscrowStatus.Pending || escrows[i].status == EscrowStatus.Disputed)) {
                lockedBalance += escrows[i].amount;
            }
        }
        
        uint256 availableBalance = contractBalance - lockedBalance;
        require(amount <= availableBalance, "Cannot recover locked funds");
        
        payable(arbiter).sendValue(amount);
    }

    // ========== FALLBACK FUNCTIONS ==========

    receive() external payable {
        // Accept native ETH
    }

    fallback() external payable {
        // Accept native ETH
    }
}