# shellcheck shell=bash

# `col -bx` strips the backspace overstrike groff uses for bold and
# underline, which bat's `man` syntax re-applies as colour.
col -bx | bat --language=man --style=plain
