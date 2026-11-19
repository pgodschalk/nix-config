# Runs the tests against the copy wired to the stand-in secret cache,
# then links the real one into $out/bin. Nix sets `out`, `helper`,
# `testHelper`, `tests` and `nu` in the environment.
#
# The caret states that an external is meant, and any failing step is
# to fail the build.
# nu-lint-ignore-file: remove_hat_not_builtin
# nu-lint-ignore-file: unhandled_external_error, catch_builtin_error_try

def main []: nothing -> nothing {
    ^$env.nu --no-config-file $env.tests $env.testHelper
    let bin = $env.out | path join bin
    mkdir $bin
    ^ln -s $env.helper ($bin | path join gitlab-mcp-headers)
}
