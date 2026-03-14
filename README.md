
## Overview

This system enables transparent tracking of disaster relief donations from donors to beneficiaries with GPS-verified delivery confirmations. Campaign organizers can create relief campaigns, register beneficiaries, authorize distributors, and track every transaction on-chain to ensure accountability and prevent fraud.

## Core Capabilities

### Campaign Management
- Create relief campaigns for specific disasters with target amounts
- Track real-time donation progress and donor participation
- Close campaigns when relief operations conclude
- Withdraw remaining funds after campaign completion

### Donation Processing
- Accept donations in STX cryptocurrency
- Maintain complete donation history per donor
- Aggregate and track total funds raised
- Provide transparent fund allocation visibility

### Beneficiary Registration
- Register individuals or families requiring assistance
- Store GPS coordinates for precise location tracking
- Allocate specific aid amounts per beneficiary
- Track verification status and needs assessment

### Distribution Tracking
- GPS-verified aid delivery with coordinate validation
- Proof-of-delivery hash storage for accountability
- Authorized distributor management per campaign
- Complete distribution history per beneficiary

### Security & Authorization
- Campaign organizer-only administrative functions
- Distributor authorization system
- Fund transfer validations
- GPS proximity verification for deliveries

## Smart Contract Functions

### Public Functions

#### `create-campaign`
Initializes a new relief campaign with metadata and fundraising targets.

**Parameters:**
- `name` (string-ascii 100): Campaign identifier
- `description` (string-ascii 500): Campaign details and objectives
- `target-amount` (uint): Fundraising goal in microSTX
- `disaster-type` (string-ascii 50): Type of disaster (earthquake, flood, etc.)
- `location` (string-ascii 100): Geographic area affected

**Returns:** Campaign ID

#### `donate`
Contribute funds to an active relief campaign.

**Parameters:**
- `campaign-id` (uint): Target campaign identifier
- `amount` (uint): Donation amount in microSTX

**Returns:** Success boolean

#### `register-beneficiary`
Add a verified beneficiary to receive aid from a campaign.

**Parameters:**
- `campaign-id` (uint): Associated campaign
- `name` (string-ascii 100): Beneficiary name
- `location` (string-ascii 100): Location description
- `gps-latitude` (int): Latitude coordinate
- `gps-longitude` (int): Longitude coordinate
- `needs-description` (string-ascii 300): Aid requirements
- `allocated-amount` (uint): Aid allocation in microSTX

**Returns:** Beneficiary ID

#### `authorize-distributor`
Grant distribution privileges to a trusted party.

**Parameters:**
- `campaign-id` (uint): Campaign identifier
- `distributor` (principal): Wallet address of distributor

**Returns:** Success boolean

#### `distribute-aid`
Execute GPS-verified aid delivery to a beneficiary.

**Parameters:**
- `beneficiary-id` (uint): Recipient identifier
- `amount` (uint): Distribution amount in microSTX
- `delivery-gps-latitude` (int): Delivery location latitude
- `delivery-gps-longitude` (int): Delivery location longitude
- `proof-hash` (buff 32): Cryptographic proof of delivery

**Returns:** Distribution ID

#### `close-campaign`
Deactivate a campaign and halt new donations.

**Parameters:**
- `campaign-id` (uint): Campaign to close

**Returns:** Success boolean

#### `update-beneficiary-verification`
Modify beneficiary verification status.

**Parameters:**
- `beneficiary-id` (uint): Beneficiary to update
- `verified` (bool): Verification status

**Returns:** Success boolean

#### `withdraw-unused-funds`
Recover remaining funds from closed campaigns.

**Parameters:**
- `campaign-id` (uint): Campaign identifier

**Returns:** Amount withdrawn

### Read-Only Functions

#### `get-campaign`
Retrieve complete campaign information.

#### `get-beneficiary`
Fetch beneficiary details and allocation status.

