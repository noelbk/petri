# Petri Dish Game ChangeLog

## 2025-10-19 (Latest)

- Implemented Turn Mechanics feature
  - Added configurable update_interval to Arena GenServer
  - Created update_tick function for manual update triggering
  - Modified schedule_tick to schedule_update
  - Ensured direction updates are immediate while movement only happens during ticks
  - Updated tests to verify the new behavior
  - Fixed edge cases in collision detection timing
  - Added comprehensive tests for turn-based mechanics
  - Improved test robustness for blob-food interactions

## 2025-10-18

- Renamed Makefile commands for better clarity:
  - Renamed `make init` to `make build`
  - Renamed `make run` to `make start` (runs in background with -d flag)
  - Updated `make demo` to depend on `make start`
  - Removed redundant `make up` and `make down` targets (functionality covered by `make start` and `make stop`)
  - Updated documentation in README.md, 00-Development.md, and 04-Usage.md to reflect these changes
- Enhanced `make clean` to specifically remove all built files:
  - Now removes _build, deps, .elixir_ls directories
  - Cleans priv/static directory for compiled assets
  - Removes assets/node_modules

## 2025-10-18

- Removed `make setup` (redundant with `make init`)
- Updated .gitignore to exclude compiled assets in priv/static
- Implemented `make test` and `make demo`
- Removed compiled assets from git tracking
- Implemented Camera & Movement feature
  - Added Camera module for viewport management and coordinate transformations
  - Implemented direction vector calculation from player to mouse position
  - Added speed limitation based on blob size
  - Improved movement smoothing to reduce jittery movement
  - Added comprehensive tests for the Camera module
  - Created documentation for the Camera & Movement feature
