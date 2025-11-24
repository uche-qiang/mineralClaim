# Mineral Claim Smart Contract

A blockchain-based solution for tokenizing mining and mineral extraction rights as tradable NFT assets on the Stacks blockchain. This smart contract utilizes oracle-based validation to ensure regulatory permits are verified before on-chain ownership claims are recognized as legally valid.

## Overview

The Mineral Claim contract implements a secure and transparent system for managing mineral extraction rights. Each claim is represented as an SIP-009 compliant NFT, with embedded metadata including location, mineral type, area, and regulatory permit information. An authorized oracle validates permits against real-world regulatory databases, ensuring that only legitimate claims with valid permits can be created and transferred.

## Features

- **NFT-Based Mineral Rights**: Each mineral claim is tokenized as a unique non-fungible token following the SIP-009 standard
- **Oracle Validation**: Integration with authorized oracles to validate regulatory permits against government databases
- **Permit Management**: Track permit validity, expiration dates, and revocation status
- **Transfer Controls**: Transfers are only permitted when claims have valid, non-expired permits
- **Audit Trail**: Complete history tracking of all claim actions (creation, transfers, validations)
- **Location & Metadata**: Store detailed claim information including location coordinates, mineral type, and area in hectares
- **Expiration Handling**: Automatic checking of permit expiration dates to prevent invalid transfers
- **Revocation Support**: Oracle can revoke permits if regulatory status changes

## Technical Specifications

- **Blockchain**: Stacks
- **Language**: Clarity (version 3)
- **Standard**: SIP-009 NFT Trait
- **Contract Name**: mineralClaim
- **Version**: 1.0.0

### Contract Architecture

The contract consists of three main components:

1. **NFT Management**: Handles minting, ownership, and transfers of mineral claim tokens
2. **Permit Validation**: Oracle-based system for validating regulatory permits
3. **History Tracking**: Immutable audit trail for all claim-related actions

### Data Structures

**Mineral Claims**
```clarity
{
  owner: principal,
  location: string-ascii (256 chars),
  mineral-type: string-ascii (64 chars),
  area-hectares: uint,
  permit-id: string-ascii (128 chars),
  permit-expiry: uint (block height),
  permit-valid: bool,
  created-at: uint (block height),
  last-validated: uint (block height)
}
```

**Permit Validation**
```clarity
{
  is-valid: bool,
  validated-by: principal,
  validated-at: uint (block height),
  revoked: bool
}
```

**Claim History**
```clarity
{
  action: string-ascii (32 chars),
  from: optional principal,
  to: optional principal,
  timestamp: uint (block height)
}
```

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) v1.0.0 or higher
- Node.js v16 or higher (for testing)
- Git

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd mineralClaim
```

2. Navigate to the contract directory:
```bash
cd mineralClaim_contract
```

3. Install dependencies:
```bash
npm install
```

4. Verify the installation:
```bash
clarinet check
```

## Usage Examples

### Creating a Mineral Claim

```clarity
;; Create a new mineral claim with permit details
(contract-call? .mineralClaim create-claim
  "GPS: 45.5231,-122.6765, Legal: Township 1N, Range 2E, Section 16"  ;; location
  "Gold"                                                                ;; mineral-type
  u100                                                                  ;; area in hectares
  "PERMIT-2024-OR-GOLD-001"                                            ;; permit-id
  u1050000                                                              ;; permit-expiry (block height)
)
```

### Oracle Permit Validation

```clarity
;; Oracle validates a permit (oracle address only)
(contract-call? .mineralClaim validate-permit
  "PERMIT-2024-OR-GOLD-001"  ;; permit-id
  true                        ;; is-valid
)

;; Update claim validity based on oracle validation
(contract-call? .mineralClaim update-claim-validity u1)
```

### Transferring a Claim

```clarity
;; Transfer claim to new owner (requires valid permit)
(contract-call? .mineralClaim transfer
  u1                                      ;; token-id
  tx-sender                               ;; sender
  'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7  ;; recipient
)
```

### Querying Claim Information

```clarity
;; Get claim details
(contract-call? .mineralClaim get-claim-details u1)

;; Check if claim is currently valid
(contract-call? .mineralClaim is-claim-valid u1)

;; Get permit validation status
(contract-call? .mineralClaim get-permit-status "PERMIT-2024-OR-GOLD-001")

