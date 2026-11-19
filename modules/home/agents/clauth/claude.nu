# The `claude` of the terminal and of Zed's agent. A session runs
# through `clauth start`: on the work account in a repository with a
# remote on a work forge, on the personal account everywhere else, and
# along the fallback chain when the daemon runs.
#
# Claude Code is run unchanged for a command that starts no session, for
# a session that brings its own config directory (Orca's, Xcode's, a
# clauth session's tree), and while the account is not logged in.
#
# The three programs are store paths in the environment (see
# ../clauth.nix), so the caret runs a variable, and a malformed
# environment fails with Nushell's own error.
#
# nu-lint-ignore-file: remove_hat_not_builtin, catch_builtin_error_try,
# nu-lint-ignore-file: external_script_as_argument

# nu-launcher's --include-path puts argv.nu in reach; the linter has no
# such path.
# nu-lint-ignore: nu_parse_error
use argv.nu

# Claude Code's subcommands, as `claude --help` lists them, none of
# which starts a session here.
const SUBCOMMANDS = [
    agents
    attach
    auth
    auto-mode
    doctor
    gateway
    import
    install
    kill
    logs
    mcp
    plugin
    plugins
    purge
    respawn
    rm
    setup-token
    stop
    ultrareview
    update
    upgrade
]

# Whether these arguments run something other than a session: a
# subcommand as the first word that is no option, or a flag that only
# prints.
def starts-no-session [...arguments: string]: nothing -> bool {
    let command = (
        $arguments | where not ($it starts-with "-") | get --optional 0
    )
    let prints = $arguments | any {|a| $a in [--help -h --version -v] }
    $prints or $command in $SUBCOMMANDS
}

# Whether clauth's fallback chain can move a session on `account`: the
# daemon decides, and `clauth start --with-fallback` refuses an account
# outside the chain or a chain of one.
def can-follow [clauth: string, account: string]: nothing -> bool {
    let file = $env.HOME | path join .clauth profiles.toml
    let chain = if ($file | path exists) {
        open $file | get --optional fallback_chain | default []
    } else { [] }
    let daemon = do { ^$clauth daemon --status } | complete
    $account in $chain and ($chain | length) > 1 and $daemon.exit_code == 0
}

# The URLs of the working directory's git remotes, none outside a
# repository. `git` is a store path rather than a name on PATH, which
# the session would inherit.
def remote-urls [git: string]: nothing -> list<string> {
    let result = do { ^$git remote -v } | complete
    if $result.exit_code != 0 {
        return []
    }
    $result.stdout
    | lines
    | parse --regex '^\S+\s+(?<url>\S+)'
    | get url
    | uniq
}

# A remote URL as `host/path`, in lower case and without `.git`, from
# the scp form `user@host:path` as well as from a URL with a scheme.
def host-path [url: string]: nothing -> string {
    let scheme = $url =~ '^[a-z][a-z0-9+.-]*://'
    let bare = (
        $url | str replace --regex '^(?:[a-z][a-z0-9+.-]*://)?(?:[^@/]+@)?' ''
    )
    let joined = if $scheme {
        $bare | str replace --regex '^([^:/]+):[0-9]+/' '$1/'
    } else {
        $bare | str replace --regex '^([^:/]+):' '$1/'
    }
    $joined | str replace --regex \.git$ '' | str lowercase
}

# Whether a remote of the working directory's repository is on one of
# `forges`, each a host or a host with a leading path.
def on-work-forge [git: string, ...forges: string]: nothing -> bool {
    remote-urls $git
    | each {|url| host-path $url }
    | any {|path|
        $forges | any {|forge|
            $path == $forge or ($path | str starts-with $"($forge)/")
        }
    }
}

def main []: nothing -> nothing {
    let arguments = argv
    let claude = $env.CLAUTH_CLAUDE_CLAUDE
    let clauth = $env.CLAUTH_CLAUDE_CLAUTH
    let git = $env.CLAUTH_CLAUDE_GIT
    let managed = $env.CLAUTH_CLAUDE_CONFIG_DIR
    let forges = open $env.CLAUTH_CLAUDE_WORK_FORGES
    hide-env CLAUTH_CLAUDE_CLAUDE CLAUTH_CLAUDE_CLAUTH CLAUTH_CLAUDE_GIT
    hide-env CLAUTH_CLAUDE_CONFIG_DIR CLAUTH_CLAUDE_WORK_FORGES

    let config_dir = $env.CLAUDE_CONFIG_DIR?
    let own_dir = $config_dir not-in [null "" $managed]
    if $own_dir or (starts-no-session ...$arguments) {
        exec $claude ...$arguments
    }

    let account = if (on-work-forge $git ...$forges) { "Work" } else {
        "Personal"
    }
    let login = (
        $env.HOME | path join .clauth profiles $account config.toml
    )
    if not ($login | path exists) {
        print --stderr (
            $"claude: no clauth account '($account)' yet, so this "
            + "session runs on Claude Code's own login; run "
            + $"`clauth login ($account)`."
        )
        exec $claude ...$arguments
    }

    let follow = if (can-follow $clauth $account) { [--with-fallback] } else {
        []
    }

    # clauth gives the session a config directory of its own, and an
    # inherited one would pin it to that directory's login instead. It
    # starts `claude` by name, which would otherwise find this wrapper.
    hide-env --ignore-errors CLAUDE_CONFIG_DIR
    $env.PATH = $env.PATH | prepend ($claude | path dirname)
    exec $clauth start $account ...$follow -- ...$arguments
}
