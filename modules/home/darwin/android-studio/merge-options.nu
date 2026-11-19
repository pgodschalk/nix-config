# Merges declared settings into the XML files of an IntelliJ platform
# IDE's configuration directory, keeping everything the IDE writes
# itself. What the declaration stops naming is taken back out at the
# next run.
#
# Arguments: the IDE's product-info.json, the directory holding its
# configuration directories, the declaration (JSON) and the directory
# keeping the state.
#
# The declaration maps a file, relative to the configuration
# directory, to a tree in the shape of the document, starting at its
# root element. A key `tag` is the first child element of that name, a
# key `tag[attribute=value]` the first with that attribute, either
# created when missing; a key `@attribute` sets an attribute to a
# string.
#
# The configuration directory is named after the IDE's version and
# created by its first start, which offers to import the previous
# version's settings unless the directory already exists, so a missing
# one is never created here.
#
# A file is rewritten whole, as the IDE writes it, so one holding what
# that cannot reproduce is left alone: a comment, a processing
# instruction or doctype, a namespace prefix, or an element mixing text
# with elements. CDATA is written back as escaped text, which the IDE
# reads the same. A symlink is left alone too, as is a file that does
# not parse; each keeps its state.
#
# Nothing here may stop the activation: every failure is reported on
# stderr and the script exits 0. The state is saved before any file
# changes, holding both the previous and the new declaration, so a run
# cut short still takes back what it should; one that cannot be saved
# changes nothing.
#
# nu-lint-ignore-file: catch_builtin_error_try, max_positional_params
# nu-lint-ignore-file: positional_to_pipeline, string_may_be_bare
# nu-lint-ignore-file: error_make_for_non_fatal, chained_str_transform
# nu-lint-ignore-file: add_label_to_error, missing_output_type
# nu-lint-ignore-file: exit_only_in_main, contains_to_regex_op
# nu-lint-ignore-file: add_type_hints_arguments

# The launcher's --include-path is what finds the module.
# nu-lint-ignore: nu_parse_error
use argv.nu

# An XML name without a namespace prefix.
const NAME_PATTERN = '[A-Za-z_][A-Za-z0-9._-]*'

def warn [message: string]: nothing -> nothing {
    print --stderr $message
}

# The first line of `error`'s message, without colour.
def error-text [error: record]: nothing -> string {
    $error.msg | ansi strip | lines | get --optional 0 | default "unknown error"
}

# The value of `key` in `record`, read without a cell path, since a key
# such as `option[name=a.b]` holds a dot.
def field [record: record, key: string]: nothing -> any {
    $record | transpose key value | where key == $key | get --optional 0.value
}

# `record` without `key`.
def without [record: record, key: string]: nothing -> record {
    $record
    | transpose key value
    | where key != $key
    | reduce --fold {} {|entry, kept|
        $kept | merge {($entry.key): $entry.value}
    }
}

# Whether `value` is a record.
def is-record [value]: nothing -> bool {
    $value | describe | str starts-with "record"
}

# Whether `value` is a record whose every value is a record.
def is-record-of-records [value]: nothing -> bool {
    (is-record $value) and ($value | values | all {|entry| is-record $entry })
}

# A selector split into its tag and the attribute it matches, if any.
def parse-selector [
    selector: string # a declared key, `tag` or `tag[attribute=value]`
]: nothing -> record<tag: string, key: string, value: string> {
    let pattern = (
        '^(?<tag>' + $NAME_PATTERN + ')'
        + '(?:\[(?<key>' + $NAME_PATTERN + ')=(?<value>[^\]]*)\])?$'
    )
    let parsed = $selector | parse --regex $pattern
    if ($parsed | is-empty) {
        error make {msg: $"`($selector)` is not a selector"}
    }
    # An attribute left out of the selector parses as null, and an
    # empty key stands for none.
    let selected = $parsed | first
    {
        tag: $selected.tag
        key: (if $selected.key == null { "" } else { $selected.key })
        value: (if $selected.value == null { "" } else { $selected.value })
    }
}

# Whether `element` is the one `selector` names.
def selects [selector: record, element: record]: nothing -> bool {
    if $element.tag != $selector.tag {
        return false
    }
    let value = field $element.attributes $selector.key
    ($selector.key | is-empty) or ($value == $selector.value)
}

# The index of the first child of `element` that `selector` names, or
# -1.
def child-index [element: record, selector: record]: nothing -> int {
    $element.content
    | enumerate
    | where (selects $selector $it.item)
    | get --optional 0.index
    | default (-1)
}

