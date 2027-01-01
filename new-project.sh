#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

usage() {
    echo "Usage: $0 <language> <repo-name> [--public]"
    echo ""
    echo "  language   python | csharp | cpp | node-spa | iac"
    echo "  repo-name  name for the new GitHub repository"
    echo "  --public   create as public repo (default: private)"
    echo ""
    echo "Needs: git, gh (signed in with 'gh auth login') and pre-commit."
    echo "BEDROCK_GITHUB_USER sets the account or organisation (default: your gh login)."
    echo ""
    echo "Examples:"
    echo "  $0 python my-new-tool"
    echo "  $0 csharp SharpLoader"
    echo "  $0 cpp exploit-helper --public"
    echo "  $0 node-spa HopStock --public"
    echo "  $0 iac my-infra"
    exit 1
}

[[ $# -lt 2 ]] && usage

TEMPLATE_LANG="$1"
REPO_NAME="$2"
VISIBILITY="--private"

[[ "${3:-}" == "--public" ]] && VISIBILITY="--public"

if [[ ! "$REPO_NAME" =~ ^[A-Za-z0-9._-]+$ ]]; then
    echo "Invalid repo-name: '$REPO_NAME' (allowed: letters, digits, '.', '_', '-')" >&2
    exit 1
fi

case "$TEMPLATE_LANG" in
    python)   TEMPLATE_DIR="$SCRIPT_DIR/python-template" ;;
    csharp)   TEMPLATE_DIR="$SCRIPT_DIR/csharp-template" ;;
    cpp)      TEMPLATE_DIR="$SCRIPT_DIR/cpp-template" ;;
    node-spa) TEMPLATE_DIR="$SCRIPT_DIR/node-spa-template" ;;
    iac)      TEMPLATE_DIR="$SCRIPT_DIR/iac-template" ;;
    *)        echo "Unknown language: $TEMPLATE_LANG"; usage ;;
esac

# The new repo goes under the signed-in gh account unless BEDROCK_GITHUB_USER says otherwise
GITHUB_USER="${BEDROCK_GITHUB_USER:-$(gh api user -q .login)}"
if [[ ! "$GITHUB_USER" =~ ^[A-Za-z0-9-]+$ ]]; then
    echo "Could not work out your GitHub user name: run 'gh auth login', or set BEDROCK_GITHUB_USER" >&2
    exit 1
fi

# Cross-platform in-place sed (BSD on macOS, GNU on Linux)
sed_i() {
    if [[ "$(uname)" == "Darwin" ]]; then
        sed -i '' "$@"
    else
        sed -i "$@"
    fi
}

# Replace PROJECT_NAME, REPO_NAME and GITHUB_USER tokens in all text files under cwd
substitute_placeholders() {
    local name="$1"
    # grep -I skips binary files
    find . -type f ! -path './.git/*' \
        | while read -r file; do
            if grep -qI "PROJECT_NAME\|REPO_NAME\|GITHUB_USER" "$file" 2>/dev/null; then
                sed_i "s/PROJECT_NAME/$name/g; s/REPO_NAME/$name/g; s/GITHUB_USER/$GITHUB_USER/g" "$file"
            fi
        done

    # Rename any files whose name contains PROJECT_NAME (e.g. .csproj, .sln)
    find . -name "*PROJECT_NAME*" ! -path './.git/*' \
        | while read -r file; do
            mv "$file" "${file//PROJECT_NAME/$name}"
        done
}

echo "==> Creating GitHub repo: $GITHUB_USER/$REPO_NAME ($VISIBILITY)"
gh repo create "$GITHUB_USER/$REPO_NAME" "$VISIBILITY"

echo "==> Cloning into $(pwd)/$REPO_NAME"
gh repo clone "$GITHUB_USER/$REPO_NAME" "$REPO_NAME"

cd "$REPO_NAME"

echo "==> Seeding from $TEMPLATE_LANG template"
# Files every template shares, then the language files (which win)
cp -r "$SCRIPT_DIR/shared/." .
cp -r "$TEMPLATE_DIR/." .

