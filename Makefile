# Elixir Petri Dish Game Makefile
# All operations are performed using Docker containers

# Variables
ELIXIR_IMAGE = elixir:1.14
PHOENIX_VERSION = 1.7.7
PROJECT_NAME = petri_dish
DOCKER_RUN = docker run --rm -v $(PWD):/app -w /app

.PHONY: help setup init start stop clean up down logs ps test

help:
	@echo "Elixir Petri Dish Game - Makefile Commands"
	@echo "----------------------------------------"
	@echo "setup     - Create a new Phoenix project with LiveView"
	@echo "init      - Initialize the project (install dependencies)"
	@echo "start     - Start the Phoenix server using Docker Compose"
	@echo "stop      - Stop the Phoenix server using Docker Compose"
	@echo "up        - Start all services using Docker Compose"
	@echo "down      - Stop and remove all services using Docker Compose"
	@echo "logs      - View logs from all services"
	@echo "ps        - List running services"
	@echo "test      - Run tests"
	@echo "clean     - Remove generated files"

setup:
	@echo "Creating new Phoenix project with LiveView..."
	@$(DOCKER_RUN) $(ELIXIR_IMAGE) bash -c "mix local.hex --force && mix archive.install hex phx_new $(PHOENIX_VERSION) --force && mix phx.new $(PROJECT_NAME) --live"
	@echo "Project created successfully!"

init:
	@echo "Installing dependencies..."
	@$(DOCKER_RUN) -w /app/$(PROJECT_NAME) $(ELIXIR_IMAGE) bash -c "mix local.hex --force && mix local.rebar --force && mix deps.get"
	@$(DOCKER_RUN) -w /app/$(PROJECT_NAME) $(ELIXIR_IMAGE) bash -c "cd assets && npm install"
	@echo "Dependencies installed successfully!"

start:
	@echo "Starting Phoenix server..."
	@docker-compose up app

stop:
	@echo "Stopping Phoenix server..."
	@docker-compose stop app

up:
	@echo "Starting all services..."
	@docker-compose up -d

down:
	@echo "Stopping and removing all services..."
	@docker-compose down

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

demo:
	@echo "Starting Phoenix server and opening in browser..."
	@docker-compose up -d app
	@sleep 5
	@open http://localhost:4000

clean:
	@echo "Cleaning up..."
	@docker-compose down -v
	@rm -rf $(PROJECT_NAME)
	@echo "Cleanup complete!"
