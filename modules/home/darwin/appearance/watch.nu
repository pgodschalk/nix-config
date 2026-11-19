# The Mac's Appearance state writer. Polling, because the Appearance
# change is a distributed notification that no shell tool can wait on
# and it writes nothing to disk: cfprefsd keeps the value in memory,
# which also rules out launchd's WatchPaths.
#
# A resident loop rather than a repeating one-shot: launchd throttles a
# job that exits to roughly one launch per ten seconds.

# The launcher's --include-path is what finds the module.
# nu-lint-ignore: nu_parse_error
use argv.nu

# The script takes no arguments; reading them is what takes the
# launcher's variable out of every child's environment.
# nu-lint-ignore: redundant_ignore
argv | ignore

loop {

    # macOS leaves AppleInterfaceStyle unset in Light Mode, so the exit
    # status is the signal rather than the output.
    let style = /usr/bin/defaults read -g AppleInterfaceStyle | complete
    let mode = if $style.exit_code == 0 { "dark" } else { "light" }
    # appearance-set reports its own failure; the next round retries.
    try { appearance-set $mode }
    sleep 1sec
}
