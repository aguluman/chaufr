.PHONY: run fmt build clean docs docs-build copy-odoc migrate-init migrate-status migrate-up migrate-down migrate-reset migrate-version gen-all-migrations gen-migration-single new-sql

SHELL := /bin/bash

# Site directory for documentation
SITE_DIR := _site

run: copy-odoc
	dune exec chaufr

fmt:
	dune fmt

build:
	dune build

clean:
	dune clean

docs:
	dune build @doc
	cd _build/default/_doc/_html && python3 -m http.server 9191

docs-build:
	dune build @doc
	@echo "Documentation built successfully in _build/default/_doc/_html"

copy-odoc: docs-build
	@echo "Copying documentation to $(SITE_DIR)/docs/"
	@rm -rf $(SITE_DIR)/docs
	@mkdir -p $(SITE_DIR)/docs
	@cp -r --preserve=all _build/default/_doc/_html/* $(SITE_DIR)/docs/
	@chmod -R u+rwX,go+rX $(SITE_DIR)/docs/
	@echo "Documentation copied to $(SITE_DIR)/docs/"

migrate-init:
	dune exec -- ./bin/migrate.exe init

migrate-status:
	dune exec -- ./bin/migrate.exe status

migrate-up:
	dune exec -- ./bin/migrate.exe up

migrate-down:
	dune exec -- ./bin/migrate.exe down

migrate-reset:
	dune exec -- ./bin/migrate.exe reset

migrate-version:
	dune exec -- ./bin/migrate.exe version

# Generate all migrations found in sql/*_up.sql and write OCaml modules to
# lib/server/database/generated/*.ml. For each sql/XXX_up.sql this will call:
#   ./scripts/gen_migration.sh XXX XXX sql/XXX_up.sql lib/server/database/generated/XXX.ml sql/XXX_down.sql
gen-all-migrations:
	@for up in sql/*_up.sql; do \
		[ -f "$$up" ] || continue; \
		base=$$(basename "$$up" .sql); \
		id=$${base%_up}; \
		up_path="$$up"; \
		down_path="sql/$${id}_down.sql"; \
		out_path="lib/server/database/generated/$${id}.ml"; \
		mkdir -p "$$(dirname "$$out_path")"; \
		echo "Generating $$out_path from $$up_path"; \
		bash ./scripts/gen_migration.sh "$$id" "$$id" "$$up_path" "$$out_path" "$$down_path"; \
	done

# Compatibility: generate a single migration (same interface as the commented example)
# Usage:
#   make gen-migration-single id=002_passwords name="Add passwords table" \
#     up=sql/002_passwords_up.sql out=lib/server/database/generated/002_passwords.ml \
#     down=sql/002_passwords_down.sql
gen-migration-single:
	@mkdir -p "$(dir $(out))"
	@bash ./scripts/gen_migration.sh "$(id)" "$(name)" "$(up)" "$(out)" "$(down)"

# A make file to generate the next sql file in #sql folder following the 
# existing 00* numbering convention. So I can say make new-sql and it 
# asks me for the name of the file, and it creates the up and down files.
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