# A new, empty element that `selector` names.
def new-element [selector: record]: nothing -> record {
    let attributes = if ($selector.key | is-empty) {
        {}
    } else {
        {
            ($selector.key): $selector.value
        }
    }
    {
        tag: $selector.tag
        attributes: $attributes
        content: []
    }
}

# Whether `element` holds nothing but what `selector` names it by.
def is-bare [element: record, selector: record]: nothing -> bool {
    let names = $element.attributes | columns
    let named_only = $names | all {|name| $name == $selector.key }
    ($element.content | is-empty) and $named_only
}

# `element` with `declared` applied to it.
def apply [element: record, declared: record]: nothing -> record {
    $declared
    | transpose key value
    | reduce --fold $element {|entry, current|
        if ($entry.key | str starts-with "@") {
            apply-attribute $current $entry.key $entry.value
        } else {
            apply-child $current $entry.key $entry.value
        }
    }
}

# `element` with the attribute the key `@name` names set to `value`.
def apply-attribute [element: record, key: string, value]: nothing -> record {
    let name = $key | str substring 1..
    if $name !~ ('^' + $NAME_PATTERN + '$') {
        error make {msg: $"`($key)` does not name an attribute"}
    }
    if ($value | describe) != "string" {
        let kind = $value | describe
        error make {msg: $"`($key)` is declared as ($kind), not a string"}
    }
    $element | update attributes { merge {($name): $value} }
}

# `element` with `declared` applied to the child the selector `key`
# names, which is created when missing.
def apply-child [element: record, key: string, declared]: nothing -> record {
    if not (is-record $declared) {
        let kind = $declared | describe
        error make {msg: $"`($key)` is declared as ($kind), not an element"}
    }
    let selector = parse-selector $key
    let index = child-index $element $selector
    if $index < 0 {
        let child = apply (new-element $selector) $declared
        $element | update content { append $child }
    } else {
        $element | update content { update $index { apply $in $declared } }
    }
}

# `element` with what `previous` declared and `declared` does not taken
# back: an attribute is removed, and a child left bare by it with it.
# `keep` keeps the children themselves, for the document's root.
def take-back [
    element: record
    previous: record
    declared: record
    --keep
]: nothing -> record {
    let names = $declared | columns
    $previous
    | transpose key value
    | reduce --fold $element {|entry, current|
        let declared_still = $entry.key in $names
        if ($entry.key | str starts-with "@") {
            if $declared_still {
                $current
            } else {
                let name = $entry.key | str substring 1..
                $current | update attributes { without $in $name }
            }
        } else {
            let selector = parse-selector $entry.key
            let index = child-index $current $selector
            if $index < 0 {
                $current
            } else {
                let inner = if $declared_still {
                    field $declared $entry.key
                } else {
                    {}
                }
                let found = $current.content | get --optional $index
                let child = take-back $found $entry.value $inner
                let droppable = not ($keep or $declared_still)
                if $droppable and (is-bare $child $selector) {
                    $current | update content { drop nth $index }
                } else {
                    $current | update content { update $index $child }
                }
            }
        }
    }
}

# Whether an element anywhere in `element` holds both text and
# elements.
def has-mixed-content [element: record]: nothing -> bool {
    if $element.tag == null {
        return false
    }
    let texts = $element.content | where tag == null | length
    let elements = $element.content | where tag != null
    if $texts > 0 and ($elements | is-not-empty) {
        return true
    }
    $elements | any {|child| has-mixed-content $child }
}

# Why `raw`, parsed as `document`, cannot be rewritten without loss, or
# null.
def unkeepable [raw: string, document: record]: nothing -> any {
    let body = $raw | str replace --regex '^\s*<\?xml[^>]*\?>' ""
    if ($body | str contains "<!--") {
        "a comment"
    } else if ($body | str contains "<?") {
        "a processing instruction"
    } else if ($body | str contains "<!DOCTYPE") {
        "a doctype"
    } else if (
        $body =~ ('</?' + $NAME_PATTERN + ':')
        or $body =~ ('\s' + $NAME_PATTERN + ':' + $NAME_PATTERN + '\s*=')
        or $body =~ '\sxmlns\s*='
    ) {
        "a namespace"
    } else if (has-mixed-content $document) {
        "an element mixing text with elements"
    } else {
        null
    }
}

# `text` escaped as the IDE escapes an attribute's value.
def escape-attribute []: string -> string {
    str replace --all "&" "&amp;"
    | str replace --all "<" "&lt;"
    | str replace --all ">" "&gt;"
    | str replace --all '"' "&quot;"
    | str replace --all "\t" "&#9;"
    | str replace --all "\n" "&#10;"
    | str replace --all "\r" "&#13;"
}

