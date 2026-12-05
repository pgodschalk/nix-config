# Usage: commit-msg MESSAGE-FILE
#
# git's commit-msg hook: commitlint with the profile's config. Git runs
# the repository's own hook after it.
#
# Unlike prepare-commit-msg this runs for `git commit -m` too, and Zed's
# commits reach it, which is the only place the rules are enforced for a
# GUI commit.
#
# The caret states that an external binary is meant, and a profiles file
# that cannot be read is to end the script.
#
# nu-lint-ignore-file: remove_hat_not_builtin, catch_builtin_error_try

# nu-launcher's --include-path puts argv.nu in reach; the linter has no
# such path.
# nu-lint-ignore: nu_parse_error
use argv.nu

def main []: nothing -> nothing {
    let arguments = argv

    # A root commit is skipped: tools that create a repository, Orca
    # among them, commit it with a fixed message such as "Initial
    # commit" that no profile's rules allow, and abort when it fails.
    let unborn = (
        ^'@git@' rev-parse --verify --quiet HEAD | complete
    ).exit_code != 0
    if $unborn {
        return
    }

    # From git config rather than the environment, so it follows the
    # repository: a hook launched by a GUI has no shell context.
    let name = (^'@git@' config --get commitmsg.profile | complete).stdout
    | str trim --right --char "\n"
    let settings = open '@profiles@'
    let profile = $settings.profiles
    | get --optional $name
    | default $settings.global

    try {
        (
            ^'@commitlint@' --config $profile.commitlintConfig
                --edit ($arguments | first)
        )
    } catch {
        exit 1
    }
}
