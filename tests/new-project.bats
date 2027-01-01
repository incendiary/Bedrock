#!/usr/bin/env bats
# new-project.sh against a stubbed gh. Never touches real GitHub.

setup() {
    # git hooks export GIT_DIR etc.; they would redirect the stub's git calls at the real repo
    unset $(compgen -e | grep '^GIT_')
    REPO_ROOT="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
    export GH_STUB_LOG="$BATS_TEST_TMPDIR/gh.log"
    export GH_STUB_ORIGIN="$BATS_TEST_TMPDIR/origin.git"
    export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@example.com
    export GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@example.com
    : > "$GH_STUB_LOG"
    git init -q --bare -b main "$GH_STUB_ORIGIN"
    export PATH="$REPO_ROOT/tests/stub:$PATH"
    WORK="$BATS_TEST_TMPDIR/work"
    mkdir "$WORK"
    cd "$WORK"
}

# required checks for a language, read from the script itself
required_checks() {
    sed -n "s/^ *$1) *REQUIRED_CHECKS='\(.*\)' *;;.*/\1/p" "$REPO_ROOT/new-project.sh"
}

# refute CMD: fail if CMD succeeds. A bare "! CMD" is not enforced by bats mid-test.
refute() {
    if "$@"; then return 1; fi
}

run_np() {
    run bash "$REPO_ROOT/new-project.sh" "$@" <<< "n"
}

check_lang() {
    local lang="$1" marker="$2"
    run_np "$lang" demo-proj
    [ "$status" -eq 0 ]
    [ -e "demo-proj/$marker" ]
    [ -e demo-proj/README.md ]
    [ -e demo-proj/.pre-commit-config.yaml ]
    run grep -rIl --exclude-dir=.git -e PROJECT_NAME -e REPO_NAME demo-proj
    [ -z "$output" ]
    [ -z "$(find demo-proj -name '*PROJECT_NAME*' -not -path '*/.git/*')" ]
    grep -q "^api repos/.*/demo-proj/branches/main/protection" "$GH_STUB_LOG"
    local checks
    checks="$(required_checks "$lang")"
    [ -n "$checks" ]
    grep -qF "\"contexts\": $checks" "$GH_STUB_LOG"
}

@test "python" { check_lang python pyproject.toml; }
@test "csharp" { check_lang csharp demo-proj.sln; }
@test "cpp" { check_lang cpp CMakeLists.txt; }
@test "node-spa" { check_lang node-spa package.json; }
@test "iac" { check_lang iac main.tf; }

@test "--public is passed to gh repo create" {
    run_np python demo-proj --public
    [ "$status" -eq 0 ]
    grep -q "^repo create .* --public" "$GH_STUB_LOG"
}

@test "pre-commit hooks are installed" {
    run_np python demo-proj
    [ "$status" -eq 0 ]
    grep -q "^pre-commit install" "$GH_STUB_LOG"
}

@test "answering y on a terminal installs the pre-push hook" {
    # the prompt needs a tty on stdin, so run under a pseudo-terminal
    run python3 -c 'import os, pty, sys; sys.exit(os.waitstatus_to_exitcode(pty.spawn(sys.argv[1:])))' \
        bash "$REPO_ROOT/new-project.sh" python demo-proj <<< "y"
    [ "$status" -eq 0 ]
    [[ "$output" == *"Install pre-push validation hook?"* ]]
    [ -x demo-proj/.git/hooks/pre-push ]
    [[ "$output" == *"Then drop your code into src/"* ]]
}

@test "secrets.sh is committed, executable and uses the project name" {
    for lang in python csharp cpp node-spa iac; do
        rm -rf demo-proj "$GH_STUB_ORIGIN"
        git init -q --bare -b main "$GH_STUB_ORIGIN"
        run_np "$lang" demo-proj
        [ "$status" -eq 0 ]
        git -C demo-proj ls-files --error-unmatch secrets.list
        [[ "$(git -C demo-proj ls-files -s secrets.sh)" == 100755* ]]
        grep -q '^_sh_service="demo-proj"' demo-proj/secrets.sh
    done
}

@test "default visibility is private" {
    run_np python demo-proj
    grep -q "^repo create .* --private" "$GH_STUB_LOG"
}

@test "bad repo name exits 1 before any gh call" {
    run_np python bad/name
    [ "$status" -eq 1 ]
    [ ! -s "$GH_STUB_LOG" ]
}

