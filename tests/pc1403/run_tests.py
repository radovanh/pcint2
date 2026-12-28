"""pcint2-1403 regression tests in PokeComWin's PC-1403 core (headless, real ROM).

    python tests/pc1403/run_tests.py [-k part] [--quick]

Needs java/javac, PokeComWin.jar and its ROM folder (see p1403.py). Exit code 1 on a failure.
"""
import os
import random
import sys

from p1403 import P1403

HERE = os.path.dirname(os.path.abspath(__file__))
PC1403 = os.path.join(HERE, "..", "..", "pc1403")
HEX = os.path.join(PC1403, "pcint2.hex")
VAR = 0xFA00 + 0xA4
ENTRY = "&F100"
QUICK = "--quick" in sys.argv
ONLY = sys.argv[sys.argv.index("-k") + 1] if "-k" in sys.argv else ""
fails = 0


def check(name, ok, detail=""):
    global fails
    if not ok:
        fails += 1
    print(("PASS " if ok else "FAIL ") + name + ("" if ok else "  " + str(detail)), flush=True)


def start(src, sec=1.0, run=True):
    m = P1403()
    m.pro(src + '\n900 "A" CALL %s:PRINT "BACK"\n' % ENTRY)
    m.load_hex(HEX)
    if run:
        m.type("RUN 900\n", enter_gap=10)
        m.sec(sec)
    return m


def var(m, c):
    return m.peek(VAR + ord(c) - 65)[0]


def body(name):
    src = open(os.path.join(PC1403, name), encoding="utf-8").read()
    return "\n".join(l for l in src.splitlines() if not l.startswith("#"))


LANG = [
    ("10 CLEAR:A=FF+02:B=01-02:C=05:C=C+B:END", {"A": 1, "B": 0xFF, "C": 4}),
    ("10 CLEAR:COS:A=02+03*04:B=03*04+02\n20 C=PEEK 00+01:D=0F AND 3C+01:END",
     {"A": 0x14, "B": 0x0E, "C": 1, "D": 0x0D}),
    ("10 CLEAR:I=10:I)=11,22,33\n20 A=10):B=12):C=I)+01\n30 I=12:I)=44:D=I):END",
     {"A": 0x11, "B": 0x33, "C": 0x12, "D": 0x44}),
    ("10 CLEAR:A=03\n20 IF A>05 THEN B=01:NOT B=02\n30 IF A<05 THEN C=01:NOT C=02\n40 END",
     {"B": 2, "C": 1}),
    ("10 CLEAR:A=01\n20 IF A=01 THEN B=01:GOTO 40\n30 IF A=02 THEN B=02:NOT B=03\n40 C=01:END",
     {"B": 1, "C": 1}),
    ("10 CLEAR:I=30:GOSUB I:GOSUB I+10:END\n30 B=03:RETURN\n40 C=02:RETURN", {"B": 3, "C": 2}),
    ("10 CLEAR:I=10:FOR 03:I)=A:A=A+01:I=I+01:NEXT:END", {"A": 4, "I": 0x14}),
    ("10 CLEAR:COS:DEG 20,04\n20 W=00:GRAD 1F,0E:A=W\n30 W=00:GRAD 20,0E:B=W:END", {"A": 0, "B": 4}),
    ("10 CLEAR:Z=95:DMS 10:END", {"X": 0, "Y": 1, "Z": 5}),
    ("10 A=05:B=A+01:IF B>=06 THEN C=02:IF A<=05 D=07:IF A<>05 E=09\n"
     '20 H=FF/03:J=0C*0D:K="A":L=3C OR 03:END',
     {"A": 5, "B": 6, "C": 2, "D": 7, "E": 0, "H": 0x55, "J": 0x9C, "K": 0x41, "L": 0x3F}),
    ("10 A05 BA+01 IF B>03 C02\n20 END", {"A": 5, "B": 6, "C": 2}),
    ("10 CLEAR:GOTO 30\n20 A=01\n30 B=02:GOTO 50\n40 C=03\n50 GOTO 70\n60 D=04\n"
     "70 E=05:F=F+01:IF F<05 THEN GOTO 30\n80 END", {"A": 0, "B": 2, "C": 0, "E": 5, "F": 5}),
    ("10 COS:DEG 1D,11,22:DEG 2C,33,44:DEG 3B,55,66:DEG 4A,77,88\n"
     "20 A=PEEK 1D:B=PEEK 1E:C=PEEK 2C:D=PEEK 2D\n30 E=PEEK 3B:F=PEEK 3C:G=PEEK 4A:H=PEEK 4B:END",
     {"A": 0x11, "B": 0x22, "C": 0x33, "D": 0x44, "E": 0x55, "F": 0x66, "G": 0x77, "H": 0x88}),
    ("10 COS:DEG 59,12,34:DEG 76,56,78,9A:A=PEEK 59:B=PEEK 5A:C=PEEK 76:D=PEEK 77:END",
     {"A": 0x12, "B": 0x34, "C": 0x56, "D": 0x78}),
    ("10 CLEAR:A=5:B=A+3:C=-1:D=A+C\n20 IF C=-1 THEN E=1\n30 F=-B:END",
     {"A": 5, "B": 8, "C": 0xFF, "D": 4, "E": 1, "F": 0xF8}),
    ("10 CLEAR:A=05B=3:A=5K=3:END", {"A": 5, "B": 3, "K": 3}),
    ("10 CLEAR:I=1:I)=1,-1,2:A=1):B=2):C=3)+1:D=B*-1:END", {"A": 1, "B": 0xFF, "C": 3, "D": 0xFF}),
    ("10 CLEAR:A=0-1:B=FF+2:C=9*9/3:D=5 AND 4 OR 8:E=0:END", {"A": 0xFF, "B": 1, "C": 0x1B, "D": 0xC, "E": 0}),
    ("5 CLEAR:GOSUB 8:IF A>=7 THEN B=1\n6 IF A<8 THEN C=2:GOTO 9\n7 D=1\n8 A=7:RETURN\n9 E=6:END",
     {"A": 7, "B": 1, "C": 2, "D": 0, "E": 6}),
    ("10 CLEAR:COS:DEG 5,7,-1:A=PEEK 5:B=PEEK 6:FOR 3:C=C+1:NEXT:END", {"A": 7, "B": 0xFF, "C": 4}),
]

