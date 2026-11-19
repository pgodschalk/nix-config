#!/usr/bin/env nu

# Refreshes the Nix hashes a Renovate bump leaves stale, for the
# Renovate workflow (.github/workflows/renovate-hashes.yml).
#
#   compute  finds each fixed-output derivation that a branch changes
#            against its merge base, and writes {old, new} hash pairs.
#   apply    rewrites those pairs in the files the branch changes, and
#            re-locks a flake input whose ref flake.nix has moved.
#   publish  commits what apply and git-files.nu changed, pushes it and
#            starts CI on it.
#
# A source that evaluation itself fetches, such as the templates
# modules/home/git/upstream.nix pins, is fixed first, from the error
# the evaluation stops with.
# A flat fixed-output derivation with a URL is prefetched, so it covers
# every system: each of its URLs in turn, a mirror:// one as each of
# nixpkgs' mirrors of its site, until one fetches. Any other is built,
# which only its own system can do.
# The `work` and `dracula-pro` inputs are private trees that exist on no
# runner, so their stubs stand in for them.
#
# A failing external command or builtin ends the script with its own
# error, which is what the workflow wants, so none is wrapped in `try`.
# nu-lint-ignore-file: catch_builtin_error_try, unhandled_external_error

const OVERRIDES = [
    --override-input
    work
    path:./stubs/work
    --override-input
    dracula-pro
    path:./stubs/dracula-pro
]

const SYSTEMS = [aarch64-darwin aarch64-linux x86_64-darwin x86_64-linux]

# The flake's derivations each target of `compute` evaluates, and
# whether it also prefetches the assets of every system.
const TARGETS = {
    darwin: {
        attributes: [darwinConfigurations.Patricks-MacBook-Pro.system]
        assets: false
    }
    linux: {
        attributes: [
            'homeConfigurations."patrick@linux".activationPackage'
            nixosConfigurations.galaxy.config.system.build.toplevel
        ]
        assets: true
    }
}

# What nix prints when a fixed-output derivation has the wrong hash.
const MISMATCH = (
    r#'hash mismatch in fixed-output derivation '(?<drv>[^']+)''#
    + r#'(?s:.*?)got:\s+(?<hash>\S+)'#
)

# What nix prints when evaluation itself fetches a fixed-output
# derivation, a source a module reads while evaluating, and finds its
# hash wrong.
const EVAL_MISMATCH = (
    r#'hash mismatch in fixed-output derivation '[^']+':\s+'#
    + r#'specified:\s+(?<old>\S+)\s+got:\s+(?<new>\S+)'#
)

# An input flake.nix pins to a ref of a GitHub repository.
const PINNED = (
    '(?s)(?<name>[\w-]+) = \{\s*url = "github:'
    + '(?<owner>[^/"]+)/(?<repo>[^/"]+)/(?<ref>[^"]+)"'
)

# Every derivation in the closure of the flake's derivation `attribute`,
# evaluated in `dir`.
def attribute-closure [dir: path, attribute: string]: nothing -> list<string> {
    cd $dir
    let drv = nix eval --raw ...$OVERRIDES $".#($attribute).drvPath"
    nix-store --query --requisites $drv | lines
}

# The sources of pkgs/`file` on every system, evaluated at `dir`.
def package-sources [dir: path, file: string]: nothing -> list<string> {
    let script = $env.FILE_PWD | path join package-sources.nix
    $SYSTEMS
    | each {|system|
        let result = with-env {
            PACKAGE_SOURCES_ROOT: ($dir | path expand)
            PACKAGE_SOURCES_FILE: $file
            PACKAGE_SOURCES_SYSTEM: $system
        } {
            nix eval --impure --raw --file $script | complete
        }
        if $result.exit_code != 0 {
            error make {
                msg: (
                    $"package-sources failed for pkgs/($file) on ($system):\n"
                    + $result.stderr
                )
                label: {text: "this package", span: (metadata $file).span}
            }
        }
        $result.stdout | lines | where ($it | is-not-empty)
    }
    | flatten
}

