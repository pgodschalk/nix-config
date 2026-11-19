# Builds SF Mono Terminal with the Nerd Fonts glyphs out of the copy
# inside Terminal.app and installs it for this user.
#
# Environment: SRC, the system font.
#
# A command that fails is meant to end the script, so what the font
# tools print goes to /dev/null: piped into `ignore`, their status goes
# too.
#
# nu-lint-ignore-file: unhandled_external_error, catch_builtin_error_try
# nu-lint-ignore-file: ignore_over_dev_null

# The launcher's --include-path is what finds the module.
# nu-lint-ignore: nu_parse_error
use argv.nu

# When a file was last modified.
def modified [file: path]: nothing -> datetime {
    ls --directory $file | first | get modified
}

# The script takes no arguments; reading them is what takes the
# launcher's variable out of every child's environment.
# nu-lint-ignore: redundant_ignore
argv | ignore

let src = $env.SRC

let dest = $env.HOME
| path join Library Fonts SFMonoTerminalNerdFont-Regular.ttf

if not ($src | path exists) {
    print --stderr $"error: ($src) is missing"
    exit 1
}

if ($dest | path exists) and (modified $dest) > (modified $src) {
    print "  already built and newer than the system font; nothing to do"
    exit 0
}

let work = mktemp --directory --tmpdir sfmono.XXXXXX
try {
    let regular = $work | path join SFMonoTerminal-Regular.ttf

    # SF Mono Terminal is a variable font, which the Nerd Fonts patcher
    # cannot handle, so it is instanced to its named Regular master
    # first.
    print "  instancing the Regular master..."
    (
        python3 -m fontTools.varLib.instancer $src
            wght=400 YAXS=324.3341064453125
            -o $regular out> /dev/null
    )

    print "  patching with Nerd Fonts glyphs (this takes about a minute)..."
    nerd-font-patcher --complete --outputdir $work $regular out> /dev/null

    mkdir ($dest | path dirname)
    cp ($work | path join SFMonoTerminalNerdFont-Regular.ttf) $dest
} finally {
    rm --recursive --force $work
}
print $"  installed ($dest)"
print "  family: SFMonoTerminal Nerd Font"
