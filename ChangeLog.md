# Petri Dish Game ChangeLog

## 2025-10-18

- Removed `make setup` (redundant with `make init`)
- Updated .gitignore to exclude compiled assets in priv/static
- Implemented `make test` and `make demo`
- Removed compiled assets from git tracking
- Implemented Camera & Movement feature (first item from roadmap)
  - Added Camera module for viewport management and coordinate transformations
  - Implemented direction vector calculation from player to mouse position
  - Added speed limitation based on blob size
  - Improved movement smoothing to reduce jittery movement
  - Added comprehensive tests for the Camera module
  - Created documentation for the Camera & Movement feature
- Updated Roadmap with more detailed information about next steps
