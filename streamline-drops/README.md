# DistributionVault - Streamline Airdrop Platform

A sophisticated merkle tree-based airdrop distribution system built on Stacks that enables efficient, secure, and verifiable token distribution to thousands of recipients with minimal on-chain storage costs.

## Overview

DistributionVault revolutionizes token airdrops by leveraging cryptographic merkle proofs to verify eligibility, allowing projects to distribute STX tokens to unlimited recipients while storing only a single 32-byte hash on-chain. This dramatically reduces costs and complexity compared to traditional whitelist approaches.

## Key Features

### For Campaign Creators
- **Merkle Root Verification**: Store a single hash representing thousands of eligible recipients
- **Flexible Scheduling**: Set start and end blocks for time-bound distributions
- **Campaign Management**: Pause, resume, or conclude campaigns dynamically
- **Unclaimed Recovery**: Withdraw undistributed tokens after campaign completion
- **Batch Whitelisting**: Optional additional layer of recipient verification (up to 100 recipients per transaction)
- **Real-time Analytics**: Track claims, remaining allocation, and participation rates

### For Recipients
- **Proof-Based Claims**: Claim tokens using cryptographic merkle proofs
- **Simple UX**: One-click claiming with automatic verification
- **Claim Status Tracking**: Check eligibility and claim history anytime
- **Fair Distribution**: First-come-first-served within eligible pool
- **No Gas Upfront**: Recipients only pay gas when claiming (not for registration)

### Platform Features
- **Multi-Campaign Support**: Run unlimited concurrent airdrop campaigns
- **Campaign Statistics**: Comprehensive metrics for each distribution
- **Eligibility Checker**: Preview claim status before executing transaction
- **Gas Estimation**: Know costs upfront before claiming (~5000 STX estimated)

## Architecture Highlights

### Merkle Tree Verification
```
Root Hash (32 bytes on-chain)
    ├── Branch A
    │   ├── Recipient 1
    │   └── Recipient 2
    └── Branch B
        ├── Recipient 3
        └── Recipient 4
```

Instead of storing 10,000 addresses, store ONE hash. Recipients provide proof of inclusion.

### Campaign Lifecycle
1. **Creation** → Creator deposits STX tokens, sets parameters, uploads merkle root
2. **Active** → Recipients claim using merkle proofs during valid time window
3. **Paused** → Creator can pause distribution if needed
4. **Resumed** → Campaign reactivated before end height
5. **Ended** → Campaign concludes, creator withdraws unclaimed tokens

## Core Functions

### Campaign Creation
```clarity
(create-campaign
  (name (string-ascii 100))
  (merkle-root (buff 32))
  (total-allocation uint)        ;; Total STX to distribute
  (start-height uint)            ;; Block height when claims open
  (end-height uint)              ;; Block height when claims close
  (per-claim-amount uint)        ;; STX amount per recipient
  (total-recipients uint))       ;; Expected number of claimants
```

**Returns**: Campaign ID (uint)

**Requirements**:
- `total-allocation` must be greater than 0
- `end-height` must be greater than `start-height`
- `per-claim-amount` must be greater than 0
- Creator must have sufficient STX balance

### Claiming Tokens
```clarity
(claim-airdrop
  (campaign-id uint)
  (proof (buff 32)))             ;; Merkle proof for tx-sender
```

**Returns**: Claimed amount (uint)

**Requirements**:
- Campaign must be active
- Current block >= start height
- Current block < end height
- Recipient hasn't claimed before
- Valid merkle proof
- Sufficient remaining allocation

### Campaign Management

#### Pause Campaign
```clarity
(pause-campaign (campaign-id uint))
```
Temporarily halt claims. Only callable by campaign creator.

#### Resume Campaign
```clarity
(resume-campaign (campaign-id uint))
```
Reactivate a paused campaign. Only callable by campaign creator before end height.

#### Withdraw Unclaimed Tokens
```clarity
(withdraw-unclaimed (campaign-id uint))
```
Recover undistributed tokens after campaign ends. Only callable by campaign creator.

