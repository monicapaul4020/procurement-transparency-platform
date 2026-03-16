
## Overview

This platform enables governments and public institutions to record contract bids, vendor proposals, and award decisions on the blockchain. Every action is permanently recorded, ensuring accountability and reducing corruption in public spending.

## Core Features

### Procurement Management
- Create procurement opportunities with detailed specifications
- Set bidding periods and eligibility criteria
- Track procurement status from open to awarded

### Bid Submission
- Vendors submit sealed bids with pricing and proposals
- Bid amounts are hashed until evaluation begins
- Support for multiple bids per vendor across different procurements

### Evaluation & Awards
- Review committee can score bids based on criteria
- Transparent award process with justification
- Automatic disqualification handling

### Audit Trail
- Complete history of all procurement activities
- Immutable records prevent tampering
- Public verification of fairness

## Data Structures

### Procurement Record
- Unique procurement ID
- Issuing authority
- Title and description
- Budget allocation
- Opening and closing dates
- Status tracking
- Winner information

### Bid Record
- Bid reference number
- Associated procurement
- Vendor information
- Bid amount
- Submission timestamp
- Evaluation score
- Status

## Smart Contract Functions

### Administrative
- `create-procurement` - Launch new procurement opportunity
- `close-procurement` - End bidding period
- `award-contract` - Select winning bid
- `cancel-procurement` - Cancel procurement with reason

### Vendor Operations
- `submit-bid` - Register bid for procurement
- `withdraw-bid` - Remove bid before deadline
- `update-vendor-profile` - Maintain vendor information

### Evaluation
- `evaluate-bid` - Score bid on criteria
- `disqualify-bid` - Remove non-compliant bids
- `challenge-decision` - Contest award decision

### Queries
- `get-procurement` - Retrieve procurement details
- `get-bid` - View bid information
- `get-bids-for-procurement` - List all procurement bids
- `get-vendor-bids` - View vendor's bid history
- `get-procurement-count` - Total procurements
- `is-authorized-evaluator` - Check evaluation permissions

## Security Features

- Role-based access control
- Authority verification for sensitive operations
- Bid confidentiality during submission phase
- Challenge mechanism for fairness disputes

## Setup

```bash
# Install dependencies
npm install

# Check contract syntax
clarinet check

# Run tests
npm test
```

## Usage Example

```clarity
;; Authority creates procurement
(contract-call? .procurement-platform create-procurement 
  u1000000 
  "Highway Repair Project"
  "Complete resurfacing of Route 101"
  u144 
  u720)

;; Vendor submits bid
(contract-call? .procurement-platform submit-bid 
  u1 
  u950000 
  "Detailed proposal with timeline")

;; Evaluate bid
(contract-call? .procurement-platform evaluate-bid 
  u1 
  u95)

;; Award contract
(contract-call? .procurement-platform award-contract 
  u1 
  "Best technical proposal and competitive pricing")
```

## License

MIT
