# Xcode's clang-format on stdin, with a fallback style: `--style=file`
# where a `.clang-format` lies at or above the file, else LLVM's with a
# 4-space indent.

# nu-launcher's --include-path puts argv.nu in reach; the linter has no
# such path.
# nu-lint-ignore: nu_parse_error
use argv.nu

# Whether a `.clang-format` lies in this directory or one above it; for
# a file, in the directory it is in. The root is not looked in.
def has-config [start: path]: nothing -> bool {
    # `path type` alone calls a link to a directory a symlink.
    mut directory = if ($start | path expand | path type) == dir {
        $start
    } else {
        $start | path dirname
    }
    while $directory != / and ($directory | is-not-empty) {
        if ($directory | path join .clang-format | path exists) {
            return true
        }
        $directory = $directory | path dirname
    }
    false
}

# The one argument is the file's path, the working directory without
# one; anything after it is dropped.
def main []: nothing -> nothing {
    let given = argv | get --optional 0
    # Zed passes an absolute path. Helix passes the path from its own
    # directory and runs this in the file's, so a path that does not
    # resolve here is taken by its name.
    let file = if (
        ($given | is-empty) or ($env.PWD | path join $given | path exists)
    ) {
        $given
    } else {
        $given | path basename
    }
    # clang-format inherits this environment: nu's own variables for a
    # script are not for it.
    # Nushell refuses to hide CURRENT_FILE and FILE_PWD, so they pass.
    hide-env NU_VERSION PROCESS_PATH

    # Absolute, or the walk ends at an empty name.
    let start = if ($file | is-empty) {
        $env.PWD
    } else {
        $env.PWD | path join $file
    }
    let style = if (has-config $start) {
        "file"
    } else {
        {BasedOnStyle: LLVM, IndentWidth: 4, ColumnLimit: 80} | to json --raw
    }
    let assume = if ($file | is-empty) {
        []
    } else {
        [$"--assume-filename=($file)"]
    }
    exec /usr/bin/xcrun clang-format $"--style=($style)" ...$assume
}
