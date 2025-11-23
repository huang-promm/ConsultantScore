# ConsultantScore

A decentralized reputation oracle for consultants built on the Stacks blockchain. ConsultantScore tracks project success rates, client satisfaction, and industry expertise with portfolio-backed scoring and time-decay updates to maintain current and accurate consultant reputations.

## Overview

ConsultantScore provides a transparent, blockchain-based reputation system that helps clients identify qualified consultants and enables consultants to build verifiable track records. The smart contract implements a sophisticated scoring algorithm that considers multiple factors including project outcomes, client satisfaction, portfolio evidence, and recency through time-decay mechanisms.

## Features

### Core Functionality

- **Consultant Registration**: Consultants can register profiles with expertise areas (up to 10 specializations)
- **Project Tracking**: Record projects with consultant-client relationships, industry categories, and project values
- **Client Ratings**: Clients rate completed projects with success indicators and satisfaction scores (0-100 scale)
- **Portfolio Management**: Consultants build portfolios with descriptions, industry tags, and optional evidence hashes
- **Expertise Verification**: Authorized verifiers can validate consultant expertise in specific industries
- **Time-Decay Scoring**: Reputation scores decay over time to encourage recent activity and maintain relevance

### Scoring System

The overall consultant score (0-100) is calculated using:

- **Success Rate (40% weight)**: Percentage of successfully completed projects
- **Average Satisfaction (40% weight)**: Mean client satisfaction score across all rated projects
- **Portfolio Bonus (20% weight)**: Up to 20 bonus points based on portfolio items (2 points per item, max 10 items)
- **Time-Decay Factor**: Scores decay at 0.01% per day (144 blocks), with a minimum floor of 50%

### Access Control

- **Contract Owner**: Can add/remove authorized verifiers and update platform fees
- **Authorized Verifiers**: Can verify consultant expertise in specific industries
- **Consultants**: Can register, add portfolio items, and update active status
- **Clients**: Can complete projects and provide ratings

## Technical Specifications

### Blockchain Platform

- **Network**: Stacks
- **Language**: Clarity (Version 3)
- **Epoch**: Latest

### Contract Constants

```clarity
MIN_SCORE: 0
MAX_SCORE: 100
DECAY_PERIOD: 144 blocks (~1 day with 10-minute blocks)
DECAY_RATE: 1 basis point (0.01%)
PLATFORM_FEE: 25 basis points (0.25%)
```

### Error Codes

- `u100`: ERR_UNAUTHORIZED - Caller lacks required permissions
- `u101`: ERR_NOT_FOUND - Requested resource does not exist
- `u102`: ERR_ALREADY_EXISTS - Resource already exists
- `u103`: ERR_INVALID_SCORE - Score outside valid range (0-100)
- `u104`: ERR_INVALID_PARAMS - Invalid function parameters
- `u105`: ERR_NOT_CLIENT - Caller is not the project client
- `u106`: ERR_ALREADY_RATED - Project already rated by client

### Data Structures

#### Consultant Profile
```clarity
{
  total-projects: uint,
  successful-projects: uint,
  total-satisfaction-score: uint,
  rating-count: uint,
  expertise-areas: (list 10 (string-ascii 50)),
  registration-block: uint,
  active: bool
}
```

#### Project Record
```clarity
{
  consultant: principal,
  client: principal,
  success: bool,
  satisfaction-score: uint,
  completion-block: uint,
  industry: (string-ascii 50),
  project-value: uint,
  verified: bool
}
```

#### Portfolio Item
```clarity
{
  description: (string-ascii 256),
  industry: (string-ascii 50),
  completion-block: uint,
  evidence-hash: (optional (buff 32))
}
```

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) - Clarity runtime and development tool
- Node.js (v14 or higher)
- A Stacks wallet for deployment

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd ConsultantScore
```

2. Navigate to the contract directory:
```bash
cd ConsultantScore_contract
```

3. Install dependencies:
```bash
npm install
```

4. Run Clarinet console for testing:
```bash
clarinet console
```

5. Run contract checks:
```bash
clarinet check
```

## Usage Examples

### Register as a Consultant

```clarity
(contract-call? .ConsultantScore register-consultant
  (list "Blockchain Development" "Smart Contracts" "DeFi"))
```

### Add a Project

```clarity
(contract-call? .ConsultantScore add-project
  'ST1CONSULTANT...  ;; consultant principal
  'ST1CLIENT...      ;; client principal
  "DeFi"             ;; industry
  u100000000)        ;; project value in micro-STX
```

### Complete and Rate a Project

Clients rate completed projects with success status and satisfaction score:

```clarity
(contract-call? .ConsultantScore complete-project
  u1      ;; project-id
  true    ;; success (true/false)
  u95)    ;; satisfaction-score (0-100)
