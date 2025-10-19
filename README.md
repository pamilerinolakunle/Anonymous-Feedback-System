# Anonymous Feedback System Smart Contract

A robust Clarity smart contract for managing anonymous feedback with built-in moderation, reputation tracking, and voting mechanisms on the Stacks blockchain.

## Overview

This smart contract enables users to submit anonymous feedback, vote on submissions, and track user reputation. It includes a comprehensive moderation system and category-based analytics for effective feedback management.

## Features

### Core Functionality
- **Anonymous Feedback Submission** - Users can submit feedback with categories, content (up to 500 characters), and up to 5 tags
- **Voting System** - Community-driven upvote/downvote mechanism with duplicate vote prevention
- **Reputation System** - Dynamic reputation tracking that can gate access to features
- **Moderation Tools** - Designated moderators can review, approve, reject, or archive feedback
- **Category Analytics** - Automatic tracking of feedback statistics per category
- **Batch Operations** - Retrieve multiple feedbacks in a single call for efficiency

### Security Features
- Role-based access control (Owner, Moderators, Users)
- Input validation on all parameters
- Prevention of duplicate votes
- Reputation-based access gates
- Bounded numeric values to prevent overflow/underflow

## Contract Architecture

### Data Structures

**Feedbacks Map**
```clarity
{
    category: string-ascii 50,
    content: string-utf8 500,
    timestamp: uint,
    upvotes: uint,
    downvotes: uint,
    status: string-ascii 20,
    reputation-impact: int
}
```

**User Reputation Map**
- Tracks integer reputation scores per principal
- Can be adjusted by moderators within limits (-100 to +100 per adjustment)
- Minimum reputation requirement configurable by owner

**Category Statistics Map**
- Tracks total and active feedback counts per category
- Automatically updated on feedback submission

## Key Functions

### Public Functions

#### `submit-feedback`
Submit anonymous feedback to the system.
- **Parameters**: `category`, `content`, `tags`
- **Requirements**: User reputation ≥ minimum requirement
- **Returns**: Feedback ID

#### `vote-feedback`
Vote on existing feedback (upvote or downvote).
- **Parameters**: `feedback-id`, `upvote` (bool)
- **Requirements**: Cannot vote twice on same feedback
- **Returns**: Success boolean

#### `moderate-feedback`
Moderate feedback status and assign reputation impact.
- **Parameters**: `feedback-id`, `new-status`, `rep-impact`
- **Requirements**: Caller must be a moderator
- **Allowed Statuses**: "pending", "approved", "rejected", "archived"

#### `add-moderator` / `remove-moderator`
Manage moderator roles (owner only).
- **Parameters**: `moderator` (principal)
- **Requirements**: Only contract owner can execute

#### `adjust-reputation`
Manually adjust user reputation (moderators only).
- **Parameters**: `user` (principal), `change` (int)
- **Limits**: -100 to +100 per adjustment

#### `set-min-reputation`
Set minimum reputation required to submit feedback (owner only).
- **Parameters**: `new-min` (int)
- **Range**: -1000 to 10000

#### `set-feedback-cost`
Set the cost for submitting feedback (owner only).
- **Parameters**: `cost` (uint)
- **Max**: 1,000,000 units

### Read-Only Functions

- `get-feedback` - Retrieve feedback details by ID
- `get-feedback-tags` - Get tags for a specific feedback
- `get-user-reputation` - Check a user's reputation score
- `check-moderator` - Verify if a principal is a moderator
- `get-category-stats` - Get statistics for a specific category
- `get-feedback-count` - Get total number of feedbacks submitted
- `get-feedback-score` - Calculate net score (upvotes - downvotes)
- `has-user-voted` - Check if a user has voted on specific feedback
- `get-feedbacks-batch` - Retrieve up to 10 feedbacks at once
- `feedback-exists` - Check if a feedback ID exists

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | `err-owner-only` | Action requires contract owner |
| u101 | `err-not-found` | Resource not found |
| u102 | `err-already-exists` | Resource already exists |
| u103 | `err-unauthorized` | Insufficient permissions |
| u104 | `err-invalid-input` | Invalid input parameters |
| u105 | `err-already-voted` | User already voted on this feedback |
| u106 | `err-not-moderator` | Action requires moderator role |
| u107 | `err-invalid-principal` | Invalid principal address |
| u108 | `err-invalid-amount` | Amount outside valid range |

## Usage Examples

### Submitting Feedback
```clarity
(contract-call? .feedback-system submit-feedback 
    "bug-report" 
    u"The login button doesn't work on mobile devices"
    (list "mobile" "ui" "critical"))
```

### Voting on Feedback
```clarity
;; Upvote feedback #1
(contract-call? .feedback-system vote-feedback u1 true)

;; Downvote feedback #2
(contract-call? .feedback-system vote-feedback u2 false)
```

### Moderating Feedback
```clarity
(contract-call? .feedback-system moderate-feedback 
    u1 
    "approved" 
    10)
```

### Adding a Moderator
```clarity
(contract-call? .feedback-system add-moderator 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
```

## Configuration Limits

- **Max Reputation Change**: ±100 per adjustment
- **Reputation Range**: -1000 to 10000
- **Max Feedback Cost**: 1,000,000 units
- **Category Length**: 50 characters max
- **Content Length**: 500 characters max
- **Tags Per Feedback**: 5 max
- **Tag Length**: 30 characters max
- **Batch Fetch Limit**: 10 feedbacks

## Deployment

1. Deploy the contract to Stacks blockchain
2. The deployer automatically becomes the contract owner
3. Add initial moderators using `add-moderator`
4. Configure minimum reputation and feedback cost as needed
5. Users can begin submitting feedback

## Best Practices

1. **Reputation Management**: Set appropriate minimum reputation thresholds to prevent spam
2. **Moderation**: Regularly review pending feedback and update statuses
3. **Categories**: Use consistent category naming for better analytics
4. **Tags**: Encourage descriptive tags for improved searchability
5. **Voting**: Monitor voting patterns to identify valuable feedback

## Security Considerations

- All user inputs are validated before processing
- Numeric values are bounded to prevent overflow attacks
- Principal validation ensures only valid Stacks addresses are used
- Duplicate vote prevention maintains voting integrity
- Role-based access control protects sensitive operations

