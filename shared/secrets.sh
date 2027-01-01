#!/usr/bin/env bash
# Keeps secret values out of the repo. Reads the environment first (CI, Linux),
# then the macOS login keychain. secrets.list holds the names this project needs.
#
#   ./secrets.sh set NAME            store a value in the keychain (prompts, or reads stdin)
#   ./secrets.sh get NAME            print one value
#   ./secrets.sh run COMMAND [ARGS]  run COMMAND with every name in secrets.list exported
set -euo pipefail

KEYCHAIN_SERVICE="PROJECT_NAME"
SECRETS_LIST="$(dirname "${BASH_SOURCE[0]}")/secrets.list"

die() { echo "secrets.sh: $*" >&2; exit 1; }

check_name() {
    [[ "$1" =~ ^[A-Za-z_][A-Za-z0-9_]*$ ]] || die "invalid name: '$1'"
}

get() {
    check_name "$1"
    # printenv, not ${!1}: only the environment counts, never this script's own variables
    if [ -n "$(printenv "$1")" ]; then
        printenv "$1"
    else
        security find-generic-password -s "$KEYCHAIN_SERVICE" -a "$1" -w 2>/dev/null \
            || die "$1 is not set: run ./secrets.sh set $1 (macOS), or export $1"
    fi
}

# `security ... -w` prompts by itself but silently cuts values at 128 characters.
# Sending hex over stdin stores the whole value and keeps it out of the process list.
set_secret() {
    local value hex LC_ALL
    check_name "$1"
    if [ -t 0 ]; then
        read -rsp "Value for $1: " value
        echo >&2
    else
        value="$(cat)"
    fi
    [ -n "$value" ] || die "empty value, nothing stored"
    LC_ALL=C
    if [[ "$value" == *[!\ -~]* ]]; then
        die "only single-line ASCII is supported: base64-encode it first"
    fi
    hex="$(printf %s "$value" | xxd -p | tr -d '\n')"
    # `security -i` reads lines of at most 4096 bytes
    [ "${#hex}" -le 3600 ] || die "value is longer than 1800 characters: keep it in a file outside the repo"
    printf 'add-generic-password -U -s "%s" -a "%s" -X %s\n' "$KEYCHAIN_SERVICE" "$1" "$hex" \
        | security -i >/dev/null 2>&1 || die "could not write to the keychain"
    echo "Stored $1 in the keychain for $KEYCHAIN_SERVICE" >&2
}

run() {
    local name value
    while IFS= read -r name || [ -n "$name" ]; do
        case "$name" in '' | '#'*) continue ;; esac
        value="$(get "$name")"
        export "$name=$value"
    done < "$SECRETS_LIST"
    exec "$@"
}

[ $# -ge 2 ] || die "usage: ./secrets.sh set NAME | get NAME | run COMMAND [ARGS]"
cmd="$1"
shift
case "$cmd" in
    set) set_secret "$1" ;;
    get) get "$1" ;;
    run) run "$@" ;;
    *) die "unknown command: $cmd" ;;
esac
