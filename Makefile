# neo — install helpers
#
# Skills live in skills/own (written here) and skills/external (vendored from
# elsewhere). Both sets are installed together by symlinking each skill
# directory into the user-level skills directories of the coding agents
# (~/.claude/skills for Claude Code, ~/.agents/skills for Codex and Cursor).
# Only the agents present on the machine are served; NEO_AGENTS="claude codex"
# names them instead (see scripts/agents.sh).
# Symlinks keep the install in sync with this repo: `git pull` updates every
# linked skill in place.

EXTERNALS := uv run --quiet --project $(CURDIR) python $(CURDIR)/scripts/externals.py

REPO       ?= gmocquet/neo
REPO_SETTINGS := uv run --project $(CURDIR)/.github/repo-settings $(CURDIR)/.github/repo-settings/scripts/repo_settings.py
REPO_SETTINGS_SECRET := REPO_SETTINGS_TOKEN
REPO_OWNER := $(firstword $(subst /, ,$(REPO)))
REPO_NAME  := $(notdir $(REPO))
# Pre-fills the fine-grained PAT form (name, description, no expiration, resource
# owner, Administration: Read and write). Repository selection has no URL
# parameter, so the user still picks the repo manually. The description reads:
# "CI token for the neo repository, the central versioned home for AI coding-agent
#  assets such as skills and hooks. Used by the repo-settings GitHub Actions
#  workflow to apply the repository configuration (settings, rulesets, and access)
#  as code. Scope: Administration read and write on neo only."
REPO_SETTINGS_TOKEN_DESC := CI%20token%20for%20the%20neo%20repository%2C%20the%20central%20versioned%20home%20for%20AI%20coding-agent%20assets%20such%20as%20skills%20and%20hooks.%20Used%20by%20the%20repo-settings%20GitHub%20Actions%20workflow%20to%20apply%20the%20repository%20configuration%20%28settings%2C%20rulesets%2C%20and%20access%29%20as%20code.%20Scope%3A%20Administration%20read%20and%20write%20on%20neo%20only.
REPO_SETTINGS_TOKEN_NAME := ci-gh-pat-token-$(REPO_NAME)
REPO_SETTINGS_TOKEN_URL := https://github.com/settings/personal-access-tokens/new?name=$(REPO_SETTINGS_TOKEN_NAME)&description=$(REPO_SETTINGS_TOKEN_DESC)&target_name=$(REPO_OWNER)&expires_in=none&administration=write

SKILLS_CLI := npx --yes skills@1.11.0
UPDATE_TOKEN_SECRET := NEO_UPDATE_TOKEN
UPDATE_TOKEN_URL := https://github.com/settings/personal-access-tokens/new?name=ci-gh-pat-update-$(REPO_NAME)&description=Lets%20the%20external-update%20workflow%20of%20$(REPO_NAME)%20open%20and%20merge%20its%20weekly%20update%20pull%20request.&target_name=$(REPO_OWNER)&expires_in=none&contents=write&pull_requests=write

.DEFAULT_GOAL := help
.PHONY: help init test sync-add sync-remove version update neo-link neo-unlink skills-link skills-unlink hooks-add hooks-remove plugins-add plugins-remove plugins-update externals externals-check externals-update externals-token-set externals-token-delete specs-validate versions pre-commit-install repo-settings-export repo-settings-validate repo-settings-diff repo-settings-apply repo-settings-token-set repo-settings-token-status repo-settings-token-delete

help: ## Show available targets
	@grep -E '^[a-zA-Z_-]+:.*## ' $(MAKEFILE_LIST) | awk 'BEGIN {FS = ":.*## "}; {printf "  %-24s %s\n", $$1, $$2}'

init: ## Set up the local dev environment (uv sync + git hooks) — run once after cloning
	@command -v uv >/dev/null 2>&1 || { echo "uv not found — install it first (e.g. brew install uv)"; exit 1; }
	@uv sync
	@$(MAKE) --no-print-directory pre-commit-install

