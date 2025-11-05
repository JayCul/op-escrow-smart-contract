# ========== CONFIGURATION ==========
include .env.sepolia
export $(shell sed 's/=.*//' .env.sepolia)

# Default values
RPC_URL=$(SEPOLIA_RPC_URL)
# AMOUNT=$(AMOUNT)  # 0.001 ETH
CONTRACT=$(ESCROW_ADDRESS)
# TOKEN=$(TOKEN)  # ETH

# ========== BASIC COMMANDS ==========
.PHONY: build clean test

build:
	forge build --force

clean:
	forge clean

test:
	forge test

# ========== DEPLOYMENT ==========
deploy-escrow-sepolia:
	@echo "Deploying Escrow to Sepolia..."
	forge script script/DeployEscrow.s.sol:DeployEscrow \
	--rpc-url $(RPC_URL) \
	--private-key $(PRIVATE_KEY) \
	--broadcast \
	--verify \
	--etherscan-api-key $(ETHERSCAN_API_KEY) \
	--slow

# ========== SETUP & CHECKS ==========
show-setup-sepolia:
	@echo "=== Sepolia ETH Setup ==="
	@echo "Network:          Sepolia Testnet"
	@echo "RPC URL:          $(RPC_URL)"
	@echo "Escrow Contract:  $(ESCROW_ADDRESS)"
	@echo "Token:            Native ETH (0x0...0)"
	@echo "Buyer:            $(BUYER_ADDRESS)"
	@echo "Seller:           $(SELLER_ADDRESS)"
	@echo "Arbiter:          $(ARBITER_ADDRESS)"
	@echo "Amount:           $(AMOUNT) wei ($$(cast from-wei $(AMOUNT)) ETH)"

check-eth-balances-sepolia:
	@echo "ETH balances on Sepolia:"
	@echo "Deployer:    $$(cast balance $(DEPLOYER_ADDRESS) --rpc-url $(RPC_URL) | xargs cast from-wei) ETH"
	@echo "Buyer:    $$(cast balance $(BUYER_ADDRESS) --rpc-url $(RPC_URL) | xargs cast from-wei) ETH"
	@echo "Seller:   $$(cast balance $(SELLER_ADDRESS) --rpc-url $(RPC_URL) | xargs cast from-wei) ETH"
	@echo "Arbiter:  $$(cast balance $(ARBITER_ADDRESS) --rpc-url $(RPC_URL) | xargs cast from-wei) ETH"
	@echo "Escrow:   $$(cast balance $(ESCROW_ADDRESS) --rpc-url $(RPC_URL) | xargs cast from-wei) ETH"

get-escrow-count-sepolia:
	@echo "Total escrows on Sepolia:"
	cast call $(CONTRACT) "escrowCount()(uint256)" --rpc-url $(RPC_URL)

# ========== ESCROW CREATION (ETH) ==========
create-escrow-eth-sepolia:
	@echo "Creating ETH escrow on Sepolia..."
	@echo "Sending $(AMOUNT) wei ($$(cast from-wei $(AMOUNT)) ETH) to escrow..."
	cast send $(ESCROW_ADDRESS) "createEscrow(address,address,address,uint256)" \
	$(BUYER_ADDRESS) $(SELLER_ADDRESS) $(TOKEN) $(AMOUNT) \
	--rpc-url $(RPC_URL) --private-key $(BUYER_KEY) \
	--value $(AMOUNT)

create-escrow-eth-custom:
	@echo "Creating ETH escrow with custom amount: $(CUSTOM_AMOUNT) wei"
	cast send $(ESCROW_ADDRESS) "createEscrow(address,address,address,uint256)" \
	$(BUYER_ADDRESS) $(SELLER_ADDRESS) $(TOKEN) $(CUSTOM_AMOUNT) \
	--rpc-url $(RPC_URL) --private-key $(BUYER_KEY) \
	--value $(CUSTOM_AMOUNT)

# ========== ESCROW INTERACTIONS ==========
get-escrow-sepolia:
	@echo "Escrow $(escrowId) details on Sepolia:"
	cast call $(CONTRACT) "escrows(uint256)(address,address,address,uint256,uint8,string)" $(escrowId) --rpc-url $(RPC_URL)

get-status-sepolia:
	@echo "Escrow $(escrowId) status on Sepolia:"
	cast call $(CONTRACT) "getEscrowStatus(uint256)(uint8)" $(escrowId) --rpc-url $(RPC_URL)

view-proof-sepolia:
	@echo "Escrow $(escrowId) proof on Sepolia:"
	cast call $(CONTRACT) "viewProof(uint256)(string)" $(escrowId) --rpc-url $(RPC_URL)

upload-proof-sepolia:
	@echo "Uploading proof to escrow $(escrowId) on Sepolia..."
	cast send $(CONTRACT) "submitProofOfShipment(uint256,string)" $(escrowId) "$(proof)" \
	--rpc-url $(RPC_URL) --private-key $(SELLER_KEY)

confirm-sepolia:
	@echo "Buyer confirming receipt for escrow $(escrowId) on Sepolia..."
	cast send $(CONTRACT) "confirmReceipt(uint256)" $(escrowId) \
	--rpc-url $(RPC_URL) --private-key $(BUYER_KEY)

