# shellcheck shell=bash

# $PPID is the ssh process; its argv must carry -T (an auth probe, not a
# git transport), and its parent must be claude.
args=$(@ps@ -o args= -p "$PPID" 2>/dev/null) || exit 1

case " $args " in
  *" -T "*) ;;
  *) exit 1 ;;
esac

parent=$(@ps@ -o ppid= -p "$PPID" 2>/dev/null | tr -d ' ') || exit 1
[ -n "$parent" ] || exit 1

# macOS reports the name a process was started under, Linux the file
# it runs, so both are checked. nixpkgs wraps claude twice, and either
# can report a wrapper's name: `.claude-wrapped_` for the inner
# script, `.claude-wrapped` for the binary.
comm=$(@ps@ -o comm= -p "$parent" 2>/dev/null) || exit 1
argv=$(@ps@ -o args= -p "$parent" 2>/dev/null) || exit 1
argv0=${argv%% *}

is_claude() {
  case "${1##*/}" in
    claude | .claude-wrapped | .claude-wrapped_) return 0 ;;
    *) return 1 ;;
  esac
}

is_claude "$comm" || is_claude "$argv0"
