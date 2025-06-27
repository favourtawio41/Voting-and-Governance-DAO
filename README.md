# 🗳️ Voting & Governance DAO

A decentralized autonomous organization (DAO) smart contract built on Stacks that enables token-based governance with proposal creation, voting, and execution mechanisms.

## 🌟 Features

- **Token-Based Governance** 🪙 - Members vote with their token holdings
- **Proposal System** 📝 - Create and manage governance proposals  
- **Quorum Requirements** ⚖️ - Ensure minimum participation for valid decisions
- **Time-Based Voting** ⏰ - Fixed voting periods for fair participation
- **Execution Logic** ⚡ - Automatic execution of passed proposals
- **Member Management** 👥 - Add/manage DAO members and token delegation
- **Transparent Voting** 🔍 - All votes and proposals are publicly viewable

## 🏗️ Contract Architecture

### Core Components

- **Members**: Token holders who can vote on proposals
- **Proposals**: Governance decisions with voting periods
- **Votes**: Individual member votes on proposals
- **Execution**: Automatic execution of passed proposals after delay

### Key Parameters

- **Voting Period**: 1440 blocks (~10 days)
- **Quorum Threshold**: 51% of total token supply
- **Min Proposal Tokens**: 100 tokens required to create proposals
- **Execution Delay**: 144 blocks (~1 day) after voting ends

## 🚀 Getting Started

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) installed
- Basic understanding of Clarity smart contracts

### Installation

1. Clone this repository
2. Navigate to the project directory
3. Run `clarinet check` to verify the contract

### 🔧 Usage

#### Initialize the DAO

```clarity
(contract-call? .voting-governance-dao initialize-dao 
  (list 'SP1... 'SP2... 'SP3...)  ;; member addresses
  (list u1000 u500 u750))         ;; token amounts
```

#### Create a Proposal

```clarity
(contract-call? .voting-governance-dao create-proposal
  "Increase member rewards"         ;; title
  "Proposal to increase..."         ;; description  
  "treasury")                       ;; proposal type
```

#### Vote on a Proposal

```clarity
(contract-call? .voting-governance-dao vote
  u1      ;; proposal ID
  true)   ;; vote (true = yes, false = no)
```

#### Execute a Proposal

```clarity
(contract-call? .voting-governance-dao execute-proposal u1)
```

#### Delegate Tokens

```clarity
(contract-call? .voting-governance-dao delegate-tokens
  'SP1...  ;; recipient
  u100)    ;; amount
```

## 📊 Read-Only Functions

### Get Proposal Details
```clarity
(contract-call? .voting-governance-dao get-proposal u1)
```

### Check Voting Status
```clarity
(contract-call? .voting-governance-dao get-proposal-status u1)
```

### View DAO Statistics
```clarity
(contract-call? .voting-governance-dao get-dao-stats)
```

### Get Member Information
```clarity
(contract-call? .voting-governance-dao get-member 'SP1...)
```

### Calculate Voting Power
```clarity
(contract-call? .voting-governance-dao calculate-voting-power 'SP1...)
```

## 🔐 Security Features

- **Authorization Checks**: Only contract owner can initialize and manage members
- **Double Voting Prevention**: Members cannot vote twice on the same proposal
- **Token Requirements**: Minimum token holdings required for proposal creation
- **Time Validation**: Proposals must be within voting period
- **Execution Delays**: Delay between vote end and execution for security

## 🎯 Governance Process

1. **Proposal Creation** 📝
   - Member with minimum tokens creates proposal
   - Voting period starts immediately
   - Proposal details stored on-chain

2. **Voting Phase** 🗳️
   - Members vote during voting period
   - Voting power based on token holdings
   - No vote changes allowed after submission

3. **Execution Phase** ⚡
   - Wait for execution delay period
   - Check if quorum met and proposal passed
   - Execute proposal if requirements satisfied

## 🛠️ Development

### Testing

```bash
clarinet test
```

### Contract Deployment

```bash
clarinet deploy --network testnet
```

## 📋 Error Codes

| Code | Description |
|------|-------------|
| u100 | Unauthorized access |
| u101 | Proposal not found |
| u102 | Proposal expired |
| u103 | Proposal not active |
| u104 | Already voted |
| u105 | Insufficient tokens |
| u106 | Proposal not passed |
| u107 | Proposal already executed |
| u108 | Invalid voting period |
| u109 | Member not found |
| u110 | Member already exists |

## 🤝 Contributing

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Add tests for new functionality
5. Submit a pull request

## 📄 License

This project is licensed under the MIT License.

## 🔗 Links

- [Stacks Documentation](https://docs.stacks.co/)
- [Clarity Language Reference](https://docs.stacks.co/clarity/)
- [Clarinet Documentation](https://github.com/hirosystems/clarinet)

---

Built with ❤️ on Stacks blockchain
