#!/usr/bin/env bats
# check-conformance.py must fail on drift. Works on a copy of the repo.

setup() {
    unset $(compgen -e | grep '^GIT_')
    cp -R "$(cd "$BATS_TEST_DIRNAME/.." && pwd)" "$BATS_TEST_TMPDIR/repo"
    cd "$BATS_TEST_TMPDIR/repo"
}

check() {
    run python3 scripts/check-conformance.py
}

@test "the repo as it stands passes" {
    check
    [ "$status" -eq 0 ]
}

@test "a pre-commit pin that drifts in the root config fails" {
    sed -i.bak 's/rev: v8\.27\.2/rev: v8.0.0/' .pre-commit-config.yaml
    check
    [ "$status" -eq 1 ]
    [[ "$output" == *"pre-commit rev for gitleaks"* ]]
}

@test "finding no required checks in new-project.sh fails" {
    sed -i.bak 's/REQUIRED_CHECKS=/CHECKS=/' new-project.sh
    check
    [ "$status" -eq 1 ]
    [[ "$output" == *"no required checks found"* ]]
}
