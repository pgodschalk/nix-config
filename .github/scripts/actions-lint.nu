#!/usr/bin/env nu

# Lints the files of every language that names this check, the GitHub
# Actions workflows, with actionlint, which runs shellcheck over each
# `run:` block when shellcheck is on PATH: the flake's, as
# shell-lint.nu runs it. The actions' metadata and the Dependabot
# configuration are languages of their own, which actions-audit.nu
# audits and actionlint does not read.
# nu-lint's language server resolves a relative `use` against the
# workspace root rather than this file's directory.
# nu-lint-ignore: nu_parse_error
use languages.nu check-files
# nu-lint-ignore: nu_parse_error
use nix-tool.nu tool
# nu-lint-ignore: nu_parse_error
use tracked-files.nu run-on

const SELF = path self

def main []: nothing -> nothing {
    let shellcheck = tool shellcheck | path dirname
    with-env {PATH: ($env.PATH | prepend $shellcheck)} {
        run-on (check-files $SELF) (tool actionlint)
    }
}