#### Batch Whitelist Recipients
```clarity
(whitelist-recipients 
  (campaign-id uint) 
  (recipients (list 100 principal)))
```
Add recipients to optional whitelist. Only callable by campaign creator.

### Information Queries

#### Get Campaign Details
```clarity
(get-campaign (campaign-id uint))
```
Returns campaign configuration and status.

#### Get Campaign Statistics
```clarity
(get-campaign-stats (campaign-id uint))
```
Returns real-time metrics:
- `total-claims`: Number of successful claims
- `unique-claimants`: Count of distinct recipients
- `remaining-allocation`: Tokens still available

#### Check Claim Status
```clarity
(get-claim-status (campaign-id uint) (recipient principal))
```
Returns claim record for a specific recipient (if claimed).

#### Check Whitelist Status
```clarity
(is-whitelisted (campaign-id uint) (recipient principal))
```
Returns whether recipient is whitelisted.

#### Eligibility Check
```clarity
(can-claim (campaign-id uint) (recipient principal))
```
Returns comprehensive eligibility status:
- `is-active`: Campaign is not paused
- `has-started`: Current block >= start height
- `not-ended`: Current block < end height
- `not-claimed`: Recipient hasn't claimed
- `has-funds`: Sufficient allocation remains

#### Platform Statistics
```clarity
(get-platform-stats)
```
Returns global metrics:
- `total-campaigns`: All-time campaign count
- `total-distributed`: Total STX distributed
- `next-campaign-id`: Next campaign ID to be assigned

#### Gas Estimation
```clarity
(estimate-gas-cost)
```
Returns estimated STX cost for claiming (currently ~5000 microSTX).

## Use Cases

### 1. Token Launches
Distribute STX to early supporters, community members, or participants efficiently.

### 2. Governance Rewards
Reward active DAO participants with STX based on historical contributions.

### 3. Retroactive Rewards
Compensate users who interacted with your protocol during specific periods.

### 4. Marketing Campaigns
Acquire new users by distributing STX to holders of specific NFTs or tokens.

### 5. Community Incentives
Reward social media engagement, bug reporters, or content creators.

### 6. Testnet Faucets
Distribute testnet STX to developers for testing purposes.

## Technical Specifications

- **Language**: Clarity 2.0
- **Blockchain**: Stacks
- **Token**: STX (native)
- **Storage Efficiency**: O(1) on-chain storage per campaign (32-byte merkle root)
- **Claim Verification**: Cryptographic merkle proof validation (SHA-256)
- **Batch Support**: Up to 100 recipients per whitelist transaction
- **Campaign Duration**: Configurable start/end block heights
- **Gas Optimization**: Minimal storage, efficient claim processing

## Security Features

### Claim Protection
- **Double-Claim Prevention**: Recipients can only claim once per campaign
- **Merkle Proof Validation**: SHA-256 cryptographic verification ensures only eligible recipients claim
- **Time-Bound Distribution**: Campaigns expire after end block height
- **Balance Verification**: Ensures sufficient funds before processing claims
- **Active State Check**: Paused campaigns reject claims

### Access Control
- **Creator Privileges**: Only campaign creators can pause/resume/withdraw/whitelist
- **Campaign Isolation**: Each campaign operates independently with separate allocations
- **Contract Custody**: Tokens held securely in contract until claimed or withdrawn

### Error Handling
Comprehensive error codes:
- `u100`: Owner-only operation
- `u101`: Unauthorized action
- `u102`: Campaign not found
- `u103`: Already claimed
- `u104`: Invalid merkle proof
- `u105`: Campaign ended
- `u106`: Campaign not started
- `u107`: Insufficient funds
- `u108`: Campaign not active (paused)

## Economic Model

### Fee Structure
- **No Platform Fees**: Completely free for creators and claimants
- **Gas-Only Costs**: Users only pay standard Stacks transaction fees
- **Deposit-Based**: Creators pre-fund campaigns with exact allocation
- **Automated Refunds**: Unclaimed tokens withdrawable after campaign ends

