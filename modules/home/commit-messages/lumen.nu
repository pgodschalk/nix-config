# lumen in the Appearance state's theme. lumen takes one of its
# built-in theme names and no theme file; every named theme fills the
# window with a ground of its own, while the two default themes leave it
# to the terminal, so each Variant takes the default for its side. It
# reads the theme once, at launch, so a running `lumen diff` keeps the
# one it started with.
#
# lumen and the state file are in the environment as LUMEN_WRAPPER_LUMEN
# and LUMEN_WRAPPER_STATE; a missing state file means dark.

# nu-launcher's --include-path puts argv.nu in reach; the linter has no
# such path.
# nu-lint-ignore: nu_parse_error
use argv.nu

def main []: nothing -> nothing {
    let arguments = argv
    let lumen = $env.LUMEN_WRAPPER_LUMEN
    let state = $env.LUMEN_WRAPPER_STATE
    hide-env LUMEN_WRAPPER_LUMEN LUMEN_WRAPPER_STATE
    let variant = try {
        open --raw $state | str trim
    } catch {
        "dark"
    }
    $env.LUMEN_THEME = if $variant == light {
        "default-light"
    } else {
        "default-dark"
    }
    exec $lumen ...$arguments
}
