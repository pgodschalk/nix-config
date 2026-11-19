#!/usr/bin/env nu

# The coverage guard, over the data file, ../languages.json or the one
# language-data.nu names for another repository. It holds the data
# file to ../languages.schema.json before it reads anything else, then
# fails on a tracked file in none of its languages and not among its
# data, a language without checks that format and lint it or the
# reason it has none, a check no language names, and a check whose
# script is missing, whose `run` names a language, or whose `run`
# another check repeats, and a check named both to format a language
# and to lint one. A file in a language the data file does not name
# fails here until it is assigned there.
#
# A check's script takes the files of every language that names the
# check, through `check-files`, so no `run` lists languages and an
# assignment always reaches its check. A format check leaves out only
# a file the repository's .prettierignore lists, as the format task
# and the editors leave it alone, and the guard fails on such a file
# unless the data file's `unformatted` gives it with the reason, and
# on one `unformatted` gives that the list leaves out. It fails as
# well on a second such list: a tracked .styluaignore, or
# ignorePatterns in an oxfmt configuration the format task names.
#
# The repository's CI runs each check exactly as its `run` says, as
# the data file's `ci` names it. That CI is the repository's only one:
# a GitHub workflow, a tracked YAML file directly under
# .github/workflows, where the repository has no .gitlab-ci.yml, or the
# tracked .gitlab-ci.yml, where it has no file under .github/workflows.
# Run in either CI, the guard fails where the data file names the
# other.
#
# - In a GitHub workflow, ../workflows/ci.yml by default, the step of
#   the check's id or `step` runs `.github/scripts/nu.sh` and the
#   script with the `run`'s arguments, and with --from-path exactly
#   where an earlier step of its job uses an action of the data file's
#   `actions` that lists the check among its `checks`. Or it uses an
#   action the data file gives an `input`, which takes the files from
#   an earlier step's output of that name, written by the `run` with
#   `outputs`. Where the data file names actions, the steps
#   `versions` and `action-versions` run action-versions.nu, the first
#   ahead of every step that passes an action its version. The
#   workflow runs on push and pull_request, filtered by branch at
#   most, and sets neither `env` nor `defaults`. A job that runs
#   checks carries only a name, its runner, permissions, a timeout and
#   its steps. Each of its steps carries only a name, an id and either
#   `run`, one line that runs a script of .github/scripts through
#   nu.sh, or `uses` and `with`. An action of the data file's
#   `actions` takes only its version, its `input` and the inputs its
#   `with` gives, and one of its `setup`, such as the checkout, only
#   the inputs given there. So no `if`, `continue-on-error`, `shell`,
#   `env`, `working-directory` or checkout `ref` skips a check or
#   changes how it runs.
# - In a GitLab pipeline a job runs the checks it names to the
#   `runner`, a tracked script, and `languages`, this guard, as its
#   script's one line. With the pipeline's `default` and the jobs it
#   `extends`, all of them in the file, it carries only `image`, a
#   string, `interruptible`, `needs`, which is [], `script`, `stage`,
#   `tags` and `timeout`. The pipeline's own `variables` are exactly
#   the data file's `ci.variables`, the pipeline sets no workflow rules
#   and it includes only GitLab's templates, whose variables and rules
#   the guard does not read. So no `before_script`, `allow_failure`,
#   `rules`, `when` or `variables` skips a check or lets it fail
#   unseen.
#
# nix-lint.nu leaves out the hosts' hardware-configuration.nix, and
# clippy lints what its crate compiles instead.
#
#   languages.nu         prints each language and its checks, and
#                        exits 1 with a line for each problem
#   languages.nu --json  prints the same as JSON, with each check's
#                        action or flake tool

# open fails with Nushell's own error, which names the file.
# nu-lint-ignore-file: catch_builtin_error_try
#
# The guard reads the data file, a workflow and a pipeline as they are
# written, so a helper over one of their values takes any type.
# nu-lint-ignore-file: missing_in_type

# nu-lint's language server resolves a relative `use` against the
# workspace root rather than this file's directory.
# nu-lint-ignore: nu_parse_error
export use language-data.nu data
# nu-lint-ignore: nu_parse_error
use language-data.nu data-path
# nu-lint-ignore: nu_parse_error
use nix-tool.nu tool
# nu-lint-ignore: nu_parse_error
use tracked-files.nu [tracked tracked-scripts]
# nu-lint-ignore: nu_parse_error
use ../../.mise/format-table.nu [ignored read-table]

const SCRIPTS = path self .
const SCHEMA = path self ../languages.schema.json
const GITHUB = {kind: github, file: .github/workflows/ci.yml}

# A workflow GitHub runs: a YAML file directly under .github/workflows.
const GITHUB_WORKFLOW = '^\.github/workflows/[^/]+\.ya?ml$'
const GITHUB_WORKFLOWS = ".github/workflows/"

# The pipeline GitLab reads.
const GITLAB_PIPELINE = ".gitlab-ci.yml"

# StyLua's own list of files it leaves alone, which it reads with the
# --respect-ignores the format task passes it.
const STYLUA_IGNORE = ".styluaignore"

# The configurations oxfmt finds at the root without --config, and the
# key of one that lists files it leaves alone, even on stdin.
const OXFMT_CONFIGS = [.oxfmtrc.json .oxfmtrc.jsonc]
const OXFMT_IGNORE = '"ignorePatterns"\s*:'

