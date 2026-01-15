# DAOStack

A comprehensive DAO governance protocol built on the Stacks blockchain using Clarity smart contracts. DAOStack enables protocol upgrades, treasury fund management, and parameter adjustments through multi-stage voting and timelock execution.

## Table of Contents

- [Overview](#overview)
- [Features](#features)
- [Technical Specifications](#technical-specifications)
- [Installation](#installation)
- [Usage Examples](#usage-examples)
- [Contract Functions](#contract-functions)
- [Deployment Guide](#deployment-guide)
- [Security Notes](#security-notes)
- [License](#license)

## Overview

DAOStack implements a complete governance system that allows token holders to participate in decentralized decision-making. The protocol supports three types of proposals: parameter changes, treasury transfers, and protocol upgrades. All proposals go through a multi-stage lifecycle including voting periods and timelock delays before execution.

## Features

### Governance Token System
- Built-in governance token with minting and transfer capabilities
- Token-based voting power determination
- Voting power delegation to other addresses

### Multi-Stage Proposal Lifecycle
- **Draft** - Initial proposal state
- **Active** - Open for voting
- **Succeeded** - Voting passed, awaiting queue
- **Queued** - In timelock period
- **Executed** - Successfully implemented
- **Cancelled** - Terminated by proposer or owner
- **Defeated** - Failed to meet voting requirements

### Three Proposal Types
1. **Parameter Proposals** - Modify governance parameters (voting period, timelock delay, thresholds)
2. **Treasury Proposals** - Transfer funds from the DAO treasury to specified recipients
3. **Upgrade Proposals** - Signal protocol upgrades with migration data

### Treasury Management
- Secure STX deposit functionality
- Governance-controlled withdrawals through approved proposals
- Real-time balance tracking

### Administrative Controls
- Emergency pause/unpause functionality
- Proposal cancellation by proposer or contract owner

## Technical Specifications

| Parameter | Default Value | Description |
|-----------|---------------|-------------|
| Voting Period | 1,440 blocks (~10 days) | Duration for casting votes |
| Timelock Delay | 144 blocks (~1 day) | Delay before execution |
| Proposal Threshold | 100 tokens | Minimum tokens to create proposal |
| Quorum Threshold | 1,000 tokens | Minimum votes for valid quorum |
| Approval Threshold | 51% | Required approval percentage |

### Clarity Version
- **Version**: 3
- **Epoch**: Latest

### Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u1000 | ERR-NOT-AUTHORIZED | Caller lacks required permissions |
| u1001 | ERR-PROPOSAL-NOT-FOUND | Specified proposal does not exist |
| u1002 | ERR-PROPOSAL-EXPIRED | Voting period has ended |
| u1003 | ERR-PROPOSAL-NOT-ACTIVE | Proposal is not in active voting stage |
| u1004 | ERR-ALREADY-VOTED | User has already voted on this proposal |
| u1005 | ERR-INSUFFICIENT-BALANCE | Insufficient token balance |
| u1006 | ERR-VOTING-NOT-ENDED | Voting period has not concluded |
| u1007 | ERR-PROPOSAL-NOT-PASSED | Proposal did not meet passing criteria |
| u1008 | ERR-TIMELOCK-NOT-EXPIRED | Timelock period is still active |
| u1009 | ERR-PROPOSAL-ALREADY-EXECUTED | Proposal has already been executed |
| u1010 | ERR-INVALID-PROPOSAL-TYPE | Unknown proposal type specified |
| u1011 | ERR-TREASURY-INSUFFICIENT-FUNDS | Treasury lacks required funds |
| u1012 | ERR-INVALID-PARAMETER | Invalid parameter value |
| u1013 | ERR-PROPOSAL-CANCELLED | Proposal has been cancelled |
| u1014 | ERR-INVALID-AMOUNT | Invalid amount specified |
| u1015 | ERR-NOT-IN-TIMELOCK | Proposal is not in timelock queue |
| u1016 | ERR-QUORUM-NOT-MET | Quorum requirement not satisfied |

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) (v2.0 or higher)
- [Node.js](https://nodejs.org/) (v16 or higher)
- Git

### Setup

1. Clone the repository:
```bash
git clone https://github.com/your-org/DAOStack.git
cd DAOStack
```

2. Navigate to the contract directory:
```bash
cd DAOStack_contract
```

3. Install dependencies:
```bash
npm install
```

4. Verify the installation:
```bash
clarinet check
```

### Running Tests

Execute the test suite:
```bash
clarinet test
```

Or using npm:
```bash
npm test
```

## Usage Examples

### Minting Governance Tokens

Only the contract owner can mint initial tokens:

```clarity
(contract-call? .DAOStack mint-tokens 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7 u1000000000)
```

### Transferring Tokens

```clarity
(contract-call? .DAOStack transfer-tokens 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7 u500000000)
```

### Delegating Voting Power

```clarity
(contract-call? .DAOStack delegate 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7)
```

### Creating a Parameter Proposal

```clarity
(contract-call? .DAOStack create-parameter-proposal
    "Increase Voting Period"
    "This proposal extends the voting period to allow more participation"
    "voting-period"
    u2880)
```

### Creating a Treasury Proposal

```clarity
(contract-call? .DAOStack create-treasury-proposal
    "Fund Development Grant"
    "Allocate funds to the development team for Q1 deliverables"
    'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7
    u50000000
    "Q1 Development Grant")
```

### Creating an Upgrade Proposal

```clarity
(contract-call? .DAOStack create-upgrade-proposal
    "Protocol V2 Upgrade"
    "Upgrade to version 2 with enhanced features"
    'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7.DAOStackV2
    "Migration includes token balance snapshot at block 50000")
```

### Casting a Vote

Vote types: 1 = For, 2 = Against, 3 = Abstain

```clarity
;; Vote in favor
(contract-call? .DAOStack cast-vote u1 u1)

;; Vote against
(contract-call? .DAOStack cast-vote u1 u2)

;; Abstain
(contract-call? .DAOStack cast-vote u1 u3)
```

### Finalizing and Executing a Proposal

```clarity
;; After voting period ends
(contract-call? .DAOStack finalize-proposal u1)

;; After timelock period expires
(contract-call? .DAOStack execute-proposal u1)
```

### Depositing to Treasury

```clarity
(contract-call? .DAOStack deposit-to-treasury u1000000000)
```

## Contract Functions

### Public Functions

#### Token Management

| Function | Parameters | Description |
|----------|------------|-------------|
| `mint-tokens` | `recipient: principal, amount: uint` | Mint governance tokens (owner only) |
| `transfer-tokens` | `recipient: principal, amount: uint` | Transfer tokens to another address |
| `delegate` | `delegatee: principal` | Delegate voting power |
| `remove-delegation` | None | Remove voting power delegation |

#### Proposal Creation

| Function | Parameters | Description |
|----------|------------|-------------|
| `create-parameter-proposal` | `title, description, parameter-name, new-value` | Create a parameter change proposal |
| `create-treasury-proposal` | `title, description, recipient, amount, memo` | Create a treasury transfer proposal |
| `create-upgrade-proposal` | `title, description, new-contract, migration-data` | Create an upgrade proposal |

#### Voting and Execution

| Function | Parameters | Description |
|----------|------------|-------------|
| `cast-vote` | `proposal-id: uint, vote-type: uint` | Cast a vote (1=for, 2=against, 3=abstain) |
| `finalize-proposal` | `proposal-id: uint` | Finalize voting and determine outcome |
| `execute-proposal` | `proposal-id: uint` | Execute a queued proposal after timelock |
| `cancel-proposal` | `proposal-id: uint` | Cancel a proposal (proposer or owner) |

#### Treasury Operations

| Function | Parameters | Description |
|----------|------------|-------------|
| `deposit-to-treasury` | `amount: uint` | Deposit STX to the DAO treasury |
| `withdraw-from-treasury` | `recipient: principal, amount: uint` | Withdraw from treasury (internal only) |

#### Administrative

| Function | Parameters | Description |
|----------|------------|-------------|
| `pause-contract` | None | Pause all contract operations (owner only) |
| `unpause-contract` | None | Resume contract operations (owner only) |

### Read-Only Functions

| Function | Parameters | Returns |
|----------|------------|---------|
| `get-voting-power` | `account: principal` | Voting power (uint) |
| `get-token-balance` | `account: principal` | Token balance (uint) |
| `get-delegate` | `account: principal` | Delegatee address (optional) |
| `get-proposal` | `proposal-id: uint` | Full proposal details |
| `get-proposal-stage` | `proposal-id: uint` | Current proposal stage |
| `get-vote` | `proposal-id, voter` | Vote details |
| `get-has-voted` | `proposal-id, voter` | Whether user has voted (bool) |
| `get-treasury-action` | `proposal-id: uint` | Treasury action details |
| `get-parameter-action` | `proposal-id: uint` | Parameter action details |
| `get-upgrade-action` | `proposal-id: uint` | Upgrade action details |
| `get-governance-parameters` | None | All governance parameters |
| `get-proposal-count` | None | Total number of proposals |
| `get-treasury-balance` | None | Current treasury balance |
| `get-total-supply` | None | Total token supply |
| `is-contract-paused` | None | Pause status (bool) |
| `calculate-proposal-result` | `proposal-id: uint` | Detailed voting results |
| `get-voting-time-remaining` | `proposal-id: uint` | Blocks until voting ends |
| `get-timelock-remaining` | `proposal-id: uint` | Blocks until timelock expires |

## Deployment Guide

### Local Development (Devnet)

1. Start the Clarinet console:
```bash
clarinet console
```

2. Deploy contracts automatically in the console environment.

### Testnet Deployment

1. Configure your deployment settings in `settings/Testnet.toml`

2. Generate deployment plan:
```bash
clarinet deployment generate --testnet
```

3. Deploy to testnet:
```bash
clarinet deployment apply --testnet
```

### Mainnet Deployment

1. Configure production settings in `settings/Mainnet.toml`

2. Generate deployment plan:
```bash
clarinet deployment generate --mainnet
```

3. Review the deployment plan carefully before proceeding.

4. Deploy to mainnet:
```bash
clarinet deployment apply --mainnet
```

### Post-Deployment Setup

1. **Mint initial tokens**: Distribute governance tokens to initial stakeholders
2. **Fund treasury**: Deposit initial STX to the DAO treasury
3. **Configure parameters**: Adjust governance parameters as needed via proposals
4. **Transfer ownership**: Consider governance over admin functions

## Security Notes

### Access Control
- Only the contract owner (deployer) can mint tokens and pause/unpause the contract
- Proposals can only be cancelled by the original proposer or contract owner
- Treasury withdrawals require approved and executed proposals

### Voting Security
- Users can only vote once per proposal
- Votes are weighted by token balance at time of voting
- Voting power is non-transferable during active voting (tokens can transfer, but vote already cast)

### Timelock Protection
- All successful proposals undergo a mandatory timelock delay before execution
- This provides a window for community review and potential cancellation
- Default timelock is approximately 1 day (144 blocks)

### Emergency Controls
- Contract owner can pause all operations in case of emergency
- Pausing prevents new proposals, voting, and execution
- Existing proposals in queue are preserved but cannot be executed while paused

### Best Practices
- Review all proposal actions carefully before voting
- Monitor the governance forum for proposal discussions
- Use delegation responsibly for accounts that cannot actively participate
- Consider the implications of parameter changes on governance dynamics

### Known Limitations
- Voting power delegation does not stack (delegate cannot re-delegate received power)
- Upgrade proposals signal intent but require manual migration execution
- Treasury transfers use internal accounting; actual STX transfers occur during execution

### Audit Recommendations
- Conduct thorough security audit before mainnet deployment
- Test all proposal types in devnet and testnet environments
- Verify timelock and quorum mechanisms work as expected
- Review access control for all privileged functions

## License

This project is open source. See the LICENSE file for details.

---

Built with Clarity on the Stacks blockchain.
