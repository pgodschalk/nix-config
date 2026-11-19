# nixpkgs' claude-code with a fallback Python.
#
# Python 3 goes last on its PATH: plugin hooks such as
# security-guidance's need a Python 3.10 or newer, and a session started
# outside a shell (Orca's runtime, launchd) has none from mise.
# A project's, mise's or a venv's Python earlier on PATH still wins.
{ claude-code, python3 }:

claude-code.overrideAttrs (old: {
  fallbackPython = python3;
  postFixup = (old.postFixup or "") + builtins.readFile ./claude-code/post-fixup.sh;
})
