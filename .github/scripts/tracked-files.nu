#!/usr/bin/env nu

# Prints the tracked files matching the pathspecs given as arguments
# that exist in the working tree. A file deleted but not yet committed
# is still in git's index, and a check handed its path fails on a file
# that is not there.

# nu-lint's language server resolves a relative `use` against the
# workspace root rather than this file's directory.
# nu-lint-ignore: nu_parse_error
use ../../.mise/format-table.nu interpreter

# The tracked files matching `pathspecs` that exist in the working tree.
export def tracked [...pathspecs: string]: nothing -> list<string> {
    git ls-files -z ...$pathspecs
    | split row (char nul)
    | where ($it | is-not-empty) and ($it | path exists)
}

# The tracked files without an extension whose shebang names one of
# `interpreters`, such as mise's file tasks, read as the format task
# reads a shebang.
export def tracked-scripts [...interpreters: string]: nothing -> list<string> {
    tracked
    | where ($it | path parse | get extension | is-empty)
    # A file that cannot be read fails with Nushell's own error.
    # nu-lint-ignore: catch_builtin_error_try
    | where (open --raw $it | interpreter) in $interpreters
}

# Runs `command` with `files` as its last arguments, as `xargs -r` does:
# not at all without files, since most tools given no paths walk the
# whole tree, and exiting 123 when the command fails.
export def --wrapped run-on [
    files: list<string> # the paths, passed last
    ...command: string # the command and its own arguments
]: nothing -> nothing {
    if ($files | is-empty) {
        return
    }

    try {
        ^($command | first) ...($command | skip 1) ...$files
    } catch {
        # The status is xargs', which no error a caller catches carries.
        # nu-lint-ignore: exit_only_in_main
        exit 123
    }
}

def main [
    ...pathspecs: string # git pathspecs; none matches every file
]: nothing -> nothing {
    for path in (tracked ...$pathspecs) {
        print $path
    }
}