# `text` escaped as the IDE escapes an element's text.
def escape-text []: string -> string {
    str replace --all "&" "&amp;"
    | str replace --all "<" "&lt;"
    | str replace --all ">" "&gt;"
    | str replace --all '"' "&quot;"
}

# `element` as the IDE writes it: two spaces of indentation, a space
# before `/>`, text inline and no XML declaration.
def render [element: record, indent: string = ""]: nothing -> string {
    if $element.tag == null {
        return $"($indent)($element.content | escape-text)"
    }
    let attributes = (
        $element.attributes
        | items {|key, value| $' ($key)="($value | escape-attribute)"' }
        | str join
    )
    let start = $"($indent)<($element.tag)($attributes)"
    let children = $element.content
    if ($children | is-empty) {
        $"($start) />"
    } else if ($children | all {|child| $child.tag == null }) {
        let text = $children
        | each {|child| $child.content | escape-text }
        | str join
        $"($start)>($text)</($element.tag)>"
    } else {
        let inner = $children
        | each {|child| render $child $"($indent)  " }
        | str join "\n"
        $"($start)>\n($inner)\n($indent)</($element.tag)>"
    }
}

# `mode`, as `ls --long` prints it, in octal.
def octal-mode [mode: string]: nothing -> string {
    $mode
    | split chars
    | last 9
    | chunks 3
    | each {|triplet|
        let read = if $triplet.0 == "r" { 4 } else { 0 }
        let write = if $triplet.1 == "w" { 2 } else { 0 }
        let execute = if $triplet.2 in [x s t] { 1 } else { 0 }
        $read + $write + $execute
    }
    | str join
}

# Writes `text` to `path` through a temporary file renamed into place,
# keeping the mode of the file it replaces.
def write-file [path: path, text: string]: nothing -> nothing {
    let temporary = $"($path).nix-merge"
    try {
        mkdir ($path | path dirname)
        $text | save --force --raw $temporary
        if ($path | path exists) {
            chmod (octal-mode (ls --long $path | get 0.mode)) $temporary
        }
        mv --force $temporary $path
    } catch {|error|
        rm --force $temporary
        error make {msg: $"writing ($path): (error-text $error)"}
    }
}

# Merges one file. Returns whether it was merged, so a file skipped
# keeps its state.
def merge-file [
    name: string
    path: path
    previous: record
    declared: record
]: nothing -> bool {
    if ($path | path type) == symlink {
        warn $"($name): ($path) is a symlink; not merged"
        return false
    }
    let raw = if ($path | path exists) {
        try {
            open --raw $path | into string
        } catch {|error|
            warn $"($name): reading ($path): (error-text $error); not merged"
            return false
        }
    } else {
        ""
    }
    let parsed = if ($raw | str trim | is-empty) {
        {ok: true, document: null}
    } else {
        try {
            {
                ok: true
                document: ($raw | from xml)
            }
        } catch {
            {ok: false, document: null}
        }
    }
    if not $parsed.ok {
        warn $"($name): ($path) is not valid XML; not merged"
        return false
    }
    let original = $parsed.document
    if $original != null {
        let reason = unkeepable $raw $original
        if $reason != null {
            warn (
                $"($name): ($path) holds content the merger cannot keep "
                + $"\(($reason)\); not merged"
            )
            return false
        }
    }

    let declared_roots = $declared | columns
    let previous_roots = $previous | columns
    if ($declared_roots | length) > 1 {
        warn (
            $"($name): the declaration names more than one root for "
            + $"($path); not merged"
        )
        return false
    }
    if (
        ($declared_roots | is-not-empty)
        and ($previous_roots | is-not-empty)
        and $declared_roots != $previous_roots
    ) {
        let previous_root = $previous_roots | str join ', '
        let declared_root = $declared_roots | first
        warn (
            $"($name): the state names ($previous_root) as the root of "
            + $"($path) and the declaration ($declared_root); not merged"
        )
        return false
    }
    let roots = $declared_roots | union $previous_roots
    if ($roots | is-empty) {
        return true
    }
    let root = parse-selector ($roots | first)
    if $original != null and not (selects $root $original) {
        warn $"($name): the root of ($path) is not ($roots | first); not merged"
        return false
    }

    # A virtual document whose one child is the root, so the root is
    # selected and created like any other element.
    let document = {
        tag: "#document"
        attributes: {}
        content: (if $original == null { [] } else { [$original] })
    }
    let merged = (
        take-back $document $previous $declared --keep
        | apply $in $declared
        | get content
        | get --optional 0
    )

    if $merged == $original or ($original == null and (is-bare $merged $root)) {
        return true
    }

    let text = render $merged
    let reparsed = try {
        $text | from xml
    } catch {
        null
    }
    if $reparsed != $merged {
        warn $"($name): ($path) would not read back as merged; not merged"
        return false
    }
    write-file $path $text
    true
}