;; Get claim history
(contract-call? .mineralClaim get-history-entry u1 u1)
(contract-call? .mineralClaim get-history-count u1)
```

## Contract Functions Documentation

### Public Functions

#### Administrative Functions

**set-oracle**
```clarity
(define-public (set-oracle (new-oracle principal)))
```
Sets the authorized oracle address. Only callable by contract owner.
- Parameters: `new-oracle` - Principal address of the new oracle
- Returns: `(ok true)` on success
- Errors: `err-owner-only (u100)` if caller is not contract owner

#### Claim Management

**create-claim**
```clarity
(define-public (create-claim
  (location (string-ascii 256))
  (mineral-type (string-ascii 64))
  (area-hectares uint)
  (permit-id (string-ascii 128))
  (permit-expiry uint)))
```
Creates a new mineral claim NFT with associated permit information.
- Parameters:
  - `location`: Geographic coordinates and legal description
  - `mineral-type`: Type of mineral (e.g., "Gold", "Silver", "Copper")
  - `area-hectares`: Size of claim in hectares
  - `permit-id`: Unique regulatory permit identifier
  - `permit-expiry`: Block height when permit expires
- Returns: `(ok token-id)` with the newly created token ID
- Errors:
  - `err-permit-expired (u105)` if permit expiry is in the past
  - `err-permit-revoked (u108)` if permit has been revoked
  - `err-invalid-permit (u104)` if existing permit is invalid

**transfer**
```clarity
(define-public (transfer (token-id uint) (sender principal) (recipient principal)))
```
Transfers a mineral claim NFT to a new owner. Only permitted if claim has valid, non-expired permit.
- Parameters:
  - `token-id`: ID of the claim to transfer
  - `sender`: Current owner (must be tx-sender)
  - `recipient`: New owner address
- Returns: `(ok true)` on successful transfer
- Errors:
  - `err-token-not-found (u102)` if token doesn't exist
  - `err-not-token-owner (u101)` if sender is not the owner
  - `err-invalid-permit (u104)` if permit is not valid
  - `err-permit-expired (u105)` if permit has expired

#### Oracle Functions

**validate-permit**
```clarity
(define-public (validate-permit (permit-id (string-ascii 128)) (is-valid bool)))
```
Oracle validates a regulatory permit. Only callable by authorized oracle.
- Parameters:
  - `permit-id`: Unique permit identifier
  - `is-valid`: Whether the permit is valid
- Returns: `(ok true)` on success
- Errors: `err-unauthorized-oracle (u103)` if caller is not authorized oracle

**update-claim-validity**
```clarity
(define-public (update-claim-validity (claim-id uint)))
```
Updates a claim's validity status based on oracle validation results.
- Parameters: `claim-id` - Token ID of the claim
- Returns: `(ok true)` if successfully updated
- Errors:
  - `err-token-not-found (u102)` if claim doesn't exist
  - `err-invalid-permit (u104)` if no permit validation exists
  - `err-permit-revoked (u108)` if permit has been revoked
  - `err-permit-expired (u105)` if permit has expired

**revoke-permit**
```clarity
(define-public (revoke-permit (permit-id (string-ascii 128))))
```
Revokes a permit. Only callable by authorized oracle.
- Parameters: `permit-id` - Permit identifier to revoke
- Returns: `(ok true)` on success
- Errors:
  - `err-unauthorized-oracle (u103)` if caller is not authorized oracle
  - `err-invalid-permit (u104)` if permit doesn't exist

### Read-Only Functions

**get-claim-details**
```clarity
(define-read-only (get-claim-details (claim-id uint)))
```
Returns complete details for a mineral claim.

**is-claim-valid**
```clarity
(define-read-only (is-claim-valid (claim-id uint)))
```
Returns boolean indicating if claim currently has valid, non-expired permit.

**get-permit-status**
```clarity
(define-read-only (get-permit-status (permit-id (string-ascii 128))))
```
Returns validation status for a specific permit.

**get-authorized-oracle**
```clarity
(define-read-only (get-authorized-oracle))
```
Returns the address of the currently authorized oracle.

**get-history-entry**
```clarity
(define-read-only (get-history-entry (claim-id uint) (sequence uint)))
```
Returns a specific history entry for a claim.

**get-history-count**
```clarity
(define-read-only (get-history-count (claim-id uint)))
```
Returns the total number of history entries for a claim.

### SIP-009 Functions

**get-last-token-id**
```clarity
(define-read-only (get-last-token-id))
```
Returns the ID of the most recently minted token.

**get-token-uri**
```clarity
(define-read-only (get-token-uri (token-id uint)))
```
Returns metadata URI for a token (currently returns none).

**get-owner**
```clarity
(define-read-only (get-owner (token-id uint)))
```
Returns the owner of a specific token.

## Deployment Guide

### Testnet Deployment

1. Configure your testnet settings in `settings/Testnet.toml`:
```toml
[network]
name = "testnet"
```

2. Deploy using Clarinet:
```bash
clarinet integrate
```

3. Set the authorized oracle:
```bash
clarinet console
>> (contract-call? .mineralClaim set-oracle 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
```

### Mainnet Deployment

1. Update `settings/Mainnet.toml` with production configuration

2. Ensure you have sufficient STX for deployment fees

3. Deploy the contract:
```bash
clarinet deployment apply --manifest deployments/mainnet.yaml
```

4. Verify deployment:
```bash
clarinet deployment check --manifest deployments/mainnet.yaml
```

5. Set production oracle address immediately after deployment

### Post-Deployment Checklist

- [ ] Verify contract is deployed and accessible
- [ ] Set the authorized oracle to the production oracle address
- [ ] Test oracle validation functionality
- [ ] Create a test claim to verify end-to-end functionality
- [ ] Verify transfer restrictions work correctly
- [ ] Document the contract address for frontend integration
- [ ] Set up monitoring for oracle validation events

## Security Notes

### Access Control

- **Contract Owner**: Only the contract owner can set the authorized oracle address
- **Oracle Authorization**: Only the authorized oracle can validate or revoke permits
- **Transfer Restrictions**: Token transfers require valid, non-expired permits

### Best Practices

1. **Oracle Security**: The oracle address should be a multi-sig wallet or secure key management system
2. **Permit Validation**: Always call `update-claim-validity` after oracle validation to update claim status
3. **Expiration Checks**: Verify permit expiration before initiating transfers
4. **History Auditing**: Use claim history functions to audit all actions on a claim
5. **Permit IDs**: Use globally unique permit identifiers to prevent collisions

### Known Limitations

1. **Oracle Dependency**: The system relies on a single authorized oracle. Consider implementing multi-oracle consensus for production.
2. **Token URI**: The contract currently returns `none` for token URIs. Implement off-chain metadata storage for production use.
3. **Permit Updates**: Claims do not automatically invalidate when permits expire; validity must be checked before transfers.
4. **History Size**: Claim history grows unbounded. Consider implementing pagination for claims with extensive history.

### Security Considerations

- All permit validations should be performed by trusted oracles with verified connections to regulatory databases
- The contract owner address should be secured using hardware wallets or multi-signature schemes
- Regular audits of permit validation history are recommended
- Consider implementing emergency pause functionality for production deployments
- Monitor oracle activity for unusual validation patterns

### Error Codes

- `u100`: Owner-only function called by non-owner
- `u101`: Caller is not the token owner
- `u102`: Token/claim not found
- `u103`: Unauthorized oracle
- `u104`: Invalid permit
- `u105`: Permit expired
- `u106`: Claim already exists
- `u107`: Invalid transfer
- `u108`: Permit revoked

## Testing

Run the test suite:
```bash
clarinet test
```

Run specific test file:
```bash
clarinet test tests/mineralClaim_test.ts
```

Check contract for errors:
```bash
clarinet check
```

## Contributing

Contributions are welcome! Please follow these guidelines:

1. Fork the repository
2. Create a feature branch
3. Write tests for new functionality
4. Ensure all tests pass with `clarinet test`
5. Submit a pull request with detailed description

## License

This project is licensed under the terms specified in the LICENSE file.

## Support

For issues, questions, or contributions, please open an issue in the GitHub repository.

## References

- [Stacks Documentation](https://docs.stacks.co/)
- [Clarity Language Reference](https://docs.stacks.co/clarity/overview)
- [SIP-009 NFT Standard](https://github.com/stacksgov/sips/blob/main/sips/sip-009/sip-009-nft-standard.md)
- [Clarinet Documentation](https://github.com/hirosystems/clarinet)
