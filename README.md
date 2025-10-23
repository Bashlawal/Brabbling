# Brabbling

A decentralized crowdfunding platform for film production with profit participation, built on the Stacks blockchain using Clarity smart contracts.

## Overview

Brabbling enables filmmakers to raise funds for their productions through a transparent, blockchain-based crowdfunding platform. Investors who fund film projects receive a share of the profits based on their investment amount. The platform features milestone-based fund releases with investor voting, ensuring accountability and transparency throughout the production process.

## Key Features

### Campaign Management
- **Create Campaigns**: Filmmakers can create fundraising campaigns with customizable funding goals, durations, and profit-sharing percentages
- **Flexible Profit Sharing**: Set profit-sharing percentages (in basis points) to define how revenue will be distributed to investors
- **Campaign Status Tracking**: Automatic status management (Active, Funded, Failed, Completed)
- **Time-Bound Fundraising**: Define specific block-based durations for fundraising periods

### Investment System
- **Transparent Investments**: Investors can contribute STX tokens to film campaigns
- **Automatic Fee Handling**: Platform fees (2.5%) are automatically calculated and collected
- **Investment Tracking**: Complete history of all investments per campaign and per investor
- **Refund Mechanism**: Automatic refunds if campaigns fail to reach their funding goals

### Milestone-Based Fund Release
- **Milestone Creation**: Filmmakers define project milestones with specific funding amounts
- **Investor Voting**: Investors vote on milestone completion before funds are released
- **Voting Power**: Voting power proportional to investment amount
- **Approval Threshold**: 51% approval rate required for milestone fund release
- **Vote Duration**: 24-hour voting periods (~144 blocks)

### Revenue Distribution
- **Revenue Deposits**: Filmmakers deposit film revenue back into the contract
- **Proportional Profit Sharing**: Investors claim revenue shares based on their investment percentage and agreed profit-sharing terms
- **Automated Calculations**: Smart contract automatically calculates claimable amounts
- **Individual Claims**: Investors claim their revenue shares independently

### Platform Governance
- **Fee Collection**: Transparent platform fee system (2.5% of investments)
- **Admin Controls**: Contract owner can withdraw accumulated platform fees
- **Campaign Statistics**: Real-time tracking of funding progress and investor counts

## Smart Contract Structure

### Core Functions

**Campaign Management**
- `create-campaign`: Create a new film funding campaign
- `finalize-campaign`: Finalize campaign status after the funding period ends
- `complete-campaign`: Mark a funded campaign as completed
- `cancel-campaign`: Cancel an active campaign

**Investment Functions**
- `invest`: Invest STX tokens in a campaign
- `refund-investment`: Claim refund if campaign fails to reach its goal

**Milestone Management**
- `add-milestone`: Add funding milestones to a campaign
- `initiate-milestone-vote`: Start a voting period for milestone approval
- `vote-on-milestone`: Cast vote for or against milestone completion
- `finalize-milestone-vote`: Complete voting and release funds if approved

**Revenue Functions**
- `deposit-revenue`: Deposit film revenue for distribution
- `claim-revenue`: Claim investor share of distributed revenue

**Read-Only Functions**
- `get-campaign`: Retrieve campaign details
- `get-investment`: View specific investment information
- `get-milestone`: Check milestone status
- `get-vote-tally`: View voting results
- `get-claimable-revenue`: Calculate available revenue for an investor
- `get-campaign-stats`: View comprehensive campaign statistics
- `get-platform-fees`: Check accumulated platform fees
- `get-campaign-nonce`: Get total number of campaigns created

### Constants

**Platform Parameters**
- Platform Fee: 2.5% (250 basis points)
- Milestone Approval Threshold: 51%
- Vote Duration: ~24 hours (144 blocks)

**Campaign Status Codes**
- STATUS_ACTIVE (1): Campaign is accepting investments
- STATUS_FUNDED (2): Campaign reached its goal
- STATUS_FAILED (3): Campaign ended without reaching goal
- STATUS_COMPLETED (4): Campaign finished and marked as complete

## How It Works

### For Filmmakers

1. **Create a Campaign**: Define your film project, funding goal, campaign duration, and profit-sharing percentage
2. **Add Milestones**: Break down your production into milestones with specific funding requirements
3. **Raise Funds**: Receive investments from supporters during the active campaign period
4. **Complete Milestones**: Submit completed milestones for investor approval
5. **Release Funds**: Access funds after investors approve milestones through voting
6. **Distribute Revenue**: Deposit film revenue to automatically distribute to investors based on profit-sharing agreement

### For Investors

1. **Browse Campaigns**: View active film projects seeking funding
2. **Invest**: Contribute STX tokens to campaigns you want to support
3. **Vote on Milestones**: Participate in governance by voting on milestone completions
4. **Monitor Progress**: Track your investments and campaign status
5. **Claim Revenue**: Receive your share of film profits based on your investment percentage

### Investment Example

If you invest 1,000 STX in a campaign with:
- Total raised: 10,000 STX
- Profit-sharing percentage: 20% (2,000 basis points)
- Film revenue: 50,000 STX

Your claimable revenue = (1,000 / 10,000) × (50,000 × 0.20) = 1,000 STX

## Security Features

- **Access Control**: Function-level authorization checks ensure only authorized users can perform sensitive operations
- **Validation**: Comprehensive input validation on all parameters
- **Double-Spend Prevention**: Investment and revenue claim tracking prevents double claiming
- **Milestone Protection**: Funds are released only after investor approval
- **Transparent Voting**: All votes are recorded on-chain and publicly verifiable
- **Refund Safety**: Automatic refund mechanism for failed campaigns
- **Atomic Operations**: All financial transactions use safe transfer methods

## Use Cases

- **Independent Film Production**: Fund feature films, documentaries, and short films
- **Series Production**: Finance TV series or web series with episodic milestones
- **Animation Projects**: Support animated films with production phase milestones
- **Film Festivals**: Fund festival submissions and distribution campaigns
- **Marketing Campaigns**: Finance film promotion and distribution efforts

## Technical Specifications

- **Blockchain**: Stacks
- **Smart Contract Language**: Clarity
- **Token**: STX (Stacks native token)
- **Version**: 1.0.0
