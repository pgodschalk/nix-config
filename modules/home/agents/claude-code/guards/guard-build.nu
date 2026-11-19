# Builds one of the Nushell hook guards: runs its tests against the
# launcher, then links the launcher into $out/bin. Nix sets `out`,
# `command`, `guard`, `tests` and `nu` in the environment.
#
# The caret states that an external is meant, and any failing step is
# to fail the build.
# nu-lint-ignore-file: remove_hat_not_builtin, unhandled_external_error
# nu-lint-ignore-file: catch_builtin_error_try

def main []: nothing -> nothing {
    ^$env.nu --no-config-file $env.tests $env.guard
    let bin = $env.out | path join bin
    mkdir $bin
    ^ln -s $env.guard ($bin | path join $env.command)
}
