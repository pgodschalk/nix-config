# Orca runs gh and glab by name, so the Nushell wrappers that fetch
# their tokens from 1Password never apply; the secret cache's copy
# stands in, of the fnox secret the host map names for the host.
#
# The token is one environment variable that the CLI sends to whichever
# host it talks to, so the host is resolved the way the CLI resolves it:
# --hostname, then the host variable, then for glab the repository's
# remote, which is all Orca gives for a local clone. A host the map
# lacks gets no token rather than another host's.
#
# gh sends its token to github.com alone. glab sends it to whichever
# host a variable, the remote or an argument names, so for glab the
# resolved host is pinned and an argument naming another host gets no
# token.
#
# The settings file the launcher names in ORCA_FORGE_SETTINGS holds the
# tool, its token and host variables, its default host, whether it
# follows the remote, the real CLI, secret-cache and the host map. The
# CLI's own arguments come from nu-launcher (pkgs/lib/nu-launcher.nix)
# through argv.nu, never on this script's command line: Nushell parses
# that line as source, and an argument such as `true` or `null` fails
# there.
#
# No pattern here uses `.`, which stops at a newline an argument may
# hold: text is cut at literal separators or at a character class.
#
# The caret states that an external is meant, a builtin that fails is to
# end the script, a separator stays quoted and is searched for as the
# literal it is, and the text a helper cuts is an argument rather than
# piped in. The chain that reads an argument is ordered tests of several
# values, which no `match` on one of them states, and an unset variable
# is meant to read as an empty one.
#
# nu-lint-ignore-file: remove_hat_not_builtin, catch_builtin_error_try
# nu-lint-ignore-file: string_may_be_bare, contains_to_regex_op
# nu-lint-ignore-file: positional_to_pipeline, if_else_chain_to_match
# nu-lint-ignore-file: default_empty_masks_missing

# argv.nu is on nu-launcher's --include-path, which the linter lacks.
# nu-lint-ignore: nu_parse_error
use argv.nu

# What Nushell sets for a script and after an external that fails, which
# is not the CLI's to inherit.
# Nushell refuses to hide CURRENT_FILE and FILE_PWD, so they pass.
const OWN_VARIABLES = [LAST_EXIT_CODE PROCESS_PATH]

# The long flags of glab whose value is free text.
const TEXT_FLAGS = [
    --hostname
    --description
    --title
    --message
    --milestone
    --field
    --raw-field
    --form
    --header
    --input
    --notes
    --label
    --template
    --placeholder
    --jq
    --name
]

# The short flags of glab whose value is free text.
const SHORT_TEXT_FLAGS = [
    -d
    -t
    -m
    -f
    -F
    -n
    -l
]

# The text before the first separator: all of it when it has none.
def before [text: string, separator: string]: nothing -> string {
    $text | split row --number 2 $separator | first
}

# The text after the first separator: all of it when it has none.
def after [text: string, separator: string]: nothing -> string {
    $text | split row --number 2 $separator | last
}

# A variable's value: empty for one that is unset, which reads the same
# here as one set to nothing.
def variable [name: string]: nothing -> string {
    $env | get --optional $name | default ""
}

# The host a URL or scp-style remote names: empty for anything else,
# `invalid` for one that is no plain hostname.
#
# The authority ends at the first / ? or #, and userinfo at its last @:
# cut in any other order, a remote such as
# https://evil.example/@gitlab.com/x reads as gitlab.com.
def url-host [url: string]: nothing -> string {
    let named = if ($url | str contains "://") {
        let authority = after $url "://"
        | split row --regex '[/?#]' --number 2
        | first
        before ($authority | split row "@" | last) ":"
    } else if ($url | str contains ":") {
        let authority = before $url ":"
        if ($authority | str contains "/") {
            ""
        } else {
            $authority | split row "@" | last
        }
    } else {
        ""
    }
    if $named =~ '[^A-Za-z0-9.-]' { "invalid" } else { $named }
}

# The first segment of HOST/OWNER/REPO, which a dot tells from a group's
# name; empty for a path of fewer segments or any other first segment.
def path-host [path: string]: nothing -> string {
    if ($path | split row "/" | length) < 3 {
        return ""
    }
    let first = before $path "/"
    let plain = not (
        ($first | str starts-with ".") or ($first | str ends-with ".")
        or $first =~ '[^A-Za-z0-9.-]'
    )
    if $plain and ($first | str contains ".") { $first } else { "" }
}

# The host a --repo value names: a URL's or remote's, or a path's.
def repo-host [value: string]: nothing -> string {
    if ($value | str contains ":") {
        url-host $value
    } else {
        path-host $value
    }
}

# The host a positional argument names. A colon alone makes no remote of
# one: a label or a title has colons too.
def positional-host [value: string]: nothing -> string {
    let remote = ($value | str contains "@") and (
        after $value "@" | str contains ":"
    )
    if $remote or ($value | str contains "://") {
        url-host $value
    } else {
        path-host $value
    }
}

# The host --hostname gives before any `--`, the last one winning; empty
# without the flag.
def flag-host [...arguments: string]: nothing -> string {
    mut host = ""
    mut previous = ""
    for argument in $arguments {
        if $argument == "--" {
            break
        }
        if $previous == "--hostname" {
            $host = $argument
        }
        if ($argument | str starts-with "--hostname=") {
            $host = after $argument "="
        }
        $previous = $argument
    }
    $host
}