# The steps of a GitHub workflow that run the guard and, where the data
# file names actions, the actions' version check, each with the words
# of its command.
const GUARD_STEPS = [
    [id, run, actions];
    [languages, [languages.nu], false]
    [versions, [action-versions.nu outputs >> '"$GITHUB_OUTPUT"'], true]
    [action-versions, [action-versions.nu check], true]
]

# A GitHub step runs a check's script with the flake's Nushell, both by
# their paths from the repository's root.
const NU_SH = ".github/scripts/nu.sh"
const STEP_SCRIPTS = ".github/scripts"

# The flag a check script takes to run the tool an action installed.
const FROM_PATH = "--from-path"

# The words that end a GitHub step's command by appending what it
# prints to the step's outputs.
const APPEND_OUTPUT = [>> '"$GITHUB_OUTPUT"']

# A script a GitHub step runs through nu.sh, by its path.
const STEP_SCRIPT = '^\.github/scripts/[A-Za-z0-9_-]+\.nu$'

# An argument the shell would not pass as it is written: one that
# expands, redirects, ends the command or starts a comment.
const UNSAFE_ARGUMENT = '[;&|<>$`\\(){}*?\[\]!~]|^#'

# The keys of a workflow that runs checks. Any other, such as `env` or
# `defaults`, reaches every step.
const GITHUB_WORKFLOW_KEYS = [
    name
    run-name
    on
    permissions
    concurrency
    jobs
]

# The triggers a workflow that runs checks runs on, and the one filter
# each may carry.
const GITHUB_TRIGGERS = [push pull_request]
const GITHUB_TRIGGER_KEYS = [branches]

# The keys of a GitHub job that runs checks. Any other, such as `if`,
# `needs`, `env`, `defaults` or `continue-on-error`, can skip its steps,
# change how they run or let them fail unseen.
const GITHUB_JOB_KEYS = [name runs-on permissions timeout-minutes steps]

# The keys of a step of such a job: one that runs a command, and one
# that uses an action.
const GITHUB_RUN_KEYS = [name id run]
const GITHUB_USES_KEYS = [name id uses with]

# The keys of a GitLab job that runs checks, once it has inherited the
# pipeline's defaults and its `extends`. Any other, such as
# `before_script`, `allow_failure`, `rules` or `variables`, can skip
# its script, change how it runs or let it fail unseen.
const GITLAB_JOB_KEYS = [
    image
    interruptible
    needs
    script
    stage
    tags
    timeout
]

# The top-level keys of a GitLab pipeline that every job inherits, as
# it inherits `default`.
const GITLAB_GLOBAL_DEFAULTS = [after_script before_script cache image services]

# The keys of a GitLab pipeline that are no jobs.
const GITLAB_KEYWORDS = [
    after_script
    before_script
    cache
    default
    image
    include
    services
    stages
    variables
    workflow
]

# The data file's path from the working directory, where it is under
# it, for messages.
def data-name []: nothing -> string {
    let path = data-path
    try {
        $path | path relative-to $env.PWD
    } catch {
        $path
    }
}

# Whether the value piped in is a record.
def is-record []: any -> bool {
    describe | str starts-with record
}

# Whether the value piped in is a list or a table.
def is-list []: any -> bool {
    let type = $in | describe
    ($type | str starts-with list) or ($type | str starts-with table)
}

# The checks an assignment, `format` or `lint`, names; none for an
# exemption.
def assigned []: oneof<list<string>, record> -> list<string> {
    let value = $in
    if ($value | is-record) { [] } else { $value }
}

# The checks the language piped in names, to format and to lint it.
def named-checks []: record -> list<string> {
    let language = $in
    ($language.format | assigned) ++ ($language.lint | assigned)
}

# The tracked files of the language `name`: those its pathspecs match,
# and the files without an extension whose shebang names one of its
# interpreters.
export def language-files [name: string]: nothing -> list<string> {
    let language = data | get languages | get --optional $name
    if $language == null {
        error make {
            msg: $"no language ($name) in (data-name)"
            label: {
                text: "this language"
                span: (metadata $name).span
            }
        }
    }
    let named = tracked ...$language.files
    let interpreters = $language.interpreters? | default []
    let scripts = if ($interpreters | is-empty) {
        []
    } else {
        tracked-scripts ...$interpreters
    }
    $named ++ $scripts | uniq
}

# The languages that name one of the checks `ids`.
export def check-languages [...ids: string]: nothing -> list<string> {
    data
    | get languages
    | transpose name language
    | where ($it.language | named-checks | any {|id| $id in $ids })
    | get name
}

# The tracked files a check's script takes, each with its language:
# those of every language that names a check whose `run` is `script`,
# by its file name, and `arguments`. A script passes its own
# `path self`, so it names none of its languages, and fails where no
# check runs it so.
export def check-language-files [
    script: path # the script, as its `path self` gives it
    ...arguments: string # its arguments in the `run`
]: nothing -> table<language: string, file: string> {
    let run = [
        ($script | path basename)
        ...$arguments
    ]
    let ids = data
    | get checks
    | transpose id check
    | where $it.check.run? == $run
    | get id
    if ($ids | is-empty) {
        error make {
            msg: $"no check of (data-name) runs ($run | str join ' ')"
            label: {
                text: "this script"
                span: (metadata $script).span
            }
        }
    }
    check-languages ...$ids
    | each {|name|
        language-files $name | each {|file| {language: $name, file: $file} }
    }
    | flatten
}