ERRORS = [
    ("10 A=5B=3:END", "ERROR 1 IN 10"),
    ("10 A=01\n20 GOTO 55\n30 END", "ERROR 4 IN 20"),
    ("10 A=01\n20 B=02\n30 C=(5:END", "ERROR 1 IN 30"),
    ("10 A=00\n20 B=05/A:END", "ERROR 2 IN 20"),
    ("10 GOSUB 10", "ERROR 5 IN 10"),
    ("10 RETURN", "ERROR 1 IN 10"),
]

if not ONLY or ONLY in "lang":
    for src, exp in LANG[:6] if QUICK else LANG:
        m = start(src, 2.0)
        got = {k: var(m, k) for k in exp}
        check(src.split("\n")[0][:52], got == exp, ({k: hex(v) for k, v in got.items()}, exp))
        m.close()

if not ONLY or ONLY in "print":
    # the ROM switches the LCD off while BASIC runs; pcint2 must switch it on (no BEEP here to do it)
    m = start('10 COS:PRINT "LIT":STOP:END', 1.5)
    check("LCD on while pcint2 runs", m.lcd_on() and m.screen().startswith("LIT"),
          (m.lcd_on(), m.screen(), m.lcd(raw=True)[0][:5].hex()))
    m.close()
    m = start('10 CLEAR:COS:A=7B:PRINT "HP";A;" ";&A;" ";CHR$ 51;:PRINT "!":STOP:END', 1.5)
    check("PRINT forms", m.screen().startswith("HP123 7B Q!"), m.screen())
    m.close()
    m = start('10 COS:CALL 05:PRINT "MIDDLE":CALL 12:PRINT "END23":STOP:END', 1.5)
    check("CALL n positions", m.screen() == "     MIDDLE       END23 ", repr(m.screen()))
    m.close()