```

### Add Portfolio Item

```clarity
(contract-call? .ConsultantScore add-portfolio-item
  "Built decentralized exchange with 100M+ TVL"
  "DeFi"
  (some 0x1234...)) ;; optional evidence hash
```

### Get Consultant Score

```clarity
(contract-call? .ConsultantScore get-consultant-score 'ST1CONSULTANT...)
```

Returns:
```clarity
{
  success-rate: u85,
  avg-satisfaction: u92,
  overall-score: u88,
  total-projects: u20,
  portfolio-bonus: u20,
  decay-factor: u95
}
```

### Verify Expertise (Authorized Verifiers Only)

```clarity
(contract-call? .ConsultantScore verify-expertise
  'ST1CONSULTANT...
  "Enterprise Architecture")
```

### Update Active Status

Consultants can toggle their availability:

```clarity
(contract-call? .ConsultantScore update-active-status true)
```

### Query Functions

#### Get Consultant Profile
```clarity
(contract-call? .ConsultantScore get-consultant 'ST1CONSULTANT...)
```

#### Get Project Details
```clarity
(contract-call? .ConsultantScore get-project u1)
```

#### Get Expertise Verification
```clarity
(contract-call? .ConsultantScore get-expertise-verification
  'ST1CONSULTANT...
  "Blockchain Development")
```

#### Get Portfolio Item
```clarity
(contract-call? .ConsultantScore get-portfolio-item
  'ST1CONSULTANT...
  u1)
```

#### Check Verifier Authorization
```clarity
(contract-call? .ConsultantScore is-authorized-verifier 'ST1VERIFIER...)
```

## Contract Functions Documentation

### Public Functions

#### register-consultant
Registers a new consultant profile.
- **Parameters**: `expertise-areas` - list of up to 10 expertise areas (string-ascii 50)
- **Access**: Any principal (one-time registration)
- **Returns**: `(ok true)` on success
- **Errors**: ERR_ALREADY_EXISTS if already registered

#### add-project
Creates a new project record.
- **Parameters**:
  - `consultant` - consultant's principal
  - `client` - client's principal
  - `industry` - industry category (string-ascii 50)
  - `project-value` - project value in micro-STX
- **Access**: Anyone can create project records
- **Returns**: `(ok project-id)` with new project ID
- **Errors**: ERR_NOT_FOUND if consultant doesn't exist, ERR_INVALID_PARAMS if project-value is zero

#### complete-project
Completes a project and records client rating.
- **Parameters**:
  - `project-id` - ID of the project to complete
  - `success` - whether project was successful (bool)
  - `satisfaction-score` - client satisfaction (0-100)
- **Access**: Only the project's client
- **Returns**: `(ok true)` on success
- **Errors**: ERR_NOT_FOUND, ERR_NOT_CLIENT, ERR_ALREADY_RATED, ERR_INVALID_SCORE

#### add-portfolio-item
Adds an item to consultant's portfolio.
- **Parameters**:
  - `description` - description of work (string-ascii 256)
  - `industry` - industry category (string-ascii 50)
  - `evidence-hash` - optional hash of supporting evidence (buff 32)
- **Access**: Registered consultants only
- **Returns**: `(ok item-id)` with new portfolio item ID
- **Errors**: ERR_NOT_FOUND if not a registered consultant

#### verify-expertise
Verifies a consultant's expertise in a specific industry.
- **Parameters**:
  - `consultant` - consultant's principal
  - `industry` - industry to verify (string-ascii 50)
- **Access**: Authorized verifiers only
- **Returns**: `(ok true)` on success
- **Errors**: ERR_UNAUTHORIZED, ERR_NOT_FOUND

#### update-active-status
Updates consultant's active/inactive status.
- **Parameters**: `active` - active status (bool)
- **Access**: Registered consultants only
- **Returns**: `(ok true)` on success
- **Errors**: ERR_NOT_FOUND

### Admin Functions

#### add-authorized-verifier
Adds a principal to the authorized verifiers list.
- **Parameters**: `verifier` - principal to authorize
- **Access**: Contract owner only
- **Returns**: `(ok true)` on success
- **Errors**: ERR_UNAUTHORIZED

#### remove-authorized-verifier
Removes a principal from the authorized verifiers list.
- **Parameters**: `verifier` - principal to deauthorize
- **Access**: Contract owner only
- **Returns**: `(ok true)` on success
- **Errors**: ERR_UNAUTHORIZED

#### update-platform-fee
Updates the platform fee (max 10%).
- **Parameters**: `new-fee` - fee in basis points (max 1000)
- **Access**: Contract owner only
- **Returns**: `(ok true)` on success
- **Errors**: ERR_UNAUTHORIZED, ERR_INVALID_PARAMS

### Read-Only Functions

#### get-consultant
Retrieves consultant profile data.
- **Parameters**: `consultant` - consultant's principal
- **Returns**: `(ok (some profile))` or `(ok none)`

#### get-project
Retrieves project details.
- **Parameters**: `project-id` - project ID
- **Returns**: `(ok (some project))` or `(ok none)`

#### get-consultant-score
Calculates and returns comprehensive consultant score.
- **Parameters**: `consultant` - consultant's principal
- **Returns**: Score breakdown including success rate, satisfaction, overall score, and decay factor
- **Errors**: ERR_NOT_FOUND

#### get-expertise-verification
Retrieves expertise verification status.
- **Parameters**:
  - `consultant` - consultant's principal
  - `industry` - industry name
- **Returns**: `(ok (some verification))` or `(ok none)`

#### get-portfolio-item
Retrieves a specific portfolio item.
- **Parameters**:
  - `consultant` - consultant's principal
  - `item-id` - portfolio item ID
- **Returns**: `(ok (some item))` or `(ok none)`

#### is-authorized-verifier
Checks if a principal is an authorized verifier.
- **Parameters**: `verifier` - principal to check
- **Returns**: `true` or `false`

## Deployment Guide

### Testnet Deployment

1. Configure your testnet settings in `ConsultantScore_contract/settings/Testnet.toml`

2. Deploy using Clarinet:
```bash
cd ConsultantScore_contract
clarinet deployments generate --testnet
clarinet deployments apply --testnet
```

3. Verify deployment:
```bash
clarinet deployments check --testnet
```

### Mainnet Deployment

1. Configure mainnet settings in `ConsultantScore_contract/settings/Mainnet.toml`

2. Ensure you have sufficient STX for deployment fees

3. Deploy using Clarinet:
```bash
cd ConsultantScore_contract
clarinet deployments generate --mainnet
clarinet deployments apply --mainnet
```

4. After deployment, initialize authorized verifiers:
```clarity
(contract-call? .ConsultantScore add-authorized-verifier 'ST1VERIFIER...)
```

### Post-Deployment Configuration

1. Add initial authorized verifiers for expertise validation
2. Configure platform fee if different from default (0.25%)
3. Document the contract address and share with users
4. Set up monitoring for contract interactions

## Security Notes

### Access Controls

- The contract owner is set at deployment time to `tx-sender` and cannot be changed
- Only the contract owner can manage authorized verifiers and platform fees
- Clients can only rate their own projects (verified by `tx-sender`)
- Projects can only be rated once to prevent manipulation

### Validation Checks

- All scores are validated to be within 0-100 range
- Project values must be greater than zero
- Consultants cannot register multiple profiles
- Platform fees are capped at 10% (1000 basis points)

### Time-Decay Mechanism

- Scores naturally decay over time to encourage recent activity
- Minimum decay floor of 50% prevents complete score collapse
- Decay rate is 0.01% per day (1 basis point per 144 blocks)

### Data Integrity

- Projects are immutable once verified and rated
- Portfolio items are timestamped with block height
- Expertise verifications include verifier principal and timestamp
- All state changes are atomic and recorded on-chain

### Best Practices

1. **For Consultants**:
   - Maintain regular activity to minimize time-decay impact
   - Add portfolio items with evidence hashes for credibility
   - Keep expertise areas focused and relevant
   - Respond to projects promptly

2. **For Clients**:
   - Provide honest satisfaction scores
   - Complete project ratings in a timely manner
   - Verify consultant expertise before engaging

3. **For Verifiers**:
   - Only verify expertise you can validate
   - Maintain independence and objectivity
   - Document verification criteria

4. **For Contract Owners**:
   - Carefully vet authorized verifiers
   - Monitor platform fee impact on usage
   - Regular security audits recommended

### Known Limitations

- Expertise areas limited to 10 per consultant
- Portfolio descriptions limited to 256 characters
- Industry names limited to 50 ASCII characters
- No built-in dispute resolution mechanism
- Score decay cannot be paused or adjusted per consultant

### Audit Recommendations

Before production use, consider:
- Third-party security audit of the smart contract
- Testing with various edge cases and attack vectors
- Formal verification of scoring algorithms
- Gas optimization analysis
- Integration testing with wallet implementations

## Contributing

Contributions are welcome. Please ensure:
- Code follows Clarity best practices
- All functions include comprehensive tests
- Documentation is updated for any changes
- Security implications are considered

## License

Review the project license file for usage terms and conditions.

## Support

For questions, issues, or feature requests, please open an issue in the project repository.
