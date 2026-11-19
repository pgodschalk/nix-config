# The arguments nu-launcher passed, in order, removed from the
# environment so no command the script runs inherits them.
export def --env main []: nothing -> list<string> {
    let count = $env.NU_LAUNCHER_ARGC? | default "0" | into int
    let names = 0..<$count | each {|i| $"NU_LAUNCHER_ARG_($i)" }
    let argv = $names | each {|name| $env | get --optional $name }
    for name in $names {
        hide-env $name
    }
    hide-env --ignore-errors NU_LAUNCHER_ARGC
    $argv
}
