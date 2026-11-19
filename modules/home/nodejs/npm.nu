# npm, or npx, with its cache, user config and update check pinned even
# where the session environment is missing, as for an app that scrubs
# its children's environment: without them npm writes ~/.npm and
# ~/.npmrc and checks the registry for a newer npm. A value already set
# wins.
#
# The real program and the defaults are in the environment as
# NPM_WRAPPER_PROGRAM, NPM_WRAPPER_CACHE and NPM_WRAPPER_USERCONFIG.

# nu-launcher's --include-path puts argv.nu in reach; the linter has no
# such path.
# nu-lint-ignore: nu_parse_error
use argv.nu

def main []: nothing -> nothing {
    let arguments = argv
    let program = $env.NPM_WRAPPER_PROGRAM
    let defaults = {
        npm_config_cache: $env.NPM_WRAPPER_CACHE
        npm_config_userconfig: $env.NPM_WRAPPER_USERCONFIG
        npm_config_update_notifier: "false"
    }
    hide-env NPM_WRAPPER_PROGRAM NPM_WRAPPER_CACHE NPM_WRAPPER_USERCONFIG
    load-env (
        $defaults
        | items {|name, value|
            {name: $name, value: ($env | get --optional $name | default $value)}
        }
        | transpose --header-row --as-record
    )
    exec $program ...$arguments
}
