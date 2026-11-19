#!/usr/bin/env nu

# The versions of the tools CI's first-party actions run, held to the
# flake's, which the editors and `mise run lint` run. The actions are
# the `actions` of ../languages.json, and the workflow the one its
# `ci` names, ../workflows/ci.yml by default, from the root.
#
#   action-versions.nu outputs  prints `<package>=<version>` for each
#                               action that takes a version, which
#                               the workflow's `versions` step adds to
#                               $GITHUB_OUTPUT
#   action-versions.nu check    exits 1 where a step of the workflow
#                               does not pass its action that output,
#                               or where an action bundles a version
#                               of its tool other than the flake's

# open and http get fail with Nushell's own error, naming what failed.
# nu-lint-ignore-file: catch_builtin_error_try

# nu-lint's language server resolves a relative `use` against the
# workspace root rather than this file's directory.
# nu-lint-ignore: nu_parse_error
use languages.nu data
# nu-lint-ignore: nu_parse_error
use nix-tool.nu version

const WORKFLOW = ".github/workflows/ci.yml"

# Usage: action-versions.nu outputs|check
def main []: nothing -> nothing {
    print --stderr "usage: action-versions.nu outputs|check"
    exit 2
}

# Each action of the data file, by repository, with its package.
def actions []: nothing -> table {
    data
    | get actions
    | transpose repository action
    | each {|row|
        {
            repository: $row.repository
            package: $row.action.package
            bundled: ($row.action.bundled? | default false)
        }
    }
}

# Prints the flake's version of each package an action takes a version
# of, one `<package>=<version>` a line.
def "main outputs" []: nothing -> nothing {
    for action in (actions | where not bundled) {
        # nu-lint's language server misreads this call: it cannot
        # resolve the `use` that imports the command.
        # nu-lint-ignore: nu_parse_error
        print $"($action.package)=(version $action.package)"
    }
}

# The problems of the workflow's steps that use `action`: none uses
# it, a step passes no version from the `versions` step, or a bundled
# tool's version is not the flake's.
def problems [action: record, steps: table]: nothing -> list<string> {
    let using = $steps
    | where uses? != null
    | where ($it.uses | str starts-with $"($action.repository)@")
    if ($using | is-empty) {
        return [$"($action.repository): no step of the workflow uses it"]
    }
    if not $action.bundled {
        let wanted = "${{ steps.versions.outputs." + $action.package + " }}"
        return (
            $using
            | where $it.with?.version? != $wanted
            | each {|step|
                $"($step.name): does not pass ($action.repository) the version ($wanted)"
            }
        )
    }
    # nu-lint's language server misreads this call: it cannot
    # resolve the `use` that imports the command.
    # nu-lint-ignore: nu_parse_error
    let flake = version $action.package
    $using
    | each {|step|
        let revision = $step.uses | str replace --regex '^[^@]*@' ''
        let manifest = (
            http get --raw
            $"https://raw.githubusercontent.com/($action.repository)/($revision)/package.json"
            | from json
        )
        let bundled = $manifest.dependencies | get --optional $action.package
        if $bundled != $flake {
            (
                $"($step.name): ($action.repository) bundles ($action.package) "
                + $"($bundled), the flake ($flake)"
            )
        }
    }
    | compact
}

# Checks every step that uses an action of the data file.
def "main check" []: nothing -> nothing {
    let ci = data | get --optional ci
    let workflow = if $ci != null and $ci.kind == github {
        $ci.file
    } else {
        $WORKFLOW
    }
    let steps = open $workflow
    | get jobs
    | values
    | each {|job| $job.steps }
    | flatten
    let found = actions | each {|action| problems $action $steps } | flatten
    for problem in $found {
        print --stderr $problem
    }
    if ($found | is-not-empty) {
        exit 1
    }
}
