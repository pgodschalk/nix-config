#!/usr/bin/env nu

# Lints every tracked Markdown file with markdownlint-cli2, which reads
# ../../.markdownlint-cli2.jsonc and those beside the files. CI runs
# markdownlint-cli2-action, which bundles its markdownlint-cli2, on the
# same files.
#
#   markdown-lint.nu          lints the files with the flake's
#                             markdownlint-cli2
#   markdown-lint.nu outputs  prints them as the `globs` output that
#                             ci.yml's step adds to $GITHUB_OUTPUT and
#                             passes the action
# nu-lint's language server resolves a relative `use` against the
# workspace root rather than this file's directory.
# nu-lint-ignore: nu_parse_error
use languages.nu check-files
# nu-lint-ignore: nu_parse_error
use nix-tool.nu tool
# nu-lint-ignore: nu_parse_error
use tracked-files.nu run-on

const SELF = path self
const DELIMITER = "END_OF_GLOBS"

# The files, each with the `:` that makes markdownlint-cli2 take it as
# a path rather than a glob, so neither its ignores nor .gitignore
# leave it out.
def globs []: nothing -> list<string> {
    check-files $SELF | each {|file| $":($file)" }
}

def main []: nothing -> nothing {

    # nu-lint's language server misreads this call: it cannot
    # resolve the `use` that imports the command.
    # nu-lint-ignore: spread_list_to_external
    run-on (globs) (tool markdownlint-cli2)
}

# Prints the files as a multiline output, one to a line. No line can be
# the delimiter, since each starts with `:`.
def "main outputs" []: nothing -> nothing {
    print $"globs<<($DELIMITER)"
    for glob in (globs) {
        print $glob
    }
    print $DELIMITER
}
