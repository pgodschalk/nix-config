"""Run a command on a terminal with its fixed colours as palette slots.

    recolour [--main-screen] COMMAND [ARGUMENT…]

For a program that draws truecolor or 256-colour values and has no
setting for them. Such colours are chosen once, by the program, and do
not follow the terminal's palette; without colour the output loses
what the colours said. So the program runs in a pseudo-terminal, and
every colour it writes is replaced on the way out by the palette slot
nearest to it: red, green, yellow, blue, magenta or cyan by hue, bright
black for a mid grey, and the terminal's default for anything close to
black or white. A grey background becomes the default one, so nothing
fills the window with a ground of its own.

With --main-screen, what the program draws on the alternate screen is
left as it is: an editor it starts keeps its own theme there.

Only what reaches a terminal is touched. A stream that is redirected
keeps the program's own bytes, and with neither standard output nor
standard error on a terminal the command is run as it is.
"""

import colorsys
import fcntl
import os
import pty
import re
import select
import signal
import sys
import termios
import tty

_SGR = re.compile(rb"\x1b\[([0-9;:]*)m")
# Entering and leaving the alternate screen.
_SCREEN = re.compile(rb"\x1b\[\?(?:1049|1047|47)([hl])")
# The longest tail that can still become one of the two.
_PARTIAL = re.compile(rb"\x1b(\[[0-9;:?]*)?$")
# The six steps of a channel in the 256-colour cube.
_CUBE = (0, 95, 135, 175, 215, 255)

_DEFAULT = {b"38": b"39", b"48": b"49", b"58": b"59"}


