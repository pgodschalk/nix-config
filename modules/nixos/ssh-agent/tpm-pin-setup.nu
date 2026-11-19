# Creates this host's PIN-protected SSH key in the TPM through
# tpm2-pkcs11, on a token named after the host, and writes its public
# half to ~/.ssh/tpm-pin.pub. The SO PIN is the one that resets a
# forgotten user PIN.
#
# Environment: TPM2_PKCS11_STORE, PKCS11_LIB.
#
# A command that fails is meant to end the script, so what tpm2_ptool
# prints goes to /dev/null: piped into `ignore`, its status goes too.
#
# nu-lint-ignore-file: unhandled_external_error, catch_builtin_error_try
# nu-lint-ignore-file: ignore_over_dev_null

# The launcher's --include-path is what finds the module.
# nu-lint-ignore: nu_parse_error
use argv.nu

# Asks for a PIN without echoing it, and drops the blanks around it.
def ask-pin [prompt: string]: nothing -> string {
    input --suppress-output $prompt | str trim
}

# The script takes no arguments; reading them is what takes the
# launcher's variable out of every child's environment.
# nu-lint-ignore: redundant_ignore
argv | ignore

let label = uname | get nodename
let store = $env.TPM2_PKCS11_STORE?
if ($store | is-empty) {
    print --stderr "tpm-pin-setup: TPM2_PKCS11_STORE is not set"
    exit 1
}
if ($store | path join tpm2_pkcs11.sqlite3 | path exists) {
    print --stderr $"tpm-pin-setup: ($store) already holds a store"
    exit 1
}

let userpin = ask-pin "User PIN: "
let again = ask-pin "User PIN again: "
if $userpin != $again {
    print --stderr "tpm-pin-setup: the PINs differ"
    exit 1
}
let sopin = ask-pin "SO PIN: "

mkdir $store
chmod 700 $store
# A transient parent leaves no persistent object in the TPM's few slots.
# tpm2_ptool takes PINs only as arguments, so they are visible in this
# user's process list while it runs.
(
    tpm2_ptool init --path $store --transient-parent tpm2-tools-ecc-default
        out> /dev/null
)
(
    tpm2_ptool addtoken --pid=1 $"--label=($label)"
        $"--userpin=($userpin)" $"--sopin=($sopin)" out> /dev/null
)
(
    tpm2_ptool addkey $"--label=($label)" --key-label=ssh --algorithm=ecc256
        $"--userpin=($userpin)" out> /dev/null
)

let pub = $env.HOME | path join .ssh tpm-pin.pub
let keys = ssh-keygen -D $env.PKCS11_LIB
let key = $keys | lines | first | split row --regex \s+ | first 2
$"($key | str join ' ') patrick@kernelpanics.nl\n" | save --raw --force $pub
ssh-keygen -lf $pub
