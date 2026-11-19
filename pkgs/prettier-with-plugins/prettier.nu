# prettier for the command line: with the Astro plugin, which claims
# .astro by extension and leaves every other file to prettier's own
# parsers, wherever no project configures prettier. A --plugin given on
# the command line replaces a config's `plugins` rather than adding to
# them, so under a config of its own a project gets plain prettier and
# its own plugins. prettier resolves a config per file; this asks once,
# for the working directory, and an .editorconfig alone is no config.
#
# prettier and the plugin are store paths in the environment (see
# ../prettier-with-plugins.nix and install.sh).

# argv.nu is on nu-launcher's --include-path, which the linter lacks.
# nu-lint-ignore: nu_parse_error
use argv.nu

def main []: nothing -> nothing {
    let arguments = argv
    let prettier = $env.PRETTIER_WRAPPER_PRETTIER
    let plugin = $env.PRETTIER_WRAPPER_ASTRO_PLUGIN
    # prettier inherits this environment: nu's own variables for a
    # script and the two store paths are not for it.
    # Nushell refuses to hide CURRENT_FILE and FILE_PWD, so they pass.
    hide-env --ignore-errors PROCESS_PATH
    hide-env PRETTIER_WRAPPER_PRETTIER PRETTIER_WRAPPER_ASTRO_PLUGIN

    let probe = $env.PWD | path join prettier-config-probe
    let found = ^$prettier --find-config-path $probe | complete
    if $found.exit_code == 0 {
        exec $prettier ...$arguments
    }

    exec $prettier $"--plugin=($plugin)" ...$arguments
}
