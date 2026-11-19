# shellcheck shell=bash

# Turns off the self-update: the binary would otherwise replace itself
# with each release it finds, which a store path cannot take.
substituteInPlace src/update.rs --replace-fail \
  'saved_auto_update && env::var(NO_UPDATE_ENV).as_deref() != Ok("1")' \
  'false && saved_auto_update && env::var(NO_UPDATE_ENV).as_deref() != Ok("1")'

# Turns off the first-run offer to install shell completions, which
# edits a shell's rc file: the package installs them itself.
substituteInPlace src/completions.rs --replace-fail \
  '    if completions_opt_out() {' \
  '    if true || completions_opt_out() {'
