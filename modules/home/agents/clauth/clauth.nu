# The `clauth` on PATH. clauth draws fixed colours, a dark theme with a
# ground of its own, and has no setting for the terminal's palette, so
# its dashboard and tables run through recolour, which writes each
# colour as the nearest palette slot and leaves the ground to the
# terminal. A session (`start`, `resume`) runs Claude Code inside, whose
# own theme recolour would repaint, and the daemon and MCP server have
# no terminal: those run clauth as it is.
#
# Both programs are store paths in the environment (see ../clauth.nix),
# so the caret runs a variable.
# nu-lint-ignore-file: remove_hat_not_builtin

# nu-launcher's --include-path puts argv.nu in reach; the linter has no
# such path.
# nu-lint-ignore: nu_parse_error
use argv.nu

const AS_IS = [start resume mcp daemon]

def main []: nothing -> nothing {
    let arguments = argv
    let clauth = $env.CLAUTH_WRAPPER_CLAUTH
    let recolour = $env.CLAUTH_WRAPPER_RECOLOUR
    hide-env CLAUTH_WRAPPER_CLAUTH CLAUTH_WRAPPER_RECOLOUR
    let command = (
        $arguments | where not ($it starts-with "-") | get --optional 0
    )
    if $command in $AS_IS {
        exec $clauth ...$arguments
    }
    exec $recolour $clauth ...$arguments
}
