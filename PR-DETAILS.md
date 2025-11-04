## Overview

This PR introduces the oracle-registry contract, a decentralized oracle infrastructure with proof-based verification and reputation-weighted data feed management.

## Changes

### Oracle Registry Contract

Implemented comprehensive oracle data management with the following capabilities:

**Core Functionality:**
- Data feed registration by authorized providers
- Data submission with cryptographic proofs
- Proof verification and registry management
- Provider reputation system
- Feed activation/deactivation controls

**Data Structures:**
- Data feeds map with provider, status, and configuration
- Data records map tracking all submitted values with proofs
- Feed record counters for history management
- Oracle providers map with authorization and reputation
- Provider feeds tracking for complete history
- Proof registry preventing double-use of proofs

**Public Functions:**
- `register-feed` - Create new data feed (provider only)
- `submit-data` - Submit data with cryptographic proof (provider only)
- `verify-data` - Verify data record with proof hash (provider only)
- `deactivate-feed` - Disable feed (provider/owner only)
- `reactivate-feed` - Enable feed (provider/owner only)
- `add-provider` - Authorize oracle provider (owner only)
- `remove-provider` - Revoke provider authorization (owner only)
- `update-reputation` - Modify provider reputation score (owner only)
- `toggle-registry` - Enable/disable registry (owner only)
- `set-data-validity-period` - Update validity window (owner only)

**Read-Only Functions:**
- `get-feed` - Retrieve feed details
- `get-data-record` - Get specific data record
- `get-record-count` - Get total records for feed
- `is-provider` - Check provider authorization
- `get-provider-reputation` - View provider reputation score
- `is-feed-active` - Verify feed status
- `get-provider-feed-count` - Get total feeds for provider
- `get-provider-feed` - Retrieve provider feed by index
- `get-proof-entry` - Lookup proof in registry
- `is-registry-active` - Check registry status
- `get-data-validity-period` - Get validity window in blocks
- `get-feed-nonce` - Get current feed ID counter

## Technical Details

- Contract size: 336 lines
- Error handling: 7 custom error codes
- Proof system: Prevents double-use of verification proofs
- Reputation: 0-based scoring system for providers (default: 100)
- Validity period: Default 144 blocks (~1 day)
- Nonce system: Auto-incrementing feed IDs
- Provider authorization: Required for all data operations

## Testing

Contract passes `clarinet check` with syntax validation complete.

## Security Considerations

- Owner-only functions for critical operations
- Provider authorization required for data submission
- Proof registry prevents proof reuse
- Feed ownership verification before operations
- Reputation system enables trust scoring
- Data validity period configurable
- Registry toggle for emergency stops
- Provider-feed linkage immutable
- Cryptographic proof verification