# The tracked files a check's script takes, as `check-language-files`
# finds them, each once.
export def check-files [
    script: path # the script, as its `path self` gives it
    ...arguments: string # its arguments in the `run`
]: nothing -> list<string> {
    check-language-files $script ...$arguments
    | each {|row| $row.file }
    | uniq
}

# The data file's `unformatted`, each group with its tracked files.
def unformatted-groups []: nothing -> list<record> {
    data
    | get --optional unformatted
    | default []
    | where ($it.files? | default [] | is-not-empty)
    | each {|entry| {files: (tracked ...$entry.files), pathspecs: $entry.files} }
}

# The tracked files the data file's `unformatted` gives: files of a
# language that .prettierignore lists, which a format check leaves
# out as the format task leaves them alone.
export def unformatted-files []: nothing -> list<string> {
    unformatted-groups | each {|group| $group.files } | flatten | uniq
}

# The repository's CI, as the data file names it.
def ci []: nothing -> record {
    data | get --optional ci | default $GITHUB
}

# The problems of the CI the data file names, `ci`, against the
# repository's tracked `files`: a file that CI does not read or that
# is not tracked, a runner that is no tracked script, the other CI's
# file, which the guard does not read, and the other CI running the
# guard.
def ci-problems [ci: record, ...files: string]: nothing -> list<string> {
    let name = data-name
    let github = $ci.kind == github
    let file = $ci.file
    let shape = if $github and not ($file =~ $GITHUB_WORKFLOW) {
        [
            (
                $"($name): ci.file ($file) is no workflow GitHub runs, "
                + "which is a YAML file directly under .github/workflows"
            )
        ]
    } else if not $github and $file != $GITLAB_PIPELINE {
        [
            $"($name): ci.file ($file) is not ($GITLAB_PIPELINE), the pipeline GitLab reads"
        ]
    } else {
        []
    }
    let untracked = if $file in $files {
        []
    } else {
        [$"($name): ci.file ($file) is not tracked"]
    }
    let runner = if $github or $ci.runner in $files {
        []
    } else {
        [
            $"($name): ci.runner ($ci.runner) is no tracked script of the repository"
        ]
    }
    let foreign = if $github {
        $files | where $it == $GITLAB_PIPELINE
    } else {
        $files | where ($it | str starts-with $GITHUB_WORKFLOWS)
    }
    let other = $foreign
    | each {|path|
        $"($path): CI the guard does not read, beside the ($ci.kind) CI ($name) names"
    }
    let running = if $github and $env.GITLAB_CI? == "true" {
        [$"the guard runs in GitLab CI, but ($name) names a GitHub workflow"]
    } else if not $github and $env.GITHUB_ACTIONS? == "true" {
        [
            $"the guard runs in GitHub Actions, but ($name) names a GitLab pipeline"
        ]
    } else {
        []
    }
    $shape ++ $untracked ++ $runner ++ $other ++ $running
}

# The keys of the definition piped in, a step or a job, beyond
# `allowed`, the ones it may carry.
def extra-keys [...allowed: string]: any -> list<string> {
    let definition = $in
    if not ($definition | is-record) {
        return []
    }
    $definition | columns | where $it not-in $allowed
}

# The words of the command piped in, as the shell splits one without
# quotes, or null for a value that is no string.
def words []: any -> oneof<list<string>, nothing> {
    let command = $in
    if ($command | describe) != string {
        return null
    }
    $command | str trim | split row --regex \s+ | compact --empty
}

# The words of the GitHub step that runs `run`.
def step-command [...run: string]: nothing -> list<string> {
    [
        $NU_SH
        $"($STEP_SCRIPTS)/($run | first)"
        ...($run | skip 1)
    ]
}

# The action a step uses, by repository, or null.
def action-of []: record -> oneof<string, nothing> {
    let uses = $in.uses?
    if ($uses | describe) != string {
        return null
    }
    $uses | str replace --regex '@.*$' ''
}

# The GitHub workflow `file` and each of its jobs, with its steps, or
# the problem that keeps them from being read.
def workflow-jobs [file: path]: nothing -> record<workflow: any, jobs: list<any>, problems: list<string>> {
    if not ($file | path exists) {
        return {
            workflow: null
            jobs: []
            problems: [$"($file) does not exist"]
        }
    }
    let workflow = open $file
    let jobs = if ($workflow | is-record) { $workflow.jobs? }
    if not ($jobs | is-record) {
        return {
            workflow: $workflow
            jobs: []
            problems: [$"($file) has no jobs"]
        }
    }
    let read = $jobs
    | items {|name, definition|
        let steps = if ($definition | is-record) { $definition.steps? }
        {
            name: $name
            definition: $definition
            steps: (
                if ($steps | is-list) {
                    $steps | where ($it | is-record)
                } else {
                    []
                }
            )
        }
    }
    {
        workflow: $workflow
        jobs: $read
        problems: []
    }
}

