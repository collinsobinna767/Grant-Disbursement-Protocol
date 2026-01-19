# Research Grant Protocol Smart Contract

## Overview

The Research Grant Protocol is a decentralized, blockchain-based funding system built on the Stacks blockchain using Clarity smart contracts. It enables researchers to submit funding proposals that undergo rigorous peer review evaluation, with approved proposals automatically receiving fund disbursement based on collective reviewer assessments.

## Key Features

- **Transparent Proposal Submission**: Researchers can submit detailed funding proposals with title, description, and requested amount
- **Decentralized Peer Review**: Authorized reviewers evaluate proposals across multiple criteria
- **Automated Fund Distribution**: Approved proposals automatically receive funds from the contract treasury
- **Reputation System**: Track reviewer participation and performance metrics
- **Governance Controls**: Administrative functions for managing reviewers and treasury

## Architecture

### Core Components

1. **Proposal Management**: Storage and lifecycle management of research proposals
2. **Peer Review System**: Multi-criteria evaluation with weighted scoring
3. **Treasury Management**: Secure fund storage and automated disbursement
4. **Access Control**: Role-based permissions for administrators and reviewers

### Data Structures

#### Research Proposals
- Proposal ID (unique identifier)
- Title (max 200 characters)
- Description (max 2000 characters)
- Researcher principal address
- Funding amount requested
- Submission block height
- Status (pending/approved/rejected/funded)
- Evaluation scores and metrics

#### Evaluation Records
- Technical merit score (0-100)
- Innovation score (0-100)
- Feasibility score (0-100)
- Impact score (0-100)
- Weighted composite score
- Evaluation timestamp

#### Peer Reviewer Registry
- Active status
- Total reviews completed
- Reputation score

## Configuration Parameters

### Proposal Limits
- Minimum funding amount: 1,000,000 microSTX (1 STX)
- Maximum funding amount: 100,000,000,000 microSTX (100,000 STX)
- Treasury capacity limit: 1,000,000,000,000 microSTX (1,000,000 STX)

### Review Process
- Review period: 144 blocks (approximately 24 hours)
- Minimum reviews required: 3
- Approval threshold: 70 out of 100 average score

### Score Weighting
The composite score is calculated using the following weights:
- Technical Merit: 25%
- Innovation: 30%
- Feasibility: 25%
- Impact: 20%

## Public Functions

### For Researchers

#### create-research-proposal
```clarity
(create-research-proposal (title (string-ascii 200)) (description (string-ascii 2000)) (funding-amount-requested uint))
```
Submit a new research funding proposal. Returns the proposal ID.

**Validations**:
- Title must be 1-200 characters
- Description must be 1-2000 characters
- Funding amount must be within configured bounds

### For Peer Reviewers

#### evaluate-proposal
```clarity
(evaluate-proposal (proposal-id uint) (technical-merit-score uint) (innovation-score uint) (feasibility-score uint) (impact-score uint))
```
Submit an evaluation for a pending proposal. Returns the weighted composite score.

**Requirements**:
- Must be an authorized reviewer
- All scores must be 0-100
- Cannot evaluate the same proposal twice
- Must evaluate before review period ends

### For Any User

#### finalize-proposal-evaluation
```clarity
(finalize-proposal-evaluation (proposal-id uint))
```
Complete the review process and determine approval status. Returns the final score and status.

**Requirements**:
- Review period must have ended
- Minimum number of reviews must be met
- Proposal must still be in pending status

#### transfer-approved-grant
```clarity
(transfer-approved-grant (proposal-id uint))
```
Disburse funds to the researcher for an approved proposal. Returns the transferred amount.

**Requirements**:
- Proposal must be approved
- Cannot be funded twice
- Treasury must have sufficient balance

#### deposit-treasury-funds
```clarity
(deposit-treasury-funds (deposit-amount uint))
```
Add funds to the contract treasury. Returns the new treasury balance.

**Requirements**:
- Deposit must not exceed treasury capacity
- Amount must be greater than zero

### For Administrators

#### authorize-peer-reviewer
```clarity
(authorize-peer-reviewer (evaluator-principal principal))
```
Grant peer reviewer status to an address. Only callable by contract administrator.

#### revoke-reviewer-authorization
```clarity
(revoke-reviewer-authorization (evaluator-principal principal))
```
Remove peer reviewer status from an address. Only callable by contract administrator.

## Read-Only Functions

### get-proposal-details
Returns complete information about a specific proposal including evaluation results.

### get-evaluation-record
Retrieves a specific reviewer's evaluation for a proposal.

### check-reviewer-authorization
Verifies if an address has active reviewer authorization.

### get-protocol-statistics
Returns comprehensive protocol statistics including next proposal ID, total grants distributed, and treasury balance.

### get-disbursement-record
Retrieves disbursement information for a funded proposal.

### has-review-period-ended
Checks if the review period has concluded for a given submission block height.

## Error Codes

### Access Control
- ERR-UNAUTHORIZED-ACCESS (100): Caller is not the administrator
- ERR-NOT-AUTHORIZED-EVALUATOR (111): Caller is not an authorized reviewer

### Proposal State
- ERR-PROPOSAL-NOT-FOUND (101): Proposal ID does not exist
- ERR-PROPOSAL-ALREADY-EXISTS (105): Proposal already exists
- ERR-PROPOSAL-ALREADY-EVALUATED (106): Proposal has already been finalized
- ERR-PROPOSAL-ALREADY-FUNDED (112): Grant already disbursed
- ERR-PROPOSAL-NOT-APPROVED (113): Proposal not approved for funding

### Input Validation
- ERR-INVALID-PROPOSAL-TITLE (102): Title violates length constraints
- ERR-INVALID-PROPOSAL-DESCRIPTION (103): Description violates length constraints
- ERR-INVALID-FUNDING-AMOUNT (104): Amount outside acceptable bounds
- ERR-INVALID-SCORE (110): Score exceeds maximum
- ERR-INVALID-EVALUATOR (117): Evaluator principal not eligible

### Review Process
- ERR-EVALUATION-PERIOD-NOT-ENDED (107): Review period still active
- ERR-EVALUATION-PERIOD-ACTIVE (114): Cannot finalize during review period
- ERR-EVALUATOR-ALREADY-VOTED (109): Reviewer already evaluated this proposal
- ERR-INSUFFICIENT-EVALUATIONS (115): Not enough reviews submitted

### Financial Operations
- ERR-INSUFFICIENT-CONTRACT-BALANCE (108): Treasury lacks funds
- ERR-CONTRACT-BALANCE-OVERFLOW (118): Deposit exceeds capacity
- ERR-TRANSFER-FAILED (116): STX transfer operation failed

## Workflow

### Standard Proposal Lifecycle

1. **Submission**: Researcher calls `create-research-proposal` with details
2. **Review Period**: Authorized reviewers call `evaluate-proposal` within 144 blocks
3. **Finalization**: Anyone calls `finalize-proposal-evaluation` after review period
4. **Disbursement**: If approved, anyone calls `transfer-approved-grant` to release funds

### Treasury Management

1. **Funding**: Users deposit STX using `deposit-treasury-funds`
2. **Distribution**: Approved proposals automatically draw from treasury
3. **Tracking**: Protocol maintains cumulative disbursement statistics

## Security Considerations

- Only the contract administrator can manage reviewer authorization
- Reviewers cannot evaluate the same proposal multiple times
- Proposals cannot be funded twice
- Treasury deposits are validated to prevent overflow
- All fund transfers use secure STX transfer primitives