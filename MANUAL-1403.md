# pcint2-1403 programming manual (PC-1403 / PC-1403H)

pcint2-1403 is the PC-1403/1403H port of **PC-Interpreter 2** (pcint2) by origuchi
(<https://github.com/woriguchi/pcint2>), a redesign of "PC-Interpreter" by Fan_PC-1251 (PiO,
August 1986). It brings the original one-line PC-1251 version to the PC-1403: the same language,
the same 120 x 7 dot screen. You type the program with line numbers in PRO mode and a
machine-code interpreter runs it much faster than BASIC.

The language is described in full in [MANUAL-1262.md](MANUAL-1262.md); everything there holds
except the points in this manual (one LCD line, the key groups, the addresses). In short: all
numbers are two hex digits, variables A-Z hold one byte, the array is `00)`-`85)`, expressions
are evaluated strictly left to right.

## Contents

1. [First program](#first-program)
2. [Trying it in the browser: Calc-U-1600 online](#trying-it-in-the-browser-calc-u-1600-online)
3. [The screen](#the-screen)
4. [Keys](#keys)
5. [Sound, time and random numbers](#sound-time-and-random-numbers)
6. [Errors and BRK](#errors-and-brk)
7. [Speed](#speed)
8. [Memory](#memory)
9. [Typing programs](#typing-programs)
10. [Differences from the PC-1251 version](#differences-from-the-pc-1251-version)

## First program

1. Load `pc1403/pcint2.bin` at &F100 (or the `.hex` listing: F100-F7DA, F900-F9E0); in the
   browser see [Calc-U-1600 online](#trying-it-in-the-browser-calc-u-1600-online).
2. Press BASIC until PRO mode, type the program.
3. In RUN mode run `CALL &F100`; with a line like line 900 below, `RUN 900` starts it.

```basic
10 COS:PRINT "HELLO":STOP:END
900 CALL &F100
```

- BRK stops a running program (`BREAK IN line`).
- `GOTO` and `GOSUB` reach lines 1-99 (the two hex digits are read as the decimal line number).
- The BASIC program must end below F100 (see [Memory](#memory)).

## Trying it in the browser: Calc-U-1600 online

[Calc-U-1600 online](https://calc-u.org/1600/play/?model=PC-1403H) emulates the PC-1403H and
the PC-1403 in the browser, with the real ROM. All samples, error messages and BRK/CONT were
tried there.

1. Open <https://calc-u.org/1600/play/?model=PC-1403H> (or pick PC-1403H or PC-1403 in the model
   picker under the machine).
2. **File ▸ Load Program…**, choose `pc1403/pcint2.bin`. The dialog asks for the load address:
   type `&F100` and press **Load** ("Goes to &F100-&F9E0").
3. **File ▸ Load Program…** again, choose a game, for example `pc1403/fly.bas` (a plain listing,
   loaded into the BASIC program area).
4. Press **BASIC** once (from CAL to RUN mode), type `RUN 900` and press ENTER. The game starts;
   on the PC keyboard the emulator's keys can be typed while it has the focus, or click them.

The browser keeps the machine's memory between visits, so the interpreter stays loaded; load
another `.bas` to change the game. A program of your own can be typed in PRO mode (press BASIC
twice from CAL) or written as a `.bas` file and loaded the same way; end it with `900 CALL &F100`.

| CAVE FLY | STAR LINE | CAVE DRIFT |
|---|---|---|
| ![CAVE FLY](images/pc1403-fly.png) | ![STAR LINE](images/pc1403-star.png) | ![CAVE DRIFT](images/pc1403-drift.png) |

(The pictures are the emulator's LCD, taken while the games ran on its PC-1403H.)

**Offline:** <https://calc-u.org> also offers **Calc-U-1403**, a Windows program of the same
emulator for the PC-1403/1403H, so pcint2 can be tried without the browser. The steps above should
apply there too; only the online version was tested.

## The screen

One line of **120 columns x 7 dots**, columns `00`-`77`, as on the PC-1251. A column is one byte,
bit 0 at the top (01 02 04 08 10 20 40 from top to bottom).

| Command | Effect |
|---|---|
| `DEG col,pattern,...` | draw, replacing what is there |
| `GRAD col,pattern,...` | draw with XOR; dots that were on are ORed into W |
| `PEEK col` | the dot pattern of a column |
| `LEFT$ n` / `RIGHT$ n` | the line moves one dot left / right, n enters at the edge |
| `COS` | clear the screen, PRINT position 00 |
| `SQR` | invert the screen |
| `CALL n` | PRINT position n (`00`-`17`), column 5n |
| `PRINT ...` | `"text"`, `n` (3 decimal digits), `&n` (2 hex digits), `CHR$ n`, joined with `;` |

Columns `78` and up are not drawn. Character codes are ASCII (`CHR$ 41` is `A`); `PRINT` uses
the PC-1403's own font, codes 20-7F (others print a space).

## Keys

### ASC (read keys)

`ASC n` reads a group of keys directly; every key held in the group is a separate bit, so several
keys can be held at once. (It is `KEY n` of the PC-1251 version; PC-1403 BASIC has no `KEY`
keyword.) The PC-1403's keyboard is wired differently from the PC-1251, so the groups are:

| | 01 | 02 | 04 | 08 | 10 | 20 | 40 | 80 |
|---|---|---|---|---|---|---|---|---|
| `ASC 81` | 7 | 8 | 9 | / | X→M | | | |
| `ASC 82` | 4 | 5 | 6 | * | RM | SHIFT | DEF | SML |
| `ASC 84` | 1 | 2 | 3 | - | M+ | Q | A | Z |
| `ASC 88` | 0 | +/- | . | + | = | W | S | X |
| `ASC 90` | HYP | SIN | COS | TAN | | E | D | C |
| `ASC A0` | HEX | DEG | LN | LOG | | R | F | V |
| `ASC C0` | EXP | y^x | √ | x² | | T | G | B |
| `ASC 01` | | C-CE | ↕ | F↔E | ↓ | Y | H | N |
| `ASC 02` | | | ) | 1/x | ↑ | U | J | M |
| `ASC 04` | | | | ( | ← | I | K | SPC |
| `ASC 08` | | | | | → | O | L | ENTER |
| `ASC 10` | | | | | | P | , | BASIC |
| `ASC 20` | | | | | | | | CAL |

Values 80h+m strobe the groups of the bits of m together, values below 80h the lower groups
(both kinds can be combined within their half: `ASC 83` reads the 7-8-9 and 4-5-6 rows ORed).
Test bits with `AND`, never with `=`.

The number keys sit in different groups, so a game reads two or three groups:

| Direction | Key | Test |
|---|---|---|
| up | 8 | `ASC 81 AND 02` |
| down | 2 | `ASC 84 AND 02` |
| left | 4 | `ASC 82 AND 01` |
| right | 6 | `ASC 82 AND 04` |
| fire | . | `ASC 88 AND 04` |

The arrow keys are `ASC 02 AND 10` (↑), `ASC 01 AND 10` (↓), `ASC 04 AND 10` (←), `ASC 08 AND 10` (→).

### INKEY$ and STOP

`INKEY$` is the ASCII code of the key held, FF if none (also for BRK, two keys at once and the
function keys). `0`-`9` 30-39, `A`-`Z` 41-5A, space 20, `.` 2E, `=` 3D, `+` 2B, `-` 2D, `*` 2A,
`/` 2F, `(` 28, `)` 29, `,` 2C, ENTER 0D, C-CE 02, ↑ 04, ↓ 05, → 0E, ← 0F. `STOP` waits until all
keys are up and then for a key.

## Sound, time and random numbers

`BEEP pitch,length`, `WAIT n` (n x 4 ms), `RND n` (0 to n-1) work as on the PC-1262 (same 768 kHz
CPU, same buzzer bits): smaller pitch = higher tone, about 4920 Hz at `00` and 590 Hz at `40`.

## Errors and BRK

| Number | Cause |
|---:|---|
| 1 | syntax: one-digit number, parenthesis, IF without relation, RETURN without GOSUB |
| 2 | division by 0 |
| 4 | the line of `GOTO`/`GOSUB` does not exist |
| 5 | GOSUB too deep |

pcint2 hands errors to BASIC: `ERROR n IN line` with the ERROR mark, the line being the pcint2
line. BRK gives `BREAK IN line`, and `CONT` then goes on in BASIC after the `CALL`. These exits
jump into the ROM at addresses traced in one ROM dump; pcint2 takes them only when it was called
from that ROM's `CALL` (return address 794C). With a different ROM revision it shows
`ERROR n IN line` / `BREAK IN line` on the LCD itself, waits for a key and returns to BASIC.

## Speed

From the CPU cycles counted by PokeComWin's PC-1403 core (768 kHz), in ms. Real-time waits
(`WAIT`, the timer step in `RND`) are not modelled exactly by the emulator.

| Statement | PC-1403 | PC-1251 |
|---|---:|---:|
| `FOR`/`NEXT` once | 0.66 | 0.80 |
| `A=05` | 0.81 | 1.03 |
| `A=A+01` | 1.47 | 1.58 |
| `A=B*C` | 1.47 | 1.60 |
| `K=ASC 84` / `KEY 84` | 1.23 | 1.65 |
| `A=INKEY$` | 5.9 | 5.0 |
| `DEG` 5 columns | 6.96 | 7.11 |
| `GRAD` 5 columns | 7.56 | 7.92 |
| `GOSUB` + `RETURN` | 2.04 | 2.41 |
| `LEFT$`/`RIGHT$` | 11.7 | 10.9 |
| `SQR` | 14.6 | 19.4 |
| `CALL 00:PRINT "ABCDE"` | 16.3 | 20.5 |

The games run at about the PC-1251's speed (frame times within -6 % to +8 %): the faster CPU is
used up by the two or three `ASC` reads the PC-1403's keyboard needs and the scrolling through the
six runs of LCD RAM, so the samples have no extra `WAIT`.

## Memory

| Address | Contents |
|---|---|
| F100-F7DA | pcint2 (start: `CALL &F100`) |
| F900-F977 | LCD RAM byte of each column |
| F980-F9D3 | key table of `INKEY$` |
| F9E0-F9FF | machine code called by `MEM` (an `RTN` is there; keep J=1, return with RTN) |
| FA00-FA85 | array `00)`-`85)` |
| FA86-FADF | pcint2's internal RAM 02h-5Bh, saved between runs |
| FAA4-FABD | variables A-Z (while pcint2 is not running) |
| FAE0-FAFA | work bytes and the GOTO cache |

- The BASIC program (from E030 on the PC-1403, 8030 on the 1403H) must end below F100; on the
  PC-1403 that leaves about 4.3 KB.
- Do not use BASIC arrays (`DIM`) while pcint2 is loaded: BASIC puts them below the variables at
  FB10, where pcint2's data is.
- Values can be passed: `900 POKE &FAA4,5:CALL &F100:PRINT PEEK &FAA5` starts with A=5 and
  prints B afterwards.

## Typing programs

- The PC-1403 takes at most 80 characters per typed line (spaces included); keep lines shorter.
- Keywords become tokens as you type; `KEY` stays letters (use `ASC`). Without `:` between
  statements two letters can form a keyword (`ON`, `TO`, `OR` ...).
- The sample `.bas` files are plain listings (no header lines), as Calc-U-1600's Load Program
  expects them.
- The PC-1403's BASIC keeps lines the same way as the PC-1261 (`hi lo length ... 0D`, ASCII text
  and the same tokens).

## Differences from the PC-1251 version

| | PC-1251/1255 | PC-1403/1403H |
|---|---|---|
| start | `CALL &C300` | `CALL &F100` |
| screen | 120 x 7 | the same |
| key groups | `KEY n` | `ASC n`, PC-1403 groups (table above) |
| machine code call | `COM$` (C5D0) | `MEM` (F9E0) |
| character codes | PC-1251 codes (`A`=51, `0`=40) | ASCII (`A`=41, `0`=30) |
| array / variables | C600-C685 / C686-C69F | FA00-FA85 / FAA4-FABD |
| BEEP | 192000/(74+6p) Hz | higher |
| GOTO lines | BCD line numbers | binary line numbers, the 2 hex digits are converted |

To port a PC-1251 program: replace `KEY` by `ASC` with the PC-1403 groups (8 and 2 are in
different groups), the `CALL` address, and character codes written as numbers.
