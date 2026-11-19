# A dircolors database as LS_COLORS, read the way GNU dircolors reads
# one, and its truecolour SGR named by the terminal's palette slots.
{ dracula, lib }:
let
  # GNU dircolors' keyword table.
  keys = {
    NORMAL = "no";
    NORM = "no";
    FILE = "fi";
    RESET = "rs";
    DIR = "di";
    LNK = "ln";
    LINK = "ln";
    SYMLINK = "ln";
    ORPHAN = "or";
    MISSING = "mi";
    FIFO = "pi";
    PIPE = "pi";
    SOCK = "so";
    BLK = "bd";
    BLOCK = "bd";
    CHR = "cd";
    CHAR = "cd";
    DOOR = "do";
    EXEC = "ex";
    LEFT = "lc";
    LEFTCODE = "lc";
    RIGHT = "rc";
    RIGHTCODE = "rc";
    END = "ec";
    ENDCODE = "ec";
    SUID = "su";
    SETUID = "su";
    SGID = "sg";
    SETGID = "sg";
    STICKY = "st";
    OTHER_WRITABLE = "ow";
    OWR = "ow";
    STICKY_OTHER_WRITABLE = "tw";
    OWT = "tw";
    CAPABILITY = "ca";
    MULTIHARDLINK = "mh";
    CLRTOEOL = "cl";
  };

  # Terminal filters and keywords dircolors accepts and ignores. Every
  # entry of upstream's file follows a filter that matches any
  # truecolour terminal, so all of them apply.
  skipped = [
    "TERM"
    "COLORTERM"
    "COLOR"
    "OPTIONS"
    "EIGHTBIT"
  ];

  # The keyword is the first word, so `*#` is a glob and not a comment;
  # the argument runs to the next `#`.
  parseLine =
    line:
    let
      pattern = "[[:space:]]*([^#[:space:]][^[:space:]]*)[[:space:]]+([^#[:space:]][^#]*).*";
      m = builtins.match pattern line;
    in
    if m == null then
      null
    else
      lib.nameValuePair (builtins.elemAt m 0) (lib.trim (builtins.elemAt m 1));

  entryKey =
    keyword:
    if lib.hasPrefix "." keyword then
      "*${keyword}"
    else if lib.hasPrefix "*" keyword then
      keyword
    else
      keys.${keyword} or (throw "dircolors: unknown keyword ${keyword}");

  hexByte = n: lib.fixedWidthString 2 "0" (lib.toHexString (lib.toInt n));

  palette = dracula.palettes.dracula;

  # Upstream's hex colours by what stands for each in the terminal's
  # palette: a role's foreground and background SGR codes, or the name
  # of one of the two colours that have no slot.
  colours =
    # `mapAttrs'` rebuilds each name-value pair, here keyed by the hex.
    lib.mapAttrs'
      (
        role: slot:
        lib.nameValuePair palette.${role} {
          fg = "3${slot}";
          bg = "4${slot}";
        }
      )
      {
        red = "1";
        green = "2";
        yellow = "3";
        purple = "4";
        pink = "5";
        cyan = "6";
      }
    // {
      ${palette.comment} = {
        fg = "90";
        bg = "100";
      };
      ${palette.foreground} = "text";
      # ANSI black, which upstream sets under or over a role's colour.
      ${builtins.head palette.ansi} = "black";
    };

  colourOf =
    triple:
    let
      hex = "#" + lib.concatMapStrings hexByte triple;
    in
    colours.${hex} or (throw "dircolors: ${hex} has no palette slot");

  # An SGR value as its attributes and its two colours. Walks the
  # parameters, so a value chaining a background, a foreground and an
  # attribute yields each `38;2;r;g;b` and `48;2;r;g;b` and keeps the
  # rest. A 38 or 48 that opens anything else throws: it would pass as a
  # fixed colour.
  parse =
    tokens:
    if tokens == [ ] then
      {
        attrs = [ ];
        fg = null;
        bg = null;
      }
    else if
      builtins.elem (builtins.head tokens) [
        "38"
        "48"
      ]
    then
      if builtins.length tokens >= 5 && builtins.elemAt tokens 1 == "2" then
        let
          ground = if builtins.head tokens == "38" then "fg" else "bg";
        in
        parse (lib.drop 5 tokens) // { ${ground} = colourOf (lib.sublist 2 3 tokens); }
      else
        throw "dircolors: ${lib.concatStringsSep ";" tokens} is no truecolour"
    else
      let
        rest = parse (builtins.tail tokens);
      in
      rest // { attrs = [ (builtins.head tokens) ] ++ rest.attrs; };

  # The value in palette slots. A black background, and default text
  # with no role behind it, are the terminal's own and take no code.
  # Black or default text on a role's colour is that role reversed,
  # which draws the text in the background colour under either Variant.
  # A background alone will not do there: Nushell's `ls` draws a name
  # that sets no foreground in its string colour.
  render =
    {
      attrs,
      fg,
      bg,
    }:
    let
      isRole = builtins.isAttrs;
      colourCodes =
        if isRole bg && (fg == "black" || fg == "text") then
          [
            bg.fg
            "07"
          ]
        else if fg != "black" && bg != "text" then
          lib.optional (isRole fg) fg.fg ++ lib.optional (isRole bg) bg.bg
        else
          throw "dircolors: a colour pair has no slot form";
      codes = attrs ++ colourCodes;
    in
    lib.concatStringsSep ";" (if codes == [ ] then [ "0" ] else codes);

  slotSgr = value: render (parse (lib.splitString ";" value));
in
{
  # The database's text as an LS_COLORS value.
  toLsColors =
    text:
    let
      entries = builtins.filter (e: e != null && !builtins.elem e.name skipped) (
        map parseLine (lib.splitString "\n" text)
      );
    in
    lib.concatMapStringsSep ":" (e: "${entryKey e.name}=${e.value}") entries;

  # One SGR value with its truecolour named by palette slot.
  inherit slotSgr;

  # An LS_COLORS value, or one of its shape such as GREP_COLORS, with
  # its truecolour SGR named by palette slot.
  toSlots =
    lsColors:
    let
      slotEntry =
        entry:
        let
          parts = builtins.match "([^=]*)=(.*)" entry;
        in
        "${builtins.elemAt parts 0}=${slotSgr (builtins.elemAt parts 1)}";
    in
    lib.concatMapStringsSep ":" slotEntry (lib.splitString ":" lsColors);
}
