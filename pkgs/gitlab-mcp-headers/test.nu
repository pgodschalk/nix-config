# Drives gitlab-mcp-headers, the command given as the only argument and
# built against a stand-in secret cache that knows the profile `known`
# alone, and fails on the first case whose exit code or output is
# wrong. The commands under test are arguments and their exit codes are
# the results, and a failing step should end the test, so none of these
# lints applies.
# nu-lint-ignore-file: unhandled_external_error, catch_builtin_error_try
# nu-lint-ignore-file: external_script_as_argument

def main [
    command: path # the gitlab-mcp-headers to drive
]: nothing -> nothing {
    let known = ^$command known | complete
    if $known.exit_code != 0 {
        print --stderr $"known profile: exit ($known.exit_code)"
        exit 1
    }
    let headers = $known.stdout | from json
    if $headers.Authorization? != "Bearer stand-in-token" {
        print --stderr "known profile: no bearer header with the cached token"
        exit 1
    }
    let listed = $headers.X-Gitlab-Enabled-Mcp-Server-Tools?
    let tools = if $listed == null {
        []
    } else {
        $listed | split row ","
    }
    let destructive = [
        accept_merge_request
        add_commit
        delete_pipeline
        fork_repository
        save_pipeline
        save_pipeline_job
        save_project
        start_duo_session
    ]
    let leaked = $destructive | where $it in $tools
    if ($leaked | is-not-empty) or ($tools | is-empty) {
        print --stderr (
            $"tool list: ($leaked | str join ',') listed, "
            + "or none at all"
        )
        exit 1
    }

    let unknown = ^$command unknown | complete
    if $unknown.exit_code == 0 or ($unknown.stdout | str trim | is-not-empty) {
        print --stderr (
            "unknown profile: headers printed, "
            + "so the server would connect"
        )
        exit 1
    }
    print "gitlab-mcp-headers: 3 cases passed"
}