# The problems of the GitHub workflow `file`, piped in, itself: a key
# beyond those a workflow that runs checks needs, and a trigger it
# lacks or filters by more than branch.
def workflow-problems [file: string]: any -> list<string> {
    let workflow = $in
    if not ($workflow | is-record) {
        return []
    }
    let keys = $workflow
    | extra-keys ...$GITHUB_WORKFLOW_KEYS
    | each {|key| $"($file) sets ($key), which reaches every step" }
    let on = $workflow.on?
    let triggers = match ($on | describe | str replace --regex '<.*' '') {
        "string" => ({} | insert $on null)
        "list" | "table" => (
            $on
            | where ($it | describe) == string
            | reduce --fold {} {|name, acc| $acc | upsert $name null }
        )
        record => $on
        _ => ({})
    }
    let trigger_problems = $GITHUB_TRIGGERS
    | each {|name|
        if $triggers not-has $name {
            return [$"($file) does not run on ($name)"]
        }
        $triggers
        | get --optional $name
        | extra-keys ...$GITHUB_TRIGGER_KEYS
        | each {|key| $"($file) filters ($name) by ($key)" }
    }
    | flatten
    $keys ++ $trigger_problems
}

# The label of the GitHub step piped in, the one at `index` of the job
# `job`, for messages.
def step-label [job: string, index: int]: record -> string {
    let step = $in
    if ($step.id? | describe) == string {
        $"step ($step.id) of job ($job)"
    } else if ($step.name? | describe) == string {
        $"step '($step.name)' of job ($job)"
    } else {
        $"step ($index + 1) of job ($job)"
    }
}

# The problems of the `run` piped in, the command of the GitHub step
# `label`: it is one line that runs a script under .github/scripts
# through nu.sh, with arguments the shell passes as they are written,
# and at most appends what the script prints to the step's outputs.
def command-problems [label: string]: any -> list<string> {
    let run = $in
    let found = $run | words
    if $found == null or ($found | is-empty) {
        return [$"($label) runs no command"]
    }
    if ($run | str trim | lines | length) > 1 {
        return [$"($label) runs more than one line"]
    }
    let plain = if ($found | last 2) == $APPEND_OUTPUT {
        $found | drop 2
    } else {
        $found
    }
    let script = $plain | get --optional 1
    let shaped = (
        ($plain | first) == $NU_SH and $script != null
        and $script =~ $STEP_SCRIPT
    )
    let runner = if not $shaped {
        [
            (
                $"($label) runs `($found | str join ' ')`, no script of "
                + $"($STEP_SCRIPTS) through ($NU_SH)"
            )
        ]
    } else {
        []
    }
    let unsafe = $plain
    | skip 2
    | where $it =~ $UNSAFE_ARGUMENT
    | each {|argument|
        $"($label) passes `($argument)`, which the shell does not pass as it is written"
    }
    $runner ++ $unsafe
}

# The problems of the `with` of the GitHub step piped in, `label`: it
# uses an action of the data file's `actions` and passes it its
# version, its `input` and the inputs its `with` gives, or one of its
# `setup` and passes it the inputs given there, each with the value
# given, and no other.
def with-problems [label: string]: record -> list<string> {
    let step = $in
    let action = $step | action-of
    let data = data
    let declared = if $action != null {
        $data.actions? | default {} | get --optional $action
    }
    let setup = if $action != null {
        $data.setup? | default {} | get --optional $action
    }
    let expected = if ($declared | is-record) {
        let given = $declared.with? | default {}
        let version = if ($declared.bundled? | default false) { [] } else { [version] }
        let input = if $declared.input? == null { [] } else { [$declared.input] }
        {
            given: $given
            keys: (($given | columns) ++ $version ++ $input)
        }
    } else if ($setup | is-record) {
        {
            given: $setup
            keys: ($setup | columns)
        }
    }
    if $expected == null {
        return [
            (
                $"($label) uses ($step.uses | to json --raw), which "
                + $"(data-name) names among neither its actions nor its setup"
            )
        ]
    }
    let with = $step.with? | default {}
    if not ($with | is-record) {
        return [$"($label) passes ($action) inputs that are no mapping"]
    }
    let extra = $with
    | columns
    | where $it not-in $expected.keys
    | each {|key| $"($label) passes ($action) ($key), which (data-name) does not give it" }
    let differing = $expected.given
    | items {|key, value|
        let passed = $with | get --optional $key
        if $passed == null {
            $"($label) passes ($action) no ($key), which (data-name) gives it"
        } else if $passed != $value {
            (
                $"($label) passes ($action) ($key) ($passed | to json --raw), "
                + $"not ($value | to json --raw)"
            )
        }
    }
    | compact
    $extra ++ $differing
}

# The problems of the steps of a GitHub job that runs checks, `job`: a
# key beyond those a step that runs a command or uses an action needs,
# a command other than one script through nu.sh, and an action the
# data file does not name or inputs it does not give.
def job-step-problems []: record -> list<string> {
    let job = $in
    $job.steps
    | enumerate
    | each {|row|
        let step = $row.item
        let label = $step | step-label $job.name $row.index
        let uses = $step has uses
        let allowed = if $uses { $GITHUB_USES_KEYS } else { $GITHUB_RUN_KEYS }
        let keys = $step
        | extra-keys ...$allowed
        | each {|key| $"($label) carries ($key)" }
        let rest = if $uses {
            $step | with-problems $label
        } else {
            $step.run? | command-problems $label
        }
        $keys ++ $rest
    }
    | flatten
}

# The actions of the data file that earlier steps of the job of the
# step piped in, `located`, use to install the tool of the check `id`
# for --from-path.
def installers [id: string]: record -> list<string> {
    let located = $in
    let actions = data | get --optional actions | default {}
    $located.job.steps
    | first $located.index
    | each {|step| $step | action-of }
    | compact
    | where $id in ($actions | get --optional $it | get --optional checks | default [])
}

