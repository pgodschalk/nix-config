# This host's Appearance state writer: reads the Mac's stream from the
# loopback end of its Rex forward and hands each line to appearance-set.
# While no Mac is connected the forward refuses or closes at once, and
# the state keeps its last value.
#
# The Mac repeats its value as a heartbeat, so a connection silent for
# READ_TIMEOUT seconds is dead without having closed: it is dropped and
# reopened at once, and the value sent on connecting resyncs the state.
#
# A background job holds each connection and sends its lines to this
# one's mailbox, where the wait for the next message is the timeout.
# Messages carry the connection's number as their tag, so one a dropped
# connection still sends is never read as the next one's.
#
# Environment: PORT, READ_TIMEOUT and BACKOFF_MAX (seconds).

# The launcher's --include-path is what finds the module.
# nu-lint-ignore: nu_parse_error
use argv.nu

# The script takes no arguments; reading them is what takes the
# launcher's variable out of every child's environment.
# nu-lint-ignore: redundant_ignore
argv | ignore

let port = $env.PORT | into int
let read_timeout = $env.READ_TIMEOUT | into int
let backoff_max = $env.BACKOFF_MAX | into int
let main = job id
mut delay = 1
mut connection = 0
loop {
    $connection += 1
    let tag = $connection
    # Drops what a connection that was dropped sent after its last read.
    job flush
    # The connection's end, a refused one included, reaches the mailbox
    # as `{closed: true}`, each line before it as `{line: …}`.
    let reader = job spawn {
        try {
            for line in (
                # socat's stderr is dropped, which silences a refused
                # connection.
                # nu-lint-ignore: ignore_over_dev_null
                socat -u $"TCP:127.0.0.1:($port)" - err> /dev/null
                | lines
            ) {
                {line: $line} | job send --tag $tag $main
            }
        }
        {closed: true} | job send --tag $tag $main
    }
    mut delivered = false
    mut silent = false
    loop {
        # `job recv` fails when its timeout passes with no message.
        let message = try {
            job recv --tag $tag --timeout ($read_timeout * 1sec)
        } catch {
            null
        }
        if $message == null {
            $silent = true
            # A connection that closes at this moment has ended its job.
            try { job kill $reader }
            break
        }
        if ($message.closed? | default false) {
            break
        }
        if $message.line in [dark light] {
            if not $delivered {
                print --stderr "connected to the Mac's Appearance stream"
                $delivered = true
            }
            $delay = 1
            try { appearance-set $message.line } catch {
                print --stderr $"appearance-set ($message.line) failed"
            }
        } else {
            print --stderr "ignoring a line that is neither dark nor light"
        }
    }
    if $silent {
        print --stderr $"stream silent for ($read_timeout)s; reconnecting"
        continue
    }
    if $delivered {
        print --stderr "stream closed; keeping the last Appearance state"
    }

    sleep ($delay * 1sec)
    $delay = [
        ($delay * 2)
        $backoff_max
    ] | math min
}