# The URLs a fixed-output derivation fetches, from its structured
# attributes or its environment.
def urls [info: record]: nothing -> list<string> {
    let structured = $info.structuredAttrs?.urls?
    if $structured != null {
        return $structured
    }
    let listed = $info.env?.urls?
    if $listed == null {
        return []
    }
    $listed | split row " " | where ($it | is-not-empty)
}

# The base URLs of each mirror site, by name, from nixpkgs' fetchurl.
def mirror-sites []: nothing -> record {
    let script = $env.FILE_PWD | path join mirrors.nix
    with-env {MIRRORS_ROOT: ($env.PWD | path expand)} {
        nix eval --impure --json --file $script | from json
    }
}

# The URL piped in as the URLs fetchurl tries for it: a
# mirror://<site>/ URL as each of the site's `mirrors`, in their order,
# and any other as itself.
def resolved [mirrors: record]: string -> list<string> {
    let url = $in
    let parsed = $url | parse --regex '^mirror://(?<site>[^/]+)/(?<path>.*)$'
    if ($parsed | is-empty) {
        return [$url]
    }
    let found = $parsed | first
    $mirrors
    | get --optional $found.site
    | default []
    | each {|base| $base + $found.path }
}

# The fixed-output derivations among the store paths piped in, as rows
# of drv, system, hash, method and urls, the URLs with `mirrors`
# resolved.
def fixed-output [mirrors: record]: list<string> -> table {
    where ($it | str ends-with .drv)
    | chunks 200
    | each {|chunk|
        nix derivation show ...$chunk
        | from json
        | get derivations
        | transpose drv info
    }
    | flatten
    | each {|row|
        let out = $row.info.outputs | get --optional out
        if ($out | is-empty) or ($out.hash? | is-empty) {
            return null
        }
        {
            drv: $"/nix/store/($row.drv)"
            system: $row.info.system
            hash: $out.hash
            method: $out.method
            urls: (urls $row.info | each { resolved $mirrors } | flatten)
        }
    }
    | compact
}

# The algorithm of the SRI hash piped in, such as `sha256`.
def algorithm []: string -> string {
    parse '{algorithm}-{rest}' | get algorithm | first
}

# What `fod` really hashes to: {hash} for a derivation checked,
# {pending} for one that cannot build until a derivation it depends on
# has its right hash, {failed, reason} for one this machine cannot
# check.
def real-hash [fod: record, current_system: string]: nothing -> record {
    if $fod.method == flat and ($fod.urls | is-not-empty) {
        mut reasons = []
        for url in $fod.urls {
            let fetched = (
                nix store prefetch-file --json
                --hash-type ($fod.hash | algorithm) $url
                | complete
            )
            if $fetched.exit_code == 0 {
                return {
                    hash: ($fetched.stdout | from json | get hash)
                }
            }
            let reason = $"prefetching ($url) failed: ($fetched.stderr)"
            $reasons ++= [$reason]
        }
        return {
            failed: $fod.drv
            reason: ($reasons | str join "\n")
        }
    }

    if $fod.system != $current_system {
        return {
            failed: $fod.drv
            reason: $"skipped ($fod.drv), which only ($fod.system) can build"
        }
    }

    let built = nix build --no-link $"($fod.drv)^out" | complete
    if $built.exit_code == 0 {
        return {hash: $fod.hash}
    }

    let mismatch = $built.stderr | parse --regex $MISMATCH
    if ($mismatch | is-empty) {
        return {
            failed: $fod.drv
            reason: $"building ($fod.drv) failed: ($built.stderr)"
        }
    }
    let found = $mismatch | last
    if ($found.drv | path basename) == ($fod.drv | path basename) {
        {hash: $found.hash}
    } else {
        {pending: $fod.drv}
    }
}

# Usage: fix-hashes.nu compute|apply|publish ...
def main []: nothing -> nothing {
    print --stderr "usage: fix-hashes.nu compute|apply|publish"
    exit 2
}