# The problems of a GitHub step, `located` (its job, its index there
# and the step), that runs the check `row` (its id and definition).
def github-step-problems [located: record, row: record]: nothing -> list<string> {
    let step = $located.step
    let earlier = $located.job.steps | first $located.index
    let actions = data | get --optional actions | default {}
    let label = $"($row.id): step ($row.check.step) of job ($located.job.name)"
    let expected = step-command ...$row.check.run
    let action = $step | action-of
    if $action == null {
        let found = $step.run? | words
        if $found == null {
            return [$"($label) runs no command"]
        }
        let rest = $found | skip 2
        let plain = ($found | first 2) ++ ($rest | where $it != $FROM_PATH)
        let mismatch = if $plain != $expected {
            [
                (
                    $"($label) runs `($found | str join ' ')`, not "
                    + $"`($expected | str join ' ')`"
                )
            ]
        } else {
            []
        }
        let installed = $located | installers $row.id | is-not-empty
        let listed = $actions
        | values
        | any {|declared| $row.id in ($declared.checks? | default []) }
        let from_path = $FROM_PATH in $rest
        let installation = if $from_path and not $installed {
            [
                (
                    $"($label) passes --from-path, but no earlier step uses "
                    + $"an action whose checks in (data-name) name it"
                )
            ]
        } else if $listed and not $from_path {
            [
                (
                    $"($label) passes no --from-path, though an action's "
                    + $"checks in (data-name) name it"
                )
            ]
        } else if $listed and not $installed {
            [$"($label) comes before the step that installs its tool"]
        } else {
            []
        }
        return ($mismatch ++ $installation)
    }

    let input = $actions | get --optional $action | get --optional input
    if $input == null {
        return [$"($label) uses ($action), which (data-name) gives no input"]
    }
    let with = $step.with?
    let value = if ($with | is-record) {
        $with | get --optional $input
    }
    let pattern = (
        '^\$\{\{\s*steps\.(?<feeder>[A-Za-z0-9_-]+)\.outputs\.'
        + '(?<output>[A-Za-z0-9_-]+)\s*\}\}$'
    )
    let reference = if ($value | describe) == string {
        $value | parse --regex $pattern | get --optional 0
    }
    if $reference == null or $reference.output != $input {
        return [
            (
                $"($label) passes ($action) no ($input) from an earlier "
                + $"step's output ($input)"
            )
        ]
    }
    let feeding = $earlier | where id? == $reference.feeder | get --optional 0
    let feeder = $"($row.id): step ($reference.feeder) of job ($located.job.name)"
    if $feeding == null {
        return [$"($feeder) is no earlier step"]
    }
    let wanted = $expected ++ [outputs >> '"$GITHUB_OUTPUT"']
    let found = $feeding.run? | words
    if $found != $wanted {
        [
            (
                $"($feeder) runs `($found | default [] | str join ' ')`, "
                + $"not `($wanted | str join ' ')`"
            )
        ]
    } else {
        []
    }
}

# How a GitHub step, `located`, runs the check `row` (its id and
# definition): the action it uses, the action an earlier step installs
# the tool with for --from-path, or the flake's tool.
def github-runner [row: record, located: record]: nothing -> string {
    let script = $row.check.run | first
    let action = $located.step | action-of
    if $action != null {
        return $action
    }
    let found = $located.step.run? | words | default []
    if $FROM_PATH not-in $found {
        return $"flake: ($script)"
    }
    let found_installers = $located | installers $row.id
    if ($found_installers | is-empty) {
        $"flake: ($script)"
    } else {
        $"($found_installers | last): ($script)"
    }
}

# What runs each check in the GitHub workflow `ci` names, by id, and
# the problems of that wiring.
def github-wiring [
    ci: record # the data file's `ci`
    checks: table # each check's id and definition
]: nothing -> record<runners: record, problems: list<string>> {
    let file = $ci.file
    let read = workflow-jobs $file
    let located = $read.jobs
    | each {|job|
        $job.steps
        | enumerate
        | each {|step|
            {job: $job, index: $step.index, step: $step.item, id: $step.item.id?}
        }
    }
    | flatten
    let check_steps = $checks | each {|row| $row.check.step }
    let ids = $checks | get id
    let actions = data | get --optional actions | default {}
    let guard_steps = $GUARD_STEPS
    | where (not $it.actions) or ($actions | is-not-empty)
    let held = ($guard_steps | get id) ++ $check_steps
    let served = $actions
    | items {|repository, declared|
        $declared.checks?
        | default []
        | where $it not-in $ids
        | each {|id| $"($repository): its checks name ($id), which is no check" }
    }
    | flatten
    let job_problems = $read.jobs
    | where ($it.steps | any {|step| $step.id? in $held })
    | each {|job|
        let keys = $job.definition
        | extra-keys ...$GITHUB_JOB_KEYS
        | each {|key| $"job ($job.name) of ($file) carries ($key)" }
        $keys ++ ($job | job-step-problems)
    }
    | flatten

    let guard_problems = $guard_steps
    | each {|wanted|
        let found = $located | where id == $wanted.id
        if ($found | is-empty) {
            return [$"($file) has no step ($wanted.id)"]
        }
        let expected = step-command ...$wanted.run
        $found
        | where ($it.step.run? | words) != $expected
        | each {|step|
            (
                $"step ($wanted.id) of job ($step.job.name) does not run "
                + $"`($expected | str join ' ')`"
            )
        }
    }
    | flatten
    let unversioned = $located
    | each {|found|
        let action = $found.step | action-of
        let declared = if $action != null {
            $actions | get --optional $action
        }
        let versioned = (
            ($declared | is-record)
            and not ($declared.bundled? | default false)
        )
        let earlier = $found.job.steps | first $found.index
        if $versioned and ($earlier | all {|step| $step.id? != versions }) {
            let label = $found.step | step-label $found.job.name $found.index
            $"($label) uses ($action), whose version no earlier step versions reads"
        }
    }
    | compact

    let check_problems = $checks
    | each {|row|
        let found = $located | where id == $row.check.step
        if ($found | is-empty) {
            return [$"($row.id): ($file) has no step ($row.check.step)"]
        }
        $found
        | each {|step| github-step-problems $step $row }
        | flatten
    }
    | flatten

    let runners = $checks
    | reduce --fold {} {|row, acc|
        let script = $row.check.run | first
        let found = $located | where id == $row.check.step | get --optional 0
        let runner = if $found == null {
            $"flake: ($script)"
        } else {
            github-runner $row $found
        }
        $acc | insert $row.id $runner
    }
    {
        runners: $runners
        problems: (
            $read.problems ++ ($read.workflow | workflow-problems $file)
            ++ $served ++ $job_problems ++ $guard_problems ++ $unversioned
            ++ $check_problems
        )
    }
}