def _indexed(index: int) -> tuple[int, int, int]:
    """The colour of an index from 16 up in xterm's 256-colour table."""
    if index >= 232:
        level = 8 + 10 * (index - 232)
        return level, level, level
    index -= 16
    return _CUBE[index // 36], _CUBE[index // 6 % 6], _CUBE[index % 6]


def _slot(red: int, green: int, blue: int, *, ground: bool) -> int | None:
    """The palette slot nearest a colour, or None for the default one.

    A background (`ground`) keeps a slot only when it is an accent:
    a grey one, however light, is a surface the terminal draws.
    """
    hue, saturation, value = colorsys.rgb_to_hsv(
        red / 255, green / 255, blue / 255
    )
    if value < 0.25:
        return None
    if saturation < (0.3 if ground else 0.2):
        return None if ground or not 0.3 <= value <= 0.75 else 8
    degrees = hue * 360
    if degrees < 20 or degrees >= 340:
        return 1
    if degrees < 75:
        return 3
    if degrees < 165:
        return 2
    if degrees < 200:
        return 6
    if degrees < 290:
        return 4
    return 5


def _code(kind: bytes, colour: tuple[int, int, int]) -> bytes:
    """The SGR parameter that sets `kind` (38, 48 or 58) to a slot."""
    if kind == b"58":
        return _DEFAULT[kind]
    slot = _slot(*colour, ground=kind == b"48")
    if slot is None:
        return _DEFAULT[kind]
    if slot == 8:
        return b"90"
    return b"%d" % ((30 if kind == b"38" else 40) + slot)


def _colour(fields: list[bytes]) -> tuple[int, int, int] | None:
    """The fixed colour the fields after 38, 48 or 58 name, if any.

    None for a palette slot (an index below 16) and for anything that
    is not a whole colour.
    """
    try:
        if fields[0] == b"2" and len(fields) >= 4:
            red, green, blue = (int(field) for field in fields[-3:])
            return red, green, blue
        if (
            fields[0] == b"5"
            and len(fields) >= 2
            and 16 <= int(fields[1]) <= 255
        ):
            return _indexed(int(fields[1]))
    except (IndexError, ValueError):
        pass
    return None


def _parameters(body: bytes) -> bytes:
    """One SGR sequence's parameters, each fixed colour as a slot."""
    tokens = body.split(b";")
    out: list[bytes] = []
    position = 0
    while position < len(tokens):
        token = tokens[position]
        position += 1
        kind, _, rest = token.partition(b":")
        if kind not in _DEFAULT:
            out.append(token)
            continue
        if rest:
            colour = _colour([field for field in rest.split(b":") if field])
            out.append(token if colour is None else _code(kind, colour))
            continue
        # The semicolon form: the colour's fields are the next tokens.
        width = {b"2": 4, b"5": 2}.get(
            tokens[position] if position < len(tokens) else b"", 0
        )
        fields = tokens[position : position + width]
        colour = _colour(fields) if width and len(fields) == width else None
        if colour is None:
            out.append(token)
            continue
        out.append(_code(kind, colour))
        position += width
    return b";".join(out)


def rewrite(data: bytes) -> bytes:
    """`data` with every fixed colour in its SGR sequences as a slot."""
    return _SGR.sub(
        lambda match: b"\x1b[" + _parameters(match.group(1)) + b"m", data
    )


class Rewriter:
    """Rewrites a stream that arrives in chunks.

    A read can end inside a sequence, so the tail that may still become
    one is kept for the next chunk. With `main_screen_only`, what is
    written while the alternate screen is up passes as it came.
    """

    def __init__(self, *, main_screen_only: bool = False) -> None:
        self._held = b""
        self._main_screen_only = main_screen_only
        self._alternate = False

    def feed(self, chunk: bytes) -> bytes:
        """The rewritten bytes that are complete so far."""
        data = self._held + chunk
        partial = _PARTIAL.search(data)
        cut = partial.start() if partial else len(data)
        self._held = data[cut:]
        data = data[:cut]
        if not self._main_screen_only:
            return rewrite(data)
        out: list[bytes] = []
        position = 0
        for switch in _SCREEN.finditer(data):
            out.append(self._span(data[position : switch.end()]))
            self._alternate = switch.group(1) == b"h"
            position = switch.end()
        out.append(self._span(data[position:]))
        return b"".join(out)

    def _span(self, data: bytes) -> bytes:
        """A stretch drawn on one screen, rewritten on the main one."""
        return data if self._alternate else rewrite(data)

    def flush(self) -> bytes:
        """What was held back, as it came, when the stream ends."""
        held, self._held = self._held, b""
        return held


def _write(target: int, data: bytes) -> None:
    """Writes all of `data`; a terminal may take less at a time."""
    while data:
        data = data[os.write(target, data) :]


def _resize(source: int, target: int) -> None:
    """Gives the pseudo-terminal the window size of the real one."""
    fcntl.ioctl(
        target,
        termios.TIOCSWINSZ,
        fcntl.ioctl(source, termios.TIOCGWINSZ, b"\0" * 8),
    )


def _child(
    argv: list[str], slave: int, *, stdin: bool, stdout: bool, stderr: bool
) -> None:
    """Becomes the command, on the pseudo-terminal where asked."""
    os.setsid()
    if stdin:
        fcntl.ioctl(slave, termios.TIOCSCTTY, 0)
    for descriptor, wanted in ((0, stdin), (1, stdout), (2, stderr)):
        if wanted:
            os.dup2(slave, descriptor)
    os.close(slave)
    try:
        os.execvp(argv[0], argv)
    except OSError as error:
        os.write(2, f"recolour: {argv[0]}: {error.strerror}\n".encode())
        os._exit(127)


def _relay(
    master: int, target: int, rewriter: Rewriter, *, stdin: bool
) -> None:
    """Relays all of the command's output to `target`, rewritten."""
    watched = [master, 0] if stdin else [master]
    while True:
        try:
            ready, _, _ = select.select(watched, [], [])
        except InterruptedError:
            continue
        if 0 in ready:
            typed = os.read(0, 65536)
            if typed:
                _write(master, typed)
            else:
                watched.remove(0)
        if master in ready:
            try:
                chunk = os.read(master, 65536)
            except OSError:
                # Linux reports the command's exit as an input/output
                # error on the pseudo-terminal.
                chunk = b""
            if not chunk:
                break
            _write(target, rewriter.feed(chunk))
    _write(target, rewriter.flush())


def main() -> None:
    """Runs the command line's command and exits with its status."""
    argv = sys.argv[1:]
    main_screen_only = argv[:1] == ["--main-screen"]
    if main_screen_only:
        argv = argv[1:]
    if not argv:
        sys.stderr.write(
            "usage: recolour [--main-screen] COMMAND [ARGUMENT…]\n"
        )
        sys.exit(2)
    stdin, stdout, stderr = (os.isatty(descriptor) for descriptor in (0, 1, 2))
    if not (stdout or stderr):
        os.execvp(argv[0], argv)
    target = 1 if stdout else 2

    master, slave = pty.openpty()
    _resize(target, slave)
    pid = os.fork()
    if pid == 0:
        os.close(master)
        _child(argv, slave, stdin=stdin, stdout=stdout, stderr=stderr)
    os.close(slave)

    signal.signal(signal.SIGWINCH, lambda *_: _resize(target, master))
    for forwarded in (signal.SIGINT, signal.SIGTERM, signal.SIGHUP):
        signal.signal(forwarded, lambda number, _: os.kill(pid, number))
    saved = termios.tcgetattr(0) if stdin else None
    try:
        if stdin:
            tty.setraw(0)
        _relay(
            master,
            target,
            Rewriter(main_screen_only=main_screen_only),
            stdin=stdin,
        )
    finally:
        if saved is not None:
            termios.tcsetattr(0, termios.TCSADRAIN, saved)

    _, status = os.waitpid(pid, 0)
    code = os.waitstatus_to_exitcode(status)
    sys.exit(code if code >= 0 else 128 - code)


if __name__ == "__main__":
    main()
