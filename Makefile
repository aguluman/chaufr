.PHONY: run fmt build clean docs docs-build trigger-docs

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

trigger-docs:
	@gh workflow run deploy.yml --ref main
