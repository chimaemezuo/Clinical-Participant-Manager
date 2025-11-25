# Decentralized Clinical Research Protocol Manager

## Overview

This smart contract provides a transparent, blockchain-based infrastructure for managing clinical research trials on the Stacks blockchain. It enables researchers to conduct studies with verifiable data integrity while participants receive immediate, transparent payments for their contributions.

## Key Features

- Protocol lifecycle management (draft, recruiting, active, completed, cancelled)
- Participant enrollment and tracking
- Secure data collection through cryptographic hashing
- Automated compensation distribution
- Immutable audit trail for regulatory compliance
- Budget allocation and tracking
- Data verification by researchers

## Protocol Lifecycle

1. **Draft**: Protocol is created but not yet accepting participants
2. **Recruiting**: Protocol is actively enrolling participants
3. **Active**: Data collection phase is underway
4. **Completed**: Protocol has finished successfully
5. **Cancelled**: Protocol has been terminated (emergency only)

## Data Phase Types

- Screening (0)
- Baseline (1)
- Follow-up (2)
- Adverse Event (3)
- Completion (4)

## Compensation Types

- Enrollment (0): Paid when participant enrolls
- Visit (1): Paid for each data submission
- Completion (2): Paid upon protocol completion
- Early Withdrawal (3): Partial payment if participant withdraws

## Public Functions

### For Researchers

#### create-clinical-protocol
Creates a new clinical research protocol.

**Parameters:**
- `protocol-title` (string-ascii 256): Title of the protocol
- `protocol-description` (string-ascii 1024): Detailed description
- `max-participants` (uint): Maximum number of participants allowed
- `enrollment-payment` (uint): Payment amount for enrollment
- `visit-payment` (uint): Payment amount per visit/data submission
- `completion-payment` (uint): Payment amount for completing the protocol
- `duration-blocks` (uint): Expected duration in blocks
- `total-budget` (uint): Total budget allocated for the protocol

**Returns:** Protocol ID

**Validations:**
- Title length: 1-256 characters
- Description length: 1-1024 characters
- Max participants: 1-10,000
- Duration: 1-1,000,000 blocks
- Budget must cover all potential payments

#### activate-recruitment
Transitions a protocol from draft to recruiting status.

**Parameters:**
- `protocol-id` (uint): ID of the protocol to activate

**Authorization:** Must be called by the lead researcher

#### start-data-collection
Transitions a protocol from recruiting to active status.

**Parameters:**
- `protocol-id` (uint): ID of the protocol

**Authorization:** Must be called by the lead researcher

#### verify-data-submission
Verifies the authenticity of data submitted by a participant.

**Parameters:**
- `protocol-id` (uint): ID of the protocol
- `participant-principal` (principal): Address of the participant
- `phase-type` (uint): Type of data phase (0-4)
- `submission-id` (uint): ID of the submission to verify

**Authorization:** Must be called by the lead researcher

#### complete-protocol
Marks a protocol as completed.

**Parameters:**
- `protocol-id` (uint): ID of the protocol

**Authorization:** Must be called by the lead researcher

#### emergency-cancel-protocol
Cancels a protocol in emergency situations.

**Parameters:**
- `protocol-id` (uint): ID of the protocol

**Authorization:** Must be called by the contract administrator

### For Participants

#### enroll-participant
Enrolls the caller in an actively recruiting protocol.

**Parameters:**
- `protocol-id` (uint): ID of the protocol to enroll in

**Validations:**
- Protocol must be in recruiting status
- Participant cannot already be enrolled
- Protocol must have available capacity

**Effects:** Automatically processes enrollment payment

#### record-data-submission
Records a cryptographic hash of clinical data submitted by the participant.

**Parameters:**
- `protocol-id` (uint): ID of the protocol
- `phase-type` (uint): Type of data phase (0-4)
- `data-hash` (buff 32): SHA-256 hash of the data

**Validations:**
- Protocol must be in active status
- Participant must be enrolled and eligible
- Data hash cannot be empty (all zeros)

