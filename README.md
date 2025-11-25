# FranchiseFlow Smart Contract

## Overview

FranchiseFlow is a decentralized franchise financing platform built on the Stacks blockchain using Clarity smart contracts. It enables franchisors to lend their creditworthiness to franchisees for expansion capital, creating a trustless and transparent financing ecosystem.

## Table of Contents

- [Features](#features)
- [Architecture](#architecture)
- [Getting Started](#getting-started)
- [Core Concepts](#core-concepts)
- [Contract Functions](#contract-functions)
- [Usage Examples](#usage-examples)
- [Security](#security)
- [Testing](#testing)
- [Deployment](#deployment)
- [Contributing](#contributing)

## Features

### 🏢 Franchisor Management
- **Credit Score System**: Franchisors register with credit scores (0-100)
- **Reputation Tracking**: Rating system for franchisors based on franchisee feedback
- **Portfolio Management**: Track total lent, repaid amounts, and active loans
- **Credit Backing**: Loan amounts backed by franchisor creditworthiness

### 👥 Franchisee Management
- **Credit Limits**: Franchisors set individualized credit limits for franchisees
- **Payment History**: Track on-time payment records (0-100 score)
- **Multi-Loan Support**: Support for multiple active loans per franchisee (configurable limit)
- **Referral System**: Earn rewards for referring new franchisees

### 💰 Loan Features
- **Interest Rates**: Customizable interest rates per loan (basis points)
- **Collateral System**: Lock collateral assets for loan security
- **Payment Schedules**: Create installment-based repayment plans
- **Due Date Tracking**: Automatic overdue detection
- **Default Management**: Mark and track defaulted loans

### 📊 Advanced Features
- **Relationship History**: Complete history of franchisor-franchisee interactions
- **Dispute Resolution**: Built-in dispute creation and resolution system
- **Platform Fees**: Configurable platform fees (default 2%, max 10%)
- **Insurance Pool**: Optional insurance contributions for risk mitigation
- **Analytics**: Comprehensive read-only functions for data analysis

## Architecture

### Data Structures

#### Franchisors
```clarity
{
  credit-score: uint,        // 0-100 creditworthiness score
  total-lent: uint,          // Total amount lent to franchisees
  total-repaid: uint,        // Total amount repaid by franchisees
  active-loans: uint,        // Number of currently active loans
  total-franchisees: uint,   // Total number of franchisees
  rating: uint,              // Average rating from franchisees
  total-ratings: uint,       // Number of ratings received
  active: bool,              // Active status
  joined-at: uint           // Block height when registered
}
```

#### Franchisees
```clarity
{
  franchisor: principal,     // Associated franchisor
  approved: bool,            // Approval status
  credit-limit: uint,        // Maximum borrowing limit
  total-borrowed: uint,      // Total amount borrowed
  total-repaid: uint,        // Total amount repaid
  active-loans: uint,        // Number of active loans
  payment-history: uint,     // Payment reliability score (0-100)
  joined-at: uint           // Block height when registered
}
```

#### Loans
```clarity
{
  franchisee: principal,     // Borrower
  franchisor: principal,     // Lender/backer
  amount: uint,              // Loan principal
  credit-backed: uint,       // Amount backed by franchisor credit
  repaid: uint,              // Amount repaid so far
  interest-rate: uint,       // Interest in basis points (500 = 5%)
  due-date: uint,            // Block height when due
  created-at: uint,          // Creation block height
  last-payment: uint,        // Last payment block height
  active: bool,              // Active status
  defaulted: bool           // Default status
}
```

## Getting Started

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) - Clarity development environment
- [Stacks Wallet](https://www.hiro.so/wallet) - For interacting with the contract
- Node.js (for testing)

### Installation

1. Clone the repository:
```bash
git clone https://github.com/yourusername/franchise-flow.git
cd franchise-flow
```

2. Check contract syntax:
```bash
clarinet check
```

3. Run tests:
```bash
npm install
npm test
```

## Core Concepts

### Credit Score System

The credit score (0-100) determines:
- **Loan backing percentage**: Higher scores = better backing
- **Minimum eligibility**: Default minimum is 50
- **Reputation**: Visible to potential franchisees

**Credit Backing Calculation:**
```
credit-backed = (loan-amount × credit-score) / 100
```

Example: A franchisor with 80 credit score backing a 100,000 STX loan provides 80,000 STX credit backing.

### Interest Calculation

Interest rates are stored in basis points:
- 100 basis points = 1%
- 500 basis points = 5%
- 1000 basis points = 10%

**Interest Calculation:**
```
interest = (loan-amount × interest-rate) / 10,000
```

### Platform Fees

Platform fees are deducted from repayments:
- Default: 2% of each repayment
- Maximum: 10%
- Collected in contract for platform sustainability

**Fee Calculation:**
```
platform-fee = (repayment-amount × fee-percentage) / 100
net-repayment = repayment-amount - platform-fee
```

## Contract Functions

### Registration Functions

#### `register-franchisor`
Register as a franchisor with initial credit score.

```clarity
(register-franchisor (credit-score uint))
```

**Parameters:**
- `credit-score`: Initial credit score (0-100)

**Returns:** `(response bool uint)`

**Example:**
```clarity
(contract-call? .franchise-flow register-franchisor u75)
```

---

#### `register-franchisee`
Register as a franchisee under a franchisor.

```clarity
(register-franchisee (franchisor principal) (referrer (optional principal)))
```

**Parameters:**
- `franchisor`: Principal address of the franchisor
- `referrer`: Optional referrer principal for rewards

**Returns:** `(response bool uint)`

**Example:**
```clarity
(contract-call? .franchise-flow register-franchisee 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM none)
```

---

#### `approve-franchisee`
Franchisor approves a franchisee with credit limit.

```clarity
(approve-franchisee (franchisee principal) (credit-limit uint))
```

**Parameters:**
- `franchisee`: Principal address of the franchisee
- `credit-limit`: Maximum borrowing limit in microSTX

**Returns:** `(response bool uint)`

**Authorization:** Only the franchisee's franchisor can call this

---

### Loan Functions

#### `request-loan`
Franchisee requests an expansion loan.

```clarity
(request-loan 
  (amount uint) 
  (interest-rate uint) 
  (duration-blocks uint) 
  (collateral-amount uint) 
  (collateral-type (string-ascii 50)))
```

**Parameters:**
- `amount`: Loan amount in microSTX
- `interest-rate`: Interest rate in basis points
- `duration-blocks`: Loan duration in blocks
- `collateral-amount`: Collateral value
- `collateral-type`: Type of collateral (e.g., "equipment", "property")

**Returns:** `(response uint uint)` - Returns loan ID on success

**Requirements:**
- Franchisee must be approved
- Amount must not exceed available credit
- Franchisor credit score must meet minimum
- Must not exceed max loans per franchisee

**Example:**
```clarity
(contract-call? .franchise-flow request-loan 
  u100000000000  ;; 100,000 STX
  u500           ;; 5% interest
  u52560         ;; ~1 year in blocks
  u20000000000   ;; 20,000 STX collateral
  "equipment")
```

---

#### `repay-loan`
Make a loan repayment.

```clarity
(repay-loan (loan-id uint) (repayment-amount uint))
```

**Parameters:**
- `loan-id`: ID of the loan to repay
- `repayment-amount`: Amount to repay (including interest)

**Returns:** `(response bool uint)`

**Notes:**
- Platform fee is automatically deducted
- Partial and full repayments supported
- Collateral unlocked on full repayment
- Updates all relevant metrics

---

#### `create-payment-schedule`
Set up installment-based repayment plan.

```clarity
(create-payment-schedule 
  (loan-id uint) 
  (installment-amount uint) 
  (frequency uint))
```

**Parameters:**
- `loan-id`: ID of the loan
- `installment-amount`: Amount per installment
- `frequency`: Blocks between payments

**Authorization:** Only the loan's franchisee

---

#### `mark-loan-default`
Mark an overdue loan as defaulted.

```clarity
(mark-loan-default (loan-id uint))
```

**Parameters:**
- `loan-id`: ID of the loan to mark as defaulted

**Authorization:** Only the loan's franchisor

**Requirements:**
- Current block height must exceed due date
- Loan must be active

---

### Rating & Reputation

#### `rate-franchisor`
Franchisees rate their franchisor.

```clarity
(rate-franchisor (rating uint))
```

**Parameters:**
- `rating`: Rating score (0-100)

**Returns:** `(response bool uint)`

**Notes:**
- Updates franchisor's average rating
- Only franchisees can rate their franchisor

---

### Dispute Resolution

#### `create-dispute`
Create a dispute for a loan.

```clarity
(create-dispute (loan-id uint) (reason (string-ascii 500)))
```

**Parameters:**
- `loan-id`: ID of the disputed loan
- `reason`: Description of the dispute

**Returns:** `(response uint uint)` - Returns dispute ID

**Authorization:** Loan's franchisee or franchisor

---

#### `resolve-dispute`
Resolve a dispute (contract owner only).

```clarity
(resolve-dispute (dispute-id uint) (resolution (string-ascii 500)))
```

**Parameters:**
- `dispute-id`: ID of the dispute
- `resolution`: Resolution description

**Authorization:** Contract owner only

---

### Read-Only Functions

#### `get-franchisor`
```clarity
(get-franchisor (franchisor principal))
```

#### `get-franchisee`
```clarity
(get-franchisee (franchisee principal))
```

#### `get-loan`
```clarity
(get-loan (loan-id uint))
```

#### `get-loan-collateral`
```clarity
(get-loan-collateral (loan-id uint))
```

#### `get-dispute`
```clarity
(get-dispute (dispute-id uint))
```

#### `get-payment-schedule`
```clarity
(get-payment-schedule (loan-id uint))
```

#### `get-relationship-history`
```clarity
(get-relationship-history (franchisor principal) (franchisee principal))
```

#### `calculate-loan-interest`
```clarity
(calculate-loan-interest (loan-id uint))
```

#### `is-loan-overdue`
```clarity
(is-loan-overdue (loan-id uint))
```

#### `get-franchisee-credit-available`
```clarity
(get-franchisee-credit-available (franchisee principal))
```

---

### Administrative Functions

#### `update-credit-score`
Franchisor updates their own credit score.

```clarity
(update-credit-score (new-score uint))
```

---

#### `update-platform-fee`
Update platform fee percentage (owner only).

```clarity
(update-platform-fee (new-fee uint))
```

**Parameters:**
- `new-fee`: New fee percentage (max 10)

---

#### `withdraw-platform-fees`
Withdraw accumulated platform fees (owner only).

```clarity
(withdraw-platform-fees (amount uint))
```

---

#### `contribute-to-insurance`
Contribute to the insurance pool.

```clarity
(contribute-to-insurance (amount uint))
```

---

#### `deactivate-franchisor`
Deactivate franchisor account.

```clarity
(deactivate-franchisor)
```

**Requirements:**
- No active loans

---

## Usage Examples

### Complete Workflow Example

```clarity
;; 1. Franchisor registers
(contract-call? .franchise-flow register-franchisor u80)

;; 2. Franchisee registers under franchisor
(contract-call? .franchise-flow register-franchisee 
  'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM 
  none)

;; 3. Franchisor approves franchisee with credit limit
(contract-call? .franchise-flow approve-franchisee 
  'ST2CY5V39NHDPWSXMW9QDT3HC3GD6Q6XX4CFRK9AG 
  u500000000000) ;; 500,000 STX limit

;; 4. Franchisee requests loan
(contract-call? .franchise-flow request-loan 
  u100000000000  ;; 100,000 STX
  u500           ;; 5% interest
  u52560         ;; ~1 year
  u20000000000   ;; 20,000 STX collateral
  "equipment")
;; Returns: (ok u1) - Loan ID 1

;; 5. Create payment schedule
(contract-call? .franchise-flow create-payment-schedule 
  u1             ;; Loan ID
  u8333333333    ;; Monthly payment amount
  u4380)         ;; ~1 month in blocks

;; 6. Make repayments
(contract-call? .franchise-flow repay-loan 
  u1             ;; Loan ID
  u8333333333)   ;; First payment

;; 7. Check loan status
(contract-call? .franchise-flow get-loan u1)

;; 8. Rate franchisor after successful loan
(contract-call? .franchise-flow rate-franchisor u90)
```

---

### Checking Available Credit

```clarity
;; Check franchisee's available credit
(contract-call? .franchise-flow get-franchisee-credit-available 
  'ST2CY5V39NHDPWSXMW9QDT3HC3GD6Q6XX4CFRK9AG)
```

---

### Handling Disputes

```clarity
;; Franchisee creates dispute
(contract-call? .franchise-flow create-dispute 
  u1 
  "Interest calculation appears incorrect")
;; Returns: (ok u1) - Dispute ID 1

;; Contract owner resolves dispute
(contract-call? .franchise-flow resolve-dispute 
  u1 
  "Interest verified as correct per contract terms")
```

---

## Security

### Access Control

- **Owner Functions**: Only contract deployer can call administrative functions
- **Franchisor Functions**: Only franchisors can approve franchisees and mark defaults
- **Franchisee Functions**: Only franchisees can request loans and make repayments
- **Bilateral Functions**: Both parties can create disputes

### Validation

- Credit score range: 0-100
- Platform fee maximum: 10%
- Authorization checks on all state-changing functions
- Amount validation (no zero or negative values)
- Credit limit enforcement

### Error Handling

All functions return proper error codes:
- `u100`: Owner only
- `u101`: Not a franchisor
- `u102`: Not a franchisee
- `u103`: Already exists
- `u104`: Not found
- `u105`: Insufficient credit
- `u106`: Loan active
- `u107`: Unauthorized
- `u108`: Invalid amount
- `u109`: Loan overdue
- `u110`: Insufficient funds
- `u111`: Transfer failed
- `u112`: Max loans reached
- `u113`: Dispute exists
- `u114`: Invalid rating

## Testing

### Unit Tests

Create test files in `tests/` directory:

```typescript
// tests/franchise-flow_test.ts
import { Clarinet, Tx, Chain, Account, types } from 'https://deno.land/x/clarinet@v1.0.0/index.ts';
import { assertEquals } from 'https://deno.land/std@0.90.0/testing/asserts.ts';

Clarinet.test({
    name: "Franchisor can register successfully",
    async fn(chain: Chain, accounts: Map<string, Account>) {
        const deployer = accounts.get('deployer')!;
        const franchisor = accounts.get('wallet_1')!;
        
        let block = chain.mineBlock([
            Tx.contractCall(
                'franchise-flow',
                'register-franchisor',
                [types.uint(75)],
                franchisor.address
            )
        ]);
        
        block.receipts[0].result.expectOk().expectBool(true);
    },
});
```

### Running Tests

```bash
clarinet test
```

## Deployment

### Testnet Deployment

1. Configure `Clarinet.toml`:
```toml
[project]
name = "franchise-flow"

[contracts.franchise-flow]
path = "contracts/Franchise-Flow.clar"
```

2. Deploy to testnet:
```bash
clarinet deploy --testnet
```

### Mainnet Deployment

```bash
clarinet deploy --mainnet
```

**Note:** Ensure thorough testing before mainnet deployment.

## Configuration

Default contract parameters (can be modified by owner):
- **Minimum Credit Score**: 50
- **Platform Fee**: 2%
- **Max Loans per Franchisee**: 5

## Best Practices

1. **For Franchisors:**
   - Maintain high credit scores for better loan backing
   - Set realistic credit limits for franchisees
   - Monitor franchisee payment history regularly
   - Respond promptly to disputes

2. **For Franchisees:**
   - Only borrow what you can repay
   - Make payments on time to maintain good payment history
   - Provide adequate collateral
   - Rate franchisors honestly

3. **For Platform Operators:**
   - Monitor dispute resolution times
   - Adjust platform fees based on operational needs
   - Review and update minimum credit requirements
   - Maintain insurance pool adequacy

## Roadmap

- [ ] Multi-signature approval for large loans
- [ ] Automated interest accrual
- [ ] Dynamic credit score adjustments
- [ ] Integration with external credit bureaus
- [ ] Mobile app interface
- [ ] Governance token for platform decisions
- [ ] Cross-chain compatibility

## Contributing

Contributions are welcome! Please:

1. Fork the repository
2. Create a feature branch
3. Add tests for new functionality
4. Ensure all tests pass
5. Submit a pull request

## License

MIT License - see LICENSE file for details

## Support

- **Documentation**: [docs.franchiseflow.io](https://docs.franchiseflow.io)
- **Discord**: [discord.gg/franchiseflow](https://discord.gg/franchiseflow)
- **Email**: support@franchiseflow.io
- **GitHub Issues**: [github.com/yourusername/franchise-flow/issues](https://github.com/yourusername/franchise-flow/issues)
