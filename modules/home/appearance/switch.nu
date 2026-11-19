# Brings the followers in line with the Appearance state. Idempotent:
# activation runs it on every switch, appearance-set on every change. A
# follower that fails is reported and the rest still run; the exit
# status is then 1.
#
# Environment: STATE_FILE and LINKS, a JSON list with one record per
# follower: path, dark, light and copy.
#
# An external that fails inside `follow` is meant to end it, which its
# caller catches, and a LINKS that cannot be read is meant to end the
# script.
#
# nu-lint-ignore-file: unhandled_external_error, catch_builtin_error_try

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

# Makes the follower's path the file WANT, as a link or a copy, and
# returns whether it had to change anything.
def follow [follower: record, want: path]: nothing -> bool {
    let path = $follower.path
    if $follower.copy {
        if (cmp --silent $want $path | complete).exit_code == 0 {
            return false
        }
        ^mkdir --parents ($path | path dirname)
        # Renamed into place, so a source that cannot be read leaves the
        # copy that is there.
        let created = ^mktemp $"($path).XXXXXX"
        let tmp = $created | str trim --right --char "\n"
        try {
            install --mode=0644 $want $tmp
            ^mv --force $tmp $path
        } finally {
            ^rm --force $tmp
        }
    } else {
        let link = readlink $path | complete
        if (
            $link.exit_code == 0
            and ($link.stdout | str trim --right --char "\n") == $want
        ) {
            return false
        }
        ^mkdir --parents ($path | path dirname)
        ln --symbolic --force --no-dereference $want $path
    }
    true
}

# Tells every Helix of this user to reload its configuration, which it
# does on SIGUSR1. nixpkgs' hx is a wrapper that execs .hx-wrapped, a
# symlink: Linux names the process after the symlink, macOS after its
# target, hx.
def reload-helix []: nothing -> nothing {
    let listing = try {
        let uid = id -u
        ^ps -U ($uid | str trim) -o pid= -o ucomm=
    } catch {
        ""
    }
    let editors = $listing
    | parse --regex '(?m)^\s*(?<pid>\d+)\s+(?<name>.*?)\s*$'
    | where name in [hx .hx-wrapped]
    for editor in $editors {
        # The signal's number differs between Linux and macOS, so the
        # external, which takes its name, sends it. A process that has
        # gone by now is no error.
        # nu-lint-ignore: redundant_ignore
        ^kill -USR1 $editor.pid | complete | ignore
    }
}

# The script takes no arguments; reading them is what takes the
# launcher's variable out of every child's environment.
# nu-lint-ignore: redundant_ignore
argv | ignore

let mode = read-mode $env.STATE_FILE
mut changed = false
mut failed = false
for follower in (open --raw $env.LINKS | from json) {
    let want = if $mode == dark { $follower.dark } else { $follower.light }
    let result = try { follow $follower $want } catch { null }
    if $result == null {
        print --stderr $"appearance-switch: ($follower.path) not set to ($want)"
        $failed = true
    } else if $result {
        $changed = true
    }
}

if $changed {
    reload-helix
}

exit (if $failed { 1 } else { 0 })
