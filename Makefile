SHELL := /bin/bash
# Default target
.DEFAULT_GOAL := help

# Site directory for documentation
SITE_DIR := _site

.PHONY: fmt
fmt: .fmt_done
.fmt_done: $(shell find . -name "*.ml" -o -name "*.css" -o -name "*.js" -o -name "*.html" | head -20)  
	@npx prettier --write --log-level=warn "static/css/**/*.css" || true
	@npx prettier --write --log-level=warn "static/js/**/*.js" || true
	@npx prettier --write --log-level=warn "$(SITE_DIR)/**/*.html" || true
	@dune fmt
	@touch .fmt_done

.PHONY: build
build:
	@dune build

.PHONY: run
run: copy-odoc fmt
	@dune exec chaufr --watch

.PHONY: clean
clean:
	@dune clean

.PHONY: test
test: 
	@dune test

.PHONY: docs-build copy-odoc
docs-build:
	@dune build @doc

copy-odoc: docs-build .odoc_done
.odoc_done: $(shell find lib -name "*.ml")
	@echo "Copying documentation to $(SITE_DIR)/"
	@rm -rf $(SITE_DIR)/
	@mkdir -p $(SITE_DIR)/
	@cp -r --preserve=all _build/default/_doc/_html/* $(SITE_DIR)/
	@chmod -R u+rwX,go+rX $(SITE_DIR)/
	@echo "Documentation copied to $(SITE_DIR)/"
	@touch .odoc_done

.PHONY: migrate-init
migrate-init:
	@dune exec -- ./bin/migrate.exe init

.PHONY: migrate-status
migrate-status:
	dune exec -- ./bin/migrate.exe status

.PHONY: migrate-up
migrate-up:
	@dune exec -- ./bin/migrate.exe up

.PHONY: migrate-down
migrate-down:
	@dune exec -- ./bin/migrate.exe down

.PHONY: migrate-reset
migrate-reset:
	@dune exec -- ./bin/migrate.exe reset

.PHONY: migrate-version
migrate-version:
	@dune exec -- ./bin/migrate.exe version

.PHONY: gen-all-migrations
gen-all-migrations:
	@for up in sql/*_up.sql; do \
		[ -f "$$up" ] || continue; \
		base=$$(basename "$$up" .sql); \
		full_id=$${base%_up}; \
		num=$$(echo "$$full_id" | sed -E 's/^0*([0-9]+)_.*/\1/'); \
		name=$$(echo "$$full_id" | sed -E 's/^[0-9]+_//'); \
		id="$${num}_$${name}"; \
		up_path="$$up"; \
		down_path="sql/$${full_id}_down.sql"; \
		out_path="lib/server/util/generated/generated_$${id}.ml"; \
		mkdir -p "$$(dirname "$$out_path")"; \
		echo "Generating $$out_path from $$up_path"; \
		bash ./scripts/gen_migration.sh "$$id" "$$name" "$$up_path" "$$out_path" "$$down_path"; \
	done
	@bash ./scripts/update_generated_list.sh

.PHONY: new-sql
new-sql:
	@num=$$(ls sql | grep -E '^[0-9]{3}_.*_up\.sql$$' | sed -E 's/^([0-9]{3})_.*_up\.sql$$/\1/' | sort -n | tail -n 1); \
	if [ -z "$$num" ]; then \
		num=0; \
	else \
		num=$$((10#$$num + 1)); \
	fi; \
	printf -v num_padded "%03d" "$$num"; \
	echo "Creating new migration files with prefix $$num_padded"; \
	read -p "Enter a short name for the migration (use underscores instead of spaces): " name; \
	up_file="sql/$${num_padded}_$${name}_up.sql"; \
	down_file="sql/$${num_padded}_$${name}_down.sql"; \
	touch "$$up_file" "$$down_file"; \
	echo "-- Write your UP migration SQL here" > "$$up_file"; \
	echo "-- Write your DOWN migration SQL here" > "$$down_file"; \
	echo "Created $$up_file and $$down_file"

.PHONY: telemetry-ports
telemetry-ports:
	@echo "Telemetry Service Ports:"
	@echo "  Grafana:    http://localhost:3000 (admin/admin)"
	@echo "  Jaeger:     http://localhost:16686"
	@echo "  Prometheus: http://localhost:9090"

.PHONY: telemetry-test
telemetry-test:
	@echo "Generating test requests for telemetry data..."
	@for i in {1..65}; do \
		curl -s http://localhost:8080/health > /dev/null; \
		curl -s http://localhost:8080/health/detailed > /dev/null; \
		curl -s http://localhost:8080/status > /dev/null; \
		curl -s http://localhost:8080/diagnostic > /dev/null; \
	done && echo "Generated 260 requests (65 iterations × 4 endpoints)"

.PHONY: help
help:
	@echo "Chaufr - Makefile Commands"
	@echo ""
	@echo "Development:"
	@echo "  make build              - Build the project"
	@echo "  make run                - Run the application with watch mode"
	@echo "  make test               - Run tests"
	@echo "  make clean              - Clean build artifacts"
	@echo "  make fmt                - Format code (OCaml, CSS, JS, HTML)"
	@echo ""
	@echo "Documentation:"
	@echo "  make docs-build         - Build OCaml documentation"
	@echo "  make copy-odoc          - Copy docs to _site/ directory"
	@echo ""
	@echo "Database Migrations:"
	@echo "  make migrate-init       - Initialize migrations"
	@echo "  make migrate-status     - Check migration status"
	@echo "  make migrate-up         - Run migrations (up)"
	@echo "  make migrate-down       - Rollback migrations (down)"
	@echo "  make migrate-reset      - Reset all migrations"
	@echo "  make migrate-version    - Show current migration version"
	@echo "  make new-sql            - Create new migration files"
	@echo "  make gen-all-migrations - Generate OCaml from SQL migrations"
	@echo ""

