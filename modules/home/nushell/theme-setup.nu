# The theme module's path is only known at run time, so `use` cannot be
# checked here.
#
# nu-lint-ignore-file: dynamic_script_import, string_may_be_bare
# The module resolves only where it is installed, so a clean checkout
# cannot parse the `use` or anything it exports.
# nu-lint-ignore-file: nu_parse_error

# Through the config directory rather than the store path inline: a
# module takes its name from its file stem, hash included for a store
# path.
use ($nu.default-config-dir | path join "dracula.nu")
dracula apply
