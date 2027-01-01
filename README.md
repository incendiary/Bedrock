# Bedrock

One command from an empty GitHub repo to a hardened, production-ready project — secret scanning wired in, CI running, branch protection requested, before you write a single line of application code.

Most project templates give you a file layout. Bedrock gives you a security posture. Three-layer secret scanning (pattern matching + verified credential detection + entropy scanning), formatting enforcement, CI pipelines, and Dependabot are all configured out of the box by `new-project.sh`, which also requests branch protection — consistently, across Python, C#, C++, Node/SPA, and IaC. The same security standard applies regardless of which language you reach for.

---

## Quickstart

You need:

- `bash` and `git`
- `python3` 3.11 or later, for the `python` template
- [GitHub CLI](https://cli.github.com/) (`gh`), signed in with `gh auth login`
- [pre-commit](https://pre-commit.com/) (`brew install pre-commit`), for the secret-scanning hooks

The new repo goes under your `gh` account. Set `BEDROCK_GITHUB_USER` to use another account or an organisation. The gitleaks Action needs a licence key for organisation repositories: add it as the `GITLEAKS_LICENSE` secret, or the `Checks` job fails. Dependabot pull requests read only Dependabot secrets, so add the key there too.

```bash
# Clone this repo once
git clone git@github.com:incendiary/Bedrock.git ~/Bedrock

# Spin up a new project, from the folder it should go in (not inside Bedrock)
cd ~/projects
~/Bedrock/new-project.sh <language> <repo-name>
```

### Examples

```bash
~/Bedrock/new-project.sh python    my-python-tool
~/Bedrock/new-project.sh csharp    SharpLoader
~/Bedrock/new-project.sh cpp       exploit-helper
~/Bedrock/new-project.sh node-spa  HopStock --public
~/Bedrock/new-project.sh iac       my-terraform-range
```

The script creates a private GitHub repo under your account, seeds it from the right template, and pushes the initial commit. It then prints the exact next steps for that language.

GitHub refuses branch protection on private repos without a paid plan. The script then prints a warning and carries on.

---

## What's in each template

| File | Purpose |
|------|---------|
| `CLAUDE.md` | Publication-readiness audit prompt — loads automatically in Claude Code |
| `.pre-commit-config.yaml` | gitleaks · TruffleHog · detect-secrets · language formatter |
| `.github/workflows/ci.yml` | Secret scans, lint, build and test, on pull requests and weekly |
| `.github/dependabot.yml` | Monthly grouped Dependabot updates for packages + Actions (major versions ignored) |
| `.gitleaks.toml` | Gitleaks config: plain-text password rules |
| `secrets.sh`, `secrets.list` | Read secrets from the environment or the macOS keychain (see [Secrets](#secrets)) |
| `.gitignore` | Comprehensive ignores for the language |
| `LICENSE` | PolyForm Noncommercial 1.0.0, without a copyright notice (see [Licence](#licence)) |
| `pre-push-validation.sh` | Runs the steps in your `ci.yml` locally before you push; `bash pre-push-validation.sh --install-hook` installs it (chains any existing pre-push hook) |
| `README.md` | Project README with roadmap table |
| `pyproject.toml` | Python: Ruff config |
| `.editorconfig` | C#: Microsoft conventions + naming/compiler warnings |
| `.clang-format` | C++: Google-based style, 100-char columns |
| `.clang-tidy` | C++: Core Guidelines + modernize checks |
| `CMakeLists.txt` | C++: CMake scaffold with optional test build |
| `package.json` (workspaces) | Node/SPA: root workspace manifest for server + client |
| `vite.config.js` | Node/SPA: Vite config proxying `/api` to Express, builds to `server/public/` |
| `versions.tf` / `main.tf` / `variables.tf` | IaC: Terraform skeleton with version pins and common tags |
| `ansible.cfg` / `vault-pass.sh` | IaC: Ansible Vault password from `secrets.sh` |
| `terraform.tfvars.example` | IaC: sample variables; real `terraform.tfvars` is gitignored |

---

## What each generated project gets

Each generated README, except the IaC one, contains a seven-item roadmap. Bedrock wires up four of those items automatically — the remaining three are handed to you to complete for your specific project.

**Configured automatically by `new-project.sh`:**

| # | Item |
|---|------|
| 1 | Secret scan — gitleaks + TruffleHog + detect-secrets (pre-commit + CI) |
| 2 | Dependency audit — Dependabot (packages + Actions, monthly) |
| 4 | Tooling — language formatter, pre-commit hooks, CI pipeline |
| 7 | Branch protection: force-push blocked, required CI checks on main (public repos, or a paid GitHub plan) |

**Completed by you after generating:**

| # | Item |
|---|------|
| 3 | Code quality pass — run the CLAUDE.md audit on your code |
| 5 | Tests — scaffold provided; write tests for your implementation |
| 6 | Documentation — README scaffold provided; fill in description + usage |

---

## Secrets

Generated projects keep secret values out of the repo:

- **On a Mac**, `./secrets.sh set NAME` stores a value in the login keychain, and `./secrets.sh run COMMAND` runs a command with every name in `secrets.list` exported.
- **Elsewhere**, `secrets.sh` uses the environment first, so CI (GitHub Actions secrets) and Linux need no changes.
- **Terraform** reads `TF_VAR_*` through `secrets.sh run`. **Ansible** variables are committed encrypted with Ansible Vault, whose password comes from `secrets.sh`.
- **Before a commit**, gitleaks blocks plain-text passwords. Its default rules look for high-entropy strings and miss passwords people choose, so each template adds rules for them. detect-secrets runs as a second check. `new-project.sh` installs the hooks if `pre-commit` is available, and warns if it is not.

Known gaps, so do not rely on the scanners alone: passwords under six characters; passwords in XML attributes; quoted passwords that contain spaces, or start with `$`, `<` or `%`; unquoted values that contain a quote, or start with one of `# $ < > | & ! ( [ % {`; unquoted passphrases whose first word is under six characters; and `ENV NAME value` in a Dockerfile (a space instead of `=`).

---

## Using CLAUDE.md

After running `new-project.sh`, open the project in Claude Code. The `CLAUDE.md` in the project root will be loaded automatically. Fill in the four context fields at the top (Type, Authorization, Release intent, Audience), then tell Claude to start the audit.

---

## Authorised use

For authorised use only. It comes without warranty, and you are responsible for how you use it.

---

## Licence

Bedrock is licensed under the [PolyForm Noncommercial License 1.0.0](LICENSE). Commercial use of Bedrock needs a paid licence (see the file). Projects made from these templates with `new-project.sh` are not bound by Bedrock's PolyForm Noncommercial licence.

A generated project gets the PolyForm Noncommercial terms by default, with no copyright notice:

- `--owner-notice "Name <contact>"` adds your own notice.
- `--no-licence` ships no licence file and no licence wording.

---

## Releases

| Version | Description |
|---------|-------------|
| v0.1.0  | Initial public release — python and C# templates |
| v0.2.0  | detect-secrets + gitleaks configs across all templates; C++ template |
| v0.3.0  | node-spa template (Express + Vue 3 + Vite) |
| v1.0.0  | All templates at full parity — tooling, secrets, branch protection |
| v1.0.1  | Renamed to Bedrock |
| v1.0.2  | Docs polish |
| v1.1.0  | IaC (Terraform) template; PolyForm Noncommercial licence; CI builds every template; fixes to the Python, C++ and node-spa templates and the secret-baseline gate |

---

## Contributing to Bedrock

```bash
git clone git@github.com:incendiary/Bedrock.git
cd Bedrock
brew install pre-commit   # or: pipx install pre-commit
pre-commit install
```

Files every project gets (gitleaks rules, `secrets.sh`, the pre-push script, the licence) live once in `shared/`.

**Universality rule:** any security or tooling addition must be applied consistently across:
- All five template `.pre-commit-config.yaml` files
- All five template `.github/workflows/ci.yml` files
- The Bedrock root `.pre-commit-config.yaml`
- The Bedrock root `.github/workflows/ci.yml`

If you add a tool in one place, add it everywhere before committing.

The rule is enforced, not just stated:

```bash
python3 -m venv .venv && source .venv/bin/activate
pip install pyyaml==6.0.2 detect-secrets==1.5.0
python scripts/check-conformance.py     # templates agree on hooks, scan jobs, check names, pre-push script
npm install --no-save bats@1.11.0 && npx bats tests/   # new-project.sh against a stubbed gh; secret rules (needs gitleaks)
```

CI runs both, and builds every template as a generated project (the `Template (…)` jobs).
