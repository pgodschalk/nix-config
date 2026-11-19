# One connection's stream of the Appearance state: its value now, then
# one line at each change, and the value again every HEARTBEAT seconds
# so the client can tell a silent connection from a dead one. socat runs
# it per connection with the socket on stdin and stdout.
#
# The client never writes, so a background job that drains stdin ends
# only at end of file, when the client has gone; a write alone would
# notice that only at the next line. The one-second wait for that job's
# message is the poll interval.
#
# Environment: STATE_FILE, HEARTBEAT (seconds).

# The launcher's --include-path is what finds the module.
# nu-lint-ignore: nu_parse_error
use argv.nu

# The Appearance state: light when the state file's first line says so,
# dark for anything else and for a file that cannot be read.
def read-mode [state_file: path]: nothing -> string {
    let light = try {
        (
            open --raw $state_file
            | decode utf-8
            | lines
            | first
        ) =~ '^[ \t]*light[ \t]*$'
    } catch {
        false
    }
    if $light { "light" } else { "dark" }
}

# The script takes no arguments; reading them is what takes the
# launcher's variable out of every child's environment.
# nu-lint-ignore: redundant_ignore
argv | ignore

let heartbeat = $env.HEARTBEAT | into int
let main = job id

# cat inherits the socket as its stdin. A cat that cannot start reads as
# a client that has gone, so the connection closes at once.
job spawn {
    # nu-lint-ignore: ignore_over_dev_null
    try { cat out> /dev/null }
    "gone" | job send $main
}

mut last = ""
mut quiet = 0
loop {
    let mode = read-mode $env.STATE_FILE
    if $mode != $last or $quiet >= $heartbeat {
        print $mode
        $last = $mode
        $quiet = 0
    }

    # `job recv` fails when its timeout passes with no message.
    let gone = try { (job recv --timeout 1sec) == gone } catch { false }
    if $gone {
        exit 0
    }
    $quiet += 1
}
