# Rewrites the colours of a nano syntax file as terminal palette slots.
#
# nano's own names beyond the eight base colours, and a #rgb value, are
# fixed 256-colour indices. Each becomes the base colour nearest to it,
# and a bright one the base colour in bold. Text on a coloured ground
# takes black: slot 0 reads on an accent in both Variants. A name this
# table does not hold fails the build.
BEGIN {
    n = split("red green blue magenta yellow cyan white", base, " ")

    for (i = 1; i <= n; i++) {
        plain[base[i]] = base[i]
        plain["light" base[i]] = base[i]
        bright["bright" base[i]] = base[i]
    }

    plain["normal"] = "normal"
    plain["black"] = "normal"
    n = split("grey gray lightblack brightblack slate", grey, " ")

    for (i = 1; i <= n; i++) plain[grey[i]] = "lightblack"

    nearest["red"] = "brick crimson"
    nearest["yellow"] = "peach orange latte brown ocher sand tawny"
    nearest["green"] = "mint lime sage"
    nearest["cyan"] = "lagoon sea sky teal"
    nearest["blue"] = "purple"
    nearest["magenta"] = "pink mauve rosy beet plum"

    for (colour in nearest) {
        n = split(nearest[colour], names, " ")

        for (i = 1; i <= n; i++) plain[names[i]] = colour
    }

    status = 0
}

# The base colour nearest a #rgb value, by its hue.
function from_hex(hex,   r, g, b, max, min, hue) {
    r = index("0123456789abcdef", tolower(substr(hex, 2, 1))) - 1
    g = index("0123456789abcdef", tolower(substr(hex, 3, 1))) - 1
    b = index("0123456789abcdef", tolower(substr(hex, 4, 1))) - 1
    max = r > g ? (r > b ? r : b) : (g > b ? g : b)
    min = r < g ? (r < b ? r : b) : (g < b ? g : b)

    if (max - min < 3) return "lightblack"

    if (max == r) hue = (g - b) / (max - min)
    else if (max == g) hue = 2 + (b - r) / (max - min)
    else hue = 4 + (r - g) / (max - min)

    if (hue < 0) hue += 6

    if (hue < 0.5 || hue >= 5.5) return "red"

    if (hue < 1.5) return "yellow"

    if (hue < 2.5) return "green"

    if (hue < 3.5) return "cyan"

    if (hue < 4.5) return "blue"

    return "magenta"
}

# One colour name as a base colour; sets `bold` for a bright one.
function slot(name) {
    if (name == "") return ""

    if (name ~ /^#[0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f]$/) return from_hex(name)

    if (name in bright) {
        bold = 1
        return bright[name]
    }

    if (name in plain) return plain[name]

    printf(\
        "%s:%d: no palette colour for %s\n",
        FILENAME,
        FNR,
        name > "/dev/stderr"\
    )
    status = 1
    return name
}

/^[[:space:]]*i?color[[:space:]]/ {
    match($0, /^[[:space:]]*i?color[[:space:]]+/)
    head = substr($0, 1, RLENGTH)
    rest = substr($0, RLENGTH + 1)
    match(rest, /^[^[:space:]]+/)
    spec = substr(rest, 1, RLENGTH)
    tail = substr(rest, RLENGTH + 1)

    count = split(spec, part, ",")
    bold = 0
    italic = 0
    first = 1

    while (first <= count &&
    (part[first] == "bold" || part[first] == "italic")) {
        if (part[first] == "bold") bold = 1
        else italic = 1

        first++
    }

    fg = slot(part[first])
    ground = first < count ? slot(part[first + 1]) : ""

    if (ground != "" && ground != "normal") fg = "black"

    spec = (bold ? "bold," : "") (italic ? "italic," : "") fg

    if (first < count) spec = spec "," ground

    print head spec tail
    next
}

{ print }

END { exit status }