#### `get-distribution`
View distribution record including GPS data.

#### `get-donation`
Check donation amount for specific donor-campaign pair.

#### `is-authorized-distributor`
Verify distributor authorization status.

#### `get-campaign-stats`
Aggregated campaign metrics (raised, target, donors, status).

#### `get-beneficiary-details`
Beneficiary summary (wallet, allocations, verification).

#### `calculate-gps-distance`
Compute simplified distance between coordinate pairs.

## GPS Verification System

The contract validates delivery locations against registered beneficiary coordinates using a simplified distance calculation. Distributions must occur within an acceptable proximity threshold (configurable via `err-invalid-gps` checks) to ensure aid reaches intended recipients.

## Error Codes

- `u100`: Owner-only operation attempted by non-owner
- `u101`: Resource not found
- `u102`: Unauthorized action
- `u103`: Invalid amount specified
- `u104`: Resource already exists
- `u105`: Campaign is closed
- `u106`: Insufficient funds available
- `u107`: Invalid status for operation
- `u108`: GPS coordinates out of acceptable range
- `u109`: Already delivered status conflict
- `u110`: Distributor not authorized

## Project Structure

```
disaster-relief-distribution/
├── contracts/
│   └── disaster-relief.clar          # Main smart contract (397 lines)
├── tests/
│   └── disaster-relief.test.ts       # Contract test suite
├── settings/
│   ├── Devnet.toml                    # Development network config
│   ├── Testnet.toml                   # Test network config
│   └── Mainnet.toml                   # Production network config
├── docs/                              # Documentation
├── Clarinet.toml                      # Project configuration
├── package.json                       # Node.js dependencies
└── README.md                          # This file
```

## Development Workflow

### Prerequisites
- Clarinet CLI installed
- Node.js and npm (for testing)

### Setup
```bash
clarinet check                         # Validate contract syntax
npm install                            # Install test dependencies
npm test                               # Run test suite
```

### Deployment
```bash
clarinet console                       # Interactive REPL
clarinet integrate                     # Integration testing
clarinet deployments generate          # Generate deployment plans
```

## Usage Example

### Campaign Lifecycle

1. **Create Campaign**
   ```clarity
   (contract-call? .disaster-relief create-campaign 
     "Earthquake Relief 2024" 
     "Emergency aid for earthquake victims"
     u50000000000 
     "earthquake" 
     "Regional District"
   )
   ```

2. **Accept Donations**
   ```clarity
   (contract-call? .disaster-relief donate u0 u10000000)
   ```

3. **Register Beneficiaries**
   ```clarity
   (contract-call? .disaster-relief register-beneficiary
     u0 
     "John Doe" 
     "Village Center"
     37774000 
     -122419000 
     "Medical supplies and shelter"
     u5000000
   )
   ```

4. **Authorize Distributors**
   ```clarity
   (contract-call? .disaster-relief authorize-distributor 
     u0 
     'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM
   )
   ```

5. **Distribute Aid**
   ```clarity
   (contract-call? .disaster-relief distribute-aid
     u0 
     u5000000 
     37774100 
     -122419100 
     0x1234...
   )
   ```

## Security Considerations

- All administrative functions restricted to campaign organizers
- GPS verification prevents fraudulent distribution claims
- On-chain proof-of-delivery creates audit trail
- Closed campaigns prevent donation manipulation
- Authorization system limits distribution access
- Fund withdrawal only possible post-campaign closure

## Future Enhancements

- Multi-signature approval for large distributions
- Time-locked fund release mechanisms
- Integration with external GPS oracles
- Beneficiary identity verification protocols
- Automated allocation algorithms
- Mobile app for field distributors
- Real-time notification system

## License

This project is provided as-is for disaster relief coordination purposes.

## Support

For implementation assistance or security concerns, review the contract code in `contracts/disaster-relief.clar` or consult Clarity documentation at [docs.stacks.co](https://docs.stacks.co).
