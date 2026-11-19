#!/usr/bin/env nu

# Parses each file of every language that names this check, json,
# jsonc and yaml, and validates it against the schema it declares
# itself -- a `# yaml-language-server: $schema=` line in YAML, a
# `$schema` key in JSON -- which is what the editor's language servers
# validate against. A file declaring no schema is parsed alone.
#
# A file is parsed as the language it is listed under, so a JSONC file
# named .json, as Zed's settings are, is read as JSONC; a language of
# another name is read as its file's extension says, and a file whose
# extension names none of the three fails the check. check-jsonschema
# parses JSON, TOML and YAML alone, so JSONC goes to it as the JSON
# Nushell parses it into.
# A file that cannot be read fails the check with Nushell's own error.
# nu-lint-ignore-file: catch_builtin_error_try

# nu-lint's language server resolves a relative `use` against the
# workspace root rather than this file's directory.
# nu-lint-ignore: nu_parse_error
use languages.nu check-language-files
# nu-lint-ignore: nu_parse_error
use nix-tool.nu tool

const SELF = path self

# The schema `file`, in `syntax`, declares on the first line that
# declares one, or nothing.
def declared-schema [file: path, syntax: string]: nothing -> oneof<string, nothing> {
    let pattern = if $syntax == yaml {
        '^#\s*yaml-language-server:\s*[$]schema=(?<schema>\S*)'
    } else {
        '.*"[$]schema"\s*:\s*"(?<schema>[^"]*)"'
    }

    open --raw $file
    | lines
    | each {|line| $line | parse --regex $pattern | get schema }
    | flatten
    | get --optional 0
}

# Whether `file` parses in `syntax`: YAML as YAML, JSONC as JSON with
# comments and JSON as JSON alone.
def parses [file: path, syntax: string]: nothing -> bool {
    let text = open --raw $file
    try {
        if $syntax == yaml {
            $text | from yaml
        } else if $syntax == jsonc {
            $text | from json
        } else {
            $text | from json --strict
        }
        true
    } catch {|error|
        # nu-lint-ignore: error_make_for_non_fatal
        print --stderr $"($file): ($error.msg)"
        false
    }
}

def main []: nothing -> nothing {
    let check_jsonschema = tool check-jsonschema
    let scratch = mktemp --directory

    let entries = check-language-files $SELF
    | each {|row|
        # yaml, jsonc or json: the language, or else the extension.
        let syntax = if $row.language in [yaml jsonc json] {
            $row.language
        } else if $row.file =~ '\.ya?ml$' {
            "yaml"
        } else if ($row.file | str ends-with .jsonc) {
            "jsonc"
        } else if ($row.file | str ends-with .json) {
            "json"
        }
        {file: $row.file, language: $row.language, syntax: $syntax}
    }
    | uniq-by file syntax
    let unparsed = $entries | where syntax == null
    for row in $unparsed {
        # nu-lint-ignore: error_make_for_non_fatal
        print --stderr $"($row.file): no syntax of this check parses ($row.language)"
    }

    let valid = $entries
    | where syntax != null
    | each {|listed|
        let file = $listed.file
        if not (parses $file $listed.syntax) {
            return false
        }
        let schema = declared-schema $file $listed.syntax
        if ($schema | is-empty) {
            return true
        }
        # A scheme check-jsonschema cannot fetch, such as Zed's zed://,
        # which only the editor serves.
        if $schema =~ '^[a-z][a-z0-9+.-]*://' and $schema !~ '^https?://' {
            print $"parsed ($file), whose schema is at no URL to fetch"
            return true
        }

        # A relative schema is relative to the file, as the editor reads
        # it.
        let schemafile = if $schema =~ :// {
            $schema
        } else {
            $"($file | path dirname | default --empty .)/($schema)"
        }
        let instance = if $listed.syntax == jsonc {
            let converted = $scratch | path join ($file | str replace --all / _)
            open --raw $file | from json | to json | save --force $converted
            $converted
        } else {
            $file
        }

        try {
            "" | ^$check_jsonschema --schemafile $schemafile $instance
            true
        } catch {
            print --stderr $"($file) fails its schema ($schema)"
            false
        }
    }

    rm --recursive --force $scratch
    if false in $valid or ($unparsed | is-not-empty) {
        exit 1
    }
}
