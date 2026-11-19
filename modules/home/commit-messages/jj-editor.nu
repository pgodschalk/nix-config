# Usage: jj-commit-editor [ARG...] FILE
#
# jj's `ui.editor`: for a description, drafts a message before the
# user's editor opens and runs commitlint after it closes; for any other
# file it is the user's editor alone.
#
# The caret states that an external binary is meant, a profiles file
# that cannot be read is to end the script, and a value that is missing
# counts as an empty one. A draft that cannot be written is a line on
# stderr while the description goes on.
#
# nu-lint-ignore-file: remove_hat_not_builtin, catch_builtin_error_try
# nu-lint-ignore-file: default_empty_masks_missing
# nu-lint-ignore-file: error_make_for_non_fatal

# nu-launcher's --include-path puts argv.nu in reach; the linter has no
# such path.
# nu-lint-ignore: nu_parse_error
use argv.nu

# What Nushell adds to the environment of a script, which the editor is
# not to inherit.
# Nushell refuses to hide CURRENT_FILE and FILE_PWD, so they pass.
const NUSHELL_VARIABLES = [NU_VERSION PROCESS_PATH]

# The user's editor as a command line, split on blanks the way a shell
# splits an unquoted variable: `code --wait` is two words. An empty
# variable counts as unset.
def editor-command []: nothing -> list<string> {
    [$env.VISUAL? $env.EDITOR? vi]
    | where ($it | is-not-empty)
    | first
    | split row --regex '[ \t\n]+'
    | where ($it | is-not-empty)
}

# The file's lines, none for a file that cannot be read.
def file-lines [file: path]: nothing -> list<string> {
    try {
        open --raw $file | into binary | decode utf-8 | lines
    } catch {
        []
    }
}

# The description without the lines jj removes.
def description [file: path]: nothing -> list<string> {
    file-lines $file | where not ($it starts-with JJ:)
}

# Whether the description has a line that is not blank.
def has-message [file: path]: nothing -> bool {
    description $file | any { $in !~ '^[[:space:]]*$' }
}

# The profile for the repository, from the profile directories piped in:
# the one git config names, so an includeIf applies in a colocated
# repository, else the first with a directory above the repository, else
# an empty string, which is the global profile.
def select-profile []: list<record> -> string {
    let directories = $in
    let configured = (^'@git@' config --get commitmsg.profile | complete).stdout
    | str trim --right --char "\n"
    if ($configured | is-not-empty) {
        return $configured
    }

    let root = (^'@jj@' root --ignore-working-copy | complete).stdout
    | str trim --right --char "\n"
    $directories
    | where $"($root)/" starts-with $"($it.directory)/"
    | get --optional 0.profile
    | default ""
}

# Whether the description is that of the working-copy change. lumen's jj
# backend drafts from @ only, so `jj describe -r X` on another change
# opens the editor without a draft.
def describes-working-copy [file: path]: nothing -> bool {
    let target = file-lines $file
    | parse --regex '^JJ: Change ID: (?<id>.*)$'
    | get --optional 0.id
    | default ""
    let current = (
        ^'@jj@' log --ignore-working-copy --no-graph --revision @
            --template 'change_id.short(8)'
        | complete
    ).stdout | str trim --right --char "\n"
    ($target | is-not-empty) and $target == $current
}

# Puts the draft above what jj wrote into the description. A file that
# cannot be written leaves the description without a draft.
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
# In a command of its own: after a `try` catches a failed capture, the
# externals that follow in the same block write to a pipe instead of the
# terminal.
# nu-lint-ignore: single_call_command
def draft [profile: string]: nothing -> string {
    try {
        ^'@draftScript@' jj $profile | str trim --right --char "\n"
    } catch {
        ""
    }
}

def main []: nothing -> nothing {
    let arguments = argv
    let file = if ($arguments | is-empty) {
        ""
    } else {
        $arguments | last
    }
    let editor = editor-command
    hide-env --ignore-errors ...$NUSHELL_VARIABLES

    # jj uses the same editor for `jj config edit` and friends.
    if not ($file | str ends-with .jjdescription) {
        try {
            exec ...$editor ...$arguments
        } catch {
            print --stderr $"jj-commit-editor: could not run ($editor | first)"
            exit 127
        }
    }

    let settings = open '@profiles@'
    let name = $settings.directories | select-profile

    if (
        not (has-message $file)
        and (is-terminal --stderr)
        and (describes-working-copy $file)
    ) {
        let drafted = draft $name
        if ($drafted | is-not-empty) {
            prepend $file $drafted
        }
    }

    # A non-zero exit aborts the jj command and leaves the text on disk
    # with jj naming the file, which is commit-msg's behaviour.
    try {
        run-external ...$editor $file
    } catch {|error|
        let code = $error.exit_code?
        if $code == null {
            print --stderr $"jj-commit-editor: could not run ($editor | first)"
            exit 127
        }
        # A negative code is the signal that ended the editor.
        exit (if $code < 0 { 128 - $code } else { $code })
    }

    # An empty description is jj's normal state for a change in
    # progress.
    if (has-message $file) {
        let profile = $settings.profiles
        | get --optional $name
        | default $settings.global
        # On stdin rather than with --edit, which looks for a git root
        # and finds none in a secondary workspace or a non-colocated
        # repository.
        try {
            description $file
            | to text
            | ^'@commitlint@' --config $profile.commitlintConfig
        } catch {|error|
            exit ($error.exit_code? | default 1)
        }
    }
}