# The host an argument sends the request to, when it is another one than
# `host`: a repository or a positional that names a host, or an API
# host. Empty when none does; the last one when several do.
#
# What a flag takes as free text is passed over, so a URL in a
# description costs no token; that a flag takes a value is known only
# for the flags listed, and what follows any other is read as a
# positional.
def host-elsewhere [arguments: list<string>, host: string]: nothing -> string {
    mut elsewhere = ""
    mut expect = ""
    mut positional_only = false
    for argument in $arguments {
        mut takes = $expect
        $expect = ""
        # A flag is no flag's value, so `-f -R …` still reads -R.
        let flag = ($argument | str starts-with "-") and (
            $argument | str length
        ) > 1
        if $flag and $takes == "text" and not $positional_only {
            $takes = ""
        }
        mut named = ""
        if $takes == "text" {
            continue
        } else if $takes == "repo" {
            $named = repo-host $argument
        } else if $takes == "api" {
            $named = before $argument ":"
        } else if $positional_only {
            $named = positional-host $argument
        } else if $argument == "--" {
            $positional_only = true
        } else if ($argument | str starts-with "--repo=") or (
            $argument | str starts-with "--head="
        ) {
            $named = repo-host (after $argument "=")
        } else if $argument in [--repo --head] {
            $expect = "repo"
        } else if ($argument | str starts-with "--api-host=") {
            $named = before (after $argument "=") ":"
        } else if $argument == "--api-host" {
            $expect = "api"
        } else if $argument in $TEXT_FLAGS {
            $expect = "text"
        } else if ($argument | str starts-with "--") {
            # Any other long flag names no host.
        } else if $flag and ($argument | str contains "R") {
            # A cluster of short flags with R in it ends in --repo's.
            let value = after $argument "R"
            let value = if ($value | str starts-with "=") {
                $value | str substring 1..
            } else {
                $value
            }
            if ($value | is-empty) {
                $expect = "repo"
            } else {
                $named = repo-host $value
            }
        } else if $argument in $SHORT_TEXT_FLAGS {
            $expect = "text"
        } else if ($argument | str starts-with "-") {
            # Any other short flag, or a lone dash, names no host.
        } else {
            $named = positional-host $argument
        }
        if ($named | is-not-empty) and $named != $host {
            $elsewhere = $named
        }
    }
    $elsewhere
}

# The host of the repository's remote, empty outside a repository or
# without git. get-url, so an insteadOf rewrite names the host git talks
# to.
def remote-host []: nothing -> string {
    let remote = try {
        ^git remote get-url origin | complete
    } catch {
        {exit_code: 1, stdout: ""}
    }
    if $remote.exit_code != 0 {
        return ""
    }
    url-host ($remote.stdout | str trim --right --char "\n")
}

# Resolves the host, puts its token in the token variable or leaves the
# CLI without one, and replaces this process with the real CLI.
def main []: nothing -> nothing {
    # Before any external runs, so that none inherits the launcher's
    # variables.
    let arguments = argv
    let settings = open --raw $env.ORCA_FORGE_SETTINGS | from json
    hide-env ORCA_FORGE_SETTINGS
    let token_var = $settings.tokenVar
    let host_var = $settings.hostVar
    let tool = $settings.tool

    # glab's token is the map's alone: an inherited one belongs to no
    # host this script resolved.
    if $settings.followsRemote {
        hide-env --ignore-errors $token_var
    }

    mut host = flag-host ...$arguments

    # A bare `auth status` probes every configured host with the one
    # token, so it is narrowed to the host the token belongs to.
    let narrow = ($host | is-empty) and (
        $arguments | take 2
    ) == [auth status]

    if ($host | is-empty) {
        $host = variable $host_var
    }
    if $settings.followsRemote {
        if ($host | is-empty) {
            $host = variable GL_HOST
        }
        # glab takes a URL for either variable.
        if ($host | str contains "://") {
            $host = url-host $host
        }
        if ($host | is-empty) {
            $host = remote-host
        }
    }
    if ($host | is-empty) {
        $host = $settings.defaultHost
    }
    let host = $host

    let arguments = if $narrow {
        $arguments | append [--hostname $host]
    } else {
        $arguments
    }

    mut elsewhere = ""
    if $settings.followsRemote {
        # Each of these names a host of its own to send the token to.
        hide-env --ignore-errors GL_HOST GITLAB_API_HOST GITLAB_URI
        load-env {$host_var: $host}
        $elsewhere = host-elsewhere $arguments $host
    }

    if ($elsewhere | is-not-empty) {
        hide-env --ignore-errors $token_var
        print --stderr (
            $"($tool): an argument names ($elsewhere), not ($host);"
            + " no token"
        )
    } else if (variable $token_var | is-empty) {
        let profile = $settings.hosts | get --optional $host
        if $profile == null {
            print --stderr $"($tool): no secret-cache entry for ($host)"
        } else {
            # secret-cache's own messages go to stderr as they are.
            let token = try {
                ^$settings.secretCache $profile $token_var
                | str trim --right --char "\n"
            } catch {
                ""
            }
            if ($token | is-empty) {
                print --stderr (
                    $"($tool): no token for ($host); fetch it once,"
                    + " approving 1Password's prompt, with:"
                    + $" secret-cache --warm ($profile) ($token_var)"
                )
            } else {
                load-env {$token_var: $token}
            }
        }
    }

    hide-env --ignore-errors ...$OWN_VARIABLES
    exec $settings.real ...$arguments
}
