# Usage: commit-message-draft VCS [PROFILE]
#
# Prints a commit message lumen drafts through its VCS backend, in the
# house style of PROFILE, or of the global profile when PROFILE is empty
# or names none. Shared by the git hook and the jj editor, so both get
# the same model, house style and retry.
#
# Every failure is a line on stderr and exit status 1, which the callers
# treat as "no draft": a commit must never be blocked because an API
# call did not work.
#
# The caret states that an external binary is meant, a profiles file
# that cannot be read is to end the script, and no profile and an empty
# one are both the global profile.
#
# nu-lint-ignore-file: remove_hat_not_builtin, catch_builtin_error_try
# nu-lint-ignore-file: default_empty_masks_missing

# nu-launcher's --include-path puts argv.nu in reach; the linter has no
# such path.
# nu-lint-ignore: nu_parse_error
use argv.nu

# A captured output as a shell's `$(…)` gives it: without its trailing
# newlines, and with every other space kept.
def chomp []: string -> string {
    str trim --right --char "\n"
}

# How long the subject is, in characters, as commitlint counts it.
def subject-length []: string -> int {
    lines | first | str length --chars
}

# lumen's prompt demands `type(scope): subject` whatever --context says,
# so a profile without that convention has the prefix cut from the
# subject instead, and the subject's first letter capitalised. Only a
# lower-case type is a prefix: "Fix: x" stays.
def strip-type []: string -> string {
    let message = $in
    # The prefix and the subject share the first line, so neither the
    # scope nor the blanks after the colon may hold a newline.
    let prefix = (
        '(?s)^[a-z]+(?:\([^)\n]*\))?!?:[ \t\r\x0B\x0C]*'
        + '(?<initial>[^[:space:]])(?<rest>.*)$'
    )
    let parts = $message | parse --regex $prefix | get --optional 0
    if $parts == null {
        return $message
    }

    # A letter whose capital is two characters, as "ß" gives "SS", stays
    # as it is.
    let capital = $parts.initial | str uppercase
    let initial = if ($capital | str length --chars) == 1 {
        $capital
    } else {
        $parts.initial
    }
    $"($initial)($parts.rest)"
}

# One draft from lumen for a request of `{vcs, key, conventional}`, or
# an empty string when lumen fails. The key reaches lumen alone, never
# this script's own environment.
def draft-once [request: record, context: string]: nothing -> string {
    let result = with-env {LUMEN_API_KEY: $request.key} {
        (
            ^'@lumen@' --config @lumenConfig@ --vcs $request.vcs draft
                --context $context
            | complete
        )
    }
    if $result.exit_code != 0 {
        return ""
    }

    let out = $result.stdout | chomp
    if $request.conventional {
        $out
    } else {
        $out | strip-type | chomp
    }
}

def main []: nothing -> nothing {
    let arguments = argv
    let name = $arguments | get --optional 1 | default ""
    let subject_limit = '@subjectLimit@' | into int

    let settings = open '@profiles@'
    let profile = $settings.profiles
    | get --optional $name
    | default $settings.global

    let cached = ^'@secretCache@' lumen LUMEN_API_KEY | complete
    let key = if $cached.exit_code == 0 {
        $cached.stdout | chomp
    } else {
        ""
    }
    if ($key | is-empty) {
        print --stderr (
            "commit message: could not resolve the lumen API key;"
            + " skipping"
        )
        exit 1
    }

    let request = {
        vcs: ($arguments | first)
        key: $key
        conventional: $profile.conventional
    }
    let draft = draft-once $request $profile.context
    if ($draft | is-empty) {
        print --stderr "commit message: lumen produced nothing; skipping"
        exit 1
    }

    # A language model cannot count characters reliably.
    let length = $draft | subject-length
    if $length <= $subject_limit {
        print $draft
        return
    }

    let retry = [
        $"($profile.context) The subject you produced was ($length) characters,"
        "which is too long. Count the characters: the subject MUST be"
        $"($subject_limit) or fewer. Shorten it."
    ] | str join " "
    let second = draft-once $request $retry
    if ($second | is-empty) {
        print $draft
        return
    }

    # Take the retry when it is within budget or merely shorter: the
    # message lands in the editor either way, so a closer miss beats the
    # first attempt.
    let second_length = $second | subject-length
    let better = $second_length <= $subject_limit or $second_length < $length
    print (if $better { $second } else { $draft })
}
