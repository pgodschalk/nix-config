# shellcheck shell=bash

# The builder of the nu-launcher check (test.nix).
set -euo pipefail

expect() {
  if [[ $1 != "$2" ]]; then
    printf 'nu-launcher: %s\n  expected: %s\n  actual:   %s\n' \
      "$3" "$2" "$1" >&2
    exit 1
  fi
}

# shellcheck disable=SC2016 # `$env.HOME` stays literal on purpose:
# nu must not expand it either.
output=$(
  echo-args true null 1.5 '(1 + 1)' '$env.HOME' -x --flag=v "" "two words"
)
# shellcheck disable=SC2016 # the same literal, as nu prints it.
expected='["true", "null", "1.5", "(1 + 1)", "$env.HOME", '
expected+='-x, "--flag=v", "", "two words"]'
expect "$(sed -n 1p <<<"$output")" "$expected" \
  "arguments arrive as strings, in order"
expect "$(sed -n 2p <<<"$output")" 0 "no launcher variable reaches a child"

output=$(echo-args)
expect "$(sed -n 1p <<<"$output")" '[]' "no arguments is an empty list"

touch "${out:?}"
