# The test's script: prints the arguments it was given as NUON, then how
# many launcher variables a child process still sees.
# nu-lint's language server resolves a relative `use` against the
# workspace root rather than this file's directory.
# nu-lint-ignore: nu_parse_error
use argv.nu

def main []: nothing -> nothing {
    print (argv | to nuon)
    # `env` is the external command, a child printing what it inherited.
    let left = env | lines | where ($it | str starts-with NU_LAUNCHER_)
    print ($left | length)
}
