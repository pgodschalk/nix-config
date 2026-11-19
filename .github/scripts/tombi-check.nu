#!/usr/bin/env nu

# Runs tombi with the arguments given, `lint` or `format --check`, on
# every tracked TOML file: the flake's tombi, or with --from-path the
# one on PATH, which CI's setup-tombi installs at the flake's version.
# tombi skips a file its configuration excludes even when it is named,
# and says so only in a count, so the check fails on any it skips.
# nu-lint's language server resolves a relative `use` against the
# workspace root rather than this file's directory.
# nu-lint-ignore: nu_parse_error
use languages.nu check-files
# nu-lint-ignore: nu_parse_error
use nix-tool.nu tool

const SELF = path self

def --wrapped main [
    --from-path # run the tombi on PATH
    ...arguments: string # tombi's subcommand and its flags
]: nothing -> nothing {
    let tombi = if $from_path { "tombi" } else { tool tombi }
    let files = check-files $SELF ...$arguments
    if ($files | is-empty) {
        return
    }
    let result = ^$tombi ...$arguments ...$files | complete
    print --raw --no-newline $result.stdout
    print --stderr --raw --no-newline $result.stderr
    if $result.exit_code != 0 {
        exit 1
    }
    let skipped = $result.stdout + $result.stderr
    | parse --regex '(?m)^(?<count>\d+) files? skipped$'
    if ($skipped | is-not-empty) {
        print --stderr (
            "tombi-check.nu: tombi skips files its configuration excludes, "
            + "though a language that names this check holds them"
        )
        exit 1
    }
}
