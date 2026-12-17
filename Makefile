# Farajaland developer commands. Run `make help` for the list.

# Recipes are POSIX sh. On Windows, make would otherwise fall back to cmd.exe
# when no sh.exe is on PATH, so point it at the sh and coreutils that ship
# with Git for Windows. `git --exec-path` is <git>/<mingw64|clangarm64|...>/
# libexec/git-core, and the tools are in <git>/usr/bin.
ifeq ($(OS),Windows_NT)
GIT_USR_BIN := $(subst /libexec/git-core,/../usr/bin,$(shell git --exec-path))
export PATH := $(GIT_USR_BIN);$(PATH)
SHELL := sh.exe
endif

# Docs checks, the same as the Docs CI workflow (.github/workflows/docs-ci.yml).
# markdownlint and Prettier run through npx (Node.js); lychee and Vale run in
# Docker. The pre-commit hook pins the same markdownlint-cli2 version.
MDLINT_VERSION := 0.23.2
# markdownlint --fix cannot pad tables, so mdlint-fix runs Prettier for them.
PRETTIER_VERSION := 3.9.9
LYCHEE_IMAGE := lycheeverse/lychee:0.24.2
VALE_IMAGE := jdkato/vale:v3.24.0
# Every tracked Markdown file. Lazy (=), so git runs only for a target that
# uses the list.
MD_FILES = $(shell git ls-files "*.md")

.DEFAULT_GOAL := help
.PHONY: help setup license license-check mdlint mdlint-fix linkcheck prose diagrams diagrams-check docs-check

help: ## List the targets
	@awk 'BEGIN { FS = ":.*## " } /^[a-z-]+:.*## / { printf "  %-15s %s\n", $$1, $$2 }' $(MAKEFILE_LIST)

setup: ## Install the git hook, which adds license headers and lints the staged Markdown
	git config core.hooksPath .githooks

# scripts/license-headers.sh decides which files need the SPDX header
# (.github/license-header.tmpl) and runs addlicense in Docker.
license: ## Add the SPDX license header to files that lack it (needs Docker)
	bash scripts/license-headers.sh add

license-check: ## List files without the license header, and fail if any, as CI does (needs Docker)
	bash scripts/license-headers.sh check

mdlint: ## Lint the Markdown files (rules: .markdownlint-cli2.jsonc)
	npx --yes markdownlint-cli2@$(MDLINT_VERSION) --no-globs $(MD_FILES)

mdlint-fix: ## Apply markdownlint's fixes and align the tables with Prettier
	npx --yes markdownlint-cli2@$(MDLINT_VERSION) --fix --no-globs $(MD_FILES) || true
	npx --yes prettier@$(PRETTIER_VERSION) --prose-wrap preserve --embedded-language-formatting off --write $(MD_FILES)
	npx --yes markdownlint-cli2@$(MDLINT_VERSION) --no-globs $(MD_FILES)

linkcheck: ## Check the links and #anchors in the Markdown files with lychee (needs Docker)
	docker run --rm -e GITHUB_TOKEN -v "$(CURDIR):/input" -w /input $(LYCHEE_IMAGE) --no-progress $(MD_FILES)

prose: ## Check spelling and term casing in the Markdown files with Vale (needs Docker)
	docker run --rm -v "$(CURDIR):/docs" -w /docs $(VALE_IMAGE) $(MD_FILES)

# scripts/diagrams.sh exports each draw.io diagram (.drawio) to the .svg next
# to it, and checks that each .svg is up to date.
diagrams: ## Export each draw.io diagram whose .svg is out of date (needs the draw.io desktop app)
	bash scripts/diagrams.sh export

diagrams-check: ## List the diagrams whose .svg is out of date, and fail if any, as CI does
	bash scripts/diagrams.sh check

docs-check: mdlint linkcheck prose diagrams-check ## Run the docs checks: mdlint, linkcheck, prose, diagrams-check
