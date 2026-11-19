"""Merge declared settings into a TOML file an app rewrites itself.

Usage: merge-toml NAME FILE DECLARED STATE [STRATEGIES]

The TOML counterpart of merge-json, for my.mergedSettings: the same
arguments, the same states beside STATE and the same merge, which
merge-json's jq filter computes over FILE read as JSON. Only what that
merge changes is written back, so the app's own keys keep their
comments, order and formatting.

A FILE that cannot be merged, whether it is not TOML or the result
cannot be written as TOML, is left as it is, both states with it, and
NAME is named in a warning: one app's broken file must not stop the
rest of the activation. A state that cannot be read counts as none.
"""

import datetime
import json
import subprocess
import sys
from collections.abc import Mapping
from pathlib import Path

# tomlkit comes from the package's Python environment, which no editor
# or check here has.
import tomlkit  # ty: ignore[import-not-found]
from tomlkit.exceptions import TOMLKitError  # ty: ignore[import-not-found]

JQ = "@jq@"
FILTER = "@filter@"


class NotMergedError(Exception):
    """FILE is left as it is, for the reason given."""


def plain(value: object) -> object:
    """Return a TOML value as JSON would hold it.

    A date or time, which JSON lacks, becomes its TOML text, so the
    merge passes it through and an unchanged one compares equal.
    """
    if isinstance(value, Mapping):
        return {str(key): plain(item) for key, item in value.items()}
    if isinstance(value, list):
        return [plain(item) for item in value]
    if isinstance(value, datetime.date | datetime.time):
        return value.isoformat()
    unwrap = getattr(value, "unwrap", None)
    return plain(unwrap()) if callable(unwrap) else value


def canonical(value: object) -> str:
    """Return a value as JSON text, so true and 1 compare unequal."""
    return json.dumps(value, sort_keys=True)


def read_object(path: Path) -> dict[str, object]:
    """Return the JSON object in a state file, or {} for any other."""
    try:
        value = json.loads(path.read_text(encoding="utf-8"))
    except (OSError, ValueError):
        return {}
    return value if isinstance(value, dict) else {}


def read_document(file: Path) -> tuple[str | None, tomlkit.TOMLDocument]:
    """Return the app's file, None when it is missing, and its parse."""
    try:
        text = file.read_text(encoding="utf-8") if file.exists() else None
        return text, tomlkit.parse(text or "")
    except (OSError, ValueError, TOMLKitError) as error:
        message = f"is not valid TOML; not merged ({error})"
        raise NotMergedError(message) from error


def merged(
    current: object,
    old: object,
    new: object,
    strategies: object,
    old_strategies: object,
) -> object:
    """Return what merge-json's filter makes of the file's value."""
    arguments = {
        "old": old,
        "new": new,
        "strategies": strategies,
        "oldStrategies": old_strategies,
    }
    flags = [
        part
        for name, value in arguments.items()
        for part in ("--argjson", name, json.dumps([value]))
    ]
    result = subprocess.run(
        [JQ, "--slurp", *flags, "--from-file", FILTER],
        input=json.dumps(current),
        capture_output=True,
        text=True,
        check=False,
    )
    if result.returncode != 0:
        raise NotMergedError(f"not merged: {result.stderr.strip()}")
    return json.loads(result.stdout)


def write_back(table: dict, value: dict[str, object]) -> None:
    """Make a parsed table equal `value`, touching only what differs.

    A key the value lacks is deleted; a table both hold is descended
    into; any other differing value is replaced whole.
    """
    for key in [key for key in table if key not in value]:
        del table[key]
    for key, wanted in value.items():
        if key in table:
            current = table[key]
            if isinstance(current, dict) and isinstance(wanted, dict):
                write_back(current, wanted)
                continue
            if canonical(plain(current)) == canonical(wanted):
                continue
        table[key] = wanted


def write_atomically(path: Path, data: bytes) -> None:
    """Replace a file atomically, so an interruption leaves it whole."""
    path.parent.mkdir(parents=True, exist_ok=True)
    temporary = path.with_name(f".{path.name}.tmp")
    temporary.write_bytes(data)
    temporary.replace(path)


def merge(
    file: Path, declared: Path, state: Path, strategies: Path | None
) -> None:
    """Merge DECLARED into FILE and record it beside STATE."""
    strategies_state = state.with_name(
        state.name.removesuffix(".json") + ".strategies.json"
    )
    declared_bytes = declared.read_bytes()
    strategies_bytes = strategies.read_bytes() if strategies else b"{}"

    original, document = read_document(file)
    value = merged(
        plain(document),
        read_object(state),
        json.loads(declared_bytes),
        json.loads(strategies_bytes),
        read_object(strategies_state),
    )
    if not isinstance(value, dict):
        raise NotMergedError("not merged: the merge is not a table")
    try:
        write_back(document, value)
        text = tomlkit.dumps(document)
    except (TypeError, ValueError, TOMLKitError) as error:
        message = f"not merged: the result is not TOML ({error})"
        raise NotMergedError(message) from error

    if text != original:
        # A table deleted last leaves the blank line before it behind.
        body = text.rstrip()
        write_atomically(file, f"{body}\n".encode() if body else b"")
    write_atomically(state, declared_bytes)
    write_atomically(strategies_state, strategies_bytes)


def main(arguments: list[str]) -> int:
    """Run the merge; 0 also when FILE is left alone with a warning."""
    name, file, declared, state, *rest = arguments
    strategies = Path(rest[0]) if rest else None
    try:
        merge(Path(file), Path(declared), Path(state), strategies)
    except NotMergedError as error:
        print(f"{name}: {file} {error}", file=sys.stderr)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
