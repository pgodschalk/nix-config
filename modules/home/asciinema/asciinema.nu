# asciinema's credential is its install ID, which it reads from a file
# alone and creates at random when there is none. Every run gets a
# private state directory that lives as long as the run, so no ID stays
# on disk and none is made up. The commands that send the ID to the
# server find it there, read from 1Password through fnox; the rest find
# the directory empty and never ask.
#
# asciinema and fnox are store paths in the environment (see
# ../asciinema.nix), so the caret runs a variable. The one error made
# here is about run-time state rather than any span of this source.
#
# nu-lint-ignore-file: remove_hat_not_builtin, add_label_to_error

# nu-launcher's --include-path puts argv.nu in reach; the linter has no
# such path.
# nu-lint-ignore: nu_parse_error
use argv.nu

# The commands that send the install ID to the server.
const ID_COMMANDS = [upload auth stream session]

# Whether these arguments name a command that sends the install ID.
# asciinema accepts any unambiguous prefix of a command's name, so the
# first word that is no option is matched as one.
def needs-id [...arguments: string]: nothing -> bool {
    let command = $arguments
    | where not ($it starts-with "-")
    | get --optional 0
    (
        ($command | is-not-empty)
        and ($ID_COMMANDS | any { $in starts-with $command })
    )
}

# Puts the install ID it is given into the state directory, in a file
# only the user can read. An empty one is fnox's failure to read it.
def write-install-id [state: path]: string -> nothing {
    let id = $in
    if ($id | is-empty) {
        let message = (
            "asciinema: could not read the install ID "
            + "from 1Password"
        )
        error make --unspanned {msg: $message}
    }
    # mktemp makes the file private before the ID is in it. main catches
    # a failing `save` or `mv`.
    let file = mktemp --tmpdir-path $state install-id.XXXXXX
    # nu-lint-ignore: catch_builtin_error_try
    $id | save --raw --force $file
    # nu-lint-ignore: catch_builtin_error_try
    mv $file ($state | path join install-id)
}

# asciinema runs as a child rather than through `exec`, so the state
# directory goes when it ends, however it ends. A signal that ends this
# script rather than asciinema leaves the directory behind.
def main []: nothing -> nothing {
    let arguments = argv
    let asciinema = $env.ASCIINEMA_WRAPPER_ASCIINEMA
    let fnox = $env.ASCIINEMA_WRAPPER_FNOX
    # asciinema inherits this environment: nu's own variables for a
    # script and the two store paths are not for it.
    # Nushell refuses to hide CURRENT_FILE and FILE_PWD, so they pass.
    hide-env NU_VERSION PROCESS_PATH
    hide-env ASCIINEMA_WRAPPER_ASCIINEMA ASCIINEMA_WRAPPER_FNOX

    let tmp = $env.TMPDIR? | default --empty /tmp
    let state = mktemp --directory --tmpdir-path $tmp asciinema.XXXXXX
    # The status is asciinema's own, the shell's 128 plus the signal
    # that ended it, or 1 for any other error, whose message is printed.
    let status = try {
        if (needs-id ...$arguments) {
            try {
                ^$fnox get --profile asciinema ASCIINEMA_INSTALL_ID
            } catch { "" }
            | str trim --right --char "\n"
            | write-install-id $state
        }
        with-env {ASCIINEMA_STATE_HOME: $state} { ^$asciinema ...$arguments }
        0
    } catch {|error|
        match $error.exit_code? {
            null => {
                print --stderr $error.msg
                1
            }
            $code if $code < 0 => (128 - $code)
            $code => $code
        }
    }
    try { rm --recursive --force $state }
    exit $status
}
