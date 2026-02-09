
## Overview

This smart contract manages the complete lifecycle of disaster insurance policies and claims processing. It handles policy purchases, premium payments, claim submissions with geospatial coordinates, witness verification workflows, and conditional payouts based on validated evidence.

## Core Features

### Policy Management
- Purchase insurance policies with customizable coverage limits and premium amounts
- Track policy status (active, expired, claimed)
- Automatic policy expiration after coverage period ends
- View policy details including coverage start/end dates

### Claims Processing
- Submit claims with geospatial coordinates (latitude/longitude)
- Attach damage descriptions and estimated loss amounts
- Multi-stage claim verification workflow
- Claims require minimum witness confirmations before approval

### Geospatial Verification
- Record precise disaster location coordinates
- Validate claims fall within insured geographic regions
- Track multiple disaster zones simultaneously
- Coordinate-based damage verification

### Witness Attestation System
- Authorized witnesses can verify claim legitimacy
- Minimum threshold of confirmations required per claim
- Prevent duplicate witness attestations
- Track witness credibility and participation

### Automated Payouts
- Process approved claims automatically
- Calculate payout amounts based on coverage limits
- Prevent duplicate payouts for same policy
- Secure fund distribution to verified claimants

## Contract Architecture

The contract uses several data structures:

- **Policies Map**: Stores all policy information indexed by unique policy-id
- **Claims Map**: Maintains claim details with geospatial and status data
- **Witness Attestations**: Tracks which witnesses verified which claims
- **Disaster Zones**: Geographic boundaries for covered disaster areas
- **Contract Balance**: Pool of funds for claim payouts

## Key Functions

- `purchase-policy`: Buy new insurance coverage with specified parameters
- `submit-claim`: File a damage claim with location and loss details
- `add-witness-attestation`: Authorized witnesses verify claim validity
- `process-payout`: Execute payment to approved claimants
- `add-disaster-zone`: Define geographic coverage areas
- `fund-contract`: Add funds to the payout pool

## Usage

1. **For Policyholders**: Purchase a policy, pay premiums, submit claims with precise coordinates
2. **For Witnesses**: Verify claims by providing attestations for genuine disaster damage
3. **For Administrators**: Manage disaster zones, authorize witnesses, fund the contract pool

## Security Features

- Only contract owner can authorize witnesses
- Claims require multiple independent verifications
- Prevention of double-claiming on same policy
- Geographic validation of claim locations
- Automated checks prevent unauthorized payouts

## Development

Built with Clarity smart contract language for Stacks blockchain. Uses Clarinet for development and testing.

### Testing
```bash
clarinet check
clarinet test
```

### Deployment
Configure network settings in `Clarinet.toml` and deploy to desired environment.
