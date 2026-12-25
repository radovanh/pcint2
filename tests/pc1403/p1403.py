"""Python side of Pc1403Shell: a PC-1403 in PokeComWin's emulator core, driven over a pipe.

    POKECOM_JAR = PokeComWin.jar  (default ../../../PokeComWin/build/PokeComWin/app/PokeComWin.jar)
    POKECOM_ROMS = folder with pc1403mem.bin + pc1403bank.bin (default .../PokeComWin/rom)

The machine boots once (cold start: "MEMORY ALL CLEAR O.K.?" -> Y, then BASIC mode) and the booted
state is cached in build/; later machines start from it.
"""
import os
import re
import subprocess

HERE = os.path.dirname(os.path.abspath(__file__))
GITHUB = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
JAR = os.environ.get("POKECOM_JAR", os.path.join(GITHUB, "PokeComWin", "build", "PokeComWin", "app", "PokeComWin.jar"))
ROMS = os.environ.get("POKECOM_ROMS", os.path.join(GITHUB, "PokeComWin", "build", "PokeComWin", "rom"))
BUILD = os.path.join(HERE, "build")
SRC = os.path.join(HERE, "harness", "tk", "horiuchi", "pokecom", "Pc1403Shell.java")
CLS = os.path.join(BUILD, "tk", "horiuchi", "pokecom", "Pc1403Shell.class")
STEPS_PER_SEC = 768000 // 4   # rough: instructions per second at 768 kHz (for waits only)

# typed character -> key name (R.id.buttonNAME)
TYPE = {" ": "SPC", "=": "EQ", "+": "PLS", "-": "MINUS", "*": "MLT", "/": "DIV", ".": "DOT",
        ",": "COMMA", "(": "K1", ")": "K2", "\n": "ENTER"}
# characters that need SHIFT first: char -> key
SHIFTED = {"!": "Q", '"': "W", "#": "E", "$": "R", "%": "T", "&": "Y", "?": "U", "@": "I",
           ":": "O", ";": "P", "^": "PLS", ">": "MINUS", "<": "MLT"}


def _compile():
    if not os.path.isfile(CLS) or os.path.getmtime(CLS) < os.path.getmtime(SRC):
        os.makedirs(BUILD, exist_ok=True)
        subprocess.run(["javac", "-nowarn", "-cp", JAR, "-d", BUILD, SRC], check=True)


class P1403:
    def __init__(self, high=False, fresh=False):
        _compile()
        self.p = subprocess.Popen(["java", "-cp", JAR + os.pathsep + BUILD, "tk.horiuchi.pokecom.Pc1403Shell",
                                   ROMS] + (["H"] if high else []),
                                  stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True, bufsize=1)
        assert self.p.stdout.readline().strip() == "ready", "no ROM?"
        state = os.path.join(BUILD, "boot1403%s.state" % ("H" if high else ""))
        if os.path.isfile(state) and not fresh:
            self.cmd("load " + state.replace("\\", "/"))
        else:
            self.boot()
            self.cmd("save " + state.replace("\\", "/"))

    def cmd(self, s):
        self.p.stdin.write(s + "\n")
        r = self.p.stdout.readline().strip()
        if r.startswith("err"):
            raise RuntimeError(s + ": " + r)
        return r

    def close(self):
        try:
            self.p.stdin.write("quit\n")
            self.p.stdin.flush()
        except OSError:
            pass
        self.p.wait(timeout=10)

    # ---- running ----
    def run(self, steps):
        self.cmd("run %d" % steps)

    def sec(self, s):
        self.run(int(s * STEPS_PER_SEC))

    def until(self, addr, steps):
        return self.cmd("until %04X %d" % (addr, steps)).startswith("hit")

    def key(self, name, hold=3000, gap=15000):
        self.cmd("press " + name)
        self.run(hold)
        self.cmd("release " + name)
        self.run(gap)

    def type(self, text, gap=15000, enter_gap=80000):
        for ch in text:
            c = ch.upper()
            if c in TYPE:
                name = TYPE[c]
            elif c.isalnum():
                name = c
            elif c in SHIFTED:
                self.key("SHIFT", gap=3000)
                name = SHIFTED[c]
            else:
                raise ValueError("no key for %r" % ch)
            self.key(name, gap=enter_gap if name == "ENTER" else gap)

    def pro(self, src):
        """BASIC PRO mode, NEW, type the program lines"""
        self.key("BASIC", gap=200000)
        self.type("NEW\n")
        self.type(src if src.endswith("\n") else src + "\n")
        self.key("BASIC", gap=200000)   # back to RUN

    def boot(self):
        self.run(3_000_000)
        self.key("Y", gap=400_000)
        self.key("BASIC", gap=400_000)

    # ---- memory ----
    def peek(self, addr, n=1):
        return bytes.fromhex(self.cmd("peek %04X %d" % (addr, n)))

    def poke(self, addr, data):
        data = bytes(data)
        for i in range(0, len(data), 200):
            self.cmd("poke %04X %s" % (addr + i, data[i:i + 200].hex()))

    def iram(self):
        return bytes.fromhex(self.cmd("iram"))

    def regs(self):
        return dict(re.findall(r"(\w+)=(\w+)", self.cmd("regs")))

    def lcd_on(self):
        """port C bit 0 as last written by OUTC (the ROM clears it while a BASIC program runs)"""
        return self.cmd("disp") == "1"

    def lcd(self, raw=False):
        """(120 column bytes, 3 symbol bytes) as the user sees them. While the LCD is off the dot
        matrix is blank and BUSY (symbol byte 1, bit 0) is lit; the other symbols stay (MAME
        pc1403.cpp, checked on a real PC-1403). raw=True gives the VRAM contents regardless."""
        b = bytes.fromhex(self.cmd("lcd"))
        cols, sym = b[:120], b[120:]
        if not raw and not self.lcd_on():
            cols, sym = bytes(120), bytes([sym[0], sym[1] | 1, sym[2]])
        return cols, sym

    def load_hex(self, path):
        for line in open(path, encoding="utf-8"):
            m = re.match(r"([0-9A-Fa-f]{4})\s+((?:[0-9A-Fa-f]{2}\s)*[0-9A-Fa-f]{2})?", line)
            if m and m.group(2):
                self.poke(int(m.group(1), 16), bytes.fromhex(m.group(2).replace(" ", "")))

    # ---- screen as text (ROM font: bank 1, 4100h + 5 x (code - 20h), right column first) ----
    _font = None

    def screen(self):
        if P1403._font is None:
            bank = open(os.path.join(ROMS, "pc1403bank.bin"), "rb").read()[0x4000:0x8000]
            t = {bytes(5): " "}
            for c in range(0x21, 0x7F):
                a = 0x100 + 5 * (c - 0x20)
                t.setdefault(bytes(reversed(bank[a:a + 5])), chr(c))
            P1403._font = t
        cols, _ = self.lcd()
        return "".join(P1403._font.get(cols[i:i + 5], "?") for i in range(0, 120, 5))
