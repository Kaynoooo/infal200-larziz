.PHONY: help check build up down logs ps health reset

# Port local de l'application, le même que APP_PORT dans compose.yaml.
APP_PORT ?= 8000

help: ## List the available targets
	@grep -E '^[a-zA-Z0-9_-]+:.*## ' $(MAKEFILE_LIST) | awk 'BEGIN { FS = ":.*## " } { printf "  %-10s %s\n", $$1, $$2 }'

check: ## Check that this machine is ready for the course
	@bash scripts/check.sh

build: ## Build the application image once
	docker compose build app

# app et photos-init partagent la même image : on la construit une seule fois avant
# de démarrer, sinon les deux builds en parallèle se marchent dessus ("already exists").
up: build ## Build the image and start the app and its database
	docker compose up -d

down: ## Stop everything, data is kept
	docker compose down

logs: ## Follow the logs
	docker compose logs -f

ps: ## Show the containers and their health
	docker compose ps

health: ## Check that the app answers on /health/live
	@curl -fsS --max-time 5 http://localhost:$(APP_PORT)/health/live && echo \
		|| { echo "The app does not answer on port $(APP_PORT): run make up, then make logs"; exit 1; }

reset: ## Delete local data (the dump is reloaded at the next make up)
	docker compose down -v
