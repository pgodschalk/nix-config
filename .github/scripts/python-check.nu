#!/usr/bin/env nu

# Lints or format-checks every tracked Python file with ruff, which
# reads ../../ruff.toml as the editors' ruff server does: the flake's
# ruff, or with --from-path the one on PATH, which CI's ruff-action
# installs at the flake's version. The files are passed by name, so
# ruff's default excludes, such as dist/, leave none of them out.
# nu-lint's language server resolves a relative `use` against the
# workspace root rather than this file's directory.
# nu-lint-ignore: nu_parse_error
use languages.nu check-files
# nu-lint-ignore: nu_parse_error
use nix-tool.nu tool
# nu-lint-ignore: nu_parse_error
use tracked-files.nu run-on

const SELF = path self

# Usage: python-check.nu lint|format [--from-path]
def main []: nothing -> nothing {
    print --stderr "usage: python-check.nu lint|format [--from-path]"
    exit 2
}

# The ruff to run.
def ruff [from_path: bool]: nothing -> string {
    if $from_path { "ruff" } else { tool ruff }
}

# ruff check.
def "main lint" [
    --from-path # run the ruff on PATH
]: nothing -> nothing {
    run-on (check-files $SELF lint) (ruff $from_path) check
}

# ruff format --check.
def "main format" [
    --from-path # run the ruff on PATH
]: nothing -> nothing {
    run-on (check-files $SELF format) (ruff $from_path) format --check
}
