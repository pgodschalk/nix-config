# SnippetsLab's `lab`, run from the app bundle.
#
# Its path is in the environment (see ../snippetslab.nix).

# nu-launcher's --include-path puts argv.nu in reach; the linter has no
# such path.
# nu-lint-ignore: nu_parse_error
use argv.nu

def main []: nothing -> nothing {
    let arguments = argv
    let lab = $env.LAB_WRAPPER_LAB
    # lab inherits this environment: nu's own variables for a script and
    # the path are not for it.
    # Nushell refuses to hide CURRENT_FILE and FILE_PWD, so they pass.
    hide-env NU_VERSION PROCESS_PATH
    hide-env LAB_WRAPPER_LAB

    # The wrapper is on PATH whether or not the app is installed, so the
    # missing case is reported rather than left to a confusing "no such
    # file". 127 is the shell's own "command not found".
    if (/bin/test -x $lab | complete).exit_code != 0 {
        print --stderr (
            "lab: SnippetsLab is not installed "
            + "at /Applications/SnippetsLab.app"
        )
        exit 127
    }

    exec $lab ...$arguments
}
