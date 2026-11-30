.PHONY: help check up down logs ps reset

help: ## List the available targets
	@grep -E '^[a-zA-Z0-9_-]+:.*## ' $(MAKEFILE_LIST) | awk 'BEGIN { FS = ":.*## " } { printf "  %-10s %s\n", $$1, $$2 }'

check: ## Check that this machine is ready for the course
	@bash scripts/check.sh

up: ## Build the image and start the app and its database
	docker compose up -d --build

down: ## Stop everything, data is kept
	docker compose down

logs: ## Follow the logs
	docker compose logs -f

ps: ## Show the containers and their health
	docker compose ps

reset: ## Delete local data (the dump is reloaded at the next make up)
	docker compose down -v
