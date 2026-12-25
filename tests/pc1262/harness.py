"""Headless sc61box harness for pcint2-1262 tests.

Needs a sc61box checkout (https://github.com/woriguchi/sc61box) with its Python dependencies
(pygame-ce, pillow, typer). Set SC61BOX to the checkout folder. For runs with the real ROM, put
cpu-1260.rom / bas-1260.rom (PC-1260/1261/1262 ROM dump) in the folder named by SC61BOX_ROM;
without them only the ROM-less tests run.
"""
import os
import re
import sys

os.environ.setdefault("SDL_VIDEODRIVER", "dummy")
os.environ.setdefault("SDL_AUDIODRIVER", "dummy")
SC61BOX = os.environ.get("SC61BOX", os.path.join(os.path.dirname(__file__), "..", "..", "..", "sc61box"))
sys.path.insert(0, os.path.abspath(SC61BOX))

from sc61box.app import open_machine  # noqa: E402
from sc61box.autotype import Typer  # noqa: E402
from sc61box.machine import CLOCK  # noqa: E402,F401

HERE = os.path.dirname(os.path.abspath(__file__))
PC1262 = os.path.join(HERE, "..", "..", "pc1262")
HEX = os.path.join(PC1262, "pcint2.hex")
DATA = 0x6400
VAR = DATA + 0xA4  # A..Z while pcint2 is not running


def labels(path=HEX):
    """label -> address, read from the comments of the .hex listing"""
    out = {}
    for line in open(path, encoding="utf-8"):
        m = re.match(r"([0-9A-F]{4}) .*?\s(\w+):\s*$", line)
        if m:
            out[m.group(2)] = int(m.group(1), 16)
    return out


def rom_available():
    d = os.environ.get("SC61BOX_ROM")
    return bool(d) and os.path.exists(os.path.join(d, "bas-1260.rom"))


class H:
    def __init__(self, model="1262", rom=True):
        self.m, self.norom = open_machine(model, norom=not rom)
        self.m.run(CLOCK)
        self.t = Typer(self.m)

    def fin(self):
        while self.t.busy:
            self.t.step()
            self.m.run(CLOCK // 200)

    def program(self, src):
        self.t.add_mode("PRO")
        self.t.add_text("NEW\n")
        self.t.add_program(src)
        self.fin()

    def type(self, text, mode=None, wait=0.5):
        if mode:
            self.t.add_mode(mode)
        self.t.add_text(text)
        self.fin()
        self.run(wait)

    def run(self, sec):
        self.m.run(int(CLOCK * sec))

    def keys(self, names, sec=0.1):
        self.m.held |= set(names)
        self.run(sec)
        self.m.held -= set(names)

    def poke(self, addr, data):
        self.m.mem[addr:addr + len(data)] = bytes(data)

    def load_hex(self, path=HEX):
        for line in open(path, encoding="utf-8"):
            mm = re.match(r"([0-9A-Fa-f]{4})\s+((?:[0-9A-Fa-f]{2}\s)*[0-9A-Fa-f]{2})?", line)
            if mm and mm.group(2):
                a = int(mm.group(1), 16)
                for i, b in enumerate(mm.group(2).split()):
                    self.m.mem[a + i] = int(b, 16)

    def var(self, c):
        return self.m.mem[VAR + ord(c) - 65]

    def cols(self):
        return self.m.columns()

    def screen(self):
        """both lines as text (font read from 8045h, as ROM and ROM-less sc61box place it)"""
        mem = self.m.mem
        if not hasattr(self, "_tab"):
            t = {bytes(5): " "}
            for c in range(0x21, 0x7B):
                a = 0x8045 + 5 * (c - 0x20)
                t.setdefault(bytes(reversed(mem[a:a + 5])), chr(c))
            self._tab = t
        c = self.m.columns()
        txt = "".join(self._tab.get(bytes(c[i:i + 5]), "?") for i in range(0, 240, 5))
        return txt[:24] + "|" + txt[24:]


def bas_body(name):
    """program lines of a sample .bas (without the # header)"""
    src = open(os.path.join(PC1262, name), encoding="utf-8").read()
    return "\n".join(l for l in src.splitlines() if not l.startswith("#")) + "\n"
