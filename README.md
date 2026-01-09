A decentralized autonomous organization platform enabling verified career coaches to offer professional coaching sessions with automated payment handling and community-driven quality control.

## Overview

This smart contract system manages a peer-to-peer career coaching marketplace where coaches can register, get verified through community ratings, and provide coaching sessions with automated payment releases upon completion.

## Core Features

### Coach Management
- Coach registration with profile details and hourly rates
- Community-based verification through rating accumulation
- Coach status tracking and performance metrics
- Withdrawal management for earned payments

### Session Management
- Session booking with automatic payment escrow
- Session completion confirmation by clients
- Automated payment release to coaches
- Session history and tracking
- Refund handling for disputed sessions

### Rating System
- Post-session rating submission by clients
- Cumulative rating tracking per coach
- Verification threshold based on rating count
- Rating-based coach reputation building

### DAO Treasury
- Platform fee collection on completed sessions
- Admin-controlled treasury management
- Fee distribution mechanism

## Technical Specifications

### Data Structures

**Coaches Map:**
- Principal address mapping to coach profiles
- Stores: name, bio, hourly rate, total earnings, session count, rating data, verification status

**Sessions Map:**
- Unique session ID mapping to session details
- Stores: coach address, client address, amount, status, timestamps

**Ratings Map:**
- Session ID to rating records
- Links ratings to specific sessions

### Constants

- Platform fee: 5% of session amount
- Verification threshold: 5 positive ratings required
- Admin principal for treasury management

## Usage Flow

1. **Coach Onboarding:**
   - Register as a coach with profile and rate
   - Complete initial sessions to build reputation
   - Achieve verification status through ratings

2. **Client Booking:**
   - Book session with preferred coach
   - Payment locked in escrow automatically
   - Attend scheduled coaching session

3. **Session Completion:**
   - Client confirms session completion
   - Rate the coach based on experience
   - Payment automatically released to coach
   - Platform fee deducted to treasury

4. **Coach Earnings:**
   - Track total earnings and session count
   - Withdraw available funds
   - Monitor ratings and verification status

## Contract Functions

### Public Functions
- `register-coach`: Register as a new coach
- `book-session`: Book and pay for a coaching session
- `complete-session`: Mark session as completed (client only)
- `rate-coach`: Submit rating after session completion
- `cancel-session`: Cancel and refund before session starts
- `withdraw-earnings`: Withdraw earned coaching fees
- `update-coach-rate`: Modify hourly rate
- `update-coach-profile`: Update bio and name

### Read-Only Functions
- `get-coach`: Retrieve coach profile details
- `get-session`: Get session information
- `get-rating`: View session rating
- `is-coach-verified`: Check verification status
- `get-coach-stats`: Get comprehensive coach statistics
- `get-platform-balance`: View treasury balance

## Security Features

- Session amount validation
- Coach existence verification before booking
- Client-only session completion authorization
- One rating per session enforcement
- Withdrawal balance validation
- Admin-only treasury access

## Development

Built with Clarity smart contract language for Stacks blockchain.

### Prerequisites
- Clarinet CLI installed
- Basic understanding of Clarity syntax

### Testing
```bash
clarinet check
clarinet test
```

## License

MIT License
