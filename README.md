# Freelance Escrow Service

## Overview

A smart contract escrow system for freelance work with milestone-based payments built on the Stacks blockchain using Clarity smart contracts.

## Description

The Freelance Escrow Service provides a trustless, automated solution for managing payments between clients and freelancers. By holding funds in escrow and releasing them upon milestone completion, this system protects both parties while enabling transparent dispute resolution. This eliminates payment risks and builds trust in freelance relationships.

## Features

- **Milestone-Based Payments**: Break projects into trackable milestones with individual payments
- **Secure Escrow**: Funds are locked in smart contract until conditions are met
- **Automated Release**: Payments automatically released upon milestone approval
- **Dispute Resolution**: Built-in mechanism for handling disagreements
- **Multi-Party Support**: Support for multiple freelancers on single project
- **Payment History**: Complete on-chain record of all transactions
- **Deadline Tracking**: Time-based milestone management
- **Refund Protection**: Automated refunds if work is not completed

## Smart Contracts

### escrow-manager

The core contract that holds funds in escrow, releases upon milestone completion, and handles disputes.

**Key Functionality:**
- Create escrow agreements with defined milestones
- Deposit funds securely into escrow
- Submit milestone completions for review
- Approve or reject milestone deliverables
- Release payments to freelancers
- Handle disputes with arbitration
- Process refunds when necessary
- Track agreement status and history

## Use Cases

- **Freelance Development**: Web, mobile, and software development projects
- **Design Services**: Graphic design, UI/UX, and creative work
- **Content Creation**: Writing, video production, and marketing content
- **Consulting Services**: Business consulting and advisory work
- **Digital Marketing**: SEO, social media, and advertising campaigns

## Technology Stack

- **Blockchain**: Stacks
- **Smart Contract Language**: Clarity
- **Development Framework**: Clarinet

## Getting Started

### Prerequisites

- Clarinet installed
- Stacks wallet
- Basic understanding of Clarity smart contracts

### Installation

```bash
# Clone the repository
git clone <repository-url>

# Navigate to project directory
cd freelance-escrow-service

# Check contracts
clarinet check

# Run tests
clarinet test
```

## Contract Usage

### Creating an Escrow

Clients create escrow agreements specifying:
- Freelancer address
- Total amount
- Number of milestones
- Payment per milestone
- Deadline for completion

### Depositing Funds

Clients deposit the full project amount into escrow before work begins.

### Submitting Milestones

Freelancers submit completed milestones for client review.

### Approving & Releasing Payments

Clients review and approve milestones, triggering automatic payment release.

### Dispute Resolution

Either party can raise disputes for arbitration and fair resolution.

## Benefits

### For Clients
- Payment protection until work is delivered
- Clear milestone tracking
- Dispute resolution mechanism
- No upfront payment risk
- Transparent process

### For Freelancers
- Guaranteed payment upon completion
- Protection against non-payment
- Clear scope with milestones
- Automated payment release
- Professional framework

### For Platforms
- Reduced mediation burden
- Automated escrow management
- Lower operational costs
- Enhanced trust and safety
- Scalable solution

## Security Considerations

- Funds locked in smart contract until release conditions are met
- Only authorized parties can perform actions
- Automated release prevents withholding
- Dispute mechanism prevents abuse
- All transactions recorded on-chain
- Time-locks prevent indefinite holding

## Development

### Testing

```bash
clarinet test
```

### Deployment

```bash
clarinet deploy
```

## Contributing

Contributions are welcome! Please feel free to submit pull requests or open issues for bugs and feature requests.

## License

MIT License

## Support

For questions or support, please open an issue in the repository.