# The defaults every job of the GitLab pipeline `pipeline` inherits:
# its `default`, over the same keys at its top level.
def gitlab-defaults [pipeline: record]: nothing -> record {
    let global = $GITLAB_GLOBAL_DEFAULTS
    | reduce --fold {} {|key, acc|
        let value = $pipeline | get --optional $key
        if $value == null { $acc } else { $acc | insert $key $value }
    }
    let declared = $pipeline.default?
    $global | merge (if ($declared | is-record) { $declared } else { {} })
}

# The job `name` of the GitLab pipeline `pipeline`, with the keys it
# inherits through `extends` from the file's other jobs underneath its
# own, and each job it extends that the file does not hold, such as an
# `include`d one, which adds keys the guard cannot read.
def gitlab-job [
    pipeline: record # the pipeline file
    name: string # the job
    --depth: int = 0 # how many `extends` led here
]: nothing -> record<job: record, unresolved: list<string>> {
    let job = $pipeline | get --optional $name
    if not ($job | is-record) or $depth > 10 {
        return {
            job: {}
            unresolved: [$name]
        }
    }
    let extends = $job.extends?
    let parents = if ($extends | describe) == string {
        [$extends]
    } else if ($extends | is-list) {
        $extends | where ($it | describe) == string
    } else {
        []
    }
    let resolved = $parents
    | each {|parent| gitlab-job $pipeline $parent --depth ($depth + 1) }
    {
        job: (
            $resolved
            | reduce --fold {} {|parent, acc| $acc | merge $parent.job }
            | merge ($job | reject --optional extends)
        )
        unresolved: ($resolved | each {|parent| $parent.unresolved } | flatten)
    }
}

# The problems of the `variables` piped in, those of the GitLab
# pipeline `file` itself, against the data file's `ci.variables`, in
# `ci`: a variable the data file does not give, and one it gives that
# the pipeline lacks or sets to another value.
def variable-problems [file: string, ci: record]: any -> list<string> {
    let set = $in | default {}
    if not ($set | is-record) {
        return [$"($file) sets variables that are no mapping"]
    }
    let name = data-name
    let declared = $ci.variables? | default {}
    let extra = $set
    | columns
    | where $declared not-has $it
    | each {|key| $"($file) sets the variable ($key), which ($name) does not give it" }
    let differing = $declared
    | items {|key, value|
        let found = $set | get --optional $key
        if $found == null {
            $"($file) sets no variable ($key), which ($name) gives it"
        } else if $found != $value {
            (
                $"($file) sets the variable ($key) to ($found | to json --raw), "
                + $"not ($value | to json --raw)"
            )
        }
    }
    | compact
    $extra ++ $differing
}

