#!/usr/bin/env nu

# Checks that every tracked XML and SVG file is well-formed XML.
# nu-lint's language server resolves a relative `use` against the
# workspace root rather than this file's directory.
# nu-lint-ignore: nu_parse_error
use languages.nu check-files
# nu-lint-ignore: nu_parse_error
use nix-tool.nu tool
# nu-lint-ignore: nu_parse_error
use tracked-files.nu run-on

const SELF = path self

def main []: nothing -> nothing {
    run-on (check-files $SELF) (tool libxml2.bin xmllint) --noout
}
