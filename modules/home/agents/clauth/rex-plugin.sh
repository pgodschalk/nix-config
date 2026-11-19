# shellcheck shell=bash

# The four plugin files `clauth rex install` would write, from the
# source it embeds them from, with rex-plugin.patch applied: the patch
# leaves @clauth@, @dashboard@, @claude@ and @clauthBin@ for this to
# fill. `$src`, `$patchFile`, `$clauthExe`, `$dashboardExe`,
# `$claudeExe` and `$clauthBin` are set by the derivation.
# shellcheck disable=SC2154
mkdir -p "$out"
for file in init.lua tag-watch.lua start-watch.sh resolve-profile.sh; do
  cp "$src/rex-plugin/$file" "$out/$file"
done
chmod u+w "$out"/*
patch --directory="$out" --strip=1 <"$patchFile"
substituteInPlace "$out/init.lua" \
  --subst-var-by clauth "$clauthExe" \
  --subst-var-by dashboard "$dashboardExe" \
  --subst-var-by claude "$claudeExe"
substituteInPlace "$out/start-watch.sh" "$out/resolve-profile.sh" \
  --subst-var-by clauthBin "$clauthBin"
