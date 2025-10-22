# Metrics Dashboard Feature

## Overview

The Metrics Dashboard feature provides real-time analytics and visualization for the Petri Dish game. Using Prometheus for metrics collection and Grafana for visualization, this feature offers insights into game performance, player behavior, and system health.

## Implementation Goals

- Display a side panel with Grafana logs and graphs in real time
- Show number of blobs and food
- Track blob size distribution
- Monitor blob age (longevity)
- Count number of blobs/food eaten
- Per-blob metrics for food eaten, blobs eaten, and age
- Grafana dashboard with multiple panels
- Prometheus integration for metrics collection

## Technical Design

### Metrics Collection

The system uses Prometheus to collect metrics from the game:

- Arena metrics (blob count, food count)
- Blob metrics (size, age, food eaten, blobs eaten)
- System metrics (memory usage, process count)
- Performance metrics (tick duration, collision calculations)

### Telemetry Integration

Elixir's Telemetry library is used to emit metrics from key points in the application:

- Game loop iterations
- Collision detection
- Blob creation and destruction
- Player actions

### Grafana Dashboard

The Grafana dashboard includes multiple panels:

- Blob population over time
- Food availability
- Blob size distribution histogram
- Blob age distribution
- Consumption metrics (food/blobs eaten)
- System performance indicators

## Implementation Details

### Metrics Endpoint

A dedicated metrics endpoint exposes Prometheus-formatted metrics:

- Located at `/metrics`
- Implemented in `petri_dish/lib/petri_dish_web/controllers/metrics_controller.ex`
- Secured with basic authentication in production

### Prometheus Configuration

Prometheus is configured to scrape metrics from the application:

- Scrape interval: 5 seconds
- Retention period: 24 hours
- Target: `app:4000/metrics`

### Grafana Setup

Grafana is provisioned with:

- Prometheus data source
- Pre-configured dashboards
- Default admin credentials
- Automatic refresh (5 seconds)

## Files Modified

- `petri_dish/lib/petri_dish/telemetry.ex` - Telemetry event definitions and handlers
- `petri_dish/lib/petri_dish/game/arena.ex` - Metric emission points
- `petri_dish/lib/petri_dish_web/controllers/metrics_controller.ex` - Metrics endpoint
- `petri_dish/lib/petri_dish_web/router.ex` - Route for metrics endpoint
- `prometheus.yml` - Prometheus configuration
- `grafana/provisioning/` - Grafana provisioning files
- `grafana/dashboards/petri_dish_dashboard.json` - Dashboard definition

## Testing Strategy

- Unit tests for telemetry module
- Unit tests for metrics controller
- Integration tests for Prometheus data collection
- Functional tests for Grafana dashboard

## Usage

The metrics dashboard can be accessed at:

- Grafana UI: http://localhost:3000 (login: admin/admin)
- Prometheus UI: http://localhost:9090

The dashboard automatically updates every 5 seconds to show the current state of the game.

## Future Enhancements

- Player-specific dashboards
- Historical data analysis
- Anomaly detection
- Performance optimization insights
- Heatmaps of arena activity
- Predictive analytics for gameplay trends
