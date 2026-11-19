# The pkl CLI keeps its package cache in ~/.pkl/cache whatever
# XDG_CACHE_HOME says, so every subcommand that takes --cache-dir gets
# one under the XDG cache. A later --cache-dir, such as the one pkl-lsp
# passes to download-package, wins.
#
# pkl and the XDG cache's default are in the environment (see
# ../pkl.nix).

# nu-launcher's --include-path puts argv.nu in reach; the linter has no
# such path.
# nu-lint-ignore: nu_parse_error
use argv.nu

# The subcommands that take --cache-dir.
const CACHED = [eval test repl download-package run]

# The commands whose subcommands take it, and those subcommands.
const PARENTS = [project analyze]
const CACHED_UNDER_PARENT = [resolve package imports]

def main []: nothing -> nothing {
    let arguments = argv
    let pkl = $env.PKL_WRAPPER_PKL
    let cache_home = $env.XDG_CACHE_HOME?
    | default --empty $env.PKL_WRAPPER_CACHE_HOME
    # pkl inherits this environment, and a Pkl program reads it through
    # `env:`: nu's own variables for a script and the two values are not
    # for it.
    # Nushell refuses to hide CURRENT_FILE and FILE_PWD, so they pass.
    hide-env NU_VERSION PROCESS_PATH
    hide-env PKL_WRAPPER_PKL PKL_WRAPPER_CACHE_HOME

    # pkl's help and usage errors draw fixed truecolor where the
    # terminal offers it and the 16 palette colours where it does not.
    # On a terminal only: a Pkl program reads both variables through
    # `env:`.
    if (is-terminal --stdout) or (is-terminal --stderr) {
        hide-env --ignore-errors COLORTERM
        $env.TERM = "xterm"
    }

    # How many leading words name the subcommand the flag follows.
    let words = if $arguments.0? in $CACHED {
        1
    } else if (
        $arguments.0? in $PARENTS and $arguments.1? in $CACHED_UNDER_PARENT
    ) {
        2
    } else {
        0
    }
    let flag = if $words > 0 {
        ["--cache-dir" $"($cache_home)/pkl"]
    } else {
        []
    }
    (
        exec $pkl ...($arguments | take $words) ...$flag
            ...($arguments | skip $words)
    )
}
