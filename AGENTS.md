# Repository Guidelines

## Project Structure & Module Organization

This repository contains five independent Linux development-environment utilities:

- `setup_codex/` — unified installer (`setup.sh`) for nvm, Node.js 24, Codex CLI (ChatGPT login), local `config.toml`, and Deoxys plugins. Default config dir is `${CODEX_HOME:-<repo-parent>/.codex}` (persisted in `~/.bashrc` via `# setup_codex`).
- `setup_codex_sub2api/` — unified installer (`setup.sh`) for Codex CLI with preconfigured **Sub2API** credentials (`auth.json` + `config.toml`) and Deoxys plugins.
- `setup_cc_sub2api/` — unified installer (`setup.sh`) for Claude Code with preconfigured **Sub2API** credentials (`settings.json`) and a local Deoxys marketplace.
- `setup_agy/` — unified installer (`setup.sh`) for the native Antigravity CLI (`agy`), Antigravity Desktop SSH remote server (`setup-ssh-server.sh`), and Deoxys plugins (`setup-plugins.sh`), without preconfigured credentials.
- `setup_proxy/` — Mihomo lifecycle manager (`mihomo.py`), shell proxy helpers (`proxy.sh`), connectivity diagnostics (`test_connection.sh`), and archive installer (`install_mihomo.sh`).

All four `setup.sh` scripts auto-install system dependencies via `apt-get` when run as root on Debian/Ubuntu, and verify dependencies without `apt-get` otherwise.

## Validation Commands

There is no build system or automated test suite. Run these focused checks from the repository root:

```bash
bash -n setup_codex/setup.sh setup_codex_sub2api/setup.sh setup_cc_sub2api/setup.sh
for script in setup_agy/*.sh; do bash -n "$script" || exit; done
python3 -c 'import json; json.load(open("setup_cc_sub2api/settings.example.json"))'
python3 -c 'import tomllib; tomllib.load(open("setup_codex/config.toml", "rb"))'
python3 -c 'import tomllib; tomllib.load(open("setup_codex_sub2api/config.toml", "rb"))'
bash -n setup_proxy/proxy.sh setup_proxy/test_connection.sh setup_proxy/install_mihomo.sh
python3 setup_proxy/mihomo.py check
```

Do not run CLI installers, edit the user's `~/.bashrc`, or restart proxy services merely to validate documentation or minor script changes. Network-dependent checks (`mihomo.py test`, `test_connection.sh`) may fail due to the environment; distinguish network failures from syntax or logic errors.

## Coding Style & Conventions

- Use 4-space indentation in Python and Bash, quote shell expansions, and use arrays for multi-argument shell commands.
- Use `snake_case` in Python and lower-case names for shell functions (`proxyon`, `proxyoff`). Inside Bash CLI wrappers, invoke `command <cli>` to avoid recursion.
- Preserve `set -eo pipefail`, temporary-directory cleanup traps, numbered Chinese section comments, and explicit error handling.
- Resolve paths relative to each script's own directory so utilities remain movable.
- In `setup_codex/config.toml`, keep global TOML keys above named tables and preserve `name@deoxys` plugin identifiers.
- In `setup_proxy/proxy.sh`, sourcing must have no network side effects; switching must clear all proxy variable variants and keep bypass rules idempotent. Update Bash startup blocks in `mihomo.py` rather than editing `~/.bashrc` directly.

## Security & Configuration

- Treat `${CODEX_HOME}/auth.json`, `setup_codex_sub2api/auth.json`, `setup_cc_sub2api/settings.json`, `setup_proxy/vless.txt`, and `setup_proxy/.proxy/` runtime files as local secrets — never commit or expose them.
- Keep installed config directories mode `700` and copied config files mode `600`. Installers must preserve existing Codex login caches.
- Claude `settings.json` is optional: missing, blank, or `{}` preserves existing configuration; a nonempty JSON object replaces it. Example JSON files must contain placeholder credentials only.
- Review changes to installer defaults, proxy bypass rules, external download URLs, and Codex permission settings carefully.

## Commit & Pull Request Guidelines

Use concise imperative commit subjects (e.g., `Improve proxy startup validation`). PRs should summarize affected utilities, list validation commands/results, and call out configuration or security impacts.
