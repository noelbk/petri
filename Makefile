# Elixir Petri Dish Game Makefile
# All operations are performed using Docker containers

# Variables
ELIXIR_IMAGE = elixir:1.14
PROJECT_NAME = petri_dish
DOCKER_RUN = docker run --rm -v $(PWD):/app -w /app

.PHONY: help build start stop clean logs ps test test_all test_integration demo

help:
	@echo "Elixir Petri Dish Game - Makefile Commands"
	@echo "----------------------------------------"
	@echo "build     - Initialize the project (install dependencies)"
	@echo "start     - Start all services (Phoenix, Prometheus, Grafana) using Docker Compose"
	@echo "stop      - Stop all services using Docker Compose"
	@echo "logs      - View logs from all services"
	@echo "ps        - List running services"
	@echo "test      - Run unit tests for game logic"
	@echo "test_all  - Run all tests including LiveView and integration tests"
	@echo "test_integration - Run only integration tests for Grafana and Prometheus"
	@echo "demo      - Start all services and open game and Grafana dashboard in browser"
	@echo "clean     - Remove all built files, including assets and files in priv"

build:
	@echo "Installing dependencies..."
	@$(DOCKER_RUN) -w /app/$(PROJECT_NAME) $(ELIXIR_IMAGE) bash -c "mix local.hex --force && mix local.rebar --force && mix deps.get"
	@$(DOCKER_RUN) -w /app/$(PROJECT_NAME) $(ELIXIR_IMAGE) bash -c "cd assets && npm install"
	@echo "Dependencies installed successfully!"

start:
	@echo "Starting all services..."
	@docker-compose up -d
	@echo "Services started in background."
	@echo "- Phoenix server: http://localhost:4000"
	@echo "- Grafana dashboard: http://localhost:3000 (login: admin/admin)"
	@echo "- Prometheus: http://localhost:9090"

stop:
	@echo "Stopping all services..."
	@docker-compose stop

logs:
	@docker-compose logs -f

ps:
	@docker-compose ps

test:
	@echo "Running tests..."
	@$(DOCKER_RUN) -w /app/$(PROJECT_NAME) $(ELIXIR_IMAGE) bash -c "mix local.hex --force && mix local.rebar --force && mix deps.get && mix test test/petri_dish/game"

test_all:
	@echo "Starting isolated test environment..."
	@docker-compose -f docker-compose.test.yml -p petri_test up -d
	@echo "Waiting for test services to be ready..."
	@sleep 10
	@echo "Running all tests (including LiveView and integration tests)..."
	@docker run --rm --network=petri_test_petri_test_net -v $(PWD):/app -w /app/$(PROJECT_NAME) $(ELIXIR_IMAGE) bash -c "mix local.hex --force && mix local.rebar --force && mix deps.get && mix test"; \
	TEST_EXIT_CODE=$$?; \
	echo "Cleaning up test environment..."; \
	docker-compose -f docker-compose.test.yml -p petri_test down; \
	exit $$TEST_EXIT_CODE

test_integration:
	@echo "Starting isolated test environment..."
	@docker-compose -f docker-compose.test.yml -p petri_test up -d
	@echo "Waiting for test services to be ready..."
	@sleep 10
	@echo "Running integration tests for Grafana and Prometheus..."
	@docker run --rm --network=petri_test_petri_test_net -v $(PWD):/app -w /app/$(PROJECT_NAME) $(ELIXIR_IMAGE) bash -c "mix local.hex --force && mix local.rebar --force && mix deps.get && mix test --only integration"; \
	TEST_EXIT_CODE=$$?; \
	echo "Cleaning up test environment..."; \
	docker-compose -f docker-compose.test.yml -p petri_test down; \
	exit $$TEST_EXIT_CODE

demo: start
	@echo "Opening browser tabs..."
	@sleep 10
	@open http://localhost:4000
	@open http://localhost:3000

clean:
	@echo "Cleaning up..."
	@docker-compose stop
	@echo "Removing built files..."
	@$(DOCKER_RUN) -w /app/$(PROJECT_NAME) $(ELIXIR_IMAGE) bash -c "rm -rf _build deps .elixir_ls priv/static assets/node_modules"
	@echo "Cleanup complete!"
