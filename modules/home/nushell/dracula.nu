# Dracula for Nushell, drawn in the terminal's own palette.
#
# Every colour names a palette slot rather than a hex value. Each
# emulator holds Dracula in those slots in Dark Mode and Alucard in
# Light Mode, so one table serves both Variants and text already on
# screen follows an Appearance switch.
#
#   use dracula.nu
#   $env.config.color_config = (dracula)
#
# `apply` sets the table and the menu styles.

# Dracula's roles by the slot that holds them, in Nushell's names for
# the slots: purple is slot 4, which Nushell calls blue, pink is slot 5,
# its magenta, and the comment colour is slot 8, its dark grey. Orange
# has no slot and draws as yellow.
#
# The foreground and the background are the terminal's defaults and have
# no slot to name: text in the background colour on a role's colour is
# that role reversed.
const ROLES = {
    foreground: default
    comment: dark_gray
    red: red
    orange: yellow
    yellow: yellow
    green: green
    cyan: cyan
    purple: blue
    pink: magenta
}

# The colour table, `dracula` once the module is used, since Nushell
# rejects a command named after its module.
#
# Dracula's grammar, applied to Nushell's two colour domains -- the
# syntax you type (`shape_*`) and the data Nushell prints back
# (everything else):
#
#   yellow  strings        purple  numbers, literals and constants
#   pink    keywords and   cyan    structure: lists, records, paths
#           operators      green   things that run: commands, signatures
#   orange  flags          red     errors
#   comment anything muted
export def main []: nothing -> record {
    let p = $ROLES
    {
        # --- Printed data ---------------------------------------------
        separator: $p.comment
        leading_trailing_space_bg: {attr: n}
        header: {fg: $p.green, attr: b}
        empty: $p.comment
        bool: $p.purple
        int: $p.purple
        float: $p.purple
        filesize: $p.purple
        duration: $p.purple
        datetime: $p.purple
        range: $p.purple
        semver: $p.purple
        semver-range: $p.purple
        string: $p.yellow
        glob: $p.yellow
        # A `color_config` key named after the type, not the type
        # itself.
        nothing: $p.comment # nu-lint-ignore: nothing_outside_signature
        binary: $p.purple
        cell-path: $p.cyan
        row_index: {fg: $p.comment, attr: b}
        record: $p.cyan
        list: $p.cyan
        block: $p.cyan
        closure: $p.green
        hints: {fg: $p.comment, attr: i}
        search_result: {fg: $p.yellow, attr: r}
        selection: {attr: r}
        selection_cursor: {fg: $p.purple, attr: r}

        # --- `open --raw` binary view ---------------------------------
        binary_printable: $p.foreground
        binary_whitespace: $p.comment
        binary_null_char: $p.red
        binary_non_ascii: $p.orange
        binary_ascii_other: $p.cyan

        # --- Syntax highlighting at the prompt ------------------------
        # Strings.
        shape_string: $p.yellow
        shape_raw_string: $p.yellow
        shape_string_interpolation: {fg: $p.cyan, attr: b}
        shape_glob_interpolation: {fg: $p.cyan, attr: b}
        shape_globpattern: {fg: $p.cyan, attr: b}

        # Literals and constants.
        shape_int: $p.purple
        shape_float: $p.purple
        shape_bool: $p.purple
        shape_binary: $p.purple
        shape_datetime: $p.purple
        shape_range: $p.purple
        shape_literal: $p.purple
        shape_nothing: $p.purple

        # Keywords, operators and the pipeline machinery.
        shape_keyword: {fg: $p.pink, attr: b}
        shape_operator: $p.pink
        shape_pipe: {fg: $p.pink, attr: b}
        shape_redirection: {fg: $p.pink, attr: b}
        shape_block: {fg: $p.pink, attr: b}
        shape_table: {fg: $p.pink, attr: b}
        shape_match_pattern: $p.green

        # Structure.
        shape_list: {fg: $p.cyan, attr: b}
        shape_record: {fg: $p.cyan, attr: b}
        shape_filepath: $p.cyan
        shape_directory: {fg: $p.cyan, attr: b}

        # Things that run.
        shape_internalcall: {fg: $p.cyan, attr: b}
        shape_external: $p.green
        # Only differs from shape_external when
        # `$env.config.highlight_resolved_externals` is on: bold marks a
        # command actually found on PATH, so a typo stays plain.
        shape_external_resolved: {fg: $p.green, attr: b}
        shape_externalarg: $p.green
        shape_signature: {fg: $p.green, attr: b}
        shape_closure: {fg: $p.green, attr: b}
        shape_custom: $p.green

        # Variables and flags. Italic is what tells a flag from a
        # string, both being yellow.
        shape_variable: $p.purple
        shape_vardecl: $p.purple
        shape_flag: {fg: $p.orange, attr: i}

        # Feedback.
        shape_matching_brackets: {attr: u}
        shape_garbage: {fg: $p.foreground, bg: $p.red, attr: b}
    }
}

# Styles for reedline's menus -- the completion popup, the ctrl+r
# history search and the help menu. These are `$env.config.menus`, a
# separate setting from `color_config`, and nushell ships them as
# `green`, `green_reverse` and `yellow`.
#
# Only the two completion menus highlight the matched substring; the
# others ignore the match styles.
export def menu-style []: nothing -> record {
    let p = $ROLES
    {
        text: $p.foreground
        # The selected row reads as a selection rather than an
        # inversion: background-coloured text on purple.
        selected_text: {fg: $p.purple, attr: br}
        description_text: $p.comment
        match_text: {fg: $p.pink, attr: b}
        selected_match_text: {fg: $p.pink, attr: br}
    }
}

# Sets the colour table and the menu styles, once: every colour names a
# palette slot, which the terminal repaints by itself.
export def --env apply []: nothing -> nothing {
    $env.config.color_config = (main)
    let style = (menu-style)
    # reedline draws a menu's marker in its own indicator colour, a
    # bright slot, unless the marker carries a colour itself.
    $env.config.menus = ($env.config.menus | each {|m|
        $m
        | upsert style $style
        | upsert marker $"(ansi $ROLES.cyan)($m.marker)(ansi reset)"
    })
}
