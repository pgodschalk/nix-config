"""Tests for recolour's rewriting of colour sequences."""

# ty runs in CI without the Nix Python environment the build tests with,
# which is the only place pytest resolves.
import pytest  # ty: ignore[import-not-found]
from recolour import Rewriter, rewrite


@pytest.mark.parametrize(
    ("rgb", "slot"),
    [
        (b"255;85;85", b"31"),  # red
        (b"255;184;108", b"33"),  # orange, which has no slot
        (b"241;250;140", b"33"),  # yellow
        (b"80;250;123", b"32"),  # green
        (b"139;233;253", b"36"),  # cyan
        (b"189;147;249", b"34"),  # purple
        (b"255;121;198", b"35"),  # pink
    ],
)
def test_a_truecolour_foreground_takes_the_slot_of_its_hue(
    rgb: bytes, slot: bytes
) -> None:
    """Each Dracula accent lands on the slot that holds its role."""
    assert rewrite(b"\x1b[38;2;" + rgb + b"m") == b"\x1b[" + slot + b"m"


def test_a_mid_grey_foreground_is_the_muted_slot() -> None:
    """Muted text stays muted: slot 8 is the comment colour."""
    assert rewrite(b"\x1b[38;2;128;128;128m") == b"\x1b[90m"


@pytest.mark.parametrize("rgb", [b"248;248;242", b"20;20;24"])
def test_a_near_white_or_near_black_foreground_is_the_default(
    rgb: bytes,
) -> None:
    """A program's own foreground or ground colour is the terminal's."""
    assert rewrite(b"\x1b[38;2;" + rgb + b"m") == b"\x1b[39m"


@pytest.mark.parametrize(
    ("index", "slot"),
    [(b"196", b"31"), (b"245", b"90"), (b"68", b"34")],
)
def test_an_indexed_colour_beyond_the_palette_is_mapped(
    index: bytes, slot: bytes
) -> None:
    """Indices from 16 up are fixed colours, like truecolor."""
    assert rewrite(b"\x1b[38;5;" + index + b"m") == b"\x1b[" + slot + b"m"


def test_an_indexed_palette_slot_is_kept() -> None:
    """An index below 16 already is a palette slot."""
    assert rewrite(b"\x1b[38;5;5m") == b"\x1b[38;5;5m"


@pytest.mark.parametrize("colour", [b"48;2;255;85;85", b"48;5;196"])
def test_an_accent_background_takes_its_slot(colour: bytes) -> None:
    """A badge keeps its colour."""
    assert rewrite(b"\x1b[" + colour + b"m") == b"\x1b[41m"


@pytest.mark.parametrize("colour", [b"48;2;20;20;30", b"48;5;236"])
def test_a_grey_background_is_the_default(colour: bytes) -> None:
    """A surface is the terminal's, so nothing fills the window."""
    assert rewrite(b"\x1b[" + colour + b"m") == b"\x1b[49m"


def test_other_parameters_stay_around_a_colour() -> None:
    """Bold and underline beside a colour survive the rewrite."""
    assert rewrite(b"\x1b[1;38;2;80;250;123;4m") == b"\x1b[1;32;4m"


@pytest.mark.parametrize("colour", [b"38:2::255:85:85", b"38:5:196"])
def test_the_colon_form_is_read(colour: bytes) -> None:
    """ISO 8613-6 writes a colour's fields with colons."""
    assert rewrite(b"\x1b[" + colour + b"m") == b"\x1b[31m"


@pytest.mark.parametrize(
    ("before", "after"),
    [(b"4;58;5;245", b"4;59"), (b"58:2::255:85:85", b"59")],
)
def test_an_underline_colour_becomes_the_default(
    before: bytes, after: bytes
) -> None:
    """An underline takes the colour of its text."""
    assert rewrite(b"\x1b[" + before + b"m") == b"\x1b[" + after + b"m"


def test_palette_and_plain_sequences_pass() -> None:
    """Nothing but a fixed colour is touched."""
    data = b"a\x1b[1;31mb\x1b[0m\x1b[2J\x1b[?25l\x1b]0;title\x07c"
    assert rewrite(data) == data


def test_a_truncated_colour_is_left_alone() -> None:
    """A sequence that names no whole colour is not guessed at."""
    assert rewrite(b"\x1b[38;2;255m") == b"\x1b[38;2;255m"


def test_a_sequence_split_across_chunks_is_rewritten_once_whole() -> None:
    """A read boundary inside a sequence does not hide it."""
    rewriter = Rewriter()
    assert (
        rewriter.feed(b"x\x1b[38;2;255;") + rewriter.feed(b"85;85my")
        == b"x\x1b[31my"
    )


def test_a_lone_escape_at_the_end_is_held_back() -> None:
    """An escape byte may be the start of a colour."""
    rewriter = Rewriter()
    assert rewriter.feed(b"x\x1b") == b"x"
    assert rewriter.feed(b"[38;5;196mz") == b"\x1b[31mz"


def test_what_is_held_back_comes_out_at_the_end() -> None:
    """A stream that ends inside a sequence loses nothing."""
    rewriter = Rewriter()
    rewriter.feed(b"x\x1b[38;2")
    assert rewriter.flush() == b"\x1b[38;2"


def test_the_alternate_screen_is_rewritten_by_default() -> None:
    """A full-screen program's colours are rewritten too."""
    assert (
        Rewriter().feed(b"\x1b[?1049h\x1b[38;5;196mb")
        == b"\x1b[?1049h\x1b[31mb"
    )


def test_the_alternate_screen_is_left_alone_when_asked() -> None:
    """An editor on the alternate screen keeps its own theme."""
    rewriter = Rewriter(main_screen_only=True)
    colour = b"\x1b[38;5;196m"
    data = colour + b"a\x1b[?1049h" + colour + b"b\x1b[?1049l" + colour + b"c"
    assert (
        rewriter.feed(data)
        == b"\x1b[31ma\x1b[?1049h" + colour + b"b\x1b[?1049l\x1b[31mc"
    )


def test_the_alternate_screen_is_remembered_between_chunks() -> None:
    """The screen in use outlives a read."""
    rewriter = Rewriter(main_screen_only=True)
    rewriter.feed(b"\x1b[?1049h")
    assert rewriter.feed(b"\x1b[38;5;196mb") == b"\x1b[38;5;196mb"


def test_a_screen_switch_split_across_chunks_is_seen() -> None:
    """A switch cut by a read boundary still counts."""
    rewriter = Rewriter(main_screen_only=True)
    assert rewriter.feed(b"x\x1b[?10") == b"x"
    assert (
        rewriter.feed(b"49h\x1b[38;5;196mb") == b"\x1b[?1049h\x1b[38;5;196mb"
    )