@test "unknown language exits 1" {
    run_np cobol demo-proj
    [ "$status" -eq 1 ]
    [ ! -s "$GH_STUB_LOG" ]
}

@test "a refused branch protection call warns and carries on with hooks installed" {
    GH_STUB_PROTECT_FAIL=1 run_np python demo-proj
    [ "$status" -eq 0 ]
    grep -q "^pre-commit install" "$GH_STUB_LOG"
    [[ "$output" == *"WARNING: branch protection is NOT enabled"* ]]
    [[ "$output" == *"Then drop your code into src/"* ]]
}

@test "another user's project names them, not the template author" {
    for lang in python csharp cpp node-spa iac; do
        rm -rf demo-proj "$GH_STUB_ORIGIN"
        git init -q --bare -b main "$GH_STUB_ORIGIN"
        GH_STUB_USER=someone run_np "$lang" demo-proj
        [ "$status" -eq 0 ]
        grep -q "^repo create someone/demo-proj" "$GH_STUB_LOG"
        refute grep -q "GITHUB_USER" demo-proj/README.md
        refute grep -q "incendiary" demo-proj/README.md
    done
}

@test "a planted secret fails detect-secrets, and nothing says to approve it into a baseline" {
    command -v detect-secrets-hook >/dev/null || skip "detect-secrets not installed"
    run_np python demo-proj
    [ "$status" -eq 0 ]
    [ ! -e demo-proj/.secrets.baseline ]
    refute grep -rq -e '--baseline' -e 'scan > .secrets.baseline' demo-proj
    [[ "$output" != *"scan > .secrets.baseline"* ]]
    printf 'key = "%s%s"\n' AKIA Q3EXAMPLEKEY7Z2A >demo-proj/planted.py
    run detect-secrets-hook demo-proj/planted.py
    [ "$status" -eq 1 ]
}

@test "the audit prompts run only tools the project declares" {
    refute grep -rq 'npx gitleaks' "$REPO_ROOT"/*-template
}

@test "C++: CI builds and runs a test, and a failing test fails it" {
    command -v cmake >/dev/null || skip "cmake not installed"
    run_np cpp demo-proj
    [ "$status" -eq 0 ]
    grep -q 'DBUILD_TESTS=ON' demo-proj/.github/workflows/ci.yml
    grep -q -- '--no-tests=error' demo-proj/.github/workflows/ci.yml
    cd demo-proj
    cmake -B build -DBUILD_TESTS=ON >/dev/null
    cmake --build build >/dev/null
    ctest --test-dir build --no-tests=error
    sed -i.bak 's/Hello from/Goodbye from/' src/main.cpp
    cmake --build build >/dev/null
    run ctest --test-dir build --no-tests=error
    [ "$status" -ne 0 ]
}

@test "environment and key files are ignored in every project" {
    for lang in python csharp cpp node-spa iac; do
        rm -rf demo-proj "$GH_STUB_ORIGIN"
        git init -q --bare -b main "$GH_STUB_ORIGIN"
        run_np "$lang" demo-proj
        [ "$status" -eq 0 ]
        for f in .env .env.local .env.production prod.env server.pem server.key; do
            git -C demo-proj check-ignore -q --no-index "$f" || { echo "$lang: $f not ignored"; return 1; }
        done
        ! git -C demo-proj check-ignore -q --no-index .env.example || { echo "$lang: .env.example ignored"; return 1; }
    done
}

@test "documented commands point at real paths and work on a stock Mac" {
    run_np csharp demo-proj
    [ -d "demo-proj/$(sed -n 's/.*secrets\.sh run dotnet run --project \([^ ]*\).*/\1/p' demo-proj/README.md)" ]
    [ -d "demo-proj/$(sed -n 's/^dotnet run --project \([^ ]*\).*/\1/p' demo-proj/README.md)" ]
    cd "$REPO_ROOT"
    run grep -rnE 'src/\*\*|gh repo edit --visibility|(^|[^3a-z])python -m venv|^ *pre-commit run|(^|")  *pip install pre-commit' \
        --include=README.md --include=CLAUDE.md --include=new-project.sh .
    echo "$output"
    [ -z "$output" ]
}

@test "an unknown option stops before any repo is created" {
    run_np python demo-proj --pubic
    [ "$status" -eq 1 ]
    [[ "$output" == *"Unknown option: --pubic"* ]]
    [ ! -s "$GH_STUB_LOG" ]
}

