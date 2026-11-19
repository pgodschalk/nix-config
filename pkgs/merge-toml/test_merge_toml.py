"""Tests for merge-toml, run as a command over the cases in tests/.

The command is $MERGE_TOML and the cases are the directories under
$MERGE_TOML_CASES. A case holds:

  file.toml            the app's file before the merge; file.txt
                       instead for content that is not valid TOML,
                       neither for a file that does not exist yet
  old.json             the state the last run left, if there was one;
                       old.txt instead for a state that is not JSON
  old-strategies.json  the strategies the last run left, if any
  new.json             what is declared now
  strategies.json      the strategies, in new.json's shape, if any
  expected.toml        the app's file after the merge, byte for byte

A case with expected.toml also expects the state to be new.json and the
strategies' state to be strategies.json, or {} without one. A case
without it expects the entry to be skipped: exit 0, a warning naming
the entry, and the file and both states byte for byte as they were.
"""

import json
import os
import shutil
import subprocess
from pathlib import Path

# ty runs in CI without the Nix Python environment the build tests with,
# which is the only place pytest resolves.
import pytest  # ty: ignore[import-not-found]

CASES = sorted(Path(os.environ.get("MERGE_TOML_CASES", "tests")).iterdir())


def first_existing(*paths: Path) -> Path | None:
    """Return the first of `paths` that exists, or None."""
    return next((path for path in paths if path.exists()), None)


def read_bytes(path: Path | None) -> bytes | None:
    """Return a file's bytes, or None for no file or a missing one."""
    return path.read_bytes() if path is not None and path.exists() else None


@pytest.mark.parametrize("case", CASES, ids=lambda case: case.name)
def test_case(case: Path, tmp_path: Path) -> None:
    """The case leaves the file and the states it expects."""
    name = case.name
    file = tmp_path / "app" / "config.toml"
    state = tmp_path / "state" / f"{name}.json"
    strategies_state = tmp_path / "state" / f"{name}.strategies.json"

    original = first_existing(case / "file.toml", case / "file.txt")
    old = first_existing(case / "old.json", case / "old.txt")
    old_strategies = first_existing(case / "old-strategies.json")
    for source, target in [
        (original, file),
        (old, state),
        (old_strategies, strategies_state),
    ]:
        if source is not None:
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(source, target)

    strategies = first_existing(case / "strategies.json")
    arguments = [name, str(file), str(case / "new.json"), str(state)]
    if strategies is not None:
        arguments.append(str(strategies))

    result = subprocess.run(
        [os.environ["MERGE_TOML"], *arguments],
        capture_output=True,
        text=True,
        check=False,
    )
    assert result.returncode == 0, result.stderr

    expected = case / "expected.toml"
    if expected.exists():
        assert file.read_bytes() == expected.read_bytes()
        declared = json.loads((case / "new.json").read_text())
        assert json.loads(state.read_text()) == declared
        assert json.loads(strategies_state.read_text()) == (
            json.loads(strategies.read_text()) if strategies else {}
        )
    else:
        assert any(
            line.startswith(f"{name}: ") for line in result.stderr.splitlines()
        ), result.stderr
        assert read_bytes(file) == read_bytes(original)
        assert read_bytes(state) == read_bytes(old)
        assert read_bytes(strategies_state) == read_bytes(old_strategies)
