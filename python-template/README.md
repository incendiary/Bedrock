# PROJECT_NAME

> **TODO:** Replace this line with a one-paragraph description of what this project does and why.

---

## Setup

```bash
# Clone and enter
git clone git@github.com:GITHUB_USER/PROJECT_NAME.git
cd PROJECT_NAME

# Create and activate virtual environment
python3 -m venv .venv
source .venv/bin/activate   # Windows: .venv\Scripts\activate

# Install dependencies
pip install -e ".[dev]"

# Install pre-commit hooks
pre-commit install
```

### Requirements
- Python 3.11+
- [pre-commit](https://pre-commit.com/)
- [gitleaks](https://github.com/gitleaks/gitleaks) (installed via pre-commit)

---

## Usage

```bash
# TODO: add usage examples
python -m src.main --help
```

---

## Secrets

Values never go in the repo. List each name in `secrets.list`, then:

```bash
./secrets.sh set API_TOKEN      # stores it in the macOS login keychain
./secrets.sh run python -m src.main   # runs with every listed name in the environment
```

The environment wins over the keychain. On Linux, export the variables. In CI, run
`gh secret set API_TOKEN` and pass it in `env:` on the one step that needs it.
The keychain does not sync between Macs, so keep a copy in your password manager.

The pre-commit hook blocks plain-text passwords. If a finding is wrong, end the line with a
`gitleaks:allow` or `pragma: allowlist secret` comment, whichever scanner reported it.

---

## Development

```bash
# Run linters
ruff check .
ruff format .
isort .

# Run tests
pytest

# Run all pre-commit hooks manually
SKIP=no-commit-to-branch pre-commit run --all-files
```

---

## Roadmap

| # | Status | Description |
|---|--------|-------------|
| [#1](../../issues/1) | ✅ Done | Secret scan — gitleaks + TruffleHog + detect-secrets (pre-commit + CI) |
| [#2](../../issues/2) | ✅ Done | Dependency audit — Dependabot (pip + Actions, weekly) |
| [#3](../../issues/3) | ⬜ Todo | Code quality pass — dead code, duplication, control flow |
| [#4](../../issues/4) | ✅ Done | Tooling — Ruff, isort, pre-commit, CI pipeline |
| [#5](../../issues/5) | ⬜ Todo | Tests — add unit/integration test coverage |
| [#6](../../issues/6) | ⬜ Todo | Documentation — fill in description + usage above |
| [#7](../../issues/7) | ⚠️ Check | Branch protection: force-push blocked and CI checks required, if GitHub accepted it (private repos need a paid plan) |

Status key: ⬜ Todo · 🔄 In Progress · ✅ Done

---

## Releases

| Version | Description |
|---------|-------------|
| v1.0.0  | Public release — all roadmap items complete |

---

## License

This project is licensed under the [PolyForm Noncommercial License 1.0.0](LICENSE). Commercial use needs a paid licence (see LICENSE).

---

> This project was uplifted for public release with the assistance of Claude (Anthropic).
> Things should work, but some paths may not have been fully re-tested. PRs and fixes welcome.
