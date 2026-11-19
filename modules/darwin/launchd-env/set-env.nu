# Exports the session's variables to launchd, which hands them to every
# program the GUI session starts.
#
# Environment: ENV_FILE, a JSON record of each variable's value by its
# name.
#
# A launchctl that fails, or an ENV_FILE that cannot be read, is meant
# to end the script.
#
# nu-lint-ignore-file: unhandled_external_error, catch_builtin_error_try

# The launcher's --include-path is what finds the module.
# nu-lint-ignore: nu_parse_error
use argv.nu

# The script takes no arguments; reading them is what takes the
# launcher's variable out of every child's environment.
# nu-lint-ignore: redundant_ignore
argv | ignore

for variable in (open --raw $env.ENV_FILE | from json | transpose name value) {
    /bin/launchctl setenv $variable.name $variable.value
}
