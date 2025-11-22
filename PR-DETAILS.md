## Summary

This PR introduces the gallery-oracle smart contract, a comprehensive solution for feeding and aggregating off-chain data for the autonomous gallery system. The contract implements secure price feeds, oracle management, and trustless data aggregation with built-in safety mechanisms.

## Changes

### New Contract: gallery-oracle.clar (270+ lines)

**Core Features:**
- **Oracle Management**: Add/remove authorized oracles with admin controls
- **Price Feed Submission**: Secure mechanism for oracles to submit price data with confidence scores
- **Data Aggregation**: Median-based price aggregation from multiple oracle sources
- **Staleness Protection**: Automatic detection and rejection of outdated data feeds
- **Emergency Controls**: Pausable functionality for critical situations
- **Access Control**: Role-based permissions with admin transfer capability

**Key Functions:**

*Public Functions:*
- `add-oracle`: Register new authorized oracles
- `remove-oracle`: Deactivate existing oracles
- `submit-price`: Submit price data with confidence metrics
- `aggregate-price`: Calculate median price from multiple oracle submissions
- `set-consensus-threshold`: Configure minimum oracle agreement requirements
- `toggle-emergency-pause`: Emergency stop mechanism
- `transfer-admin`: Transfer administrative control

*Read-Only Functions:*
- `get-price`: Retrieve aggregated price data
- `get-latest-feed`: Get most recent oracle submission
- `get-oracle-info`: Query oracle statistics and status
- `is-oracle-authorized`: Check oracle authorization status
- `get-consensus-threshold`: View current consensus requirements
- `get-oracle-count`: Count of active oracles
- `get-admin`: View contract administrator
- `is-paused`: Check emergency pause status
- `get-oracle-submission`: Query specific oracle submissions by round

**Security Features:**
- Input validation on all price submissions
- Price staleness checks (MAX_STALENESS: 1000 blocks)
- Minimum oracle requirements (MIN_ORACLES: 3)
- Admin-only privileged operations
- Confidence score validation (0-100 range)
- Emergency pause functionality

**Data Structures:**
- `authorized-oracles`: Map of authorized oracle principals
- `oracle-data`: Tracks oracle statistics and activity
- `price-feeds`: Latest price submissions per asset
- `aggregated-prices`: Consensus price data with metadata
- `oracle-submissions`: Historical submission tracking by round

## Technical Details

**Contract Size:** 270+ lines of Clarity code

**Constants Defined:**
- Error codes: ERR-NOT-AUTHORIZED (u100), ERR-INVALID-PRICE (u101), ERR-STALE-DATA (u102), etc.
- MAX_STALENESS: 1000 blocks
- MIN_ORACLES: 3 required oracles

**State Variables:**
- `contract-admin`: Current administrator
- `oracle-count`: Number of active oracles
- `consensus-threshold`: Minimum oracles for consensus (default: 2)
- `update-counter`: Round tracking for submissions
- `emergency-pause`: System pause state

## Testing

Contract validated with `clarinet check` - all syntax checks passed with minor warnings for unchecked data (acceptable for this use case).

## Benefits

1. **Decentralized Data**: Multiple oracle support prevents single point of failure
2. **Data Integrity**: Median calculation resistant to outlier manipulation
3. **Transparency**: All submissions and aggregations tracked on-chain
4. **Security**: Multi-layered access controls and validation
5. **Flexibility**: Configurable thresholds and pausable operations
6. **Auditability**: Complete historical record of oracle submissions

## Future Enhancements

- Weighted oracle contributions based on historical accuracy
- Automated oracle reputation scoring
- Time-weighted average price (TWAP) calculations
- Multi-asset batch operations
- Slashing mechanisms for malicious oracles
