"""pcint2-1262 regression tests in sc61box (headless).

    SC61BOX=path/to/sc61box SC61BOX_ROM=path/to/roms python tests/pc1262/run_tests.py [--quick]

Runs every test with the real ROM (when SC61BOX_ROM holds bas-1260.rom/cpu-1260.rom) and with
sc61box's ROM-less BASIC (the mode of the online emulator). Exit code 1 on any failure.
"""
import random
import sys

from harness import CLOCK, H, bas_body, labels, rom_available

QUICK = "--quick" in sys.argv
MODES = ([True] if rom_available() else []) + [False]
fails = 0


def check(name, ok, detail=""):
    global fails
    if not ok:
        fails += 1
    print(("PASS " if ok else "FAIL ") + name + ("" if ok else "  " + str(detail)))


def run(src, rom, sec=2.0, model="1262"):
    h = H(model, rom)
    h.program(src + '\n900 "A" CALL &5C00:PRINT "BACK"\n')
    h.load_hex()
    h.type("RUN 900\n", "RUN", sec)
    return h


# (program, expected variables) - most are the examples of the manual
LANG = [
    ("10 CLEAR:A=FF+02:B=01-02:C=05:C=C+B:END", {"A": 1, "B": 0xFF, "C": 4}),
    ("10 CLEAR:COS:A=02+03*04:B=03*04+02\n20 C=PEEK 00+01:D=0F AND 3C+01:END",
     {"A": 0x14, "B": 0x0E, "C": 1, "D": 0x0D}),
    ("10 CLEAR:I=10:I)=11,22,33\n20 A=10):B=12):C=I)+01\n30 I=12:I)=44:D=I):END",
     {"A": 0x11, "B": 0x33, "C": 0x12, "D": 0x44}),
    ("10 CLEAR:A=03\n20 IF A=05 THEN B=01:C=01\n30 D=01:END", {"B": 0, "C": 0, "D": 1}),
    ("10 CLEAR:A=03\n20 IF A>05 THEN B=01:NOT B=02\n30 IF A<05 THEN C=01:NOT C=02\n40 END",
     {"B": 2, "C": 1}),
    ("10 CLEAR:A=03\n20 IF A>01 THEN IF A<05 THEN B=01:NOT B=02\n30 END", {"B": 1}),
    ("10 CLEAR:A=01\n20 IF A=01 THEN B=01:GOTO 40\n30 IF A=02 THEN B=02:NOT B=03\n40 C=01:END",
     {"B": 1, "C": 1}),
    ("10 CLEAR:I=30:GOSUB I:GOSUB I+10:END\n30 B=03:RETURN\n40 C=02:RETURN", {"B": 3, "C": 2}),
    ("10 CLEAR:I=10:FOR 03:I)=A:A=A+01:I=I+01:NEXT:END", {"A": 4, "I": 0x14}),
    ("10 CLEAR:COS:DEG 20,04\n20 W=00:GRAD 1F,0E:A=W\n30 W=00:GRAD 20,0E:B=W:END", {"A": 0, "B": 4}),
    ("10 CLEAR:Z=95:DMS 10:END", {"X": 0, "Y": 1, "Z": 5}),
    ("10 A=05:B=A+01:IF B>03 THEN C=02:IF A>=05 D=07:IF A<=04 E=09\n15 IF A<>04 G=0A\n"
     '20 H=FF/03:J=0C*0D:K="A":L=3C OR 03:END',
     {"A": 5, "B": 6, "C": 2, "D": 7, "E": 0, "G": 0xA, "H": 0x55, "J": 0x9C, "K": 0x41, "L": 0x3F}),
    ("10 A05 BA+01 IF B>03 C02\n20 END", {"A": 5, "B": 6, "C": 2}),
    ("10 CLEAR:GOTO 30\n20 A=01\n30 B=02:GOTO 50\n40 C=03\n50 GOTO 70\n60 D=04\n"
     "70 E=05:F=F+01:IF F<05 THEN GOTO 30\n80 END", {"A": 0, "B": 2, "C": 0, "D": 0, "E": 5, "F": 5}),
    ("10 COS:DEG 3B,11,22:DEG 77,33,44:DEG B3,55,66:DEG EF,77\n"
     "20 A=PEEK 3B:B=PEEK 3C:C=PEEK 77:D=PEEK 78:E=PEEK B3:F=PEEK B4:G=PEEK EF:END",
     {"A": 0x11, "B": 0x22, "C": 0x33, "D": 0x44, "E": 0x55, "F": 0x66, "G": 0x77}),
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
    ("10 A=01\n200 B=(02:END", "ERROR 1 IN 200"),
]