test: ## Run every test suite (they only touch throwaway directories)
	@set -e; for suite in $$(find .github/repo-settings bin hooks skills/*.sh plugins/*.sh scripts -name '*tests.sh' | sort); do \
		echo "== $$suite"; \
		bash "$$suite"; \
	done

sync-add: skills-link hooks-add plugins-add neo-link ## Install every AI asset at the user level (skills + hooks + plugins) for the agents present, and the neo command; repo-settings excluded
	@echo "sync-add: skills linked, hooks registered, plugins installed, for the agents present."

sync-remove: skills-unlink hooks-remove plugins-remove neo-unlink ## Remove everything installed by sync-add
	@echo "sync-remove: skills unlinked, hooks unregistered, plugins uninstalled."

version: ## Show the release this checkout is on, and how many commits it holds after it
	@"$(CURDIR)/scripts/version.sh"

update: ## Install the latest release, or VERSION=vX.Y.Z to stay on one, VERSION=latest to follow again; then reinstall everything
	@"$(CURDIR)/scripts/update.sh" "$(VERSION)"

neo-link: ## Symlink the `neo` command into ~/bin (skipped when that directory does not exist)
	@"$(CURDIR)/bin/neo-link.sh" link

neo-unlink: ## Remove the `neo` command installed by `make neo-link`
	@"$(CURDIR)/bin/neo-link.sh" unlink

skills-link: ## Symlink every skill (own + external) into ~/.claude/skills and ~/.agents/skills, for the agents present
	@"$(CURDIR)/skills/skills-link.sh" link

skills-unlink: ## Remove the skill symlinks installed by `make skills-link`
	@"$(CURDIR)/skills/skills-link.sh" unlink

hooks-add: ## Register this repo's hooks for the agents present among Claude Code, Codex and Cursor (jq merge, existing config preserved)
	@"$(CURDIR)/hooks/hooks-config.sh" add

hooks-remove: ## Unregister this repo's hooks from the three agents (other hooks and keys preserved)
	@"$(CURDIR)/hooks/hooks-config.sh" remove

plugins-add: ## Install this repo's plugins for the agents present (Claude Code, Codex, Cursor)
	@"$(CURDIR)/plugins/plugins-config.sh" add

plugins-remove: ## Uninstall the plugins installed by `make plugins-add`
	@"$(CURDIR)/plugins/plugins-config.sh" remove

plugins-update: ## Vendor the latest stable release of every plugin, then regenerate the derived files
	@$(EXTERNALS) update-plugins

externals: ## Regenerate EXTERNALS.md and the plugin marketplaces from the lock files
	@$(EXTERNALS) generate

externals-update: ## Update every external skill and plugin to its latest upstream version, then regenerate the derived files
	@cd "$(CURDIR)/skills/external" && $(SKILLS_CLI) update -p -y
	@$(EXTERNALS) update-plugins

externals-token-set: ## Open the pre-filled PAT page, then store the token as NEO_UPDATE_TOKEN (lets the weekly update merge itself)
	@echo "This token lets the external-update workflow open its pull request as you and merge it"
	@echo "once the checks pass. Scope: Contents and Pull requests read/write on $(REPO) only."
	@echo "On the page, set Repository access -> Only select repositories -> $(REPO), then Generate token."
	@if command -v open >/dev/null 2>&1; then open "$(UPDATE_TOKEN_URL)"; \
		elif command -v xdg-open >/dev/null 2>&1; then xdg-open "$(UPDATE_TOKEN_URL)"; \
		else echo "Open this URL: $(UPDATE_TOKEN_URL)"; fi
	@printf "Press Enter once the token is generated and copied... "; read -r _
	@echo "Paste the token when prompted (input is masked):"
	@gh secret set $(UPDATE_TOKEN_SECRET) --repo $(REPO)

externals-token-delete: ## Delete the NEO_UPDATE_TOKEN secret (the weekly update goes back to waiting for a manual merge)
	@gh secret delete $(UPDATE_TOKEN_SECRET) --repo $(REPO)
	@echo "Secret deleted. Revoke the token itself at https://github.com/settings/personal-access-tokens"

externals-check: ## Fail when a generated file or a vendored copy is out of date
	@$(EXTERNALS) check

specs-validate: ## Validate every OpenSpec spec and change in strict mode, with the pinned OpenSpec CLI (bin/openspec)
	@"$(CURDIR)/bin/openspec" validate --all --strict

versions: ## Compare the external assets of this repo with what each agent has installed
	@$(EXTERNALS) versions

pre-commit-install: ## Install the pre-commit, commit-msg, and pre-push git hooks using the project's pinned pre-commit
	@command -v uv >/dev/null 2>&1 || { echo "uv not found — install it first (e.g. brew install uv)"; exit 1; }
	@uv run pre-commit install --hook-type pre-commit --hook-type commit-msg --hook-type pre-push

repo-settings-export: ## Export the live repo config into .github/repo-settings/repo-settings.json (manual)
	@$(REPO_SETTINGS) export --repo $(REPO)

repo-settings-validate: ## Validate repo-settings.json against the JSON Schema
	@$(REPO_SETTINGS) validate

repo-settings-diff: ## Show drift between repo-settings.json and the live repo config (check before pushing)
	@$(REPO_SETTINGS) diff --repo $(REPO)

repo-settings-apply: ## Apply repo-settings.json to the repo config via the API
	@$(REPO_SETTINGS) apply --repo $(REPO)

repo-settings-token-set: ## Open the pre-filled PAT creation page, wait for the token, then store it as the REPO_SETTINGS_TOKEN secret
	@echo "About this token: it lets the CI apply $(REPO_NAME)'s GitHub configuration"
	@echo "(settings, rulesets, access) as code. $(REPO_NAME) = central versioned home for"
	@echo "AI coding-agent assets (skills, hooks). Scope: Administration read/write on $(REPO_NAME)."
	@echo ""
	@echo "Opening the pre-filled PAT page (name, description, no expiration, and"
	@echo "Administration: Read and write are already set). You only need to:"
	@echo "  - set Repository access -> Only select repositories -> $(REPO)"
	@echo "    (GitHub has no URL parameter to pre-select the repository)"
	@echo "  - click Generate token, then copy it."
	@echo ""
	@if command -v open >/dev/null 2>&1; then open "$(REPO_SETTINGS_TOKEN_URL)"; \
		elif command -v xdg-open >/dev/null 2>&1; then xdg-open "$(REPO_SETTINGS_TOKEN_URL)"; \
		else echo "Open this URL: $(REPO_SETTINGS_TOKEN_URL)"; fi
	@printf "Press Enter once the token is generated and copied... "; read -r _
	@echo "Paste the token when prompted (input is masked):"
	@gh secret set $(REPO_SETTINGS_SECRET) --repo $(REPO)
	@echo ""
	@echo "Secret stored on $(REPO). Next steps:"
	@echo "  1. Check it:          make repo-settings-token-status"
	@echo "  2. Preview the drift:  make repo-settings-diff"
	@echo "  3. Re-run the red 'repo-settings' CI check on your PR (or push again) — it passes now."
	@echo "  4. Merge the PR; on the main branch the CI applies repo-settings.json to the repo."

repo-settings-token-status: ## Report whether the REPO_SETTINGS_TOKEN Actions secret exists
	@gh secret list --repo $(REPO) | grep -q '^$(REPO_SETTINGS_SECRET)[[:space:]]' \
		&& echo "$(REPO_SETTINGS_SECRET): set on $(REPO)" \
		|| echo "$(REPO_SETTINGS_SECRET): not set on $(REPO)"

repo-settings-token-delete: ## Delete the REPO_SETTINGS_TOKEN Actions secret and open the tokens page to revoke the PAT
	@if gh secret delete $(REPO_SETTINGS_SECRET) --repo $(REPO) 2>/dev/null; then \
		echo "==> deleted the $(REPO_SETTINGS_SECRET) Actions secret from $(REPO)"; \
	else \
		echo "==> $(REPO_SETTINGS_SECRET) Actions secret not found on $(REPO) (already removed?)"; \
	fi
	@echo ""
	@echo "GitHub has no API to delete a personal access token — revoke it in the browser:"
	@echo "  find the fine-grained token named '$(REPO_SETTINGS_TOKEN_NAME)' (or whichever you created), open it, and Delete."
	@echo "  https://github.com/settings/personal-access-tokens"
	@if command -v open >/dev/null 2>&1; then open "https://github.com/settings/personal-access-tokens"; \
		elif command -v xdg-open >/dev/null 2>&1; then xdg-open "https://github.com/settings/personal-access-tokens"; \
		else echo "Open this URL: https://github.com/settings/personal-access-tokens"; fi
