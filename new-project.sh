#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

usage() {
    echo "Usage: $0 <language> <repo-name> [--public] [--owner-notice 'Name <contact>' | --no-licence]"
    echo ""
    echo "  language   python | csharp | cpp | node-spa | iac"
    echo "  repo-name  name for the new GitHub repository"
    echo "  --public   create as public repo (default: private)"
    echo "  --owner-notice 'Name <contact>'  add your copyright notice to the licence"
    echo "  --no-licence                     ship no licence file and no licence wording"
    echo ""
    echo "Needs: git, gh (signed in with 'gh auth login') and pre-commit; python3 3.11+ for python."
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
shift 2
VISIBILITY="--private"
OWNER_NOTICE=""
LICENCE=yes
while [[ $# -gt 0 ]]; do
    case "$1" in
        --public)  VISIBILITY="--public" ;;
        --private) VISIBILITY="--private" ;;
        --owner-notice)
            [[ $# -ge 2 && -n "$2" && "$2" != *$'\n'* ]] || { echo "--owner-notice needs a one-line 'Name <contact>'" >&2; exit 1; }
            OWNER_NOTICE="$2"
            shift
            ;;
        --no-licence) LICENCE=no ;;
        *)         echo "Unknown option: $1" >&2; usage ;;
    esac
    shift
done
if [[ "$LICENCE" == no && -n "$OWNER_NOTICE" ]]; then
    echo "--owner-notice and --no-licence cannot be used together" >&2
    exit 1
fi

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

# Names the build tools reserve, or that would shadow a Python module once the package is installed
package="$(printf %s "$REPO_NAME" | tr 'A-Z.-' 'a-z__')"
[[ "$package" == [0-9]* ]] && package="_$package"
clash=no
case "$TEMPLATE_LANG" in
    cpp)
        case "$package" in all|clean|help|install|package|test) clash=yes ;; esac
        ;;
    python)
        # 3.11 is what the template needs, and it can list the standard library
        if ! python3 -c 'import sys; sys.exit(sys.version_info < (3, 11))' 2>/dev/null; then
            echo "The python template needs python3 3.11 or later (brew install python)" >&2
            exit 1
        fi
        case "$package" in
            coverage|iniconfig|pip|pluggy|pygments|pytest|pytest_cov|setuptools|tests) clash=yes ;;
        esac
        python3 -c 'import keyword, sys; n = sys.argv[1]; sys.exit(keyword.iskeyword(n) or n in sys.stdlib_module_names)' \
            "$package" || clash=yes
        ;;
esac
if [[ "$clash" == yes ]]; then
    echo "'$REPO_NAME' would give a project that cannot build or test: choose another name" >&2
    exit 1
fi

# The new repo goes under the signed-in gh account unless BEDROCK_GITHUB_USER says otherwise
GITHUB_USER="${BEDROCK_GITHUB_USER:-$(gh api user -q .login)}"
if [[ ! "$GITHUB_USER" =~ ^[A-Za-z0-9_-]+$ ]]; then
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

# Replace PROJECT_NAME, REPO_NAME, PACKAGE_NAME and GITHUB_USER tokens in all text files under cwd
substitute_placeholders() {
    local name="$1"
    # grep -I skips binary files
    find . -type f ! -path './.git/*' \
        | while read -r file; do
            if grep -qI "PROJECT_NAME\|REPO_NAME\|PACKAGE_NAME\|GITHUB_USER" "$file" 2>/dev/null; then
                sed_i "s/PROJECT_NAME/$name/g; s/REPO_NAME/$name/g; s/PACKAGE_NAME/$package/g; s/GITHUB_USER/$GITHUB_USER/g" "$file"
            fi
        done

    if [[ -d src/PACKAGE_NAME ]]; then
        mv src/PACKAGE_NAME "src/$package"
    fi

    # Rename any files whose name contains PROJECT_NAME (e.g. .csproj, .sln)
    find . -name "*PROJECT_NAME*" ! -path './.git/*' \
        | while read -r file; do
            mv "$file" "${file//PROJECT_NAME/$name}"
        done
}

case "$(pwd -P)/" in
    "$(cd "$SCRIPT_DIR" && pwd -P)/"*)
        echo "Run this from outside the Bedrock folder, where the new project should go" >&2
        exit 1
        ;;
esac

# Check before creating anything on GitHub, so a failure leaves no empty repo behind
if [[ -e "$REPO_NAME" ]]; then
    echo "$(pwd)/$REPO_NAME already exists: nothing was created" >&2
    exit 1
fi

echo "==> Creating GitHub repo: $GITHUB_USER/$REPO_NAME ($VISIBILITY)"
gh repo create "$GITHUB_USER/$REPO_NAME" "$VISIBILITY"

echo "==> Cloning into $(pwd)/$REPO_NAME"
gh repo clone "$GITHUB_USER/$REPO_NAME" "$REPO_NAME"

cd "$REPO_NAME"

echo "==> Seeding from $TEMPLATE_LANG template"
# Files every template shares, then the language files (which win)
cp -r "$SCRIPT_DIR/shared/." .
cp -r "$TEMPLATE_DIR/." .

if [[ "$LICENCE" == no ]]; then
    echo "==> Leaving out the licence"
    rm LICENSE
    # the README's License section, then any separator left dangling at the end
    awk '/^## License/ { skip = 1; next } skip && /^---$/ { skip = 0; getline; next } !skip' README.md \
        | awk '/^(---)?$/ { held = held $0 "\n"; next } { printf "%s", held; held = ""; print }' > README.tmp
    mv README.tmp README.md
    for f in pyproject.toml package.json package-lock.json client/package.json server/package.json; do
        if [[ -f "$f" ]]; then
            sed_i '/^license = /d; /"license": "SEE LICENSE IN LICENSE",/d' "$f"
        fi
    done
elif [[ -n "$OWNER_NOTICE" ]]; then
    NOTICE="Required Notice: Copyright $(date +%Y) $OWNER_NOTICE" \
        awk '{ print } NR == 2 { print ENVIRON["NOTICE"]; print "" }' LICENSE > LICENSE.tmp
    mv LICENSE.tmp LICENSE
fi

echo "==> Substituting PROJECT_NAME → $REPO_NAME"
substitute_placeholders "$REPO_NAME"

echo "==> Setting up git"
git add -A
git commit -m "chore: initialise from $TEMPLATE_LANG template"
git branch -M main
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
        echo "  python3 -m venv .venv && source .venv/bin/activate"
        echo "  pip install -e '.[dev]'"
        ;;
    csharp)
        echo "  dotnet restore"
        ;;
    cpp)
        echo "  cmake -B build -DCMAKE_BUILD_TYPE=Release"
        ;;
    node-spa)
        echo "  npm install"
        echo "  npm run dev"
        ;;
    iac)
        echo "  terraform init && terraform fmt -check -recursive && terraform validate"
        echo "  brew install checkov   # used by the pre-commit hook"
        echo "  cp terraform.tfvars.example terraform.tfvars   # then edit; it is gitignored"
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
