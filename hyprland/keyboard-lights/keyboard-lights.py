#!/usr/bin/python3
"""Logitech G915: other colors while SUPER is held.

Hyprland writes "down" or "up" in $XDG_RUNTIME_DIR/keyboard-lights (see
keyboard-lights.lua). The normal colors are the ones saved by Solaar.

The keyboard goes idle about 1 s after the last key. On the next one, Solaar sends
all the normal colors again, over ours: while SUPER is held, we watch for that and
paint again.
"""
import fcntl
import glob
import os
import re
import select
import sys
import time

PURPLE, CYAN, RED, GREEN, PINK = 0x8000FF, 0x00D4FF, 0xE01B24, 0x57E389, 0xFF3090
YELLOW = 0xFFD000
WHITE = 0xFFFFFF
DIM = 0x737373  # the white keys while SUPER is held: low white (0x000000 = off)

# Colors while SUPER is held. Key numbers follow the US layout: the comments
# give the AZERTY key.
SUPER_COLORS = {
    40: PURPLE,  # Tab
    17: PURPLE,  # A
    26: PURPLE,  # W
    22: PURPLE,  # V
    14: PURPLE,  # N
    21: PURPLE,  # U
    16: PURPLE,  # P
    48: PURPLE,  # M
    5: CYAN,     # E
    3: CYAN,     # C
    2: CYAN,     # B
    25: YELLOW,  # Y
    41: CYAN,    # Space
    1: RED,      # Q
    19: RED,     # S
    10: GREEN,   # J
    11: GREEN,   # K
    12: RED,     # L
    15: YELLOW,  # O
    # Workspaces, top row: one color per screen
    **dict.fromkeys(range(27, 31), GREEN),  # 1 to 4
    **dict.fromkeys(range(31, 35), PINK),   # 5 to 8
}

SOLAAR = os.path.expanduser("~/.config/solaar/config.yaml")
RUNTIME = os.environ["XDG_RUNTIME_DIR"]
SW_ID = 0x02  # marks our requests, Solaar uses 0x08 and above


def normal_colors():
    """Colors saved by Solaar. A key without a color is white."""
    with open(SOLAAR) as f:
        text = f.read()
    text = text[text.index("_NAME: G915"):]
    found = re.search(r"\n  per-key-lighting: \{(.*?)\}", text, re.S)
    colors = {int(k): int(v, 0) for k, v in re.findall(r"(-?\d+): (-?\w+)", found[1])}
    return {k: WHITE if v < 0 else v for k, v in colors.items() if k > 0}


