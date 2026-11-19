# Runs each my.mergedSettings entry's merge in the manifest, merge-json
# or merge-toml, in turn, on its file and on each of its copies the
# entry's globs find. Either skips a file it cannot merge and exits
# 0, so a failure is unexpected; it is reported, and the rest still
# run, since it must not stop the activation.
#
# The caret states that an external is meant.
# nu-lint-ignore-file: remove_hat_not_builtin

# Where a merge keeps the strategies beside a state.
def strategies-state []: string -> string {
    path parse | update extension strategies.json | path join
}

def main []: nothing -> nothing {
    let entries = try {
        open --raw '@manifest@' | from json
    } catch {
        print --stderr (
            "merged settings: the manifest is unreadable, "
            + "nothing merged"
        )
        []
    }
    for entry in $entries {
        # A copy's state sits beside the entry's, named by a hash of the
        # copy's path.
        let copies = $entry.state
        | path parse
        | update extension copies
        | path join
        let copied = (
            $entry.copies
            | each {|pattern| glob $pattern }
            | flatten
            | each {|copy|
                let id = $copy | hash sha256 | str substring 0..15
                {file: $copy, state: ($copies | path join $"($id).json")}
            }
        )
        # A copy holds what the file held when its program took it, so
        # one with no state yet starts from the file's state before this
        # run replaces it, and what the file has stopped declaring since
        # is taken back out of the copy too.
        let unseeded = if ($entry.state | path exists) {
            $copied | where not ($it.state | path exists)
        } else {
            []
        }
        for copy in $unseeded {
            try {
                mkdir ($copy.state | path dirname)
                cp $entry.state $copy.state
                let strategies = $entry.state | strategies-state
                if ($strategies | path exists) {
                    cp $strategies ($copy.state | strategies-state)
                }
            } catch {
                print --stderr $"($entry.name): ($copy.file) not seeded"
            }
        }
        let own = {file: $entry.file, state: $entry.state}
        for target in ([$own] | append $copied) {
            try {
                (
                    ^$entry.merge $entry.name $target.file $entry.declared
                    $target.state $entry.strategies
                )
            } catch {
                print --stderr $"($entry.name): ($target.file) not merged"
            }
        }
    }
}