if not ONLY or ONLY in "scroll":
    # typed lines must stay below the 80-character input buffer
    m = start("10 COS:DEG 00,11:DEG 1D,22:DEG 1E,33:DEG 77,44:LEFT$ 7F:STOP\n20 RIGHT$ 05:STOP:SQR:STOP:END",
              1.5)
    pick = (0, 1, 0x1C, 0x1D, 0x1E, 0x76, 0x77)
    want = [(0, 0, 34, 51, 0, 68, 127), (5, 0, 0, 34, 51, 0, 68), (250, 255, 255, 221, 204, 255, 187)]
    for i, w in enumerate(want):
        cols, _ = m.lcd()
        got = tuple(cols[k] for k in pick)
        check("scroll step %d" % i, got == w, (got, w))
        m.key("5", gap=200000)
    m.close()

    m = start("10 COS:I=00:FOR 77:DEG I,I:I=I+01:NEXT:STOP:LEFT$ 7F:STOP\n20 RIGHT$ 55:STOP:END", 3)
    a, _ = m.lcd()
    check("all 120 columns drawn", list(a) == list(range(120)), list(a))
    m.key("5", gap=300000)
    b, _ = m.lcd()
    check("LEFT$ moves all 120 columns", list(b) == list(range(1, 120)) + [0x7F], list(b))
    m.key("5", gap=300000)
    c, _ = m.lcd()
    check("RIGHT$ moves all 120 columns", list(c) == [0x55] + list(range(1, 120)), list(c))
    m.close()

if not ONLY or ONLY in "errors":
    for src, msg in ERRORS:
        m = start(src, 1.5)
        check(msg, msg in m.screen(), m.screen())
        m.close()
    m = start("10 A=A+01:GOTO 20\n20 GOTO 10", 0.5)
    m.cmd("brk")
    m.sec(1.0)
    check("BRK", "BREAK IN" in m.screen(), m.screen())
    m.type("CONT\n", enter_gap=400000)
    check("CONT after BREAK goes on after the CALL", m.screen().startswith("BACK"), m.screen())
    m.close()

if not ONLY or ONLY in "keys":
    for key, code, asc, bits in (("2", 0x32, "84", 2), ("8", 0x38, "81", 2), ("A", 0x41, "84", 0x40),
                                 ("ENTER", 0x0D, "08", 0x80), ("DA", 0x05, "01", 0x10), ("SPC", 0x20, "04", 0x80)):
        m = start("10 N=INKEY$:IF N<>FF THEN GOTO 10\n20 N=INKEY$:K=ASC %s:IF N=FF THEN GOTO 20\n30 END" % asc,
                  0.5)
        m.cmd("press " + key)
        m.sec(0.6)
        m.cmd("release " + key)
        m.sec(0.3)
        check("INKEY$/ASC %s key %s" % (asc, key), (var(m, "N"), var(m, "K")) == (code, bits),
              (hex(var(m, "N")), hex(var(m, "K"))))
        m.close()
    m = start("10 K=ASC 81:L=ASC 84:M=ASC 82:IF K AND L=00 THEN GOTO 10\n20 END", 0.5)
    for k in ("8", "2", "6"):
        m.cmd("press " + k)
    m.sec(0.6)
    m.cmd("releaseall")
    m.sec(0.3)
    check("ASC reads 8, 2 and 6 together", (var(m, "K") & 2, var(m, "L") & 2, var(m, "M") & 4) == (2, 2, 4),
          (var(m, "K"), var(m, "L"), var(m, "M")))
    m.close()

if not ONLY or ONLY in "rnd":
    m = start("10 CLEAR:FOR FF:A=RND 06:B=A):A)=B+01:IF A>05 THEN C=01\n20 NEXT:END", 8)
    hist = list(m.peek(0xFA00, 6))
    check("RND 06 range and spread %s" % hist, var(m, "C") == 0 and sum(hist) == 256 and min(hist) > 25, hist)
    m.close()

if not ONLY or ONLY in "samples":
    for name in sorted(f for f in os.listdir(PC1403) if f.endswith(".bas")):
        m = P1403()
        m.pro(body(name))
        m.load_hex(HEX)
        m.type("RUN 900\n", enter_gap=10)
        random.seed(1)
        for _ in range(12 if QUICK else 40):
            k = random.choice(["8", "2", "4", "6", "DOT", "Q", "A", "5"])
            m.cmd("press " + k)
            m.sec(0.25)
            m.cmd("releaseall")
            m.sec(0.05)
        s = m.screen()
        check("sample " + name, "ERROR" not in s and "BREAK" not in s, s)
        m.close()

print("failures:", fails)
sys.exit(1 if fails else 0)
