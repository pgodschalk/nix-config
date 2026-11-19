# Xcode's swift-format, defaulted to a 4-space indent. The injected
# configuration is a fallback, supplied only when no `.swift-format`
# exists at or above the file; `swift-format format -` finds one from
# the working directory even when reading stdin.

# nu-launcher's --include-path puts argv.nu in reach; the linter has no
# such path.
# nu-lint-ignore: nu_parse_error
use argv.nu

# Whether a `.swift-format` lies in this directory or one above it; for
# a file, in the directory it is in. The root is not looked in.
def has-config [start: path]: nothing -> bool {
    # `path type` alone calls a link to a directory a symlink.
    mut directory = if ($start | path expand | path type) == dir {
        $start
    } else {
        $start | path dirname
    }
    while $directory != / and ($directory | is-not-empty) {
        if ($directory | path join .swift-format | path exists) {
            return true
        }
        $directory = $directory | path dirname
    }
    false
}

# The one argument is the file's path, the working directory without
# one; anything after it is dropped.
def main []: nothing -> nothing {
    let file = argv | get --optional 0
    # swift-format inherits this environment: nu's own variables for a
    # script are not for it.
    # Nushell refuses to hide CURRENT_FILE and FILE_PWD, so they pass.
    hide-env NU_VERSION PROCESS_PATH

    # Absolute, or the walk ends at an empty name.
    let start = if ($file | is-empty) {
        $env.PWD
    } else {
        $env.PWD | path join $file
    }
    let fallback = if (has-config $start) {
        []
    } else {
        let configuration = {
            version: 1
            indentation: {spaces: 4}
        }
        | to json --raw
        ["--configuration" $configuration]
    }
    exec /usr/bin/xcrun swift-format format ...$fallback -
}
