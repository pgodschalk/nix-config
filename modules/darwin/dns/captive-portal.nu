# Hands each network service's DNS back to the network, so a captive
# portal's sign-in page resolves, then takes it back once Enter or
# Ctrl-C is pressed. Lookups in between go to the network's resolver
# unencrypted. `captive-portal restore` only takes it back, after a run
# that was cut short. Run both with sudo: networksetup(8) needs root to
# change network settings once system-wide settings need an
# administrator password, which modules/darwin/security.nix sets.
#
# Environment: CAPTIVE_PORTAL_SERVICES and CAPTIVE_PORTAL_RESOLVERS, each
# the path of a JSON list.
#
# A networksetup that fails is meant to end the script with its status,
# and the launcher sets both variables, so their JSON cannot fail; the
# prompt's `try` is there for Ctrl-C.
#
# nu-lint-ignore-file: unhandled_external_error, catch_builtin_error_try

# The launcher's --include-path is what finds the module.
# nu-lint-ignore: nu_parse_error
use argv.nu

# The listed services this Mac has. networksetup's first line is a
# note, and a disabled service's name starts with an asterisk.
def services []: nothing -> list<string> {
    let present = (
        networksetup -listallnetworkservices
        | lines
        | skip 1
        | str replace --regex '^\*' ''
    )
    open $env.CAPTIVE_PORTAL_SERVICES | where $it in $present
}

# Points every listed service at the given servers; `empty` means the
# network's own.
def set-dns [...servers: string]: nothing -> nothing {
    for service in (services) {
        networksetup -setdnsservers $service ...$servers
    }
}

# The list of resolvers dnscrypt-proxy listens on.
def resolvers []: nothing -> list<string> {
    open $env.CAPTIVE_PORTAL_RESOLVERS
}

def restore []: nothing -> nothing {
    set-dns ...(resolvers)
    print "DNS goes through dnscrypt-proxy again."
}

# Read once: argv takes the arguments out of the environment.
let arguments = argv
if $arguments in [
    []
    [restore]
] and not (is-admin) {
    print --stderr "captive-portal changes network settings, which takes root: run it with sudo"
    exit 1
}

match $arguments {
    [] => {
        set-dns empty
        print "DNS now comes from the network, unencrypted."
        try { input "Sign in to the portal, then press Enter. " } catch { }
        restore
    }
    [restore] => { restore }
    _ => {
        print --stderr "usage: captive-portal [restore]"
        exit 2
    }
}
