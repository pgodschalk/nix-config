# shellcheck shell=bash

# Through `run`, so a dry-run activation prints the command instead. The
# merger reports its own failures and exits 0; anything else is reported
# here, since it must not stop the activation.
androidStudioMergeFailed="android-studio: the option merger failed; "
androidStudioMergeFailed+="nothing is known to be merged"
run @mergeOptions@ @productInfo@ @configurations@ @declared@ @stateDirectory@ \
  || warnEcho "$androidStudioMergeFailed"
