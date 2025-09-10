# Service Agreement Contract

A robust Clarity smart contract for managing service agreements between clients and providers with built-in escrow, milestone-based payments, and dispute resolution on the Stacks blockchain.

## Overview

This smart contract enables trustless service agreements where clients can hire providers for various services with guaranteed payment protection through an escrow system. The contract supports milestone-based payments, automatic dispute resolution, and platform fee collection.

## Key Features

### 🔒 **Escrow System**
- Funds are securely held in the contract until milestones are completed
- Automatic payment release upon milestone completion and client approval
- Full refund protection for clients in case of disputes

### 📋 **Milestone-Based Payments**
- Break large projects into smaller, manageable milestones (up to 5 per agreement)
- Providers mark milestones as completed
- Clients approve and release payments for each milestone
- Equal distribution of total payment across all milestones

### ⚖️ **Dispute Resolution**
- Either party can raise disputes with detailed reasons
- Contract owner acts as arbitrator
- Automatic fund distribution based on dispute resolution
- Complete dispute history tracking

### 💰 **Platform Fee System**
- Configurable platform fee (default 2.5%)
- Automatic fee deduction from payments
- Admin controls for fee rate adjustments (max 10%)

## Contract Functions

### Public Functions

#### Agreement Management
- `create-agreement()` - Create a new service agreement with escrow
- `accept-agreement()` - Provider accepts the agreement terms
- `cancel-agreement()` - Client cancels pending agreements with full refund

#### Milestone Operations
- `complete-milestone()` - Provider marks milestone as completed
- `release-milestone-payment()` - Client approves and releases milestone payment
- `auto-release-payment()` - Automatic payment release after deadline

#### Dispute Handling
- `raise-dispute()` - Either party can raise a dispute
- `resolve-dispute()` - Admin resolves disputes with fund distribution

#### Admin Functions
- `set-platform-fee-rate()` - Adjust platform fee rate
- `emergency-withdraw()` - Emergency fund recovery (admin only)

### Read-Only Functions
- `get-agreement()` - Retrieve agreement details
- `get-milestone()` - Get milestone status and payment info
- `get-dispute()` - View dispute information
- `get-platform-fee-rate()` - Current platform fee rate
- `calculate-fee()` - Calculate platform fee for given amount

## Usage Example

### 1. Creating an Agreement
```clarity
;; Client creates agreement for web development service
(contract-call? .service-agreement create-agreement
  'SP1ABC123...  ;; provider address
  u1000000      ;; 1000 STX (in microSTX)
  "Website development with 3 pages"
  u1000         ;; deadline (block height)
  u3            ;; 3 milestones
)
```

### 2. Provider Accepts
```clarity
;; Provider accepts agreement
(contract-call? .service-agreement accept-agreement u1)
```

### 3. Milestone Completion
```clarity
;; Provider completes first milestone
(contract-call? .service-agreement complete-milestone u1 u1)

;; Client releases payment for milestone
(contract-call? .service-agreement release-milestone-payment u1 u1)
```

### 4. Dispute Resolution
```clarity
;; Either party raises dispute
(contract-call? .service-agreement raise-dispute u1 "Work not meeting requirements")

;; Admin resolves dispute
(contract-call? .service-agreement resolve-dispute u1 "Client gets partial refund" true)
```

## Agreement Lifecycle

```
PENDING → ACTIVE → COMPLETED
    ↓       ↓         ↑
CANCELLED  DISPUTED → ↑
```

1. **PENDING**: Agreement created, waiting for provider acceptance
2. **ACTIVE**: Both parties agreed, work can begin
3. **COMPLETED**: All milestones completed and paid
4. **CANCELLED**: Agreement cancelled (only from PENDING state)
5. **DISPUTED**: Dispute raised, requires admin resolution

## Security Features

### Input Validation
- All user inputs are validated and sanitized
- Agreement ID bounds checking
- Milestone number validation
- String length verification

### Authorization Controls
- Only agreement parties can perform relevant actions
- Admin-only functions for platform management
- Milestone completion restricted to providers
- Payment release restricted to clients

### Financial Security
- Funds locked in escrow until completion
- Platform fee calculation with overflow protection
- Emergency withdrawal for admin recovery
- Automatic deadline-based payment release

## Error Codes

| Code | Error | Description |
|------|-------|-------------|
| 100 | ERR_UNAUTHORIZED | User not authorized for this action |
| 101 | ERR_INVALID_AGREEMENT | Invalid agreement parameters |
| 102 | ERR_INSUFFICIENT_FUNDS | Not enough funds for operation |
| 103 | ERR_AGREEMENT_EXISTS | Agreement already exists |
| 104 | ERR_AGREEMENT_NOT_FOUND | Agreement does not exist |
| 105 | ERR_INVALID_STATUS | Invalid agreement status for operation |
| 106 | ERR_PAYMENT_FAILED | Payment transfer failed |
| 107 | ERR_DEADLINE_PASSED | Deadline has passed |
| 108 | ERR_DISPUTE_EXISTS | Dispute already exists |
| 109 | ERR_INVALID_INPUT | Invalid input parameters |

## Configuration

### Platform Settings
- **Default Fee Rate**: 2.5% (250 basis points)
- **Maximum Fee Rate**: 10% (1000 basis points)
- **Maximum Milestones**: 5 per agreement
- **Dispute Timeout**: 144 blocks (~24 hours)

## Events

The contract emits events for all major actions:
- `agreement-created`
- `agreement-accepted`
- `milestone-completed`
- `payment-released`
- `dispute-raised`
- `dispute-resolved`
- `agreement-cancelled`
- `auto-payment-released`

## Deployment

1. Deploy the contract to Stacks blockchain
2. Set appropriate platform fee rate if different from default
3. Configure dispute timeout if needed
4. Test with small amounts before production use

## Best Practices

### For Clients
- Clearly define milestones and deliverables
- Set reasonable deadlines
- Review work promptly and release payments
- Communicate issues before raising disputes

### For Providers
- Accept agreements only if terms are clear
- Complete milestones as specified
- Update clients on progress regularly
- Mark milestones complete only when fully done

### For Platform Operators
- Monitor dispute frequency
- Resolve disputes fairly and promptly
- Keep platform fees reasonable
- Maintain emergency procedures

