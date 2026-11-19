# age-keygen makes a classic X25519 key unless given -pq; here a new key
# is a post-quantum hybrid, ML-KEM-768 with X25519, unless the flag is
# spelled out: `-pq=false` asks for a classic one. -y converts an
# existing identity and takes no -pq, so it passes through as given.
#
# The real age-keygen is a store path in the environment (see
# ../age.nix).

# nu-launcher's --include-path puts argv.nu in reach; the linter has no
# such path.
# nu-lint-ignore: nu_parse_error
use argv.nu

def main []: nothing -> nothing {
    let arguments = argv
    let age_keygen = $env.AGE_KEYGEN_WRAPPER_AGE_KEYGEN
    # age-keygen inherits this environment: nu's own variables for a
    # script and the store path are not for it.
    # Nushell refuses to hide CURRENT_FILE and FILE_PWD, so they pass.
    hide-env NU_VERSION PROCESS_PATH
    hide-env AGE_KEYGEN_WRAPPER_AGE_KEYGEN

    let as_given = $arguments
    | any { $in in ["-y" "-pq" "--pq"] or $in =~ '^--?pq=' }
    let flags = if $as_given { [] } else { ["-pq"] }
    exec $age_keygen ...$flags ...$arguments
}
