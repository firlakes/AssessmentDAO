# AssessmentDAO

Taxpayer coordination protocol for assessment contestation enabling decentralized levy dispute resolution and equity-based appraisal review oracles.

## Overview

AssessmentDAO is a decentralized autonomous organization built on the Stacks blockchain that enables property taxpayers to contest property tax assessments through a transparent, oracle-based voting system. The protocol allows qualified appraisers to register as oracles, review disputed assessments, and vote on their validity, creating a decentralized alternative to traditional assessment appeal processes.

## Features

- **Decentralized Dispute Resolution**: Submit property assessment disputes with stake-based commitment
- **Oracle Registration System**: Qualified appraisers can register and participate as voting oracles
- **Transparent Voting Mechanism**: Oracle-based voting on disputed assessments with on-chain justifications
- **Automated Finalization**: Time-locked dispute resolution based on oracle consensus
- **Assessment History Tracking**: Complete on-chain record of property assessments and disputes
- **Reputation System**: Oracle reputation scoring based on review participation
- **Stake Requirements**: Economic incentives through STX staking for both disputants and oracles
- **Configurable Parameters**: Owner-controlled settings for minimum stakes and review periods

## Technical Specifications

### Blockchain Platform
- **Blockchain**: Stacks
- **Language**: Clarity 3.0
- **Token**: STX (for staking)

### Key Parameters

- **Minimum Dispute Stake**: 1,000,000 microSTX (1 STX)
- **Minimum Oracle Stake**: 5,000,000 microSTX (5 STX) - configurable
- **Review Period**: 144 blocks (approximately 24 hours) - configurable
- **Property ID Format**: ASCII string (max 64 characters)
- **Reasoning Length**: UTF-8 string (max 500 characters)
- **Vote Justification Length**: UTF-8 string (max 300 characters)

### Dispute Status Values

- `0` - Pending: Dispute submitted and awaiting oracle votes
- `1` - Under Review: Currently being evaluated
- `2` - Approved: Oracle consensus supports the contested assessment
- `3` - Rejected: Oracle consensus rejects the contested assessment
- `4` - Settled: Dispute has been finalized

### Error Codes

