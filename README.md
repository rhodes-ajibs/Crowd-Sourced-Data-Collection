# Crowd-Sourced Data Collection Smart Contract

A robust Clarity smart contract for the Stacks blockchain that enables decentralized data collection campaigns with automated validation and reward distribution.

## Overview

This contract allows campaign creators to crowdsource data from contributors, validate submissions, and automatically distribute STX rewards. It includes reputation tracking, platform fees, and comprehensive security features.

## Features

### Core Functionality
- **Campaign Creation**: Launch data collection campaigns with customizable parameters
- **Data Submission**: Contributors submit data with IPFS storage references
- **Validation System**: Campaign creators approve/reject submissions
- **Automated Rewards**: Secure reward distribution with platform fee deduction
- **Reputation Tracking**: Build contributor credibility through performance metrics

### Security Features
- Authorization checks on all privileged operations
- Double-spending prevention
- Budget overflow protection
- Emergency withdrawal mechanism
- Input validation and error handling

## Contract Architecture

### Data Structures

**Campaigns**
```clarity
{
  creator, title, description, reward-per-submission,
  total-budget, remaining-budget, min-submissions,
  max-submissions, current-submissions, is-active,
  created-at, expires-at
}
```

**Submissions**
```clarity
{
  campaign-id, contributor, data-hash, ipfs-cid,
  submitted-at, is-validated, is-approved,
  validator, reward-paid
}
```

**Reputation System**
- Campaign-specific contributor stats (submissions, earnings)
- Global user reputation (total/approved submissions, total earned)

## Usage Guide

### For Campaign Creators

**1. Create a Campaign**
```clarity
(create-campaign 
  "Data Collection Title"
  "Detailed description of required data"
  u1000000  ;; Reward per submission (1 STX in microSTX)
  u10       ;; Minimum submissions
  u100      ;; Maximum submissions
  u1440     ;; Duration in blocks (~10 days)
)
```

**2. Validate Submissions**
```clarity
(validate-submission u1 true)  ;; Approve submission #1
(validate-submission u2 false) ;; Reject submission #2
```

**3. Close Campaign**
```clarity
(close-campaign u1)  ;; Returns remaining budget
```

### For Contributors

**1. Submit Data**
```clarity
(submit-data 
  u1  ;; Campaign ID
  "abc123...def"  ;; Data hash (SHA-256)
  "QmX...abc"     ;; IPFS CID
)
```

**2. Claim Rewards**
```clarity
(claim-reward u1)  ;; Claim reward for submission #1
```

**3. Check Reputation**
```clarity
(get-user-reputation tx-sender)
```

## Read-Only Functions

| Function | Description |
|----------|-------------|
| `get-campaign` | Retrieve campaign details by ID |
| `get-submission` | Get submission information |
| `get-contributor-stats` | View contributor's campaign statistics |
| `get-user-reputation` | Check user's global reputation |
| `calculate-reward` | Calculate net reward after platform fees |
| `get-campaign-nonce` | Get total campaigns created |
| `get-submission-nonce` | Get total submissions made |

## Fee Structure

- **Platform Fee**: 5% (default, adjustable by owner up to 20%)
- **Reward Distribution**: 95% to contributor, 5% to platform
- Example: 1 STX reward = 0.95 STX to contributor + 0.05 STX platform fee

## Error Codes

| Code | Description |
|------|-------------|
| u100 | Owner-only operation |
| u101 | Campaign/submission not found |
| u102 | Unauthorized access |
| u103 | Already exists (duplicate) |
| u104 | Invalid amount/parameter |
| u105 | Campaign inactive/expired |
| u106 | Already submitted |
| u107 | Insufficient funds |
| u108 | Invalid status |
| u109 | No submissions available |
| u110 | Already validated |

## Administrative Functions

**Set Platform Fee** (Owner only)
```clarity
(set-platform-fee u10)  ;; Set to 10%
```

**Emergency Withdrawal** (Owner only)
```clarity
(emergency-withdraw u1)  ;; Withdraw remaining campaign budget
```

## Workflow Example

1. **Creator** creates campaign with 10 STX budget (10 submissions × 1 STX each)
2. **Contributor** submits data with IPFS reference
3. **Creator** validates and approves submission
4. **Contributor** claims 0.95 STX reward (0.05 STX goes to platform)
5. Process repeats until budget exhausted or campaign closed
6. **Creator** closes campaign and retrieves any remaining budget

## Best Practices

### For Campaign Creators
- Set realistic reward amounts to attract quality contributors
- Define clear data requirements in description
- Validate submissions promptly to maintain contributor engagement
- Monitor budget and submission quality regularly

### For Contributors
- Ensure data quality meets campaign requirements
- Store data securely on IPFS before submission
- Track multiple campaigns to maximize earnings
- Build reputation through consistent, quality submissions

## Technical Specifications

- **Language**: Clarity (Stacks blockchain)
- **Contract Size**: 298 lines
- **Storage**: On-chain metadata + IPFS references
- **Payment**: STX (microSTX denomination)
- **Block Time**: ~10 minutes (Stacks network)

## Security Considerations

1. **Budget Lock**: Campaign budget is locked in contract upon creation
2. **Single Claim**: Each submission can only claim reward once
3. **Validation Required**: Rewards only paid after creator approval
4. **Expiration Checks**: Campaigns expire after specified block height
5. **Authorization**: Strict access control on critical functions

## Future Enhancements

- Multi-validator consensus mechanism
- Dispute resolution system
- Staking for contributors
- Campaign templates
- Batch validation operations
- Partial reward payments
