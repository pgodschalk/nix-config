# PowerShell Editor Services on stdio, for an editor that starts a
# language server with no arguments.
#
# pwsh and the bundled modules are store paths in the environment (see
# ../powershell.nix).

# nu-launcher's --include-path puts argv.nu in reach; the linter has no
# such path.
# nu-lint-ignore: nu_parse_error
use argv.nu

def main []: nothing -> nothing {
    let pwsh = $env.PWSH_LSP_WRAPPER_PWSH
    let bundled = $env.PWSH_LSP_WRAPPER_BUNDLED
    # The server takes no arguments; reading them is what takes them out
    # of its environment.
    argv
    # pwsh inherits this environment: nu's own variables for a script
    # and the two store paths are not for it.
    # Nushell refuses to hide CURRENT_FILE and FILE_PWD, so they pass.
    hide-env NU_VERSION PROCESS_PATH
    hide-env PWSH_LSP_WRAPPER_PWSH PWSH_LSP_WRAPPER_BUNDLED

    # A fresh session directory per launch, because PSES writes session
    # details on startup and two editors sharing one path overwrite each
    # other's. Nothing cleans it up, since `exec` replaces this script,
    # and macOS's per-boot TMPDIR clears it.
    let tmp = $env.TMPDIR? | default --empty /tmp
    let session = mktemp --directory --tmpdir-path $tmp pses.XXXXXX

    # `-LogLevel Warning` because the server warns that Normal is
    # deprecated, and the warning arrives as a window/logMessage every
    # session.
    let command = [
        $"($bundled)/PowerShellEditorServices/Start-EditorServices.ps1"
        "-HostName Helix -HostProfileId helix -HostVersion 1.0.0"
        $"-BundledModulesPath '($bundled)'"
        $"-LogPath '($session)/pses.log'"
        $"-SessionDetailsPath '($session)/session.json'"
        "-LogLevel Warning -Stdio"
    ]
    | str join " "
    exec $pwsh -NoLogo -NoProfile -Command $command
}