- `u100` - Owner only operation
- `u101` - Record not found
- `u102` - Unauthorized action
- `u103` - Record already exists
- `u104` - Invalid status for operation
- `u105` - Insufficient stake amount
- `u106` - Dispute is closed for voting
- `u107` - Already voted on this dispute
- `u108` - Invalid amount provided

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) installed
- [Node.js](https://nodejs.org/) v14 or higher
- Stacks wallet for deployment

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd AssessmentDAO
```

2. Navigate to the contract directory:
```bash
cd AssessmentDAO_contract
```

3. Install dependencies:
```bash
npm install
```

4. Verify contract syntax:
```bash
clarinet check
```

5. Run tests:
```bash
clarinet test
```

## Usage Examples

### For Taxpayers

#### Submit a Property Assessment Dispute

```clarity
(contract-call? .AssessmentDAO submit-dispute
  "PROPERTY-ID-12345"     ;; property-id
  u250000000              ;; current-assessment (250,000 STX)
  u200000000              ;; contested-assessment (200,000 STX)
  u"Assessment appears inflated compared to comparable properties in the neighborhood. Recent sales data supports a lower valuation."
)
```

### For Oracles/Appraisers

#### Register as an Oracle

```clarity
(contract-call? .AssessmentDAO register-oracle)
```

#### Vote on a Dispute

```clarity
(contract-call? .AssessmentDAO vote-on-dispute
  u0                      ;; dispute-id
  true                    ;; vote (true = approve, false = reject)
  u"Contested assessment is supported by comparable property analysis and recent market data."
)
```

#### Deregister and Withdraw Stake

```clarity
(contract-call? .AssessmentDAO deregister-oracle)
```

### Administrative Functions

#### Finalize a Dispute

```clarity
(contract-call? .AssessmentDAO finalize-dispute u0)
```

#### Update Minimum Oracle Stake (Owner Only)

```clarity
(contract-call? .AssessmentDAO set-min-oracle-stake u10000000)
```

#### Update Review Period (Owner Only)

```clarity
(contract-call? .AssessmentDAO set-review-period u288)
```

## Contract Functions Documentation

### Public Functions

#### `submit-dispute`
Submits a new property assessment dispute.

**Parameters:**
- `property-id` (string-ascii 64): Unique identifier for the property
- `current-assessment` (uint): Current assessed value in microSTX
- `contested-assessment` (uint): Proposed alternative assessment in microSTX
- `reasoning` (string-utf8 500): Explanation for the dispute

**Returns:** `(response uint uint)` - Dispute ID on success

**Stake Required:** 1,000,000 microSTX (automatically transferred to contract)

---

#### `register-oracle`
Registers the caller as an oracle/appraiser.

**Parameters:** None

**Returns:** `(response bool uint)` - Success indicator

**Stake Required:** Current minimum oracle stake (default: 5,000,000 microSTX)

**Initial Reputation:** 100

---

#### `vote-on-dispute`
Allows an active oracle to vote on a pending dispute.

**Parameters:**
- `dispute-id` (uint): ID of the dispute to vote on
- `vote` (bool): true for approve, false for reject
- `justification` (string-utf8 300): Reasoning for the vote

**Returns:** `(response bool uint)` - Success indicator

**Requirements:**
- Caller must be an active oracle
- Dispute must be in pending status
- Oracle cannot have already voted on this dispute

---

#### `finalize-dispute`
Finalizes a dispute based on oracle votes after the review period.

**Parameters:**
- `dispute-id` (uint): ID of the dispute to finalize

**Returns:** `(response uint uint)` - Final status on success

**Requirements:**
- Dispute must be in pending status
- Review period must have elapsed
- Automatically updates assessment history if approved
- Returns stake to taxpayer if approved

---

#### `deregister-oracle`
Deregisters the caller as an oracle and returns their stake.

**Parameters:** None

**Returns:** `(response bool uint)` - Success indicator

**Effects:**
- Marks oracle as inactive
- Returns staked STX to the oracle

---

#### `set-min-oracle-stake`
Updates the minimum stake required for oracle registration (owner only).

**Parameters:**
- `new-stake` (uint): New minimum stake in microSTX

**Returns:** `(response bool uint)` - Success indicator

**Authorization:** Contract owner only

---

#### `set-review-period`
Updates the review period for disputes (owner only).

**Parameters:**
- `new-period` (uint): New review period in blocks

**Returns:** `(response bool uint)` - Success indicator

**Authorization:** Contract owner only

### Read-Only Functions

#### `get-dispute`
Retrieves complete details of a dispute.

**Parameters:**
- `dispute-id` (uint): ID of the dispute

**Returns:** `(response (optional {...}) uint)` - Dispute data or none

---

#### `get-oracle`
Retrieves oracle registration details.

**Parameters:**
- `oracle-addr` (principal): Address of the oracle

**Returns:** `(response (optional {...}) uint)` - Oracle data or none

---

#### `get-dispute-vote`
Retrieves an oracle's vote on a specific dispute.

**Parameters:**
- `dispute-id` (uint): ID of the dispute
- `oracle-addr` (principal): Address of the oracle

**Returns:** `(response (optional {...}) uint)` - Vote data or none

---

#### `get-assessment-history`
Retrieves assessment history for a property.

**Parameters:**
- `property-id` (string-ascii 64): Property identifier

**Returns:** `(response (optional {...}) uint)` - Assessment history or none

---

#### `get-dispute-nonce`
Returns the current dispute counter.

**Returns:** `(response uint uint)` - Next available dispute ID

---

#### `get-min-oracle-stake`
Returns the current minimum oracle stake requirement.

**Returns:** `(response uint uint)` - Stake amount in microSTX

---

#### `get-review-period`
Returns the current review period duration.

**Returns:** `(response uint uint)` - Review period in blocks

---

#### `is-active-oracle`
Checks if an address is an active oracle.

**Parameters:**
- `oracle-addr` (principal): Address to check

**Returns:** `(response bool uint)` - Active status

---

#### `get-dispute-summary`
Retrieves a summary of dispute voting results.

**Parameters:**
- `dispute-id` (uint): ID of the dispute

**Returns:** `(response {...} uint)` - Summary including vote counts and result

## Deployment Guide

### Devnet Deployment

1. Start local Devnet:
```bash
clarinet integrate
```

2. Deploy contract:
```bash
clarinet deployments apply -p deployments/devnet.yaml
```

### Testnet Deployment

1. Configure your Testnet settings in `settings/Testnet.toml`

2. Deploy to Testnet:
```bash
clarinet deployments apply -p deployments/testnet.yaml --network testnet
```

### Mainnet Deployment

1. Configure your Mainnet settings in `settings/Mainnet.toml`

2. Ensure thorough testing and audit completion

3. Deploy to Mainnet:
```bash
clarinet deployments apply -p deployments/mainnet.yaml --network mainnet
```

4. Verify the contract deployment on a Stacks explorer

## Security Notes

### For Users

- **Stake at Risk**: Dispute stakes are only returned if the oracle consensus approves the contested assessment
- **Oracle Requirements**: Only active, registered oracles can vote on disputes
- **Time Locks**: Disputes cannot be finalized until the review period (default 144 blocks) has elapsed
- **Immutable Votes**: Once cast, oracle votes cannot be changed or withdrawn

### For Developers

- **Access Control**: Administrative functions are restricted to the contract owner
- **Validation**: All input parameters are validated before processing
- **Reentrancy Protection**: Clarity's design prevents reentrancy attacks
- **Economic Security**: Stake requirements align incentives for honest participation
- **No Upgrade Path**: This contract cannot be upgraded once deployed; thorough testing is essential

### Best Practices

1. **Audit Before Deployment**: Have the contract professionally audited
2. **Test Thoroughly**: Use Devnet and Testnet extensively before Mainnet deployment
3. **Monitor Initial Usage**: Closely watch early disputes for unexpected behavior
4. **Document Property IDs**: Establish clear property identification standards
5. **Oracle Vetting**: Consider implementing oracle qualification criteria off-chain
6. **Dispute Resolution**: Establish clear guidelines for assessment evaluation

### Known Considerations

- **Oracle Participation**: System effectiveness depends on active oracle participation
- **Consensus Mechanism**: Simple majority voting may need enhancement for edge cases
- **Reputation System**: Reputation scores are tracked but not currently used in vote weighting
- **Finality**: Finalized disputes cannot be reopened or appealed within the contract
- **Property ID Management**: No validation of property ID format or uniqueness across disputes

## Data Structures

### Dispute Record
```clarity
{
  taxpayer: principal,
  property-id: (string-ascii 64),
  current-assessment: uint,
  contested-assessment: uint,
  reasoning: (string-utf8 500),
  stake-amount: uint,
  status: uint,
  created-at: uint,
  total-votes-approve: uint,
  total-votes-reject: uint
}
```

### Oracle Record
```clarity
{
  registered-at: uint,
  stake-amount: uint,
  reputation-score: uint,
  total-reviews: uint,
  active: bool
}
```

### Vote Record
```clarity
{
  vote: bool,
  justification: (string-utf8 300),
  voted-at: uint
}
```

### Assessment History Record
```clarity
{
  last-assessment: uint,
  last-updated: uint,
  dispute-count: uint
}
```

## Contributing

Contributions are welcome. Please:

1. Fork the repository
2. Create a feature branch
3. Add tests for new functionality
4. Ensure all tests pass with `clarinet test`
5. Submit a pull request with clear description

## License

This project's license is specified in the repository. Please review before use or contribution.

## Support

For issues, questions, or contributions, please use the repository's issue tracker.

## Version

Current Version: 1.0.0

## Acknowledgments

Built on the Stacks blockchain using Clarity smart contract language.