**Effects:** Automatically processes visit payment

#### withdraw-from-protocol
Allows a participant to withdraw from a protocol.

**Parameters:**
- `protocol-id` (uint): ID of the protocol
- `reason-text` (optional string-ascii 256): Optional withdrawal reason

**Effects:**
- Updates participation status to withdrawn
- Decrements protocol participant count
- Processes partial withdrawal compensation (50% of completion payment)

## Read-Only Functions

### get-protocol-details
Retrieves complete metadata for a protocol.

**Parameters:**
- `protocol-id` (uint): ID of the protocol

**Returns:** Protocol details or none

### get-participant-details
Retrieves enrollment and engagement data for a participant.

**Parameters:**
- `protocol-id` (uint): ID of the protocol
- `participant-principal` (principal): Address of the participant

**Returns:** Participant enrollment details or none

### get-submission-details
Retrieves specific data submission record.

**Parameters:**
- `protocol-id` (uint): ID of the protocol
- `participant-principal` (principal): Address of the participant
- `phase-type` (uint): Type of data phase
- `submission-id` (uint): ID of the submission

**Returns:** Submission details including verification status or none

### get-payment-details
Retrieves specific compensation transaction record.

**Parameters:**
- `protocol-id` (uint): ID of the protocol
- `participant-principal` (principal): Address of the participant
- `transaction-id` (uint): ID of the transaction

**Returns:** Payment transaction details or none

### is-participant-enrolled
Checks if a principal is enrolled in a protocol.

**Parameters:**
- `protocol-id` (uint): ID of the protocol
- `participant-principal` (principal): Address to check

**Returns:** Boolean indicating enrollment status

### get-enrollment-capacity
Calculates current enrollment capacity metrics.

**Parameters:**
- `protocol-id` (uint): ID of the protocol

**Returns:** Object containing enrolled count, max capacity, and available slots

### get-budget-status
Calculates current budget allocation and expenditure.

**Parameters:**
- `protocol-id` (uint): ID of the protocol

**Returns:** Object containing total budget, remaining balance, and total spent

## Error Codes

- `u100`: Unauthorized access
- `u101`: Protocol not found
- `u102`: Protocol already exists
- `u103`: Protocol not active
- `u104`: Protocol already active
- `u105`: Participant not found
- `u106`: Participant already enrolled
- `u107`: Invalid protocol status
- `u108`: Insufficient funds
- `u109`: Payment already processed
- `u110`: Invalid data type
- `u111`: Data already submitted
- `u112`: Invalid payment amount
- `u113`: Protocol capacity exceeded
- `u114`: Invalid protocol duration
- `u115`: Participant not eligible
- `u116`: Invalid input
- `u117`: Invalid protocol ID

## Security Considerations

- All payments are processed automatically through the contract
- Data is stored as cryptographic hashes only (actual data stored off-chain)
- Participant privacy is maintained through principal addresses
- Only authorized researchers can manage their protocols
- Emergency cancellation restricted to contract administrator
- All actions create an immutable audit trail

## Usage Example

```clarity
;; Researcher creates a protocol
(create-clinical-protocol 
  "Phase II Clinical Trial" 
  "A randomized controlled trial studying treatment efficacy"
  u100 ;; max participants
  u1000 ;; enrollment payment
  u500 ;; visit payment
  u5000 ;; completion payment
  u52560 ;; ~1 year duration
  u650000) ;; total budget

;; Activate recruitment
(activate-recruitment u1)

;; Participant enrolls
(enroll-participant u1)

;; Start data collection
(start-data-collection u1)

;; Participant submits data
(record-data-submission u1 u1 0x1234...) ;; baseline data

;; Researcher verifies submission
(verify-data-submission u1 'ST1PARTICIPANT... u1 u1)
```

## Limitations

- Maximum 10,000 participants per protocol
- Maximum protocol duration of 1,000,000 blocks
- Title limited to 256 characters
- Description limited to 1,024 characters
- Withdrawal reason limited to 256 characters
- Data stored as hashes only (32 bytes)