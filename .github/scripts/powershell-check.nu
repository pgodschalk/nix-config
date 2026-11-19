#!/usr/bin/env nu

# Lints or format-checks every tracked PowerShell file as PowerShell
# Editor Services does in the editors: `lint` with the PSScriptAnalyzer
# it bundles and the rules powershell-check.ps1 holds, `format` with
# pwsh-format, as the format task formats PowerShell.
# nu-lint's language server resolves a relative `use` against the
# workspace root rather than this file's directory.
# nu-lint-ignore: nu_parse_error
use formatters.nu check
# nu-lint-ignore: nu_parse_error
use languages.nu check-files
# nu-lint-ignore: nu_parse_error
use nix-tool.nu [formatter package tool]

const SELF = path self
const SCRIPT = path self powershell-check.ps1

# Usage: powershell-check.nu lint|format
def main []: nothing -> nothing {
    print --stderr "usage: powershell-check.nu lint|format"
    exit 2
}

# PSScriptAnalyzer with Editor Services' rules.
def "main lint" []: nothing -> nothing {
    let files = check-files $SELF lint
    if ($files | is-empty) {
        return
    }
    let services = package powershell-editor-services
    let analyzer = $services
    | path join lib/powershell-editor-services/PSScriptAnalyzer
    let environment = {POWERSHELL_TELEMETRY_OPTOUT: "1", POWERSHELL_UPDATECHECK: Off}
    with-env $environment {
        (
            ^(tool powershell pwsh) -NoLogo -NoProfile -NonInteractive
            -File $SCRIPT -Analyzer $analyzer ...$files
        )
    }
}

# PSScriptAnalyzer's formatter with Editor Services' settings.
def "main format" []: nothing -> nothing {
    check-files $SELF format | check (formatter pwsh-format)
}