@test "licence: included by default with nobody's copyright notice" {
    for lang in python csharp cpp node-spa iac; do
        rm -rf demo-proj "$GH_STUB_ORIGIN"
        git init -q --bare -b main "$GH_STUB_ORIGIN"
        run_np "$lang" demo-proj
        [ "$status" -eq 0 ]
        grep -q "^PolyForm Noncommercial" demo-proj/LICENSE
        refute grep -q -e "incendiary" -e "^Required Notice:" -e "paid licence" demo-proj/LICENSE demo-proj/README.md
    done
}

@test "licence: --owner-notice adds the given name" {
    run_np python demo-proj --owner-notice 'A & B / C <a@example.com>'
    [ "$status" -eq 0 ]
    grep -qx "Required Notice: Copyright $(date +%Y) A & B / C <a@example.com>" demo-proj/LICENSE
}

@test "licence: --no-licence leaves no licence file or reference" {
    for lang in python csharp cpp node-spa iac; do
        rm -rf demo-proj "$GH_STUB_ORIGIN"
        git init -q --bare -b main "$GH_STUB_ORIGIN"
        run_np "$lang" demo-proj --no-licence
        [ "$status" -eq 0 ]
        [ ! -e demo-proj/LICENSE ]
        refute git -C demo-proj grep -n -w -e 'LICENSE' # -w: GITLEAKS_LICENSE in ci.yml is not a reference
        refute git -C demo-proj grep -n -e 'PolyForm' -e '## License' -e '^license = '
        if [ "$lang" = node-spa ]; then
            python3 -c 'import json; json.load(open("demo-proj/package-lock.json")); json.load(open("demo-proj/package.json"))'
        fi
    done
}

@test "licence: --owner-notice with --no-licence is refused before any gh call" {
    run_np python demo-proj --no-licence --owner-notice 'A'
    [ "$status" -eq 1 ]
    [ ! -s "$GH_STUB_LOG" ]
}

@test "an existing local folder stops before any repo is created" {
    mkdir demo-proj
    run_np python demo-proj
    [ "$status" -eq 1 ]
    [[ "$output" == *"already exists"* ]]
    refute grep -q "^repo create" "$GH_STUB_LOG"
}

@test "a clone that starts on another branch still ends up on main" {
    GH_STUB_BRANCH=master run_np python demo-proj
    [ "$status" -eq 0 ]
    [ "$(git -C demo-proj branch --show-current)" = main ]
    git -C "$GH_STUB_ORIGIN" rev-parse --verify main
}

@test "running inside the Bedrock checkout is refused" {
    mkdir bed
    cp -R "$REPO_ROOT/new-project.sh" "$REPO_ROOT/shared" "$REPO_ROOT/python-template" bed/
    cd bed
    run bash ./new-project.sh python demo-proj <<< "n"
    [ "$status" -eq 1 ]
    [[ "$output" == *"outside the Bedrock folder"* ]]
    refute grep -q "^repo create" "$GH_STUB_LOG"
}

@test "node-spa: the server listens on this machine only unless HOST says otherwise" {
    command -v node >/dev/null || skip "node not installed"
    run_np node-spa demo-proj
    [ "$status" -eq 0 ]
    # a stand-in express that reports where it was asked to listen, so nothing opens a port
    mkdir -p demo-proj/node_modules/express
    echo '{"name":"express","type":"module","exports":"./index.js"}' >demo-proj/node_modules/express/package.json
    cat >demo-proj/node_modules/express/index.js <<'JS'
export default function express() {
  return { use() {}, get() {}, listen: (port, host) => console.log(`host=${typeof host === 'string' ? host : 'all'}`) };
}
express.json = express.static = () => {};
JS
    run env -u HOST node demo-proj/server/src/index.js
    [[ "$output" == *"host=127.0.0.1"* ]]
    HOST=0.0.0.0 run node demo-proj/server/src/index.js
    [[ "$output" == *"host=0.0.0.0"* ]]
}

@test "python: the code lives in a package named after the project" {
    run_np python 2nd-Demo.tool
    [ "$status" -eq 0 ]
    [ -f 2nd-Demo.tool/src/_2nd_demo_tool/main.py ]
    [ ! -e 2nd-Demo.tool/src/main.py ]
    [ ! -e 2nd-Demo.tool/src/__init__.py ]
    refute git -C 2nd-Demo.tool grep -n -e PACKAGE_NAME -e 'src\.main'
    grep -q '^from _2nd_demo_tool.main import main' 2nd-Demo.tool/tests/test_main.py
}

