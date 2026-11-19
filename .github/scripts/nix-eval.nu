#!/usr/bin/env nu

# Forces a full evaluation of the flake attribute named in the argument
# without building the configuration itself; fetched sources read at
# evaluation time are still realised. The `work` and `dracula-pro`
# inputs are private trees that exist on no runner, so their stubs stand
# in for them.
def main [
    attribute: string # A flake attribute, such as `.#name.drvPath`
]: nothing -> nothing {
    (
        nix eval --raw --override-input work path:./stubs/work
        --override-input dracula-pro path:./stubs/dracula-pro $attribute
    )
}
