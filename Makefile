# Elixir Petri Dish Game Makefile
# All operations are performed using Docker containers

# Variables
ELIXIR_IMAGE = elixir:1.14
PROJECT_NAME = petri_dish
DOCKER_RUN = docker run --rm -v $(PWD):/app -w /app

.PHONY: help build start stop clean logs ps test test_all demo

help:
	@echo "Elixir Petri Dish Game - Makefile Commands"
	@echo "----------------------------------------"
	@echo "build     - Initialize the project (install dependencies)"
	@echo "start     - Start the Phoenix server using Docker Compose"
	@echo "stop      - Stop the Phoenix server using Docker Compose"
	@echo "logs      - View logs from all services"
	@echo "ps        - List running services"
	@echo "test      - Run tests"
	@echo "test_all  - Run all tests including LiveView tests"
	@echo "demo      - Start server and open in browser"
	@echo "clean     - Remove all built files, including assets and files in priv"

build:
	@echo "Installing dependencies..."
	@$(DOCKER_RUN) -w /app/$(PROJECT_NAME) $(ELIXIR_IMAGE) bash -c "mix local.hex --force && mix local.rebar --force && mix deps.get"
	@$(DOCKER_RUN) -w /app/$(PROJECT_NAME) $(ELIXIR_IMAGE) bash -c "cd assets && npm install"
	@echo "Dependencies installed successfully!"

start:
	@echo "Starting Phoenix server..."
	@docker-compose up -d app
	@echo "Server started in background. Access at http://localhost:4000"

stop:
	@echo "Stopping Phoenix server..."
	@docker-compose stop app

logs:
	@docker-compose logs -f

ps:
	@docker-compose ps

test:
	@echo "Running tests..."
	@$(DOCKER_RUN) -w /app/$(PROJECT_NAME) $(ELIXIR_IMAGE) bash -c "mix local.hex --force && mix local.rebar --force && mix deps.get && mix test test/petri_dish/game"

test_all:
	@echo "Running all tests (including LiveView tests that may fail due to session issues)..."
	@$(DOCKER_RUN) -w /app/$(PROJECT_NAME) $(ELIXIR_IMAGE) bash -c "mix local.hex --force && mix local.rebar --force && mix deps.get && mix test"

demo: start
	@echo "Opening browser..."
	@sleep 5
	@open http://localhost:4000

clean:
	@echo "Cleaning up..."
	@docker-compose stop app
	@echo "Removing built files..."
	@$(DOCKER_RUN) -w /app/$(PROJECT_NAME) $(ELIXIR_IMAGE) bash -c "rm -rf _build deps .elixir_ls priv/static assets/node_modules"
	@echo "Cleanup complete!"