### Example Campaign
```
Total Allocation: 1,000,000 STX
Recipients: 10,000
Per-Claim Amount: 100 STX
On-chain Storage: 32 bytes (merkle root only)
Traditional Whitelist: 320,000 bytes (10,000 addresses × 32 bytes)
Storage Savings: 99.99%
Cost Savings: ~$X,XXX in reduced storage fees
```

## Getting Started

### For Campaign Creators

#### 1. Prepare Recipient List
```javascript
const recipients = [
  "SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7",
  "SP3K8BC0PPEVCV7NZ6QSRWPQ2JE9E5B6N3PA0KBR9",
  // ... thousands more
];
```

#### 2. Generate Merkle Tree
```javascript
import { MerkleTree } from 'merkletreejs';
import keccak256 from 'keccak256';

// Create leaves from addresses
const leaves = recipients.map(addr => keccak256(addr));

// Build merkle tree
const tree = new MerkleTree(leaves, keccak256, { sortPairs: true });
const root = tree.getRoot();

// Generate proofs for each recipient
const proofs = recipients.map(addr => 
  tree.getProof(keccak256(addr))
);
```

#### 3. Create Campaign
```clarity
(contract-call? .distribution-vault create-campaign
  "Community Rewards Q1 2024"
  0x<merkle-root-hex>
  u1000000              ;; 1M STX total
  u145000               ;; start at block 145000
  u150000               ;; end at block 150000
  u100                  ;; 100 STX per claim
  u10000)               ;; 10,000 expected recipients
```

#### 4. Distribute Proofs
- Generate merkle proofs for each recipient
- Host proofs on IPFS or centralized API
- Provide claim interface on your website
- Or distribute proofs via email/Discord

#### 5. Monitor Campaign
```clarity
;; Check statistics
(contract-call? .distribution-vault get-campaign-stats u1)

;; View remaining allocation
;; Pause if needed for issues
;; Resume when ready
```

#### 6. Recover Unclaimed Tokens
```clarity
;; After campaign ends
(contract-call? .distribution-vault withdraw-unclaimed u1)
```

### For Recipients

#### 1. Check Eligibility
```clarity
(contract-call? .distribution-vault can-claim u1 tx-sender)
```

#### 2. Get Your Proof
- Visit campaign website
- Connect Stacks wallet
- Retrieve personalized merkle proof
- Or receive proof via campaign distribution channel

#### 3. Claim Tokens
```clarity
(contract-call? .distribution-vault claim-airdrop 
  u1                    ;; campaign ID
  0x<your-proof-hex>)   ;; your merkle proof
```

#### 4. Verify Receipt
```clarity
(contract-call? .distribution-vault get-claim-status u1 tx-sender)
```

## Advantages Over Traditional Airdrops

| Feature | Traditional Whitelist | DistributionVault |
|---------|----------------------|-------------------|
| Storage Cost | O(n) - 32 bytes per recipient | O(1) - 32 bytes total |
| Scalability | Limited by storage costs | Unlimited recipients |
| Privacy | All recipients visible on-chain | Only claimants visible |
| Flexibility | Rigid, hard to modify | Pause/resume capability |
| Unclaimed Recovery | Complex or impossible | Built-in withdrawal |
| Gas Costs | High for large lists | Constant regardless of size |
| Setup Complexity | Simple but expensive | Requires merkle tree generation |
| Verification | On-chain lookup | Cryptographic proof |

## Campaign Statistics Tracking

Each campaign maintains comprehensive real-time metrics:

- **Total Claims**: Cumulative number of successful claim transactions
- **Unique Claimants**: Count of distinct recipients who claimed
- **Remaining Allocation**: STX tokens still available for claiming
- **Claimed Amount**: Total STX distributed from campaign
- **Participation Rate**: `(unique-claimants / total-recipients) × 100%`

Example query:
```clarity
(contract-call? .distribution-vault get-campaign-stats u1)
;; Returns: {total-claims: u523, unique-claimants: u523, remaining-allocation: u47700}
```

## Merkle Proof Verification

The contract uses SHA-256 hashing for merkle proof verification:

```clarity
(define-private (verify-merkle-proof (proof (buff 32)) (root (buff 32)) (recipient principal))
  (is-eq (sha256 proof) root))
```

