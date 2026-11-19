# Dracula Pro's Alucard gives the terminal three bright colours that do
# not show on its background: bright black, bright yellow and bright
# white. Each takes the colour the theme itself has for that role.
#
# Black takes the terminal's background, as Alucard's palette has it in
# Ghostty, Rex and Orca: a bar a program draws in slot 0 then sits in
# the ground in every terminal alike.
#
# A colour written without its `#` is one Zed rejects, falling back to
# its own default for that key, so every such value gets the `#`.
#
# Dracula Pro's themes spell the scrollbar thumb's colour
# `scrollbar_thumb.background`, a name Zed keeps only as a deprecated
# alias of `scrollbar.thumb.background`, so it moves to the current one.
.themes |= map(
  .style |= walk(
    if type == "string" and test("^[0-9A-Fa-f]{6}([0-9A-Fa-f]{2})?$") then
      "#" + .
    else
      .
    end
  )
  | if (.style | has("scrollbar_thumb.background"))
      and (.style | has("scrollbar.thumb.background") | not)
    then
      .style["scrollbar.thumb.background"] =
        .style["scrollbar_thumb.background"]
      | del(.style["scrollbar_thumb.background"])
    else
      .
    end
  | if .appearance == "light" then
      .style["terminal.ansi.black"] = .style["terminal.background"]
      | .style["terminal.ansi.bright_black"] = .style.syntax.comment.color
      | .style["terminal.ansi.bright_yellow"] = .style["terminal.ansi.yellow"]
      | .style["terminal.ansi.bright_white"] = .style["terminal.ansi.white"]
    else
      .
    end
)
