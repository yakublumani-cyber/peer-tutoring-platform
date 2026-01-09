A blockchain-based tutoring marketplace where educators connect with students through verified learning sessions. Tutors receive token rewards for completed sessions that students confirm as valuable.

## Overview

This platform establishes a transparent system for educational exchanges. Tutors register their expertise, students book sessions, and tokens flow based on verified completion. The smart contract handles session scheduling, payment escrow, completion verification, and reputation tracking.

## Core Features

### For Tutors
- Register with subject expertise and hourly rates
- Set availability windows for booking
- Receive automatic payment after verified sessions
- Build reputation through student feedback scores
- Track total sessions and earnings history

### For Students
- Browse available tutors by subject and rating
- Book sessions with token deposit held in escrow
- Confirm session completion to release payment
- Rate tutors based on learning experience
- View session history and spending

### Platform Mechanics
- Session tokens locked during booking
- Multi-signature verification (tutor + student)
- Automated payment release on confirmation
- Dispute resolution through timeout mechanism
- Reputation system influencing tutor visibility

## Technical Architecture

The contract manages:
- Tutor profiles with expertise and pricing
- Session state transitions from booked to completed
- Escrow mechanics with automatic release
- Rating aggregation for reputation scores
- Availability scheduling to prevent double-booking

## Security Model

- Funds locked until both parties confirm
- Timeout mechanism for abandoned sessions
- Principal-based access control
- Input validation on all state changes
- Immutable session records for audit trail

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Basic understanding of Clarity smart contracts

### Installation

```bash
cd peer-tutoring-platform
clarinet check
```

### Testing

```bash
clarinet test
```

## Contract Functions

### Tutor Operations
- `register-tutor`: Create tutor profile with subjects and rate
- `update-availability`: Set time windows for bookings
- `confirm-session`: Mark session as taught
- `withdraw-earnings`: Transfer earned tokens to wallet

### Student Operations
- `book-session`: Reserve tutor time with deposit
- `confirm-completion`: Verify learning and release payment
- `rate-tutor`: Submit feedback score (1-5 stars)
- `cancel-booking`: Cancel before session start

### Read-Only Queries
- `get-tutor-profile`: View tutor details and stats
- `get-session-details`: Check session status
- `get-tutor-rating`: Calculate average rating
- `get-available-tutors`: List tutors by subject

## Token Economics

Students deposit tokens when booking sessions. Funds remain in escrow until both tutor and student confirm completion. This dual-confirmation prevents disputes and ensures quality.

## Development Roadmap

Future enhancements may include:
- Subject-specific certification requirements
- Bulk session package discounts
- Referral rewards for platform growth
- Advanced scheduling with calendar integration
- Multi-session courses with milestone payments

## License

MIT License - Open source educational infrastructure
