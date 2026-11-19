#!/usr/bin/env nu

# Audits the files of every language that names this check, the
# workflows, the actions' metadata and the Dependabot configuration,
# with zizmor. CI's zizmor-action audits the same files and runs its
# online audits as well, with the workflow's token; here they run only
# where GH_TOKEN is set. A finding at any severity fails the check, and
# so does a file zizmor cannot parse, which it would otherwise skip
# with a warning; ../zizmor.yml holds the audits' settings.
#
#   actions-audit.nu          audits the files with the flake's zizmor
#   actions-audit.nu outputs  prints them as the `inputs` output that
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
const CONFIG = path self ../zizmor.yml

def main []: nothing -> nothing {
    run-on (check-files $SELF) (tool zizmor) --config $CONFIG --strict-collection
}

# Prints the files on one line, separated by spaces, which zizmor-action
# splits as the shell splits an unquoted word. A path that splitting or
# globbing would change fails here instead.
def "main outputs" []: nothing -> nothing {
    let files = check-files $SELF
    let unsafe = $files | where $it =~ '[\s*?\[]'
    if ($unsafe | is-not-empty) {
        print --stderr (
            "actions-audit.nu: zizmor-action cannot take these paths:\n"
            + ($unsafe | str join "\n")
        )
        exit 1
    }
    print $"inputs=($files | str join ' ')"
}