# What runs each check in the GitLab pipeline `ci` names, through its
# `runner` script, by id, and the problems of that wiring.
def gitlab-wiring [
    ci: record # the data file's `ci`
    checks: table # each check's id and definition
]: nothing -> record<runners: record, problems: list<string>> {
    let file = $ci.file
    if not ($file | path exists) {
        return {
            runners: {}
            problems: [$"($file) does not exist"]
        }
    }
    let pipeline = open $file
    if not ($pipeline | is-record) {
        return {
            runners: {}
            problems: [$"($file) has no jobs"]
        }
    }
    let ids = $checks | get id
    let defaults = gitlab-defaults $pipeline
    let jobs = $pipeline
    | columns
    | where $it not-in $GITLAB_KEYWORDS
    | where not ($it | str starts-with .)
    | each {|name|
        let resolved = gitlab-job $pipeline $name
        {
            name: $name
            job: ($defaults | merge $resolved.job)
            unresolved: $resolved.unresolved
        }
    }
    let workflow = $pipeline.workflow?
    let rules = if ($workflow | is-record) and ($workflow.rules? != null) {
        [$"($file) sets workflow rules, which can keep every job from running"]
    } else {
        []
    }
    # A GitLab template is GitLab's own; any other file the pipeline
    # includes can add defaults or workflow rules the guard does not
    # read.
    let included = $pipeline.include?
    let entries = if $included == null {
        []
    } else if ($included | is-list) {
        $included
    } else {
        [$included]
    }
    let unread = $entries
    | where not (($it | is-record) and ($it | columns) == [template])
    | each {|entry|
        $"($file) includes ($entry | to nuon), which the guard does not read"
    }
    let skipped = $rules ++ $unread ++ ($pipeline.variables? | variable-problems $file $ci)

    let read = $jobs
    | each {|row|
        # A string, or a list of them, nested as YAML anchors leave it.
        let script = $row.job.script?
        let lines = if $script == null {
            []
        } else if ($script | is-list) {
            $script | flatten
        } else {
            [$script]
        }
        let commands = $lines | each {|line| $line | words }
        let calls = $commands
        | compact
        | where ($it | get --optional 0) == $ci.runner
        if ($calls | is-empty) {
            return {runs: [], problems: []}
        }
        let unreadable = if null in $commands {
            [$"($row.name): a line of its script is no command"]
        } else {
            []
        }
        let beside = if ($lines | length) > 1 {
            [$"($row.name): runs more than ($ci.runner) in its script"]
        } else {
            []
        }
        let names = $calls | each {|call| $call | skip 1 } | flatten
        let unknown = $names
        | where $it not-in $ids and $it != languages
        | each {|name| $"($row.name): runs ($name), which is no check" }
        let keys = $row.job
        | extra-keys ...$GITLAB_JOB_KEYS
        | each {|key| $"($row.name): carries ($key)" }
        let image = $row.job.image?
        let entrypoint = if $image == null or ($image | describe) == string {
            []
        } else {
            [
                (
                    $"($row.name): its image is no string, so it can set "
                    + "an entrypoint or a user that changes how its script runs"
                )
            ]
        }
        let unresolved = $row.unresolved
        | each {|name| $"($row.name): extends ($name), which is no job of ($file)" }
        let needs = if $row.job.needs? != [] {
            [
                (
                    $"($row.name): needs ($row.job.needs? | to nuon), not [], "
                    + "so it can wait on a job or take its artifacts"
                )
            ]
        } else {
            []
        }
        {
            runs: ($names | each {|name| {job: $row.name, name: $name} })
            problems: (
                $unreadable ++ $beside ++ $unknown ++ $keys ++ $entrypoint
                ++ $unresolved ++ $needs
            )
        }
    }
    let runs = $read | get runs | flatten
    let named = $runs | each {|run| $run.name }
    let missing = $checks
    | where id not-in $named
    | each {|row| $"($row.id): no job of ($file) runs it" }
    let guard = if languages in $named {
        []
    } else {
        [$"no job of ($file) runs the guard, languages"]
    }
    let runners = $checks
    | reduce --fold {} {|row, acc|
        let jobs = $runs | where name == $row.id | get job | uniq
        let script = $row.check.run | first
        $acc
        | insert $row.id $"flake: ($script), job ($jobs | str join ', ')"
    }
    {
        runners: $runners
        problems: (
            $skipped ++ ($read | get problems | flatten) ++ $missing ++ $guard
        )
    }
}

# What runs each check in CI, by id, and the problems of that wiring.
def wiring [checks: table]: nothing -> record<runners: record, problems: list<string>> {
    let ci = ci
    if $ci.kind == gitlab {
        gitlab-wiring $ci $checks
    } else {
        github-wiring $ci $checks
    }
}

# The problems of the oxfmt configurations the format task's command
# lines name, with the data file's in place of the table's, and of one
# at the root: each that sets ignorePatterns, a second list of files
# no formatter touches beside .prettierignore.
def oxfmt-problems []: nothing -> list<string> {
    let declared = data | get --optional formatters | default {}
    let named = read-table
    | get formatters
    | merge $declared
    | values
    | where command == oxfmt
    | each {|formatter|
        let args = $formatter.args
        $args
        | enumerate
        | each {|row|
            let next = $args | get --optional ($row.index + 1)
            if $row.item in ["-c" "--config"] {
                $next
            } else {
                $row.item | parse --regex '^(?:-c|--config)=(?<path>.+)$' | get --optional 0.path
            }
        }
        | compact
    }
    | flatten
    $named ++ $OXFMT_CONFIGS
    | uniq
    | where ($it | path exists)
    | where (open --raw $it | decode utf-8) =~ $OXFMT_IGNORE
    | each {|config|
        (
            $"($config): its ignorePatterns leave files out of oxfmt, the "
            + "format task and oxfmt-format included; .prettierignore is "
            + "the one such list"
        )
    }
}

# The problems of the data file against ../languages.schema.json, which
# every other problem's reading of it depends on.
def schema-problems []: nothing -> list<string> {
    let result = ^(tool check-jsonschema) --schemafile $SCHEMA (data-path)
    | complete
    if $result.exit_code == 0 {
        []
    } else {
        [$"(data-name): ($result.stdout)($result.stderr | str trim)"]
    }
}

# The problems of the assignment `kind` of the language piped in: each
# check it names that `checks` does not have.
def assignment-problems [
    kind: string # `format` or `lint`
    checks: record # every check, by id
]: record -> list<string> {
    let language = $in
    $language
    | get --optional $kind
    | assigned
    | where $checks not-has $it
    | each {|id| $"($language.name): ($kind) names ($id), which is no check" }
}

