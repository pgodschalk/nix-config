# shellcheck shell=bash

# A running TablePlus may write its in-memory ViewSetting back over
# these.
if /usr/bin/pgrep -xq TablePlus; then
  echo "tableplus: TablePlus is running; it may overwrite these" >&2
  echo "tableplus: settings." >&2
fi

while IFS= read -r tablePlusKey \
  && IFS= read -r tablePlusType \
  && IFS= read -r tablePlusValue; do
  run /usr/bin/defaults write @domain@ ViewSetting -dict-add \
    "$tablePlusKey" "$tablePlusType" "$tablePlusValue"
done <@viewSettings@

# The app reads its custom themes out of these two dictionaries, and
# none from a file in its Themes folder. Each is read into a variable
# first: a substitution that fails inside the command's own arguments
# writes an empty string and still succeeds.
tablePlusThemes=$(/bin/cat @themes@)
tablePlusThemeIds=$(/bin/cat @themeIds@)
run /usr/bin/defaults write @domain@ ViewSetting -dict-add \
  Themes "$tablePlusThemes" \
  LocalThemeIDs "$tablePlusThemeIds"

# The model is substituted in, so its version annotation sits beside the
# binding in the .nix rather than inside this command: a `\`
# continuation splices the next line on, and a comment there would
# swallow the rest of it.
run /usr/bin/defaults write @domain@ default_vendor -string anthropic_ai
run /usr/bin/defaults write @domain@ default_vendor_options \
  -dict-add anthropic_ai_default_model -string @model@