class Keyboard:
    def __init__(self):
        self.fd = None
        self.overpainted = False  # Solaar painted after us

    def close(self):
        if self.fd is not None:
            os.close(self.fd)
        self.fd = None

    def open(self):
        for path in glob.glob("/sys/class/hidraw/hidraw*"):
            with open(path + "/device/uevent") as f:
                if "0000046D:0000C541" not in f.read():
                    continue
            with open(path + "/device/report_descriptor", "rb") as f:
                if not f.read().startswith(bytes.fromhex("0600ff0901a1018510")):
                    continue
            self.fd = os.open("/dev/" + os.path.basename(path), os.O_RDWR | os.O_NONBLOCK)
            break
        else:
            raise OSError("G915 receiver not found")
        for self.slot in range(1, 7):
            self.feature = 0
            try:
                reply = self.request(0x00, bytes([0x80, 0x81]))  # per-key lighting
            except OSError:
                continue
            if reply[0]:
                self.feature = reply[0]
                return
        raise OSError("G915 not answering")

    def read(self):
        r = os.read(self.fd, 64)
        # "Show the result" (0x7_) sent by another program
        if len(r) > 3 and r[1:3] == bytes([self.slot, self.feature]) and r[3] >> 4 == 7 and r[3] & 0x0F not in (0, SW_ID):
            self.overpainted = True
        return r

    def read_waiting(self):
        while select.select([self.fd], [], [], 0)[0]:
            self.read()

    def request(self, function, data):
        self.read_waiting()
        function |= SW_ID
        os.write(self.fd, (bytes([0x11, self.slot, self.feature, function]) + data).ljust(20, b"\0"))
        end = time.monotonic() + 0.4
        while (left := end - time.monotonic()) > 0:
            if not select.select([self.fd], [], [], left)[0]:
                break
            r = self.read()
            if len(r) < 6 or r[1] != self.slot:
                continue
            if r[2] == self.feature and r[3] == function:
                return r[4:]
            if r[2] in (0x8F, 0xFF) and r[3] == self.feature and r[4] == function:
                raise OSError(f"keyboard error {r[5]:#x}")
        raise OSError("keyboard timeout")

    def paint(self, colors, keys):
        """Color `keys`, all at once. `colors` holds every key of the keyboard."""
        by_color = {}
        for key in sorted(keys):
            by_color.setdefault(colors[key], []).append(key)
        # The most common color first, as ranges; the others are painted over it
        main = max(by_color, key=lambda c: len(by_color[c]))
        ranges = []
        last = None
        for key in sorted(colors):
            if key not in keys:
                last = None
            elif last is None:
                ranges.append([key, key])
                last = key
            else:
                ranges[-1][1] = last = key
        for i in range(0, len(ranges), 3):
            self.request(0x50, b"".join(bytes(r) + main.to_bytes(3, "big") for r in ranges[i:i + 3]))
        for color, group in by_color.items():
            if color != main:
                for i in range(0, len(group), 13):
                    self.request(0x60, color.to_bytes(3, "big") + bytes(group[i:i + 13]))
        self.request(0x70, b"\0")  # show the result


def apply(keyboard, state, pipe):
    normal = normal_colors()
    held = {k: DIM if c == WHITE else c for k, c in normal.items()} | SUPER_COLORS
    keys = {k for k in held if normal.get(k) != held[k]}
    colors = held if state == "down" else {**held, **normal}
    # A sleeping keyboard needs a moment to answer. Stop if SUPER changed meanwhile.
    for attempt in range(5):
        if attempt and select.select([pipe], [], [], 0.05)[0]:
            return
        try:
            if keyboard.fd is None:
                keyboard.open()
            keyboard.read_waiting()
            keyboard.overpainted = False
            keyboard.paint(colors, keys)
            return
        except OSError as e:
            keyboard.close()
            print(f"{state}: {e}", file=sys.stderr, flush=True)


def main():
    lock = open(RUNTIME + "/keyboard-lights.lock", "w")
    try:
        fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
    except BlockingIOError:
        sys.exit("already running")
    pipe = RUNTIME + "/keyboard-lights"
    if not os.path.exists(pipe):
        os.mkfifo(pipe, 0o600)
    fd = os.open(pipe, os.O_RDWR)
    keyboard = Keyboard()
    try:
        keyboard.open()  # now, so that the first press is fast
    except OSError:
        keyboard.close()  # tried again at the first press
    state = "up"
    while True:
        held = state == "down" and keyboard.fd is not None
        if not (held and keyboard.overpainted):
            ready = select.select([fd, keyboard.fd] if held else [fd], [], [])[0]
            if fd not in ready:
                try:
                    keyboard.read_waiting()
                except OSError:  # unplugged: found again at the next press
                    keyboard.close()
                continue
        why = "again"
        if select.select([fd], [], [], 0)[0]:
            states = os.read(fd, 4096).decode().split()
            if not states:
                continue
            state = why = states[-1]  # only the latest state matters
        start = time.monotonic()
        try:
            apply(keyboard, state, fd)
        except Exception as e:  # e.g. Solaar is writing its file: wait for the next press
            keyboard.overpainted = False
            print(f"{state}: {e!r}", file=sys.stderr, flush=True)
        if "-v" in sys.argv:
            print(f"{why} {(time.monotonic() - start) * 1000:.0f} ms", flush=True)


main()
