# PROJECT_NAME

> **TODO:** Replace this line with a one-paragraph description of what this project does and why.

---

## Setup

```bash
# Clone and enter
git clone git@github.com:GITHUB_USER/PROJECT_NAME.git
cd PROJECT_NAME

# Install pre-commit hooks
brew install pre-commit   # or: pipx install pre-commit
pre-commit install

# Build
cmake -B build -DCMAKE_BUILD_TYPE=Release
cmake --build build
```

### Requirements
- CMake 3.20+
- C++17-capable compiler (GCC 9+, Clang 10+, MSVC 2019+)
- [pre-commit](https://pre-commit.com/)
- clang-format (for pre-commit hook)
- [gitleaks](https://github.com/gitleaks/gitleaks) (installed via pre-commit)

---

## Usage

```bash
# TODO: add usage examples
./build/PROJECT_NAME --help
```

---

## Secrets

Values never go in the repo. List each name in `secrets.list`, then:

```bash
./secrets.sh set API_TOKEN      # stores it in the macOS login keychain
./secrets.sh run ./build/PROJECT_NAME   # runs with every listed name in the environment
```

The environment wins over the keychain. On Linux, export the variables. In CI, run
`gh secret set API_TOKEN` and pass it in `env:` on the one step that needs it.
The keychain does not sync between Macs, so keep a copy in your password manager.

The pre-commit hook blocks plain-text passwords. If a finding is wrong, end the line with a
`gitleaks:allow` or `pragma: allowlist secret` comment, whichever scanner reported it.

---

## Development

```bash
# Format code
find src -name '*.cpp' -o -name '*.h' | xargs clang-format -i

# Check formatting without modifying
find src -name '*.cpp' -o -name '*.h' | xargs clang-format --dry-run --Werror

# Build with tests
cmake -B build -DBUILD_TESTS=ON
cmake --build build
ctest --test-dir build --output-on-failure

# Run all pre-commit hooks manually
SKIP=no-commit-to-branch pre-commit run --all-files
```

---

## Roadmap

| # | Status | Description |
|---|--------|-------------|
| [#1](../../issues/1) | ✅ Done | Secret scan — gitleaks + TruffleHog + detect-secrets (pre-commit + CI) |
| [#2](../../issues/2) | ✅ Done | Dependency audit — Dependabot (Actions, monthly) |
| [#3](../../issues/3) | ⬜ Todo | Code quality pass — dead code, duplication, memory safety |
| [#4](../../issues/4) | ✅ Done | Tooling — clang-format, pre-commit, CI pipeline (clang-tidy config for local use) |
| [#5](../../issues/5) | ⬜ Todo | Tests — add unit/integration test coverage (Google Test / Catch2) |
| [#6](../../issues/6) | ⬜ Todo | Documentation — fill in description + usage above |
| [#7](../../issues/7) | ⚠️ Check | Branch protection: force-push blocked and CI checks required, if GitHub accepted it (private repos need a paid plan) |

Status key: ⬜ Todo · 🔄 In Progress · ✅ Done

---

## Releases

| Version | Description |
|---------|-------------|
| v0.1.0  | Initial scaffold |

---

## Authorised use

For authorised use only. It comes without warranty, and you are responsible for how you use it.

---

## License

This project is licensed under the [PolyForm Noncommercial License 1.0.0](LICENSE).

---

> This project was uplifted for public release with the assistance of Claude (Anthropic).
> Things should work, but some paths may not have been fully re-tested. PRs and fixes welcome.