# The problems of the checks themselves: a script that does not exist,
# a check no language names, a `run` that names a language, and a
# `run` two checks share.
def check-problems [checks: table, languages: table]: nothing -> list<string> {
    let names = $languages | get name
    let referenced = $languages
    | each {|language| $language | named-checks }
    | flatten
    | uniq
    let own = $checks
    | each {|row|
        let script = $row.check.run | first
        let missing = if not ($SCRIPTS | path join $script | path exists) {
            [$"($row.id): runs ($script), which does not exist"]
        } else {
            []
        }
        let unnamed = if $row.id not-in $referenced {
            [$"($row.id): no language names it"]
        } else {
            []
        }
        let listed = $row.check.run
        | skip 1
        | where $it in $names
        | each {|name|
            (
                $"($row.id): its run names the language ($name); a check "
                + "takes the files of every language that names it"
            )
        }
        $missing ++ $unnamed ++ $listed
    }
    | flatten
    let shared = $checks
    | each {|row| {id: $row.id, run: ($row.check.run | str join " ")} }
    | group-by run --to-table
    | where ($it.items | length) > 1
    | each {|group|
        $"($group.items | get id | str join ', '): one run, ($group.run)"
    }
    let formatting = $languages
    | each {|language| $language.format | assigned }
    | flatten
    let both = $languages
    | each {|language| $language.lint | assigned }
    | flatten
    | where $it in $formatting
    | uniq
    | each {|id| $"($id): named both to format a language and to lint one" }
    $own ++ $shared ++ $both
}

def main [
    --json # print the coverage as JSON
]: nothing -> nothing {
    let invalid = schema-problems
    if ($invalid | is-not-empty) {
        for problem in $invalid {
            print --stderr $problem
        }
        exit 1
    }

    let data = data
    let name = data-name
    let checks = $data.checks
    | transpose id check
    | each {|row|
        let check = $row.check | upsert step ($row.check.step? | default $row.id)
        {id: $row.id, check: $check}
    }
    let ci = wiring $checks

    let languages = $data.languages
    | transpose name language
    | each {|row|
        {
            name: $row.name
            files: (language-files $row.name)
            format: $row.language.format
            lint: $row.language.lint
        }
    }
    let data_files = $data.data
    | each {|entry|
        {files: (tracked ...$entry.files), pathspecs: $entry.files}
    }

    let claimed = $languages | get files | flatten | uniq
    let exempt = $data_files | get files | flatten | uniq
    let all = tracked

    let unassigned = $all
    | where $it not-in $claimed and $it not-in $exempt
    | each {|file|
        $"($file): in no language of ($name) and not among its data"
    }
    let both = $exempt
    | where $it in $claimed
    | each {|file| $"($file): both data and in a language" }
    let stale = $data_files
    | where ($it.files | is-empty)
    | each {|entry| $"data ($entry.pathspecs | str join ', ') matches no file" }

    # What .prettierignore lists no format check holds, so each file is
    # one `unformatted` gives with the reason, and the reverse.
    let groups = unformatted-groups
    let unformatted = $groups | each {|group| $group.files } | flatten | uniq
    let listed = ignored ...$all | where $it in $all
    let undeclared = $listed
    | where $it not-in $unformatted
    | each {|file|
        (
            $"($file): .prettierignore lists it, so no format check holds "
            + $"it, but ($name) gives no reason among its unformatted"
        )
    }
    let unlisted = $unformatted
    | where $it not-in $listed
    | each {|file|
        $"($file): among the unformatted of ($name), but .prettierignore does not list it"
    }
    let stale_unformatted = $groups
    | where ($it.files | is-empty)
    | each {|group| $"unformatted ($group.pathspecs | str join ', ') matches no file" }
    let stylua = $all
    | where ($it | path basename) == $STYLUA_IGNORE
    | each {|file|
        (
            $"($file): StyLua leaves alone what it lists, the format task "
            + "and lua-format included; .prettierignore is the one such list"
        )
    }
    let assignments = $languages
    | each {|language|
        [format lint]
        | each {|kind| $language | assignment-problems $kind $data.checks }
        | flatten
    }
    | flatten
    let problems = (
        $unassigned ++ $both ++ $stale ++ $undeclared ++ $unlisted
        ++ $stale_unformatted ++ $stylua ++ (oxfmt-problems) ++ $assignments
        ++ (check-problems $checks $languages)
        ++ (ci-problems (ci) ...$all) ++ $ci.problems
    )

    let checks_by_id = $checks | reduce --fold {} {|row, acc|
        $acc | insert $row.id $row.check
    }
    let coverage = $languages
    | each {|language|
        let describe = {|value|
            if ($value | is-record) {
                {exempt: $value.exempt}
            } else {
                $value
                | each {|id|
                    let check = $checks_by_id | get --optional $id
                    if $check == null {
                        {check: $id}
                    } else {
                        {
                            check: $id
                            runs: $check.description
                            ci: ($ci.runners | get --optional $id)
                        }
                    }
                }
            }
        }
        {
            language: $language.name
            files: ($language.files | length)
            format: (do $describe $language.format)
            lint: (do $describe $language.lint)
        }
    }

    if $json {
        print ($coverage | to json --indent 2)
    } else {
        let summary = $coverage
        | each {|row|
            let label = {|value|
                if ($value | is-record) {
                    "exempt"
                } else {
                    $value | get check | str join ", "
                }
            }
            {
                language: $row.language
                files: $row.files
                format: (do $label $row.format)
                lint: (do $label $row.lint)
            }
        }
        print ($summary | table --index false)
    }

    for problem in $problems {
        print --stderr $problem
    }
    if ($problems | is-not-empty) {
        exit 1
    }
}
