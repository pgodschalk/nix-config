# Ghostty's shell integration does not survive the trip through zsh: it
# prepends its own directory to XDG_DATA_DIRS, where Nushell looks for
# the autoload script (`nushell/vendor/autoload/ghostty.nu`), and
# /etc/zshenv runs nix-darwin's set-environment, which overwrites that
# variable rather than appending. The GHOSTTY_* variables are untouched.
#
# Autoloading only defines the module. Ghostty activates it by appending
# `--execute 'use ghostty *'` to its command, which `zsh -c` drops as
# positional parameters.
#
# `nu` is the one on the login shell's PATH, not the one running this
# script.

# The launcher's --include-path is what finds the module.
# nu-lint-ignore: nu_parse_error
use argv.nu

# The script takes no arguments; reading them is what takes the
# launcher's variable out of the shell's environment.
# nu-lint-ignore: redundant_ignore
argv | ignore

# What Nushell sets for a script, which is not the shell's to inherit.
# Nushell refuses to hide CURRENT_FILE and FILE_PWD, so they pass.
hide-env --ignore-errors NU_VERSION PROCESS_PATH

let integration = $env.GHOSTTY_SHELL_INTEGRATION_XDG_DIR?
if ($integration | is-not-empty) {
    # An unset XDG_DATA_DIRS reads as an empty one.
    $env.XDG_DATA_DIRS = $"($integration):($env.XDG_DATA_DIRS?)"
    let activate = "use ghostty *"
    exec nu --execute $activate
}

exec nu
