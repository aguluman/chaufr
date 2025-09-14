.PHONY: run fmt build clean docs docs-build migrate-init migrate-status migrate-up migrate-down migrate-reset migrate-version

run:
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