@test "names that would give a broken project are refused before any repo is created" {
    for pair in python:lambda python:platform python:tests python:pytest cpp:test; do
        run_np "${pair%:*}" "${pair#*:}"
        [ "$status" -eq 1 ] || { echo "$pair accepted"; return 1; }
        [[ "$output" == *"choose another name"* ]]
    done
    refute grep -q "^repo create" "$GH_STUB_LOG"
}

@test "a managed-user login with an underscore is accepted" {
    GH_STUB_USER=jo_acme run_np python demo-proj
    [ "$status" -eq 0 ]
}

@test "python: a missing or old python3 says so, and test tool names are refused" {
    mkdir "$BATS_TEST_TMPDIR/oldpy"
    printf '#!/bin/sh\nexit 1\n' >"$BATS_TEST_TMPDIR/oldpy/python3"
    chmod +x "$BATS_TEST_TMPDIR/oldpy/python3"
    PATH="$BATS_TEST_TMPDIR/oldpy:$PATH" run_np python demo-proj
    [ "$status" -eq 1 ]
    [[ "$output" == *"needs python3 3.11 or later"* ]]
    for name in coverage pytest-cov pluggy iniconfig pygments; do
        run_np python "$name"
        [[ "$output" == *"choose another name"* ]] || { echo "$name accepted"; return 1; }
    done
    refute grep -q "^repo create" "$GH_STUB_LOG"
}

@test "every README states the terms of use, and tool versions are pinned and consistent" {
    cd "$REPO_ROOT"
    for f in README.md *-template/README.md; do
        grep -q 'authorised use only' "$f" || { echo "$f"; return 1; }
        grep -q 'without warranty' "$f" || { echo "$f"; return 1; }
    done
    refute git grep -n -i -e 'isort' -e 'profile = "black"' -e 'lts/\*' -e '| v1.0.0  | Public release' -- '*-template' shared .github
    refute git grep -nE '"(pytest|pytest-cov|pre-commit|detect-secrets)"' -- '*-template/pyproject.toml'
    for f in *-template/.github/workflows/ci.yml .github/workflows/ci.yml; do
        grep -q 'GITLEAKS_VERSION: "8.27.2"' "$f" || { echo "$f"; return 1; }
    done
}

@test "toolchains: supported .NET, advisory checkov, committed lock file, one clang-format version" {
    cd "$REPO_ROOT"
    grep -q '<TargetFramework>net10.0<' csharp-template/src/PROJECT_NAME.csproj
    refute git grep -n -e '\.NET 8' -e '"8\.x"' -- csharp-template .github
    grep -q -- '--args=--soft-fail' iac-template/.pre-commit-config.yaml
    refute grep -q 'terraform.lock.hcl' iac-template/.gitignore
    local v
    v="$(sed -n '/mirrors-clang-format/{n;s/.*rev: v//p;}' cpp-template/.pre-commit-config.yaml)"
    grep -q "pip install clang-format==$v" cpp-template/.github/workflows/ci.yml
    refute grep -q 'clang-tidy' cpp-template/.github/workflows/ci.yml
}

@test "docs: no dead issue links or references to files that are not there" {
    cd "$REPO_ROOT"
    [ ! -e REVIEW.md ]
    [ ! -e ROADMAP.md ]
    refute git grep -n -e '\.\./\.\./issues' -e 'ROADMAP\.md' -e 'REVIEW\.md' -e 'local-ci\.sh' -e '`modules/`' -- . ':!tests'
}

@test "node-spa: no dependencies the code does not use" {
    cd "$REPO_ROOT"
    refute git grep -n -i -e 'multer' -e 'better-sqlite3' -e 'sqlite' -- node-spa-template/server node-spa-template/package-lock.json README.md
}

@test "dependabot reaches the template workflows and leaves Ruff in step with its hook" {
    cd "$REPO_ROOT"
    for lang in python csharp cpp node-spa iac; do
        grep -qF "\"/$lang-template/.github/workflows\"" .github/dependabot.yml
    done
    grep -q 'dependency-name: "ruff"' python-template/.github/dependabot.yml
    local v
    v="$(sed -n '/ruff-pre-commit/{n;s/.*rev: v//p;}' python-template/.pre-commit-config.yaml)"
    grep -q "\"ruff==$v\"" python-template/pyproject.toml
    for f in *-template/.github/workflows/ci.yml .github/workflows/ci.yml; do
        grep -qF 'GITLEAKS_LICENSE: ${{ secrets.GITLEAKS_LICENSE }}' "$f" || { echo "$f"; return 1; }
    done
}
