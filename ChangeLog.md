# Petri Dish Game ChangeLog

## 2025-10-22 (Latest)

- Enhanced project documentation and development guidelines
  - Added Docker First Approach guidelines to the roadmap
  - Added Task Completion Process with checklist format to the roadmap
  - Created simplified documentation structure with features/ directory
  - Added concise feature documentation for:
    - Distributed Actor Architecture
    - Scaling Capabilities
    - Zero Downtime Upgrades
    - Metrics Dashboard
    - Camera and Movement
  - Moved camera_and_movement.md to features directory
  - Simplified documentation structure by removing unnecessary README files
  - Verified all tests pass with the new documentation structure

## 2025-10-19

- Fixed and enhanced Log Analytics Dashboard feature
  - Fixed game freezing issue by removing redundant Arena startup code
  - Fixed Prometheus data collection for blob and food count metrics
  - Added per-blob metrics for food eaten, blobs eaten, age, and size
  - Updated Grafana dashboard with new panels for per-blob metrics
  - Reduced console noise by only logging metrics when values change
  - Fixed arithmetic error in format_time function
  - Enhanced metrics controller to properly access analytics data
  - Improved telemetry handlers to cache previous values
  - Updated roadmap with detailed next steps and testing requirements

- Implemented Log Analytics Dashboard feature
  - Enhanced blob data structure to track age (in turns), food eaten, and blobs eaten
  - Added telemetry for metrics collection and reporting
  - Set up Grafana and Prometheus in Docker for advanced analytics
  - Created UI components for the side panel to display real-time analytics
  - Added charts for blob size and age distribution
  - Implemented color-coded visualizations for analytics data
  - Added link to full Grafana dashboard for detailed metrics
  - Improved player stats display with age and consumption metrics
  - Updated Makefile to start and manage all services (Phoenix, Prometheus, Grafana)
  - Enhanced demo command to open both game and Grafana dashboard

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
