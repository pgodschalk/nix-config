# shellcheck shell=bash

shopt -s nullglob

unzip -q @src@ -d unpacked

roots=(unpacked/*/)
if [ "${#roots[@]}" -ne 1 ]; then
  echo "jetbrains-plugin: @src@ holds ${#roots[@]}" \
    "top-level directories, not one" >&2
  exit 1
fi

# `$out` is the build's output path, set by Nix.
# shellcheck disable=SC2154
cp -R "${roots[0]}" "$out"

# The descriptor is META-INF/plugin.xml inside one of the plugin's jars.
# A jar unzip cannot list fails the build.
descriptor=
for jar in "$out"/lib/*.jar; do
  entries=$(unzip -Z1 "$jar")
  if grep --quiet --line-regexp --fixed-strings \
    META-INF/plugin.xml <<<"$entries"; then
    descriptor=$(unzip -p "$jar" META-INF/plugin.xml)
    break
  fi
done

if [ -z "$descriptor" ]; then
  echo "jetbrains-plugin: no jar in @src@ holds META-INF/plugin.xml" >&2
  exit 1
fi

if ! grep --quiet --fixed-strings "<id>"@id@"</id>" <<<"$descriptor"; then
  echo "jetbrains-plugin: @src@ is not the plugin "@id@ >&2
  exit 1
fi

themes=(@themeIds@)
for theme in "${themes[@]}"; do
  if ! grep --quiet --fixed-strings "id=\"$theme\"" <<<"$descriptor"; then
    echo "jetbrains-plugin: @src@ declares no theme $theme" >&2
    exit 1
  fi
done
