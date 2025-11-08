# Tropical Cyclone Port Closure Cover

## Overview

A parametric insurance smart contract system designed to provide coverage for port closures and berth downtime caused by tropical cyclones. This decentralized solution enables automated payouts based on verifiable cyclone tracking data, port status attestations, and berth capacity metrics.

## Description

This project implements a comprehensive parametric insurance solution for maritime ports vulnerable to tropical cyclone activity. The system eliminates traditional insurance friction by automating claim verification and payouts through on-chain smart contracts powered by real-time weather and port operational data.

**Key Features:**
- **Automated Coverage**: Instant payouts triggered by predetermined cyclone intensity and port closure thresholds
- **Transparent Operations**: All policy terms, triggers, and payouts recorded on-chain
- **No Claims Process**: Eliminates manual claims filing and dispute resolution
- **Fair Pricing**: Risk-based premiums calculated from historical cyclone patterns
- **Multi-Berth Support**: Coverage weighted by individual berth capacity and utilization

## System Architecture

The system consists of three independent smart contracts that work together to provide comprehensive cyclone-related port closure coverage:

### 1. Cyclone Track Intensity Oracle
**Purpose**: Provides real-time cyclone tracking and intensity data

**Functionality:**
- Records cyclone position coordinates (latitude/longitude)
- Tracks maximum sustained wind speeds
- Maintains wind radii measurements at different intensity levels
- Stores historical best track data for verification
- Provides nowcasting capabilities for imminent threats

### 2. Port Status Attestation
**Purpose**: Validates official port closure declarations and harbor conditions

**Functionality:**
- Records official harbor condition level changes (Zulu, Yankee, X-Ray, etc.)
- Stores port authority bulletin references
- Tracks closure start and end timestamps
- Validates authorized attestors
- Maintains berth-specific operational status

### 3. Berth Downtime Payouts
**Purpose**: Calculates and executes parametric payouts based on closures

**Functionality:**
- Manages policy parameters (premium, coverage limits, thresholds)
- Calculates downtime duration from closure records
- Weights payouts by affected berth capacity
- Distributes funds to policyholders automatically
- Tracks payout history and remaining coverage

## Technical Specifications

**Blockchain**: Stacks
**Smart Contract Language**: Clarity
**Development Framework**: Clarinet

### Coverage Parameters

- **Trigger Conditions**: Port closure due to tropical cyclone within specified radius
- **Wind Speed Threshold**: Configurable minimum sustained winds (typically 64+ knots)
- **Coverage Period**: Seasonal (June 1 - November 30 Atlantic) or annual
- **Payout Structure**: Per-day rate × closure duration × berth capacity weight
- **Maximum Payout**: Defined per policy, typically 30-90 days coverage

### Data Requirements

**Cyclone Tracking:**
- Position updates every 3-6 hours
- Wind speed in knots (1-minute sustained)
- Radii of 34, 50, and 64-knot winds
- Storm category classification

**Port Operations:**
- Official harbor condition declarations
- Closure authorization signatures
- Berth-specific capacity metrics (TEU, tonnage)
- Historical throughput data

## Use Cases

### Port Operators
Protect against revenue loss during mandatory cyclone closures affecting cargo operations and vessel movements.

### Shipping Lines
Hedge schedule disruption costs when tropical weather forces port diversions or delays.

### Terminal Operators
Cover fixed costs (labor, equipment) during storm-related berth shutdowns.

### Supply Chain Partners
Mitigate financial impact of cargo delays due to cyclone-induced port closures.

## Installation

```bash
# Clone the repository
git clone https://github.com/tftuyt66-source/Tropical-Cyclone-Port-Closure-Cover.git

# Navigate to project directory
cd Tropical-Cyclone-Port-Closure-Cover

# Install dependencies
npm install

# Verify contract syntax
clarinet check
```

## Testing

```bash
# Run all tests
npm test

# Run specific test file
clarinet test tests/cyclone-track-intensity-oracle_test.ts

# Check contract in console
clarinet console
```

## Deployment

```bash
# Test on local devnet
clarinet integrate

# Deploy to testnet
clarinet deploy --testnet

# Deploy to mainnet (production)
clarinet deploy --mainnet
```

## Project Structure

```
Tropical-Cyclone-Port-Closure-Cover/
├── contracts/
│   ├── cyclone-track-intensity-oracle.clar
│   ├── port-status-attestation.clar
│   └── berth-downtime-payouts.clar
├── tests/
│   ├── cyclone-track-intensity-oracle_test.ts
│   ├── port-status-attestation_test.ts
│   └── berth-downtime-payouts_test.ts
├── settings/
│   ├── Devnet.toml
│   ├── Testnet.toml
│   └── Mainnet.toml
├── Clarinet.toml
├── package.json
└── README.md
```

## Contract Interactions

### Recording Cyclone Data
```clarity
(contract-call? .cyclone-track-intensity-oracle update-cyclone-position 
  "AL092025" 
  u2550 ;; 25.5°N latitude
  u-8010 ;; -80.1°W longitude
  u85 ;; 85 knot winds
  u40) ;; 40 nautical mile radius
```

### Attesting Port Closure
```clarity
(contract-call? .port-status-attestation declare-closure
  "PORT-MIAMI-01"
  "CONDITION-ZULU"
  u1699200000 ;; Unix timestamp
  "NWS-Advisory-45")
```

### Claiming Payout
```clarity
(contract-call? .berth-downtime-payouts process-claim
  "POLICY-12345"
  u72 ;; hours of downtime
  u5000) ;; berth capacity weight
```

## Security Considerations

- **Oracle Trust**: Cyclone data must come from authorized meteorological sources (NHC, JTWC)
- **Attestation Authority**: Only verified port authorities can declare official closures
- **Fund Management**: Contract holds premium pool; requires adequate capitalization
- **Access Control**: Admin functions restricted to authorized principals
- **Payout Limits**: Maximum coverage caps prevent fund depletion

## Regulatory Compliance

This parametric insurance product may require licensing depending on jurisdiction:
- **US**: May require surplus lines insurance license
- **EU**: Compliance with Insurance Distribution Directive (IDD)
- **International Maritime**: Follows port authority regulations per location

**Disclaimer**: This is experimental blockchain-based parametric coverage. Consult legal counsel before deployment.

## Future Enhancements

- Multi-sig authorization for large payouts
- Integration with IoT port sensors for automated attestations
- Support for multiple simultaneous cyclone events
- Reinsurance pool for catastrophic seasons
- Historical seasonal risk analytics dashboard
- Cross-chain oracle support (Chainlink, Band Protocol)

## Contributing

Contributions are welcome! Please follow these guidelines:

1. Fork the repository
2. Create a feature branch (`git checkout -b feature/enhancement`)
3. Write tests for new functionality
4. Ensure `clarinet check` passes
5. Submit a pull request with detailed description

## Resources

- [Stacks Documentation](https://docs.stacks.co/)
- [Clarity Language Reference](https://docs.stacks.co/clarity/)
- [Clarinet Documentation](https://docs.hiro.so/clarinet/)
- [National Hurricane Center](https://www.nhc.noaa.gov/)
- [Joint Typhoon Warning Center](https://www.metoc.navy.mil/jtwc/)

## License

MIT License - See LICENSE file for details

## Contact

**Project**: Tropical Cyclone Port Closure Cover
**Repository**: https://github.com/tftuyt66-source/Tropical-Cyclone-Port-Closure-Cover
**Developer**: tftuyt66-source

---

*Built with Clarity on Stacks blockchain*
