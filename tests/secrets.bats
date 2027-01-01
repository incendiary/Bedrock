#!/usr/bin/env bats
# Plants made-up passwords in a throwaway repo: the shared .gitleaks.toml must catch every one.
# Needs gitleaks on PATH. Values are built at run time so this file stays clean.

setup() {
    unset $(compgen -e | grep '^GIT_') GITLEAKS_CONFIG
    REPO_ROOT="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
    export PATH="$REPO_ROOT/tests/stub:$PATH" # never touch the real keychain
    P="Summer""2023x"
    cd "$BATS_TEST_TMPDIR"
}

# stage everything in ./p and scan it the way the pre-commit hook does
scan() {
    cp "$REPO_ROOT/shared/.gitleaks.toml" p/
    git -C p init -q
    git -C p add -A
    (cd p && gitleaks git --pre-commit --staged --redact --no-banner -v)
}

# planted FILE RULE CONTENT: gitleaks must report RULE for CONTENT in FILE
planted() {
    rm -rf p && mkdir p
    printf '%s\n' "$3" > "p/$1"
    run scan
    [ "$status" -eq 1 ] || { echo "missed $1"; return 1; }
    [[ "$output" == *"$2"* ]] || { echo "$1 not reported by $2"; return 1; }
}

@test "Ansible inventory, inline" { planted inventory.ini password-unquoted "h1 ansible_user=a ansible_password=$P"; }  # pragma: allowlist secret
@test "Ansible become password" { planted group.yml password-unquoted "ansible_become_pass: $P"; }  # pragma: allowlist secret
@test "env file" { planted .env.example password-unquoted "DB_PASSWORD=$P"; }  # pragma: allowlist secret
@test "Python keyword argument" { planted a.py password-quoted "c = connect(host, password=\"$P\")"; }  # pragma: allowlist secret
@test "JSON" { planted a.json password-quoted "{\"password\": \"$P\"}"; }  # pragma: allowlist secret
@test "connection string" { planted appsettings.json password-connection-string "{\"d\": \"Server=db;Password=$P;\"}"; }  # pragma: allowlist secret
@test "connection string ending in the password" { planted a.cs password-connection-string "cs = \"Server=db;User=a;Password=$P\""; }  # pragma: allowlist secret
@test "Dockerfile ENV" { planted Dockerfile password-unquoted "ENV DB_PASSWORD=$P"; }  # pragma: allowlist secret
@test "YAML value containing #" { planted d.yml password-unquoted "password: ab#$P"; }  # pragma: allowlist secret
@test "Terraform variable default" {
    planted v.tf terraform-secret-default "variable \"db_password\" {
  default = \"$P\"
}"
}

@test "references are not flagged" {
    mkdir p
    cat > p/ok.yml <<'EOF'
ansible_password: "{{ vault_win_password }}"
db_password: vault_db_password
api_password: ${API_PASSWORD}
root_password: <your-password>
EOF
    cat > p/ok.py <<'EOF'
password = os.environ["DB_PASSWORD"]
EOF
    cat > p/ok.tf <<'EOF'
variable "db_password" {
  type      = string
  sensitive = true
}
EOF
    scan
}

# --- secrets.sh ---

secrets_project() {
    mkdir p
    cp "$REPO_ROOT/shared/secrets.sh" p/
    printf '# comment\nBEDROCK_TEST_A\n' > p/secrets.list
}

@test "secrets.sh run exports listed names from the environment" {
    secrets_project
    BEDROCK_TEST_A="a b\$c" run p/secrets.sh run printenv BEDROCK_TEST_A
    [ "$status" -eq 0 ]
    [ "$output" = 'a b$c' ]
}

@test "secrets.sh run stops and names a missing secret" {
    secrets_project
    run p/secrets.sh run touch ran
    [ "$status" -eq 1 ]
    [[ "$output" == *"BEDROCK_TEST_A is not set"* ]]
    [ ! -e ran ]
}

@test "secrets.sh refuses a value it cannot store whole" {
    secrets_project
    run p/secrets.sh set BEDROCK_TEST_A <<< "$(printf 'one\ntwo')"
    [ "$status" -eq 1 ]
}

@test "secrets.sh does not hand out its own variables as secrets" {
    secrets_project
    printf 'SERVICE\nLIST\n' > p/secrets.list
    unset SERVICE LIST
    run p/secrets.sh run touch ran
    [ "$status" -eq 1 ]
    [[ "$output" == *"SERVICE is not set"* ]]
    [ ! -e ran ]
    SERVICE=mine LIST=other run p/secrets.sh run bash -c 'echo "$SERVICE,$LIST"'
    [ "$status" -eq 0 ]
    [ "$output" = "mine,other" ]
}

@test "root config: an address that only starts like an allowed one is reported" {
    mkdir p
    cp "$REPO_ROOT/.gitleaks.toml" p/
    printf 'host: 10.0.0.%s\n' 157 > p/a.yml
    git -C p init -q && git -C p add -A
    run bash -c 'cd p && gitleaks git --pre-commit --staged --redact --no-banner -v'
    [ "$status" -eq 1 ]
    [[ "$output" == *internal-ip-rfc1918* ]]
}

@test "secrets.sh does not hand out its working variables either" {
    secrets_project
    cmd=C name=N value=V run p/secrets.sh get cmd
    [ "$output" = C ]
    printf 'name\nvalue\n' > p/secrets.list
    name=N value=V run p/secrets.sh run bash -c 'echo "$name,$value"'
    [ "$output" = "N,V" ]
}
