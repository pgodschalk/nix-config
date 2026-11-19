# ~/.claude as clauth reads it: a real directory holding a link to each
# entry of Claude Code's config directory, which comes in as
# CLAUTH_MIRROR_SOURCE. A real directory rather than one link to it, so
# that ~/.claude/CLAUDE.md is a link of its own, which the managed
# settings exclude as an ancestor's project memory without excluding the
# file it names (modules/shared/claude-code-policy.nix).
# The global state and the login stay out: clauth keeps those per
# account, seeding each session's global state from ~/.claude.json.
# Orca writes its agent hooks to ~/.claude/settings.json whatever
# CLAUDE_CONFIG_DIR says, and resolves the link before it writes, so
# they land in the managed settings.
#
# An entry already there that is neither such a link nor an empty
# directory is left in place and named. A failing removal or link ends
# the activation with Nushell's own error.
# nu-lint-ignore-file: unhandled_external_error, catch_builtin_error_try

const LEFT_OUT = [.claude.json .credentials.json]

# The login's keys in Claude Code's global state, which clauth keeps per
# account.
const ACCOUNT_KEYS = [oauthAccount primaryApiKey customApiKeyResponses]

# Makes `link` a link to `target`, replacing a stale link or an empty
# directory; whether it is one now.
def place [link: path, target: path]: nothing -> bool {
    let kind = $link | path type | default missing
    let replace = match $kind {
        missing => false
        symlink => {
            if (ls --all --long $link | get --optional 0.target) == $target {
                return true
            }
            true
        }
        dir => {
            ls --all $link | is-empty
        }
        _ => { return false }
    }
    if $replace {
        rm $link
    } else if $kind != missing {
        return false
    }
    ln -s $target $link
    true
}

# Gives ~/.claude.json the config directory's global state, without its
# login, while it holds no finished onboarding: a session seeded from a
# bare one asks for onboarding and the theme again. Keys it has already
# win, and once seeded clauth keeps it in step with the sessions. A file
# caught mid-write is left alone.
def seed-global [source: path, global: path]: nothing -> nothing {
    let existing = if ($global | path exists) {
        try {
            open --raw $global | from json
        } catch {
            return
        }
    } else {
        {}
    }
    if ($existing.hasCompletedOnboarding? | default false) {
        return
    }
    if not ($source | path exists) {
        return
    }
    let seeded = (
        open --raw $source
        | from json
        | reject --optional ...$ACCOUNT_KEYS
        | merge $existing
    )
    let temporary = $"($global).clauth-seed"
    $seeded | to json | save --force $temporary
    chmod 600 $temporary
    mv --force $temporary $global
}

def main []: nothing -> nothing {
    let source = $env.CLAUTH_MIRROR_SOURCE
    hide-env CLAUTH_MIRROR_SOURCE
    let mirror = $env.HOME | path join .claude

    if ($mirror | path type) == symlink {
        rm $mirror
    }
    mkdir $mirror

    let names = (
        ls --all $source
        | get name
        | path basename
        | where $it not-in $LEFT_OUT
    )
    for name in $names {
        let link = $mirror | path join $name
        if not (place $link ($source | path join $name)) {
            print --stderr $"clauth: left ($link) in place"
        }
    }

    # A link to an entry the config directory no longer has.
    let stale = (
        ls --all --long $mirror
        | where type == symlink
        | where ($it.target | str starts-with $"($source)/")
        | where not ($it.target | path exists)
    )
    for entry in $stale {
        rm $entry.name
    }

    seed-global ($source | path join .claude.json) (
        $env.HOME | path join .claude.json
    )
}
