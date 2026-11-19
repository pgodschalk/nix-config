# Usage: lfs-hook EVENT [ARG...]
#
# Git LFS's hook for EVENT in a repository that uses LFS but has no hook
# of its own for it. Git runs the repository's own hook after every
# hook in config, and `git lfs install` writes one that already calls
# git-lfs, so this one stands aside when that hook exists. Without
# pre-push the pointers are pushed and the objects are not.
#
# git-lfs is run with `exec`, so it reads git's own standard input and
# its exit status is the one git sees. The caret states that an
# external binary is meant.
#
# nu-lint-ignore-file: remove_hat_not_builtin
# nu-lint-ignore-file: default_empty_masks_missing

# nu-launcher's --include-path puts argv.nu in reach; the linter has no
# such path.
# nu-lint-ignore: nu_parse_error
use argv.nu

# What Nushell adds to the environment of a script, which git-lfs is not
# to inherit.
# Nushell refuses to hide CURRENT_FILE and FILE_PWD, so they pass.
const NUSHELL_VARIABLES = [NU_VERSION PROCESS_PATH]

# Whether test(1) holds for a path under a flag given without its dash:
# Nushell has no test for "the user may execute this", and `path type`
# does not follow a link.
def holds [flag: string, path: string]: nothing -> bool {
    (^'@test@' $"-($flag)" $path | complete).exit_code == 0
}

# The repository's common directory, empty outside a repository. Hooks
# and the LFS store live there, which in a linked worktree is not
# `--git-dir`.
#
# In a command of its own: after a `try` catches a failed capture, the
# externals that follow in the same block write to a pipe instead of the
# terminal.
# nu-lint-ignore: single_call_command
def common-directory []: nothing -> string {
    try {
        ^'@git@' rev-parse --git-common-dir | str trim --right --char "\n"
    } catch {
        ""
    }
}

def main []: nothing -> nothing {
    let arguments = argv
    let event = $arguments | get --optional 0 | default ""
    let rest = $arguments | skip 1
    let common_dir = common-directory
    hide-env --ignore-errors ...$NUSHELL_VARIABLES

    if ($common_dir | is-empty) or not (holds d $"($common_dir)/lfs") {
        return
    }
    if not (holds x $"($common_dir)/hooks/($event)") {
        exec '@gitLfs@' $event ...$rest
    }
}