# The derivations the branch adds to the closures of the target's
# attributes and to the sources of the packages it changes, against
# `base`: the merge base's revision and a checkout of it.
def changed-drvs [spec: record, base: record]: nothing -> list<string> {
    let from_attributes = $spec.attributes
    | each {|attribute|
        let head = attribute-closure . $attribute
        let before = attribute-closure $base.dir $attribute
        $head | where $it not-in $before
    }
    | flatten

    let packages = if $spec.assets {
        git diff --name-only $base.rev HEAD -- 'pkgs/*.nix'
        | lines
        | each { path basename }
    } else {
        []
    }
    let from_assets = $packages
    | each {|file|
        let head = package-sources . $file
        let before = package-sources $base.dir $file
        $head | where $it not-in $before
    }
    | flatten

    $from_attributes ++ $from_assets | uniq
}

# Rewrites, in `files`, each hash that evaluating `attributes` finds
# wrong, until they all evaluate, and returns the {old, new} pairs. A
# source a module reads while evaluating is fetched by the evaluation,
# which fails on its hash before any closure can be listed.
def fix-evaluation [attributes: list<string>, ...files: string]: nothing -> list<record> {
    mut pairs = []
    mut rounds = 0
    loop {
        let failures = $attributes
        | each {|attribute|
            nix eval --raw ...$OVERRIDES $".#($attribute).drvPath" | complete
        }
        | where exit_code != 0
        if ($failures | is-empty) {
            break
        }
        let found = $failures
        | each {|failure| $failure.stderr | parse --regex $EVAL_MISMATCH }
        | flatten
        | uniq
        if ($found | is-empty) {
            error make {
                msg: ($failures | first | get stderr)
                label: {
                    text: "fails to evaluate"
                    span: (metadata $attributes).span
                }
            }
        }
        if $rounds == 5 {
            error make {
                msg: "fix-hashes.nu: evaluation still fails after 5 rounds"
                label: {
                    text: "still fails to evaluate"
                    span: (metadata $attributes).span
                }
            }
        }
        for line in ($found | rewrite-files ...$files) {
            # Progress for the workflow's log rather than a failure.
            # nu-lint-ignore: error_make_for_non_fatal
            print --stderr $line
        }
        $pairs = $pairs ++ $found
        $rounds += 1
    }
    $pairs
}

# Writes the {old, new} hash pairs the branch invalidates.
#
# A derivation that builds on another, such as a vendor directory on its
# source, only reports its own hash once the other is right, so the
# pairs found are written into the working tree and the search repeats
# until it finds none. Run it on a throwaway checkout.
def "main compute" [
    target: string # `darwin` or `linux`
    out: path # where the JSON list goes
    --base: string = origin/main # the ref the branch is compared with
]: nothing -> nothing {
    let spec = $TARGETS | get --optional $target
    if $spec == null {
        print --stderr $"fix-hashes.nu: no target ($target); darwin or linux"
        exit 2
    }
    let current_system = nix eval --raw --impure --expr builtins.currentSystem
    let mirrors = mirror-sites
    let rev = git merge-base $base HEAD | str trim
    let dir = mktemp --directory
    git worktree add --detach $dir $rev

    mut pairs = fix-evaluation $spec.attributes ...(changed-nix-files $rev)
    mut unchecked = []
    for _ in 1..5 {
        let results = changed-drvs $spec {rev: $rev, dir: $dir}
        | fixed-output $mirrors
        | each {|fod| {fod: $fod, result: (real-hash $fod $current_system)} }
        for failure in ($results | where $it.result.reason? != null) {
            print --stderr $failure.result.reason
        }
        let found = $results
        | where ($it.result.hash? | default $it.fod.hash) != $it.fod.hash
        | each {|row| {old: $row.fod.hash, new: $row.result.hash} }
        | uniq
        $unchecked = $results
        | where $it.result.hash? == null
        | each {|row| $row.fod.drv }
        if ($found | is-empty) {
            break
        }
        $pairs = $pairs ++ $found
        for line in ($found | rewrite-files ...(changed-nix-files $rev)) {
            print --stderr $line
        }
    }

    git worktree remove --force $dir
    $pairs | to json | save --force $out
    print --stderr $"($pairs | length) stale hashes"
    if ($unchecked | is-not-empty) {
        print --stderr $"could not check ($unchecked | str join ' ')"
        exit 1
    }
}

