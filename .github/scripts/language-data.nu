# The data file of the checks: ../languages.json, or the one
# LANGUAGE_CHECKS_DATA names for another repository the language-checks
# package checks. A relative path is from the working directory, the
# root of the repository being checked.

# open fails with Nushell's own error, which names the file.
# nu-lint-ignore-file: catch_builtin_error_try

const DEFAULT = path self ../languages.json

# The path of the data file.
export def data-path []: nothing -> string {
    $env.LANGUAGE_CHECKS_DATA? | default $DEFAULT | path expand
}

# The data file.
export def data []: nothing -> record {
    open (data-path)
}
