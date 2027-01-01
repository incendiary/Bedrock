#!/usr/bin/env bats
# pre-push-validation.sh against small made-up workflows. Needs python3 with PyYAML.

setup() {
    unset $(compgen -e | grep '^GIT_') CI
    REPO_ROOT="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
    cd "$BATS_TEST_TMPDIR"
    git init -q p
    mkdir -p p/.github/workflows p/sub
    cp "$REPO_ROOT/shared/pre-push-validation.sh" p/
    cd p
}

# workflow STEPS: a one-job workflow holding the given steps
workflow() {
    printf 'jobs:\n  a:\n    steps:\n%s\n' "$1" > .github/workflows/ci.yml
}

gate() {
    run bash pre-push-validation.sh
}

@test "guarded steps never run on the laptop" {
    workflow '      - name: deploy
        if: github.event_name == '\''release'\''
        run: touch deployed-if
      - name: token
        env:
          TOKEN: ${{ secrets.TOKEN }}
        run: touch deployed-env'
    gate
    [ "$status" -eq 0 ]
    [ ! -e deployed-if ]
    [ ! -e deployed-env ]
    [[ "$output" == *"skipped"*"job / deploy"* ]]
    [[ "$output" == *"skipped"*"job / token"* ]]
}

@test "a check is not dropped because a word ends in gh" {
    workflow '      - run: echo --audit-level high && false'
    gate
    [ "$status" -ne 0 ]
}

@test "a line that installs and then checks still runs" {
    workflow '      - run: dotnet restore && false'
    gate
    [ "$status" -ne 0 ]
}

@test "working-directory is honoured" {
    workflow '      - working-directory: sub
        run: touch here'
    gate
    [ "$status" -eq 0 ]
    [ -e sub/here ]
}

@test "without PyYAML the push is allowed, with a warning" {
    workflow '      - run: false'
    mkdir "$BATS_TEST_TMPDIR/noyaml"
    echo 'raise ImportError' > "$BATS_TEST_TMPDIR/noyaml/yaml.py"
    PYTHONPATH="$BATS_TEST_TMPDIR/noyaml" gate
    [ "$status" -eq 0 ]
    [[ "$output" == *"PyYAML"*"Push not gated"* ]]
}

@test "C++: building as the README says, then the gate, passes" {
    command -v cmake >/dev/null || skip "cmake not installed"
    cp -R "$REPO_ROOT/cpp-template/." .
    git add -A
    cmake -B build -DCMAKE_BUILD_TYPE=Release >/dev/null
    cmake --build build >/dev/null
    gate
    echo "$output"
    [ "$status" -eq 0 ]
}

@test "a missing tool is not counted as a pass, and fails in CI" {
    workflow '      - run: no-such-tool-here'
    gate
    [ "$status" -eq 0 ]
    [[ "$output" == *"0 CI step(s) passed"* ]]
    CI=true gate
    [ "$status" -ne 0 ]
}
