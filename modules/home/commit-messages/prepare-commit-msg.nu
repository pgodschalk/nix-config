# Usage: prepare-commit-msg MESSAGE-FILE [SOURCE [SHA]]
#
# git's prepare-commit-msg hook: puts a drafted message at the top of
# MESSAGE-FILE when the commit has none yet. Git runs the repository's
# own hook after it.
#
# The caret states that an external binary is meant, no source and an
# empty one are the same, and a draft that cannot be written is a line
# on stderr while the commit goes on.
#
# nu-lint-ignore-file: remove_hat_not_builtin, error_make_for_non_fatal
# nu-lint-ignore-file: default_empty_masks_missing

# nu-launcher's --include-path puts argv.nu in reach; the linter has no
# such path.
# nu-lint-ignore: nu_parse_error
use argv.nu

# Whether the file already holds a message, for clients that leave the
# source empty while still supplying one, Zed among them.
#
# Everything from git's scissors line onwards is cut first: with
# commit.verbose git appends the staged diff below it, and those lines
# are not comments, so the test would see `diff --git a/...` and
# silently stop generating for every commit.
def has-message [file: path]: nothing -> bool {
    let text = try {
        open --raw $file | into binary | decode utf-8
    } catch {
        ""
    }
    $text
    | lines
    | take until { $in =~ '^# -+ >8 -+$' }
    | any { $in !~ '^(#|[[:space:]]*$)' }
}

# Prepended, so the editor still shows git's status summary below. A
# file that cannot be written leaves the commit without a draft.
def prepend [file: path, draft: string]: nothing -> nothing {
    let original = try {
        open --raw $file | into binary
    } catch {
        0x[]
    }
    try {
        [
            ($"($draft)\n" | into binary)
            $original
        ]
        | bytes collect
        | save --raw --force $"($file).lumen"
        mv --force $"($file).lumen" $file
    } catch {
        print --stderr "commit message: could not write the draft; skipping"
    }
}

# The drafted message, or an empty string when there is none; the draft
# script says why on stderr.
#
# `git`, not lumen's auto-detection, which in a colocated repository can
# pick jj and draft from its working-copy commit rather than from what
# is staged.
#
# In a command of its own: after a `try` catches a failed capture, the
# externals that follow in the same block write to a pipe instead of the
# terminal.
# nu-lint-ignore: single_call_command
def draft [profile: string]: nothing -> string {
    try {
        ^'@draftScript@' git $profile | str trim --right --char "\n"
    } catch {
        ""
    }
}

def main []: nothing -> nothing {
    let arguments = argv
    let file = $arguments | first
    # git's commit source: "message" (-m/-F), "template", "merge",
    # "squash" or "commit" (-c/-C/--amend). Any of them means a message
    # already exists; empty means a bare `git commit`.
    let source = $arguments | get --optional 1 | default ""

    # Generating costs a network round trip and may raise a Touch ID
    # prompt, so only ever from a terminal.
    let wanted = (
        ($source | is-empty)
        and not (has-message $file)
        and (is-terminal --stderr)
    )
    if $wanted {
        # From git config rather than the environment, so it follows the
        # repository: a hook launched by a GUI has no shell context.
        let profile = (
            ^'@git@' config --get commitmsg.profile | complete
        ).stdout
        | str trim --right --char "\n"
        let drafted = draft $profile
        if ($drafted | is-not-empty) {
            prepend $file $drafted
        }
    }
}
