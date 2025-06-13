# 🫀 Blockchain Organ Donor Registry

A decentralized organ donor registry built on the Stacks blockchain using Clarity smart contracts. This system provides an immutable, transparent, and secure way to register organ donors and recipients, with automated matching based on blood compatibility and organ requirements.

## 🌟 Features

- 🩸 **Blood Type Compatibility**: Automatic validation of blood type compatibility between donors and recipients
- 🫁 **Multi-Organ Support**: Support for heart, liver, kidney, lung, pancreas, cornea, bone, and skin donations
- 📊 **Priority System**: Recipients can be assigned priority scores (0-100) for organ allocation
- 🔒 **Immutable Records**: All registrations and matches are permanently recorded on the blockchain
- 👥 **Dual Registration**: Separate registration systems for donors and recipients
- ✅ **Match Confirmation**: Two-step matching process with confirmation requirement

## 🚀 Getting Started

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) installed
- Basic understanding of Clarity smart contracts

### Installation

1. Clone this repository
2. Navigate to the project directory
3. Run Clarinet commands to interact with the contract

## 📋 Usage

### Register as a Donor

```clarity
(contract-call? .organ-donor-registry register-donor 
  "John Doe" 
  u30 
  "O+" 
  (list "heart" "liver" "kidney"))
```

### Register as a Recipient

```clarity
(contract-call? .organ-donor-registry register-recipient 
  "Jane Smith" 
  u45 
  "A+" 
  "heart" 
  u85)
```

### Create a Match (Contract Owner Only)

```clarity
(contract-call? .organ-donor-registry create-match u1 u1 "heart")
```

### Confirm a Match (Contract Owner Only)

```clarity
(contract-call? .organ-donor-registry confirm-match u1)
```

## 🔍 Read-Only Functions

- `get-donor`: Retrieve donor information by ID
- `get-recipient`: Retrieve recipient information by ID
- `get-match`: Retrieve match information by ID
- `get-donor-by-wallet`: Get donor info by wallet address
- `get-recipient-by-wallet`: Get recipient info by wallet address
- `get-total-donors`: Get total number of registered donors
- `get-total-recipients`: Get total number of registered recipients
- `get-total-matches`: Get total number of matches created

## 🩸 Supported Blood Types

- A+, A-, B+, B-, AB+, AB-, O+, O-

## 🫁 Supported Organs

- Heart
- Liver
- Kidney
- Lung
- Pancreas
- Cornea
- Bone
- Skin

## 🔐 Security Features

- Only contract owner can create and confirm matches
- Blood type compatibility validation
- Duplicate registration prevention
- Organ availability verification
- Priority score validation (0-100)

## 📊 Data Structure

### Donor Record
- Wallet address
- Name (up to 50 characters)
- Age
- Blood type
- Available organs list
- Registration block height
- Active status

### Recipient Record
- Wallet address
- Name (up to 50 characters)
- Age
- Blood type
- Needed organ
- Priority score (0-100)
- Registration block height
- Match status

### Match Record
- Donor ID
- Recipient ID
- Organ type
- Match block height
- Confirmation status

## 🤝 Contributing

This is an MVP implementation. Contributions are welcome to enhance functionality, security, and user experience.

## ⚠️ Disclaimer

This is a proof-of-concept implementation for educational purposes. Real-world organ donation systems require extensive medical, legal, and regulatory compliance that is not addressed in this MVP.
```

**Git Commit Message:**
```
feat: implement blockchain organ donor registry MVP with donor/recipient registration and matching system
```

**GitHub Pull Request Title:**
```
🫀 Add Blockchain Organ Donor Registry MVP
```

**GitHub Pull Request Description:**
```
## Summary
Implements a complete MVP for a blockchain-based organ donor registry system using Clarity smart contracts.

## What's Added
- **Donor Registration**: Users can register as organ donors with blood type and available organs
- **Recipient Registration**: Users can register as recipients with needed organ and priority score
- **Blood Compatibility**: Automatic validation of blood type compatibility between donors and recipients
- **Organ Matching**: Contract owner can create matches between compatible donors and recipients
- **Match Confirmation**: Two-step process for confirming organ matches
- **Immutable Records**: All registrations and matches permanently stored on blockchain
- **Multi-organ Support**: Support for 8 different organ types
- **Priority System**: Recipients can have priority scores from 0-100

## Key Features
- 150+ lines of clean Clarity code
- Comprehensive error handling
- Blood type compatibility logic
- Donor/recipient lookup functions
- Match tracking and confirmation system
- Active status management for donors

## Testing
Ready for Clarinet testing and deployment to Stacks blockchain.
