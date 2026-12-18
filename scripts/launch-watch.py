#!/usr/bin/env python3
"""Report desktop entries launched through GIO, one JSON line each.

GIO announces every desktop entry it launches (gtk-launch, which Omarchy's
launcher uses; an app's Open With; a file manager) with the session-bus signal
org.gtk.gio.DesktopAppInfo.Launched, whose first argument is the entry's path.
This follows that signal through `busctl --user monitor` and prints
{"id": "<desktop id>"} for each launch, so the dock can bounce the app's tile
(DockLaunch.js, launchBounceFrom: "anywhere").

The desktop id follows the XDG rule: the path below an `applications`
directory, with "/" turned into "-", without ".desktop". Lines are read at
most MAX_LINE bytes at a time (a longer one is dropped), the path's bytes must
be exactly one valid UTF-8 string, and anything unexpected is skipped; the
script exits when busctl does.
"""
import ctypes
import json
import os
import signal
import subprocess
import sys

MATCH = ("type='signal',interface='org.gtk.gio.DesktopAppInfo',"
         "member='Launched',path='/org/gtk/gio/DesktopAppInfo'")
MAX_LINE = 65536
MAX_PATH = 4096
PR_SET_PDEATHSIG = 1


def desktop_id(path):
    """The XDG desktop id of a .desktop file path, or "" when it is not one."""
    if not isinstance(path, str) or not path.endswith(".desktop") or len(path) > MAX_PATH:
        return ""
    marker = "/applications/"
    rel = path.rsplit(marker, 1)[1] if marker in path else path.rsplit("/", 1)[-1]
    rel = rel[: -len(".desktop")].replace("/", "-")
    return rel if rel and "\n" not in rel else ""


def launched_path(message):
    """The desktop file path a busctl JSON Launched message carries, or ""."""
    try:
        if message.get("member") != "Launched":
            return ""
        data = message["payload"]["data"][0]
        if not isinstance(data, list) or len(data) > MAX_PATH + 1:
            return ""
        # The C string GIO sends: one trailing NUL at most, and every other
        # value a byte. Dropping bad values instead would join what is left
        # into a path nobody launched.
        if data and type(data[-1]) is int and data[-1] == 0:
            data = data[:-1]
        if not all(type(b) is int and 0 < b < 256 for b in data):
            return ""
        return bytes(data).decode("utf-8")
    except UnicodeDecodeError:
        return ""
    except (KeyError, IndexError, TypeError, AttributeError):
        return ""


def bounded_lines(stream, limit=MAX_LINE):
    """The lines of a binary stream, read at most `limit` bytes at a time, so
    one huge line never sits in memory whole; a line longer than that is
    dropped."""
    skipping = False
    while True:
        chunk = stream.readline(limit + 1)
        if not chunk:
            return
        whole = chunk.endswith(b"\n")
        if skipping:
            skipping = not whole
            continue
        if not whole and len(chunk) > limit:
            skipping = True
            continue
        yield chunk.decode("utf-8", "replace").rstrip("\n")


def lines_out(lines):
    """The output lines for an iterable of busctl output lines."""
    for line in lines:
        try:
            message = json.loads(line)
        except ValueError:
            continue
        ident = desktop_id(launched_path(message)) if isinstance(message, dict) else ""
        if ident:
            yield json.dumps({"id": ident})


def die_with(parent):
    """Exit when `parent` does: armed, then checked, since it may already be gone."""
    ctypes.CDLL(None, use_errno=True).prctl(PR_SET_PDEATHSIG, signal.SIGTERM)
    if os.getppid() != parent:
        os._exit(0)


def exit_on_signal(_signum, _frame):
    sys.exit(0)


STOPS = {signal.SIGTERM, signal.SIGHUP}


def main():
    # Stopped by the dock (SIGTERM), its session (SIGHUP) or its death: the
    # bus monitor goes too, and is reaped, rather than left behind. The stop
    # signals wait while busctl starts, so none lands between its start and
    # the cleanup that ends it.
    die_with(os.getppid())
    signal.signal(signal.SIGTERM, exit_on_signal)
    signal.signal(signal.SIGHUP, exit_on_signal)
    me = os.getpid()

    def child_setup():
        signal.pthread_sigmask(signal.SIG_UNBLOCK, STOPS)
        die_with(me)

    signal.pthread_sigmask(signal.SIG_BLOCK, STOPS)
    try:
        proc = subprocess.Popen(
            ["busctl", "--user", "monitor", "--json=short", "--match=" + MATCH],
            stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, preexec_fn=child_setup)
    except OSError:
        return 1
    try:
        signal.pthread_sigmask(signal.SIG_UNBLOCK, STOPS)
        for out in lines_out(bounded_lines(proc.stdout)):
            print(out, flush=True)
    except (BrokenPipeError, KeyboardInterrupt):
        pass
    finally:
        proc.kill()
        proc.wait()
    return 0


if __name__ == "__main__":
    sys.exit(main())
