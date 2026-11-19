# The format task's table, ./formatters.json, read as the format task
# and CI's format checks read it: a file's language and the formatter
# that language takes.

# open fails with Nushell's own error, which names the file.
# nu-lint-ignore-file: catch_builtin_error_try

const TABLE = path self formatters.json

# The list of files no formatter touches, from the repository's root,
# which the editors' oxfmt server and prettier read there themselves.
const IGNORE = ".prettierignore"

# The table.
export def read-table []: nothing -> record {
    open $TABLE
}

# The root-relative `paths` the repository's .prettierignore lists, as
# git matches a .gitignore at the root, run from the root. The format
# task leaves each alone, and CI's format checks leave out each that
# the data file's `unformatted` gives too; a path that does not exist
# yet, or an absolute one outside the root, is listed by no pattern.
export def ignored [...paths: string]: nothing -> list<string> {
    let inside = $paths | where not ($it | str starts-with /)
    if ($inside | is-empty) or not ($IGNORE | path exists) {
        return []
    }
    (
        git --literal-pathspecs ls-files -z --cached --others --ignored
        $"--exclude-from=($IGNORE)" -- ...$inside
    )
    | split row (char nul)
    | compact --empty
}

# The interpreter the shebang of the content piped in names, as Helix
# reads it: the program, or the one env runs past its flags, up to a
# dot or a digit, so `python3` names python. Nothing without a shebang.
export def interpreter []: oneof<binary, string> -> oneof<string, nothing> {
    let content = $in | into binary
    if not ($content | bytes starts-with 0x[2321]) {
        return null
    }
    let newline = $content | bytes index-of 0x[0a]
    let end = if $newline < 0 {
        $content | bytes length
    } else {
        $newline
    }
    $content
    | bytes at 0..<$end
    | decode utf-8
    | parse --regex '^#!\s*(?:\S*[/\\](?:env\s+(?:-\S+\s+)*)?)?(?<program>[^\s.\d]+)'
    | get --optional 0.program
}

# The language of the file at the root-relative `path` whose content
# is piped in, or null: the longest of the table's patterns the path
# matches, else its whole name, else its extension, else the
# interpreter its shebang names.
export def language-for [
    table: record # the format task's table
    path: string # relative to the repository's root
]: oneof<binary, string> -> oneof<string, nothing> {
    let content = $in
    let absolute = $"/($path)"
    let matched = $table.patterns | where $absolute =~ $it.pattern
    if ($matched | is-not-empty) {
        return ($matched | first | get language)
    }
    let named = $table.files
    | get --optional ($path | path basename)
    | default (
        $table.files | get --optional ($path | path parse | get extension)
    )
    if $named != null {
        return $named
    }
    let program = $content | interpreter
    if $program == null {
        return null
    }
    $table.interpreters | get --optional $program
}

# The formatter of the file at the root-relative `path` whose content
# is piped in, or null.
export def formatter-for [
    table: record # the format task's table
    path: string # relative to the repository's root
]: oneof<binary, string> -> oneof<record, nothing> {
    let language = $in | language-for $table $path
    if $language == null {
        return null
    }
    $table.formatters | get --optional $language
}
