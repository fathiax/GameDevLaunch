# GameDevLaunch Smart Contract

## Overview
GameDevLaunch is a decentralized crowdfunding platform specifically designed for indie game developers. It enables developers to secure funding for their game projects with milestone-based accountability through development checkpoints.

## Features
- **Checkpoint-based Development**: Game projects are broken into development milestones
- **Backer Protection**: Automatic refunds if checkpoints aren't met
- **Transparent Progress**: All development milestones tracked on-chain
- **Time-bound Projects**: Prevents indefinite development cycles

## Key Functions

### `launch-game-project`
Create a new game development project campaign.

**Parameters:**
- `funding-budget` (uint): Total STX needed for development
- `dev-checkpoints` (uint): Number of development milestones (1-10)
- `timeline` (uint): Development deadline in blocks (max 52,560 blocks ≈ 1 year)

**Returns:** Game project ID

### `pledge-to-game`
Back a game project with STX.

**Parameters:**
- `game-id` (uint): ID of the game project
- `pledge` (uint): Amount of STX to pledge

### `achieve-checkpoint`
Mark a development checkpoint as complete (developer only).

**Parameters:**
- `game-id` (uint): ID of the game project

### `release-dev-funds`
Claim development funds after completing all checkpoints (developer only).

**Parameters:**
- `game-id` (uint): ID of the game project

### `claim-pledge-refund`
Request refund if development checkpoints aren't met or project is abandoned.

**Parameters:**
- `game-id` (uint): ID of the game project

## Game Project States
- `STATUS-IN-DEVELOPMENT (1)`: Active development, accepting pledges
- `STATUS-RELEASED (2)`: All checkpoints achieved, game released
- `STATUS-CANCELLED (3)`: Refund processed
- `STATUS-ABANDONED (4)`: Timeline expired without completion

## Usage Example
```clarity
;; Launch a game project
(launch-game-project u500000 u6 u26280)

;; Back the game
(pledge-to-game u0 u50000)

;; Developer achieves checkpoints
(achieve-checkpoint u0)

;; After all checkpoints, claim funds
(release-dev-funds u0)
```

## Typical Development Checkpoints
1. **Prototype Phase**: Core gameplay mechanics
2. **Alpha Build**: Basic features implemented
3. **Beta Testing**: Feature-complete version
4. **Polish Phase**: Bug fixes and refinements
5. **Launch Preparation**: Marketing materials and store setup
6. **Release**: Final game launch

## Error Codes
- `ERR_GAME_NOT_FOUND (300)`: Game project doesn't exist
- `ERR_NOT_DEVELOPER (303)`: Only lead developer can perform action
- `ERR_CHECKPOINTS_INCOMPLETE (304)`: All checkpoints must be completed
- `ERR_INVALID_BUDGET (305)`: Budget must be greater than 0
- `ERR_GAME_ABANDONED (310)`: Development timeline expired

## Best Practices
- Set realistic checkpoints based on your development roadmap
- Communicate progress to backers regularly
- Complete checkpoints on time to maintain backer trust
- Set appropriate timelines for your game's scope

## Security Features
- Only lead developer can achieve checkpoints and claim funds
- Backers can only refund their own pledges
- Timeline enforcement prevents abandoned projects
- All transactions validated before execution