echo "==> Substituting PROJECT_NAME → $REPO_NAME"
substitute_placeholders "$REPO_NAME"

echo "==> Setting up git"
git add -A
git commit -m "chore: initialise from $TEMPLATE_LANG template"
git push origin main

# After the initial commit: the hooks block commits to main
if ! { command -v pre-commit >/dev/null && pre-commit install; }; then
    echo "WARNING: pre-commit hooks are NOT installed, so nothing checks for secrets before a commit." >&2
    echo "         Run 'pre-commit install' in $REPO_NAME (get it with: brew install pre-commit)." >&2
fi

echo "==> Setting default branch to main"
gh repo edit "$GITHUB_USER/$REPO_NAME" --default-branch main

echo "==> Enabling branch protection on main"
case "$TEMPLATE_LANG" in
    python)   REQUIRED_CHECKS='["Secret Scan","Lint","Test"]' ;;
    csharp)   REQUIRED_CHECKS='["Secret Scan","Build & Test"]' ;;
    cpp)      REQUIRED_CHECKS='["Secret Scan","Build & Test"]' ;;
    node-spa) REQUIRED_CHECKS='["Secret Scan","Lint","Build"]' ;;
    iac)      REQUIRED_CHECKS='["Secret Scan","Validate"]' ;;
esac

if ! gh api "repos/$GITHUB_USER/$REPO_NAME/branches/main/protection" \
  --method PUT \
  --input - <<EOF
{
  "required_status_checks": {
    "strict": true,
    "contexts": $REQUIRED_CHECKS
  },
  "enforce_admins": false,
  "required_pull_request_reviews": null,
  "restrictions": null,
  "allow_force_pushes": false,
  "allow_deletions": false
}
EOF
then
    echo "WARNING: branch protection is NOT enabled on $REPO_NAME, so main can be force-pushed or merged without CI." >&2
    echo "         GitHub refuses it on private repos without a paid plan." >&2
fi

echo ""
echo "Done. Next steps:"
echo "  cd $REPO_NAME"
case "$TEMPLATE_LANG" in
    python)
        echo "  python -m venv .venv && source .venv/bin/activate"
        echo "  pip install -e '.[dev]'"
        echo "  pre-commit install"
        echo "  # Regenerate secrets baseline after adding project code:"
        echo "  # detect-secrets scan > .secrets.baseline && git add .secrets.baseline"
        ;;
    csharp)
        echo "  dotnet restore"
        echo "  pip install pre-commit detect-secrets && pre-commit install"
        ;;
    cpp)
        echo "  cmake -B build -DCMAKE_BUILD_TYPE=Release"
        echo "  pip install pre-commit detect-secrets && pre-commit install"
        ;;
    node-spa)
        echo "  npm install"
        echo "  pip install pre-commit detect-secrets && pre-commit install"
        echo "  npm run dev"
        echo "  # Regenerate secrets baseline after adding project code:"
        echo "  # detect-secrets scan > .secrets.baseline && git add .secrets.baseline"
        ;;
    iac)
        echo "  terraform init && terraform fmt -check -recursive && terraform validate"
        echo "  pip install pre-commit detect-secrets checkov && pre-commit install"
        echo "  cp terraform.tfvars.example terraform.tfvars   # then edit; it is gitignored"
        echo "  # Regenerate secrets baseline after adding config:"
        echo "  # detect-secrets scan > .secrets.baseline && git add .secrets.baseline"
        ;;
esac
echo ""
INSTALL_HOOK=n
if [ -t 0 ]; then
    echo "  Optional: Install pre-push validation hook?"
    echo "  This will run checks locally before every push, preventing CI failures."
    read -p "  Install pre-push validation hook? (y/n) " -n 1 -r INSTALL_HOOK
    echo
fi
if [[ $INSTALL_HOOK =~ ^[Yy]$ ]]; then
    bash pre-push-validation.sh --install-hook
fi
echo ""
echo "  Then drop your code into src/ and update README.md + CLAUDE.md context fields."
echo "  Open in Claude Code — CLAUDE.md loads automatically to start the audit."