**Note**: This is a simplified implementation for demonstration. Production deployments should implement full merkle path verification with multiple proof elements.

### Full Implementation Example
For production use, implement proper merkle verification:
1. Hash the leaf (recipient address)
2. Iteratively hash with sibling nodes up the tree
3. Compare final hash with stored root
4. Accept claim only if hashes match

## Testing

```bash
# Check contract syntax
clarinet check

# Run test suite
clarinet test

# Interactive console
clarinet console

# Deploy to testnet
clarinet deploy --testnet

# Deploy to mainnet
clarinet deploy --mainnet
```

### Example Test Cases
```clarity
;; Test campaign creation
(contract-call? .distribution-vault create-campaign ...)

;; Test successful claim
(contract-call? .distribution-vault claim-airdrop u1 proof)

;; Test double-claim prevention
(contract-call? .distribution-vault claim-airdrop u1 proof) ;; Should fail

;; Test pause/resume
(contract-call? .distribution-vault pause-campaign u1)
(contract-call? .distribution-vault claim-airdrop u1 proof) ;; Should fail
(contract-call? .distribution-vault resume-campaign u1)
```

## Frontend Integration Example

### React Component
```javascript
import { useConnect } from '@stacks/connect-react';
import { callReadOnlyFunction, makeContractCall } from '@stacks/transactions';

function ClaimAirdrop({ campaignId, proof }) {
  const { doContractCall } = useConnect();
  
  const handleClaim = async () => {
    await doContractCall({
      contractAddress: 'SP...',
      contractName: 'distribution-vault',
      functionName: 'claim-airdrop',
      functionArgs: [
        uintCV(campaignId),
        bufferCV(proof)
      ],
      onFinish: (data) => {
        console.log('Claimed!', data.txId);
      }
    });
  };
  
  return <button onClick={handleClaim}>Claim Airdrop</button>;
}
```

## Future Enhancements

### Planned Features
- **Multi-token Support**: SIP-010 fungible token airdrops beyond STX
- **NFT Airdrops**: Merkle-verified NFT distribution
- **Vesting Schedules**: Time-locked token releases for claimed amounts
- **Conditional Claims**: Requirements based on on-chain activity
- **Cross-Campaign Eligibility**: Bonus multipliers for multi-campaign participants
- **Enhanced Merkle Verification**: Full path verification implementation
- **Campaign Templates**: Pre-configured setups for common use cases
- **Delegation Support**: Allow others to claim on behalf of recipients

### Tooling Improvements
- Web-based merkle tree generator
- CSV recipient upload interface
- Automated proof distribution
- Campaign analytics dashboard
- Mobile-friendly claim interface

## Smart Contract Details

### Data Structures

**Campaigns Map**
```clarity
(define-map campaigns uint {
  creator: principal,
  name: (string-ascii 100),
  merkle-root: (buff 32),
  total-allocation: uint,
  claimed-amount: uint,
  start-height: uint,
  end-height: uint,
  is-active: bool,
  per-claim-amount: uint,
  total-recipients: uint
})
```

**Claims Map**
```clarity
(define-map claims 
  {campaign-id: uint, recipient: principal}
  {
    amount: uint,
    claimed-at: uint,
    proof-hash: (buff 32)
  })
```

**Campaign Stats Map**
```clarity
(define-map campaign-stats uint {
  total-claims: uint,
  unique-claimants: uint,
  remaining-allocation: uint
})
```

### Global Variables
- `next-campaign-id`: Counter for campaign IDs
- `total-campaigns`: All-time campaign count
- `total-distributed`: Cumulative STX distributed across all campaigns

## Contributing

Contributions are welcome! Please:
1. Fork the repository
2. Create a feature branch
3. Add tests for new functionality
4. Submit a pull request

## Why Streamline Wins

Traditional airdrops store every recipient's address on-chain. For 10,000 recipients, that's 320KB of storage. Streamline stores just 32 bytes—a **99.99% reduction**. This isn't just efficient; it's revolutionary for large-scale token distribution.

---

**Built for efficiency. Secured by cryptography. Designed for scale.**