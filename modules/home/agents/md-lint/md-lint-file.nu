# The Markdown hook for a harness that has no Claude Code hooks: the
# file comes as the argument, relative to the working directory, and the
# report goes to stdout for the harness to hand to its model. Exits as
# the hook does: 0 when the file is clean or not Markdown, 2 with a
# report, and 2 on a usage error.
#
# The hook is a store path in the environment (see ../md-lint.nix), so
# the caret runs a variable.
# nu-lint-ignore-file: remove_hat_not_builtin

# nu-launcher's --include-path puts argv.nu in reach; the linter has no
# such path.
# nu-lint-ignore: nu_parse_error
use argv.nu

def main []: nothing -> nothing {
    let arguments = argv
    let hook = $env.MD_LINT_FILE_HOOK
    hide-env MD_LINT_FILE_HOOK
    if ($arguments | length) != 1 {
        print --stderr "usage: md-lint-file PATH"
        exit 2
    }
    let event = {
        tool_input: {
            file_path: ($arguments | first)
        }
    } | to json
    let result = $event | ^$hook | complete
    print --raw --no-newline $result.stderr
    exit $result.exit_code
}