dispute-sepolia:
	@echo "Raising dispute for escrow $(escrowId) on Sepolia..."
	cast send $(CONTRACT) "raiseDispute(uint256)" $(escrowId) \
	--rpc-url $(RPC_URL) --private-key $(BUYER_KEY)

release-sepolia:
	@echo "Arbiter releasing funds for escrow $(escrowId) on Sepolia..."
	cast send $(CONTRACT) "releaseFunds(uint256)" $(escrowId) \
	--rpc-url $(RPC_URL) --private-key $(ARBITER_KEY)

refund-sepolia:
	@echo "Arbiter refunding buyer for escrow $(escrowId) on Sepolia..."
	cast send $(CONTRACT) "refundBuyer(uint256)" $(escrowId) \
	--rpc-url $(RPC_URL) --private-key $(ARBITER_KEY)

# ========== SEPOLIA ETH WORKFLOWS ==========
workflow-happy-path-eth-sepolia:
	@echo "=== HAPPY PATH: ETH Transaction on Sepolia ==="
	@echo "1. Checking balances..."
	@$(MAKE) check-eth-balances-sepolia
	@echo "2. Creating ETH escrow..."
	@$(MAKE) create-escrow-eth-sepolia
	@ESCROW_ID=$$(cast call $(CONTRACT) "escrowCount()(uint256)" --rpc-url $(RPC_URL)); \
	echo "3. Seller uploading proof for escrow $$ESCROW_ID..."; \
	$(MAKE) upload-proof-sepolia escrowId=$$ESCROW_ID proof="QmSepoliaETHProof123"; \
	echo "4. Buyer confirming receipt..."; \
	$(MAKE) confirm-sepolia escrowId=$$ESCROW_ID; \
	echo "5. ✅ ETH transaction completed successfully!"; \
	$(MAKE) check-eth-balances-sepolia

workflow-dispute-eth-sepolia:
	@echo "=== DISPUTE: ETH Refund on Sepolia ==="
	@echo "1. Creating ETH escrow..."
	@$(MAKE) create-escrow-eth-sepolia
	@ESCROW_ID=$$(cast call $(CONTRACT) "escrowCount()(uint256)" --rpc-url $(RPC_URL)); \
	echo "2. Buyer raising dispute for escrow $$ESCROW_ID..."; \
	$(MAKE) dispute-sepolia escrowId=$$ESCROW_ID; \
	echo "3. Arbiter refunding buyer..."; \
	$(MAKE) refund-sepolia escrowId=$$ESCROW_ID; \
	echo "4. ✅ ETH dispute resolved: Buyer refunded!"; \
	$(MAKE) check-eth-balances-sepolia

workflow-release-eth-sepolia:
	@echo "=== RELEASE: ETH Release on Sepolia ==="
	@echo "1. Creating ETH escrow..."
	@$(MAKE) create-escrow-eth-sepolia
	@ESCROW_ID=$$(cast call $(CONTRACT) "escrowCount()(uint256)" --rpc-url $(RPC_URL)); \
	echo "2. Buyer raising dispute for escrow $$ESCROW_ID..."; \
	$(MAKE) dispute-sepolia escrowId=$$ESCROW_ID; \
	echo "3. Arbiter releasing funds..."; \
	$(MAKE) release-sepolia escrowId=$$ESCROW_ID; \
	echo "4. ✅ ETH dispute resolved: Buyer refunded!"; \
	$(MAKE) check-eth-balances-sepolia

# ========== FUND MANAGEMENT ==========
send-eth-to-buyer:
	@echo "Sending $(AMOUNT) wei to buyer for testing..."
	cast send $(BUYER_ADDRESS) --value $(AMOUNT) \
	--rpc-url $(RPC_URL) --private-key $(PRIVATE_KEY)

send-eth-to-seller:
	@echo "Sending $(AMOUNT) wei to seller for testing..."
	cast send $(SELLER_ADDRESS) --value $(AMOUNT) \
	--rpc-url $(RPC_URL) --private-key $(PRIVATE_KEY)

# ========== HELP ==========
help-sepolia-eth:
	@echo "Sepolia ETH Commands:"
	@echo ""
	@echo "DEPLOYMENT:"
	@echo "  make deploy-escrow-sepolia    - Deploy Escrow to Sepolia"
	@echo ""
	@echo "SETUP:"
	@echo "  make show-setup-sepolia       - Show Sepolia ETH setup"
	@echo "  make check-eth-balances-sepolia - Check all ETH balances"
	@echo "  make send-eth-to-buyer        - Fund buyer account"
	@echo ""
	@echo "ETH ESCROW WORKFLOWS:"
	@echo "  make create-escrow-eth-sepolia - Create ETH escrow"
	@echo "  make workflow-happy-path-eth-sepolia - Complete ETH transaction"
	@echo "  make workflow-dispute-eth-sepolia - ETH dispute resolution"
	@echo ""
	@echo "ACTIONS:"
	@echo "  make upload-proof-sepolia escrowId=1 proof=..."
	@echo "  make confirm-sepolia escrowId=1"
	@echo "  make dispute-sepolia escrowId=1"
	@echo "  make refund-sepolia escrowId=1"

.PHONY: deploy-escrow-sepolia create-escrow-eth-sepolia workflow-happy-path-eth-sepolia \
        workflow-dispute-eth-sepolia help-sepolia-eth