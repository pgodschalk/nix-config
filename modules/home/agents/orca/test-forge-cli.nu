# The `orca-forge-cli` check: runs forge-cli.nu behind its launcher as
# built for glab, $glab, and for gh, $gh, over a table of command lines,
# in a clone whose remote is git.work.example. The stand-in CLI prints
# the token it is handed, which is its fnox profile's name.
#
# The caret states that an external is meant, a builtin that fails is to
# end the check, a failure is about the run rather than any span of
# source, a row reads as the command line it is, quoted or not, a
# verdict is ordered tests of several values, which no `match` on one of
# them states, and a text is searched for as the literal it is.
#
# nu-lint-ignore-file: remove_hat_not_builtin, catch_builtin_error_try
# nu-lint-ignore-file: add_label_to_error, string_may_be_bare
# nu-lint-ignore-file: if_else_chain_to_match, contains_to_regex_op

# What a row's launcher must not inherit from the build.
const CLEARED = [
    GITLAB_TOKEN
    GH_TOKEN
    GITLAB_HOST
    GL_HOST
    GH_HOST
    GITLAB_API_HOST
]

# The command lines: the token the CLI must be handed, a text its output
# must hold when one is given, the variables set for the run, and the
# tool with its arguments.
const ROWS = [
    [token holds environment command];

    # The host: the remote's, a variable's, a flag's.
    [glab-work "host=git.work.example" {} [glab mr list]]
    [glab "host=gitlab.com" {GL_HOST: gitlab.com} [glab mr list]]
    [glab "host=gitlab.com" {GITLAB_HOST: "https://gitlab.com"} [glab mr list]]
    [glab "host=gitlab.com" {GL_HOST: "https://gitlab.com/"} [glab mr list]]
    [glab "" {} [glab mr list --hostname gitlab.com]]
    [none "" {GITLAB_HOST: unmapped.example} [glab mr list]]
    [glab-work "--hostname git.work.example" {} [glab auth status]]
    [glab-work "" {GITLAB_TOKEN: inherited} [glab mr list]]
    [
        glab-work
        "host=git.work.example"
        {GITLAB_API_HOST: evil.example}
        [glab mr list]
    ]

    # An argument that names another host costs the token.
    [none "" {} [glab mr list -R "evil.example/team/repo"]]
    [none "" {} [glab mr list "-wRevil.example/team/repo"]]
    [none "" {} [glab mr list -wR "evil.example/team/repo"]]
    [none "" {} [glab mr list "--repo=https://evil.example/team/repo"]]
    [none "" {} [glab mr list --repo "git@evil.example:team/repo.git"]]
    [none "" {} [glab mr view "evil.example/g/n/r"]]
    [none "" {} [glab repo view "git@evil.example:team/repo.git"]]
    [none "" {} [glab repo clone "https://evil.example/team/repo"]]
    [none "" {} [glab api "https://evil.example/api/v4/user"]]
    [none "" {} [glab mr create --head "evil.example/a/b"]]
    [none "" {} [glab mr create -f -R "evil.example/team/repo"]]
    [
        none
        ""
        {}
        [glab mr view "--" "https://evil.example/a/b/-/merge_requests/1"]
    ]
    [
        none
        ""
        {}
        [
            glab
            auth
            login
            --hostname
            git.work.example
            --api-host
            "evil.example:3443"
        ]
    ]
    [none "" {GITLAB_TOKEN: inherited} [glab mr list -R "evil.example/a/b"]]

    # A host after the authority's end, or before the userinfo's last @,
    # is not the one the request goes to.
    [
        none
        ""
        {}
        [glab mr list "--repo=https://evil.example/@git.work.example/x"]
    ]
    [none "" {} [glab mr list -R "https://evil.example?@git.work.example/x"]]
    [none "" {} [glab repo clone "https://evil.example#@git.work.example/x"]]
    [
        none
        ""
        {}
        [glab mr list -R "https://user@git.work.example@evil.example/team/repo"]
    ]
    [
        none
        ""
        {}
        [glab repo view "git@git.work.example@evil.example:team/repo.git"]
    ]
    [
        none
        "host=evil.example"
        {GITLAB_HOST: "https://evil.example/@gitlab.com/x"}
        [glab mr list]
    ]
    [
        glab-work
        ""
        {}
        [
            glab
            mr
            list
            "--repo=https://user:pass@git.work.example:8443/team/repo"
        ]
    ]

    # One that names the same host, or none, keeps it.
    [glab-work "" {} [glab mr list -R "team/repo"]]
    [glab-work "" {} [glab mr list -R "group/sub/repo"]]
    [glab-work "" {} [glab mr list -R "git.work.example/team/repo"]]
    [glab-work "" {} [glab mr list "--repo=git@git.work.example:team/repo.git"]]
    [glab-work "" {} [glab issue list --label "bug:high" "team/repo"]]

    # A URL in free text keeps it.
    [
        glab-work
        ""
        {}
        [
            glab
            mr
            create
            -t
            "Fix: see https://evil.example/x"
            -d
            "body https://evil.example/y"
            --fill
        ]
    ]
    [
        glab-work
        ""
        {}
        [
            glab
            mr
            create
            --description
            "https://evil.example/y"
            "--title=https://evil.example"
        ]
    ]
    [
        glab-work
        ""
        {}
        [
            glab
            api
            -X
            POST
            "projects/:id/notes"
            -f
            "body=https://evil.example"
        ]
    ]
    [
        glab-work
        ""
        {}
        [glab api "projects/:id/notes" "--field=url=https://evil.example"]
    ]

    # gh sends its token to github.com alone, and keeps an inherited
    # one.
    [gh "" {} [gh pr list]]
    [gh "" {} [gh pr list -R "https://evil.example/o/r"]]
    [inherited "" {GH_TOKEN: inherited} [gh pr list]]
    [gh "--hostname github.com" {} [gh auth status]]
    [none "" {} [gh pr list --hostname ghe.example]]
]