for rom in MODES:
    tag = "[ROM] " if rom else "[no ROM] "
    for src, exp in LANG:
        h = run(src, rom)
        got = {k: h.var(k) for k in exp}
        check(tag + src.split("\n")[0][:48], got == exp, (got, exp))

    h = run('10 CLEAR:COS:A=7B:PRINT "HP";A;" ";&A;" ";CHR$ 51;:PRINT "!":STOP:END', rom, 1)
    check(tag + "PRINT forms", h.screen().startswith("HP123 7B Q!"), h.screen())
    h = run('10 COS:PRINT "HELLO":CALL 18:PRINT "LINE TWO":CALL 2B:PRINT "WRAP":STOP:END', rom, 1)
    check(tag + "CALL n on line 2", h.screen() == "HELLO".ljust(24) + "|" + "LINE TWO".ljust(19) + "WRAP ",
          h.screen())

    # scrolling: LEFT$ / RIGHT$ with one (line 1) and two (both lines) values, SQR
    h = run("10 COS:DEG 00,11:DEG 77,22:DEG 78,33:DEG EF,44:LEFT$ 7F:STOP:LEFT$ 01,02:STOP:"
            "RIGHT$ 05:STOP:RIGHT$ 06,07:STOP:SQR:STOP:END", rom, 1)
    pick = (0, 1, 0x76, 0x77, 0x78, 0x79, 0xEE, 0xEF)
    want = [(0, 0, 34, 127, 51, 0, 0, 68), (0, 0, 127, 1, 0, 0, 68, 2), (5, 0, 34, 127, 0, 0, 68, 2),
            (6, 5, 0, 34, 7, 0, 0, 68), (249, 250, 255, 221, 248, 255, 255, 187)]
    for i, w in enumerate(want):
        c = h.cols()
        got = tuple(c[k] for k in pick)
        check(tag + "scroll step %d" % i, got == w, (got, w))
        h.keys(["2"], 0.2)
        h.run(0.5)

    for src, msg in ERRORS:
        h = run(src, rom, 1)
        s = h.screen()
        check(tag + msg, msg in s, s)
    h = run("10 A=A+01:GOTO 20\n20 GOTO 10", rom, 0.5)
    h.m.brk = True
    h.run(0.2)
    h.m.brk = False
    h.run(0.5)
    check(tag + "BRK", "BREAK IN" in h.screen(), h.screen())
    if rom:
        h.type("CONT\n", None, 1.0)
        check(tag + "CONT after BREAK goes on after the CALL", h.screen().startswith("BACK"), h.screen())
    else:
        h.keys(["5"], 0.2)
        h.run(1.0)
        check(tag + "key after message returns to BASIC", h.screen().startswith("BACK"), h.screen())

    for key, code, bits in (("2", 0x32, 4), ("A", 0x41, 0x40), ("ENTER", 0x0D, 0), (".", 0x2E, 1)):
        h = run("10 N=INKEY$:IF N<>FF THEN GOTO 10\n20 N=INKEY$:K=ASC 84:IF N=FF THEN GOTO 20\n30 END",
                rom, 0.3)
        h.m.held.add(key)
        h.run(0.3)
        check(tag + "INKEY$/ASC key " + key, (h.var("N"), h.var("K")) == (code, bits),
              (hex(h.var("N")), hex(h.var("K"))))
    h = run("10 K=ASC 84:L=ASC 01:M=ASC 82:IF K=00 THEN GOTO 10\n20 END", rom, 0.3)
    h.m.held |= {"8", "4", "6"}
    h.run(0.3)
    check(tag + "ASC reads 8+4+6 together", (h.var("K") & 2, h.var("L") & 8, h.var("M") & 8) == (2, 8, 8))

    h = run("10 CLEAR:FOR FF:A=RND 06:B=A):A)=B+01:IF A>05 THEN C=01\n20 NEXT:END", rom, 4)
    hist = list(h.m.mem[0x6400:0x6406])
    check(tag + "RND 06 range and spread %s" % hist, h.var("C") == 0 and min(hist) > 25, hist)

    # samples: random key presses for a while, no error message may appear
    for name in ("fly.bas", "ufo.bas", "star.bas", "drift.bas", "twin.bas", "deep.bas"):
        h = H("1262", rom)
        h.program(bas_body(name))
        h.load_hex()
        h.type("RUN 900\n", "RUN", 0.2)
        random.seed(1)
        for _ in range(16 if QUICK else 40):
            h.m.held.add(random.choice(["8", "2", "4", "6", ".", "Q", "A", "5"]))
            h.run(0.25)
            h.m.held.clear()
        s = h.screen()
        check(tag + "sample " + name, "ERROR" not in s and "BREAK" not in s, s)

print("failures:", fails)
sys.exit(1 if fails else 0)
