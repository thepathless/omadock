"""A transient absolute pointer for the live suites, driven on stdin.

A cursor WARP is not pointer motion: the compositor moves the cursor without
delivering an enter/motion to the surface it lands on, so a dock's hover never
engages and every assertion downstream of "the tile is hovered" reads resting
state (tests/live/macos-tooltip.sh spent a release red this way). A uinput
absolute device emits the same events a tablet does, and Hyprland maps it
across the whole layout, so a move at the headless output's global coordinates
is a real motion there.

    python3 uinput-pointer.py <layout-width> <layout-height>

then, one command per line on stdin:

    move X Y                 one absolute motion to (X, Y)
    sweep X0 Y0 X1 Y1        nine motions (120 ms) from (X0, Y0) to (X1, Y1)
    click X Y                move there, then a real left press/release
    quit                     destroy the device and exit

Each command is answered with `ok` on stdout (or `error <reason>`), so a
caller can sequence on it instead of sleeping. The device exists only while
this process does: `quit`, SIGINT and SIGTERM all destroy it.
"""

import fcntl
import os
import signal
import struct
import sys
import time

UI_DEV_CREATE = 0x5501
UI_DEV_DESTROY = 0x5502
UI_SET_EVBIT = 0x40045564
UI_SET_KEYBIT = 0x40045565
UI_SET_ABSBIT = 0x40045567

EV_SYN, EV_KEY, EV_ABS = 0, 1, 3
ABS_X, ABS_Y = 0, 1
BTN_LEFT = 0x110

# input_event is 24 bytes on 64-bit: two time fields, type, code, value.
EVENT = struct.Struct("llHHI")
NAME = b"omadock-live-pointer"


class Pointer:
    def __init__(self, width, height):
        self.fd = os.open("/dev/uinput", os.O_WRONLY | os.O_NONBLOCK)
        for ev in (EV_SYN, EV_KEY, EV_ABS):
            fcntl.ioctl(self.fd, UI_SET_EVBIT, ev)
        # A button is what makes libinput treat this as a pointer; without it
        # the ABS reports are read as relative motion (measured: the cursor
        # stays put and drifts by a few pixels).
        fcntl.ioctl(self.fd, UI_SET_KEYBIT, BTN_LEFT)
        fcntl.ioctl(self.fd, UI_SET_ABSBIT, ABS_X)
        fcntl.ioctl(self.fd, UI_SET_ABSBIT, ABS_Y)
        self.w, self.h = width, height
        dev = bytearray(1116)
        dev[0:len(NAME)] = NAME
        struct.pack_into("HHHH", dev, 80, 3, 0x1234, 0x5678, 1)  # bus, vendor, product, version
        struct.pack_into("i", dev, 88, 0)                          # ff_effects_max
        struct.pack_into("i", dev, 92, width)                      # absmax X
        struct.pack_into("i", dev, 96, height)                     # absmax Y
        os.write(self.fd, bytes(dev))
        fcntl.ioctl(self.fd, UI_DEV_CREATE)
        # udev/libinput need a beat to see the device before it can move.
        time.sleep(0.5)

    def _emit(self, etype, code, value):
        os.write(self.fd, EVENT.pack(0, 0, etype, code, value))

    def move(self, x, y):
        self._emit(EV_ABS, ABS_X, max(0, min(self.w - 1, int(round(x)))))
        self._emit(EV_ABS, ABS_Y, max(0, min(self.h - 1, int(round(y)))))
        self._emit(EV_SYN, 0, 0)

    def click(self, x, y):
        # Wayland has no synthetic click: only a real button event drives one.
        self.move(x, y)
        time.sleep(0.04)
        self._emit(EV_KEY, BTN_LEFT, 1)
        self._emit(EV_SYN, 0, 0)
        time.sleep(0.06)
        self._emit(EV_KEY, BTN_LEFT, 0)
        self._emit(EV_SYN, 0, 0)

    def close(self):
        try:
            fcntl.ioctl(self.fd, UI_DEV_DESTROY)
        finally:
            os.close(self.fd)


def main(argv):
    if len(argv) != 3:
        print("error usage: uinput-pointer.py <width> <height>", flush=True)
        return 2
    try:
        pointer = Pointer(int(argv[1]), int(argv[2]))
    except OSError as err:
        print("error /dev/uinput: %s" % err, flush=True)
        return 1

    def stop(_signum, _frame):
        raise SystemExit(0)

    signal.signal(signal.SIGTERM, stop)
    signal.signal(signal.SIGINT, stop)
    try:
        print("ready", flush=True)
        for line in sys.stdin:
            parts = line.split()
            if not parts:
                continue
            try:
                if parts[0] == "quit":
                    break
                if parts[0] == "move" and len(parts) == 3:
                    pointer.move(float(parts[1]), float(parts[2]))
                elif parts[0] == "sweep" and len(parts) == 5:
                    x0, y0, x1, y1 = (float(v) for v in parts[1:5])
                    for i in range(9):
                        pointer.move(x0 + (x1 - x0) * i / 8, y0 + (y1 - y0) * i / 8)
                        time.sleep(0.015)
                elif parts[0] == "click" and len(parts) == 3:
                    pointer.click(float(parts[1]), float(parts[2]))
                else:
                    print("error unknown command: %s" % line.strip(), flush=True)
                    continue
            except (OSError, ValueError) as err:
                print("error %s" % err, flush=True)
                return 1
            print("ok", flush=True)
    finally:
        pointer.close()
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