# Ends the check with its message.
def fail [message: string]: nothing -> error {
    error make --unspanned {msg: $"orca-forge-cli: ($message)"}
}

# What is wrong with a row's run, empty when nothing is: the launcher
# fails, its output opens with another token, or lacks the text.
def failure [row: record]: nothing -> list<string> {
    let tool = $row.command | first
    let arguments = $row.command | skip 1
    let launcher = $env | get --optional $tool
    if $launcher == null or ($launcher | is-empty) {
        fail $"the derivation sets no ($tool)"
    }
    hide-env --ignore-errors ...$CLEARED
    let result = with-env $row.environment {
        ^$launcher ...$arguments | complete
    }
    let output = $result.stdout | str trim --right --char "\n"
    let line = $"($tool) ($arguments | str join ' ')"
    let variables = $row.environment
    | items {|name, value| $"($name)=($value)" }
    | str join " "
    if $result.exit_code != 0 {
        [$"FAIL: ($line) \(($variables)\): exit code ($result.exit_code)"]
    } else if not ($"($output) " | str starts-with $"token=($row.token) ") {
        [
            (
                $"FAIL: ($line) \(($variables)\): wanted"
                + $" token=($row.token), got ($output)"
            )
        ]
    } else if not ($output | str contains $row.holds) {
        [$"FAIL: ($line): ($output) lacks ($row.holds)"]
    } else {
        []
    }
}

# Makes the clone, runs every row in it and fails when any row does.
def main []: nothing -> nothing {
    let clone = $env.TMPDIR | path join clone
    mkdir $clone
    cd $clone
    for arguments in [
        [init --quiet .]
        [remote add origin "git@git.work.example:team/repo.git"]
    ] {
        let git = ^git ...$arguments | complete
        if $git.exit_code != 0 {
            fail $"git ($arguments | first) fails: ($git.stderr)"
        }
    }

    let failures = $ROWS | each {|row| failure $row } | flatten
    for message in $failures {
        print --stderr $message
    }
    print $"orca-forge-cli: ($ROWS | length) rows ran"
    if ($failures | is-not-empty) {
        fail $"($failures | length) rows failed"
    }
}
