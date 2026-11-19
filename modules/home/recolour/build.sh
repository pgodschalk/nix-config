# shellcheck shell=bash

# Builds recolour, running its tests first.
#
# `$out` is the build's output path, set by Nix.
# shellcheck disable=SC2154
set -euo pipefail

mkdir -p "$out/lib" "$out/bin"
cp @module@ "$out/lib/recolour.py"

work=$(mktemp -d)
cp @module@ "$work/recolour.py"
cp @tests@ "$work/test_recolour.py"
(cd "$work" && @pytest@ -m pytest -q -p no:cacheprovider test_recolour.py)

# -I keeps PYTHONPATH and user site-packages out of a wrapper that runs
# in whatever environment the wrapped tool is started from.
cat >"$out/bin/recolour" <<EOF2
#!/bin/sh
exec @python@ -I $out/lib/recolour.py "\$@"
EOF2
chmod +x "$out/bin/recolour"
