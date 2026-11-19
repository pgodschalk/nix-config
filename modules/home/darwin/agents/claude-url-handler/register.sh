# shellcheck shell=bash

lsregister=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister

# Claude Code's own copy in ~/Applications, which it writes while its
# deep-link registration is on.
if [ -e @stray@ ]; then
  run "$lsregister" -u @stray@
  run rm -rf @stray@
fi

run "$lsregister" -f -R @bundle@