# Saves `state` to `file` through a temporary file. Returns whether it
# was saved.
def save-state [name: string, file: path, state: record]: nothing -> bool {
    let temporary = $"($file).nix-merge"
    try {
        mkdir ($file | path dirname)
        $state | to json | save --force --raw $temporary
        mv --force $temporary $file
        true
    } catch {|error|
        rm --force $temporary
        warn $"($name): saving ($file): (error-text $error)"
        false
    }
}

def run-merge [...arguments: string]: nothing -> nothing {
    if ($arguments | length) != 4 {
        warn (
            "usage: merge-options <product-info.json> <configurations> "
            + "<declared.json> <state directory>"
        )
        return
    }
    let product_info = $arguments.0?
    let configurations = $arguments.1?
    let declared_file = $arguments.2?
    let state_directory = $arguments.3?

    if not ($product_info | path exists) {
        warn $"merge-options: ($product_info) does not exist; nothing merged"
        return
    }
    let product = try {
        open --raw $product_info | from json
    } catch {|error|
        warn (
            $"merge-options: reading ($product_info): "
            + $"(error-text $error); nothing merged"
        )
        return
    }
    if not (is-record $product) {
        warn (
            $"merge-options: ($product_info) is not a JSON object; "
            + "nothing merged"
        )
        return
    }
    let name = $product.dataDirectoryName?
    if (
        ($name | describe) != "string"
        or $name !~ '^[A-Za-z0-9][A-Za-z0-9._-]*$'
    ) {
        warn (
            $"merge-options: ($product_info) names no configuration "
            + "directory; nothing merged"
        )
        return
    }

    let directory = $configurations | path join $name
    if not ($directory | path exists) {
        warn (
            $"($name): ($directory) does not exist until the IDE's first "
            + "start; not merged"
        )
        return
    }

    let declared = try {
        open --raw $declared_file | from json
    } catch {|error|
        warn (
            $"($name): reading ($declared_file): "
            + $"(error-text $error); nothing merged"
        )
        return
    }
    if not (is-record-of-records $declared) {
        warn (
            $"($name): ($declared_file) is not a declaration by file; "
            + "nothing merged"
        )
        return
    }

    let state_file = $state_directory | path join $"($name).json"
    let previous = if ($state_file | path exists) {
        let read = try {
            {
                ok: true
                value: (open --raw $state_file | from json)
            }
        } catch {
            {ok: false, value: null}
        }
        if not $read.ok or not (is-record-of-records $read.value) {
            warn (
                $"($name): ($state_file) is unreadable, and without it "
                + "nothing can be taken back; it is kept as it is and "
                + "nothing merged"
            )
            return
        }
        $read.value
    } else {
        {}
    }

    let files = $declared | columns | union ($previous | columns)

    # Saved first, so a run cut short leaves a state that takes back
    # both what was and what is declared.
    let pending = (
        $files
        | reduce --fold {} {|file, kept|
            let before = field $previous $file | default {}
            let now = field $declared $file | default {}
            $kept | merge {($file): ($before | merge deep $now)}
        }
    )
    if not (save-state $name $state_file $pending) {
        warn $"($name): nothing merged"
        return
    }

    let state = (
        $files
        | reduce --fold {} {|file, kept|
            let path = $directory | path join $file
            let before = field $previous $file | default {}
            let now = field $declared $file | default {}
            let merged = try {
                merge-file $name $path $before $now
            } catch {|error|
                warn $"($name): ($path) not merged: (error-text $error)"
                false
            }
            let kept_value = if $merged {
                field $declared $file
            } else {
                field $previous $file
            }
            if $kept_value == null {
                $kept
            } else {
                $kept | merge {($file): $kept_value}
            }
        }
    )
    # The warning is all a failed save leaves to do.
    # nu-lint-ignore: redundant_ignore
    save-state $name $state_file $state | ignore
}

try {
    run-merge ...(argv)
} catch {|error|
    warn $"merge-options: stopped: ($error.rendered | ansi strip)"
}
