# pwsh-format.ps1 on the script the format task or the
# powershell-format check hands over on stdin, formatted as Editor
# Services formats it in the editors. pwsh, the script,
# PSScriptAnalyzer and the indentation are in the environment (see
# ../formatters.nix).

# nu-launcher's --include-path puts argv.nu in reach; the linter has no
# such path.
# nu-lint-ignore: nu_parse_error
use argv.nu

# `exec`, so pwsh reads the launcher's stdin directly.
def main []: nothing -> nothing {
    # The format task passes no arguments; reading them is what takes
    # them out of pwsh's environment.
    argv
    let pwsh = $env.PWSH_FORMAT_PWSH
    let script = $env.PWSH_FORMAT_SCRIPT
    let analyzer = $env.PWSH_FORMAT_ANALYZER
    let indentation = $env.PWSH_FORMAT_INDENTATION
    let kind = $env.PWSH_FORMAT_KIND
    # Nushell refuses to hide CURRENT_FILE and FILE_PWD, so they pass.
    hide-env NU_VERSION PROCESS_PATH
    hide-env PWSH_FORMAT_PWSH PWSH_FORMAT_SCRIPT PWSH_FORMAT_ANALYZER
    hide-env PWSH_FORMAT_INDENTATION PWSH_FORMAT_KIND
    load-env {POWERSHELL_TELEMETRY_OPTOUT: "1", POWERSHELL_UPDATECHECK: Off}
    (
        exec $pwsh -NoLogo -NoProfile -NonInteractive -File $script
        -Analyzer $analyzer -IndentationSize $indentation -Kind $kind
    )
}