# The Nix files the branch changes against `rev`, and the package of
# each side file it changes: a lockfile Dependabot bumps in pkgs/<name>/
# leaves the hash to rewrite in pkgs/<name>.nix.
def changed-nix-files [rev: string]: nothing -> list<string> {
    git diff --name-only $rev HEAD
    | lines
    | each {|file|
        let package = $file
        | parse --regex '^(?<dir>pkgs/[^/]+)/'
        | get --optional 0.dir
        [
            (if ($file | str ends-with .nix) { $file })
            (if $package != null { $"($package).nix" })
        ]
    }
    | flatten
    | compact
    | uniq
    | where ($it | path exists)
}

# Replaces the old hash of each {old, new} pair piped in with its new
# one, in every spelling, in `files`, and returns a line for each file a
# pair changes.
def rewrite-files [...files: string]: list<record> -> list<string> {
    each {|pair|
        let swaps = $pair.old | spellings | zip ($pair.new | spellings)
        $files
        | each {|file|
            let before = open --raw $file
            let after = $swaps
            | reduce --fold $before {|swap, text|
                $text | str replace --all ($swap | first) ($swap | last)
            }
            if $after == $before {
                return null
            }
            $after | save --force $file
            $"($file): ($pair.old) -> ($pair.new)"
        }
    }
    | flatten
    | compact
}

# The hash piped in, and the same hash in the other two spellings Nix
# accepts.
def spellings []: string -> list<string> {
    let hash = $in
    let algorithm = $hash | algorithm
    [
        $hash
        (nix hash convert --hash-algo $algorithm --to nix32 $hash | str trim)
        (nix hash convert --hash-algo $algorithm --to base16 $hash | str trim)
    ]
}

# Rewrites each pair in the files the branch changes, then re-locks a
# flake input whose ref in flake.nix no longer matches flake.lock.
def "main apply" [
    ...pairs: path # the JSON files `compute` wrote
    --base: string = origin/main # the ref the branch is compared with
]: nothing -> nothing {
    let rev = git merge-base $base HEAD | str trim
    let found = $pairs | each { open } | flatten | uniq
    for line in ($found | rewrite-files ...(changed-nix-files $rev)) {
        print --stderr $line
    }
    for input in (relock-moved-inputs) {
        print --stderr $"flake.lock: ($input.name) -> ($input.ref)"
    }
}

# Each input `flake.nix` pins as `github:owner/repo/ref` whose ref
# differs from the lock's gets its lock entry rewritten from a prefetch,
# and is returned. `nix flake update` is not used: with the stubs
# overriding the private inputs it would write the stubs into
# flake.lock.
def relock-moved-inputs []: nothing -> list<record> {
    open --raw flake.nix
    | parse --regex $PINNED
    | each {|input|
        let lock = open --raw flake.lock | from json
        let node = $lock.nodes | get --optional $input.name
        if ($node | is-empty) or $node.original.ref? == $input.ref {
            return null
        }

        let source = $"github:($input.owner)/($input.repo)/($input.ref)"
        let fetched = nix flake prefetch --json $source | from json
        let locked = $node.locked
        | upsert narHash $fetched.hash
        | upsert rev $fetched.locked.rev
        | upsert lastModified $fetched.locked.lastModified
        let relocked = $node
        | upsert locked $locked
        | upsert original.ref $input.ref
        $lock
        | upsert nodes ($lock.nodes | upsert $input.name $relocked)
        | to json --indent 2
        | $in + "\n"
        | save --force flake.lock
        {name: $input.name, ref: $input.ref}
    }
    | compact
}

# Commits what `apply` and git-files.nu changed to the branch, pushes
# it, and starts CI on it: a push made with the workflow's token starts
# no workflow. Untracked files, such as the downloaded hash lists, are
# not changes.
def "main publish" [
    branch: string # the branch to push to
]: nothing -> nothing {
    if (git status --porcelain --untracked-files=no | is-empty) {
        print --stderr "no hash needed refreshing"
        return
    }

    let bot = "github-actions[bot]"
    git config user.name $bot
    git config user.email $"41898282+($bot)@users.noreply.github.com"
    git add --update
    git commit --message "chore(deps): refresh hashes and git files"
    git push origin $"HEAD:refs/heads/($branch)"
    gh workflow run ci.yml --ref $branch
}
