# pcint2-1262 programming manual (PC-1261 / PC-1262)

pcint2-1262 is the PC-1261/PC-1262 port of **PC-Interpreter 2** (pcint2) by origuchi
(<https://github.com/woriguchi/pcint2>), itself a redesign of "PC-Interpreter" by Fan_PC-1251
(PiO, August 1986). You type a program with line numbers in PRO mode, like BASIC, and a
machine-code interpreter runs it much faster than BASIC. The language is the same as on the
PC-1251; this manual describes it for the PC-1261/1262, and the differences are collected in
[Differences from the PC-1251 version](#differences-from-the-pc-1251-version).

All numbers are **hexadecimal**, 00-FF. There are 26 one-byte variables, a 134-byte array,
a 240 x 7 dot screen (two LCD lines) and game commands for scrolling, overlay drawing with hit
detection and reading several keys at once.

## Contents

1. [First program](#first-program)
2. [Numbers and variables](#numbers-and-variables)
3. [Expressions](#expressions)
4. [The array](#the-array)
5. [Conditions and loops](#conditions-and-loops)
6. [The screen](#the-screen)
7. [Scrolling](#scrolling)
8. [Keys](#keys)
9. [Hit detection](#hit-detection)
10. [Sound, time and random numbers](#sound-time-and-random-numbers)
11. [Score](#score)
12. [Command list](#command-list)
13. [Errors and BRK](#errors-and-brk)
14. [Speed](#speed)
15. [Memory](#memory)
16. [Typing programs](#typing-programs)
17. [Differences from the PC-1251 version](#differences-from-the-pc-1251-version)

## First program

1. Load `pc1262/pcint2.hex` (5C00-63C0 and nothing else). In sc61box, open a sample `.bas`
   together with `pcint2.hex`; the samples name it in their `# hex:` line.
2. Type the program in PRO mode.
3. In RUN mode run `CALL &5C00`. With a calling line like line 900 below, `DEF` `A` (or
   `RUN 900`) starts it.

```basic
10 COS:PRINT "HELLO":STOP:END
900 "A" CALL &5C00
```

`COS` clears the screen, `STOP` waits for a key, `END` returns to BASIC. pcint2 starts at the
lowest line and returns to BASIC at `END` or after the last line. Line 900 starts with `"A"`, so
pcint2 reads it as a comment.

- Stop a running program with BRK (see [Errors and BRK](#errors-and-brk)).
- `GOTO` and `GOSUB` can only reach lines 1-99.
- Keep `MEM` at 2304 or more, or the BASIC program grows into pcint2 (see [Memory](#memory)).

## Numbers and variables

Numbers are hexadecimal, 00-FF, and wrap around. 0-9 may be written with one digit (`A=5` or
`A=05`); everything else takes two: decimal 10 is `0A`, decimal 16 is `10` (`A=B` copies the
variable B).

A `-` may stand where an expression starts: `D=-1` is `D=FF`, `A=-B` is `A=00-B`. Adding FF
subtracts 1. Inside an expression it does not negate: `B*-1` is read as `B*00-01` and always
gives FF, without an error.

The variables are A-Z, one byte each. They keep their values between runs, so start a program
with `CLEAR`.

```basic
10 CLEAR:A=FF+02:B=01-02:C=05:C=C+B:END
```

gives A=01, B=FF, C=04. W is written by `GRAD` (hit bits), X, Y and Z are the score of `DMS`.

A character in quotes is its code: `"A"` is 41 (ASCII, see [Keys](#keys)).

`=`, `:` and `THEN` may be left out; these two lines do the same:

```
A=05:B=A+01:IF B>03 THEN C=02
A05 BA+01 IF B>03 C02
```

A variable A-F followed directly by 0-9 or A-F is read as a hex number: `BA C01` is `B=AC`
followed by a stray `01` (error 1). Write `BA:C01`. The same goes for a one-digit number: `A=5:B=3`
needs its `:` (`5B` would be one number), `A=05B=3` and `A=5K=3` do not. A space does not separate.

## Expressions

| Operation | Example | Result |
|---|---|---|
| add | `A+01` | |
| subtract | `A-01` | |
| multiply | `A*03` | low 8 bits |
| divide | `A/03` | quotient; dividing by 0 is error 2 |
| bitwise AND | `A AND 0F` | |
| bitwise OR | `A OR 80` | |

**Evaluation is strictly left to right**, with no precedence and no parentheses:
`A=02+03*04` is (2+3)x4 = 14h. Write `A=03*04+02` for 2+3x4.

Functions (`PEEK`, `RND`, `ASC`) take only the next term: `PEEK A+01` is (PEEK A)+1.

## The array

A variable or number followed by `)` is an array element: `00)` to `85)` (134 bytes).

```basic
10 CLEAR:I=10:I)=11,22,33
20 A=10):B=12):C=I)+01
30 I=12:I)=44:D=I):END
```

- To assign, the index must be a variable (`I)=05`); `10)=05` is not possible. Reading `10)`
  works.
- A list with `,` fills consecutive elements.
- The index is a number or one variable only; `I+01)` means I + (element 01).
- Do not use `86)` and higher: that memory holds pcint2's saved state (A-Z are `A4)`-`BD)`).

## Conditions and loops

### IF

`IF expression relation expression THEN statements`. Relations: `=` `<>` `<` `>` `<=` `>=`.
If the condition holds, the rest of the line runs; if not, everything up to the end of the line
(or up to `NOT`) is skipped.

- There must be a relation: `IF A THEN` is error 1, write `IF A<>00 THEN`.
- `THEN` followed by a line number alone is not possible: write `THEN GOTO 30`.
- `THEN` may be left out, but not when the right side ends in a variable A-F or a one-digit
  number and the next statement starts with A-F (`IF A=D B=01` reads `DB` as a number, `IF A=5 B=1`
  reads `5B`).
- Values compare as unsigned 00-FF.

### NOT (else)

```basic
10 CLEAR:A=03
20 IF A>05 THEN B=01:NOT B=02
30 IF A<05 THEN C=01:NOT C=02
40 END
```

B becomes 02, C becomes 01. One `NOT` per line. "A and B" is `IF ... THEN IF ...`; "A or B" needs
two lines.

### GOTO, GOSUB, RETURN

`GOTO 20`, `GOSUB 60`, `RETURN`. The target may be an expression: `GOTO I` with I=20 goes to line
20 (the two hex digits are read as the decimal line number). GOSUB nests 5 deep. Up to 11 targets
are remembered, so later jumps to them do not search the program.

### FOR and NEXT

`FOR n` ... `NEXT` runs the body **n+1 times** (`FOR 00` once, `FOR FF` 256 times). There is no
loop variable and only one level: a `FOR` inside a `FOR` replaces the outer loop.

## The screen

The screen is **240 columns x 7 dots on two LCD lines**:

| Columns | Where |
|---|---|
| 00-77 | line 1, left to right |
| 78-EF | line 2, left to right |
| F0-FF | not shown (drawing there is ignored) |

A column is one byte, the **dot pattern**: bit 0 is the top dot, bit 6 the bottom one
(01 02 04 08 10 20 40 from top to bottom). `7F` is a vertical line. Line 2 of the same column is
78h further: column 10 of line 2 is `88`.

### DEG

`DEG column,pattern,pattern,...` draws from the column to the right, replacing what was there.

```basic
10 COS:DEG 10,3E,41,41,41,3E:STOP:END
```

Multiplying a pattern moves it down: `DEG 05,07*P,02*P` draws a 3-dot shape at height P
(01, 02, 04, ...).

### GRAD

`GRAD column,pattern,...` draws over what is there with XOR: drawing the same pattern twice
restores the background. Dots that were already on are ORed into W (see
[Hit detection](#hit-detection)).

### PEEK

`PEEK column` reads the dot pattern of a column.

### PRINT

`PRINT` writes at the text position set by `CALL n`. There are 48 positions: `CALL 00`-`CALL 17`
on line 1, `CALL 18`-`CALL 2F` on line 2 (the same numbering as BASIC's `CURSOR`). A character
is 5 columns, so position n is column 5n. `COS` sets position 00. Text that passes the end of
line 1 continues on line 2.

| Form | Prints |
|---|---|
| `PRINT "ABC"` | text |
| `PRINT A` | 3 decimal digits, leading zeros as spaces |
| `PRINT &A` | 2 hex digits |
| `PRINT CHR$ 41` | the character with that code (`A`) |
| `PRINT "HP";A` | parts joined with `;` |

A `;` at the end makes the next `PRINT` continue; otherwise it starts at the same position again.

```basic
10 CLEAR:COS:A=7B:PRINT "HP";A;" ";&A;" ";CHR$ 51;:PRINT "!":STOP:END
```

shows `HP123 7B Q!`.

### SQR, COS

`SQR` inverts the whole screen (both lines), `COS` clears it.

## Scrolling

| Command | Effect |
|---|---|
| `LEFT$ n` | line 1 moves one dot left, n is drawn in the new rightmost column |
| `RIGHT$ n` | line 1 moves one dot right, n is drawn in the new leftmost column |
| `LEFT$ n,m` | both lines move left, n enters line 1 and m enters line 2 |
| `RIGHT$ n,m` | both lines move right |

With one value only line 1 moves, so line 2 can hold a score or status that stays put. One
line takes about 9 ms, both lines about 16 ms. Everything on the moving line moves with it,
including your own ship; redraw it with `GRAD` after the scroll (see the samples).

`LEFT$ PEEK 00` rotates line 1. `TWIN CAVE` (`pc1262/twin.bas`) scrolls two caves with
`LEFT$ N,M`.

### One tall playfield

`DEEP CAVE` (`pc1262/deep.bas`) treats the two lines as one field of 14 rows: rows 0-6 are line 1,
rows 7-13 line 2. The ship is a row bit P (01-40) plus a line offset L (00 or 78), drawn with
`GRAD 20+L,P,P,P`; moving up from P=01 on line 2 sets L=00, P=40. Each new cave column is two
values from a mask table (`I)=00,01,03,07,0F,1F,3F,7F`, the first k rows): with gap rows G to
E-1, line 1 gets `7F-B) OR A)` with A=min(G,7), B=min(E,7), and line 2 the same with A and B
reduced by 7 (0 if negative). Note the order: `A) OR 7F-B)` would compute (A) OR 7F)-B).

## Keys

### ASC (read keys)

`ASC n` reads one group of keys directly; **every key held in the group is a separate bit**, so
several keys can be held at once. (This is `KEY n` of the PC-1251 version; PC-1261 BASIC has no
`KEY` keyword.)

| | 01 | 02 | 04 | 08 | 10 | 20 | 40 | 80 |
|---|---|---|---|---|---|---|---|---|
| `ASC 84` | . | 8 | 2 | 5 | DEF | Q | A | Z |
| `ASC 82` | + | 9 | 3 | 6 | SHIFT | W | S | X |
| `ASC 81` | - | CL | * | / | down | E | D | C |
| `ASC 01` | | 7 | 1 | 4 | up | R | F | V |
| `ASC 02` | | | = | P | left | T | G | B |
| `ASC 04` | | | | O | right | Y | H | N |
| `ASC 08` | | | | | | U | J | M |
| `ASC 10` | | | | | | I | K | SPC |
| `ASC 20` | | | | | | | L | ENTER |
| `ASC 40` | | | | | | | | 0 |

Test bits with `AND`: `IF K AND 02>00 THEN ...`, never `IF K=02` (that fails as soon as a
second key is held). `ASC 84` alone gives up (8), down (2), fire (. or Z) and a second player
on Q/A. The four directions are `ASC 84 AND 02` (8), `ASC 84 AND 04` (2), `ASC 01 AND 08` (4)
and `ASC 82 AND 08` (6).

### INKEY$

`INKEY$` is the ASCII code of the key held, or FF if none (also FF for BRK, SHIFT, DEF and for
several keys at once). Codes: `0`-`9` 30-39, `A`-`Z` 41-5A, space 20, `.` 2E, `=` 3D, ENTER 0D,
CL 02, up 04, down 05, right 0E, left 0F. Write `IF INKEY$="Y" THEN ...`.

`STOP` waits until all keys are up and then for a key, so `STOP:N=INKEY$` gets the key pressed.

## Hit detection

When `GRAD` draws a dot that is already on, that bit is ORed into W. W is never cleared by
itself:

1. `GRAD` the old position again (erases it).
2. `W=00`.
3. `GRAD` the new position.
4. `IF W>00` - it hit something.

`PEEK` checks a column without drawing.

## Sound, time and random numbers

`BEEP pitch,length`: a smaller pitch is a higher tone; length is the number of periods, n+1.
The game stops while it sounds.

| Pitch | 00 | 10 | 20 | 40 | 80 | FF |
|---|---:|---:|---:|---:|---:|---:|
| Hz (sc61box) | 4920 | 1730 | 1050 | 590 | 310 | 160 |

The tones are higher than on the PC-1251 (the CPU is faster); 20 periods of `BEEP 40` take
about 34 ms.

`WAIT n` waits n x 4 ms (`WAIT FF` is about 1 s); BRK works while waiting.

`RND n` is 0 to n-1.

## Score

`DMS n` adds n (two decimal digits) to X, Y, Z read as one 6-digit decimal number. Print it
with `&`: `PRINT &X;&Y;&Z`.

## Command list

n and "expression" are values 00-FF; columns and patterns may be expressions too.

| Command | Effect |
|---|---|
| `var=expr` | assignment (`=` may be left out) |
| `var)=expr,expr,...` | array assignment, `,` continues with the next element |
| `CLEAR` | variables and array to 0 |
| `IF expr rel expr THEN ...` | condition; if false, skip to `NOT` or the end of the line |
| `NOT` | the statements for "condition false"; one per line |
| `GOTO expr`, `GOSUB expr`, `RETURN` | jump, subroutine (5 deep) |
| `FOR n` ... `NEXT` | n+1 times, one level |
| `COS` | clear the screen, PRINT position 00 |
| `SQR` | invert the screen |
| `DEG col,pattern,...` | draw, replacing |
| `GRAD col,pattern,...` | draw with XOR, hit bits into W |
| `LEFT$ n[,m]`, `RIGHT$ n[,m]` | scroll line 1 (with m: both lines) by one dot |
| `CALL n` | PRINT position n (00-2F) |
| `PRINT ...` | text, `n`, `&n`, `CHR$ n`, joined with `;` |
| `BEEP pitch,length` | sound |
| `WAIT n` | n x 4 ms |
| `STOP` | wait for a key |
| `DMS n` | add n to the 6-digit decimal score X Y Z |
| `MEM` | call machine code at 63C0 (`COM$` of the PC-1251 version) |
| `END` | back to BASIC |
| `"...` | comment up to `NOT` or the end of the line |

| Function | Value |
|---|---|
| `ASC n` | key bits of group n (several keys at once) |
| `INKEY$` | ASCII code of the key held, FF if none |
| `PEEK col` | dot pattern of a column |
| `RND n` | 0 to n-1 |
| `"A"` | character code |

## Errors and BRK

| Number | Cause |
|---:|---|
| 1 | syntax: parenthesis, IF without relation, RETURN without GOSUB |
| 2 | division by 0 |
| 4 | the line of `GOTO`/`GOSUB` does not exist |
| 5 | GOSUB too deep |

- **With the real ROM** (real PC-1261/1262, or sc61box with the ROM loaded) pcint2 hands the
  error to BASIC: `ERROR n IN line` with the ERROR mark, as a BASIC error. BRK gives
  `BREAK IN line`, where line is the pcint2 line, and `CONT` then goes on in BASIC after the
  `CALL`.
- **Without the ROM** (sc61box's ROM-less BASIC, the default of the online emulator) machine code
  cannot pass an error to BASIC, so pcint2 writes `ERROR n IN line` or `BREAK IN line` on line 2
  itself, waits for a key and then returns to BASIC.

## Speed

Measured in sc61box with the real ROM (ms per statement). The PC-1251 column is the original
pcint2 measured the same way.

| Statement | PC-1262 | PC-1251 |
|---|---:|---:|
| `FOR`/`NEXT` once | 0.64 | 0.80 |
| `A=05` | 0.80 | 1.03 |
| `A=A+01` | 1.48 | 1.58 |
| `A=B*C` | 1.48 | 1.60 |
| `IF B=05 THEN A=02` (true) | 2.30 | 2.49 |
| `GOSUB` + `RETURN` | 2.04 | 2.41 |
| `K=ASC 84` / `KEY 84` | 1.22 | 1.65 |
| `A=INKEY$` | 4.71 | 5.03 |
| `A=RND 06` (average) | 4.30 | 4.47 |
| `DEG` 5 columns | 6.87 | 7.11 |
| `GRAD` 5 columns | 7.44 | 7.92 |
| `LEFT$`/`RIGHT$` one line | 8.66 | 10.90 |
| `LEFT$ n,m` both lines | 16.25 | - |
| `SQR` (both lines) | 28.74 | 19.43 (one line) |
| `CALL 00:PRINT "ABCDE"` | 16.4 | 20.5 |

A whole game frame comes out 12-23% faster than on the PC-1251. When porting a PC-1251 game,
add a `WAIT` to the frame loop to keep its speed: measured frame times were CAVE FLY 74 ms
(PC-1251: 91 ms), UFO SHOT 46 (52), STAR LINE 105 (118), CAVE DRIFT 57 (66); one `WAIT 01` is
about 4 ms.

## Memory

| Address | Contents |
|---|---|
| 5C00-62EC | pcint2 (start: `CALL &5C00`) |
| 6300-6333 | key table of `INKEY$` |
| 63C0-63FF | machine code called by `MEM` (an `RTN` is there; keep J=1 and return with RTN) |
| 6400-6485 | array `00)`-`85)` |
| 6486-64DF | pcint2's internal RAM 02h-5Bh, saved between runs |
| 64A4-64BD | variables A-Z (while pcint2 is not running) |
| 64E0-64FA | pcint2 work bytes and the GOTO cache |

- The BASIC program must end below 5C00: keep `MEM` at 2304 or more.
- Do not use BASIC arrays (`DIM`, or `A(27)` and up) while pcint2 is loaded; BASIC puts them
  at the top of the program area, where pcint2's data is.
- BASIC and pcint2 can pass values: `900 POKE &64A4,5:CALL &5C00:PRINT PEEK &64A5` starts with
  A=5 and prints B afterwards (`CLEAR` in the program sets them to 0).
- While `MEM` machine code runs, A-Z are in internal RAM 20h-39h and the array is at 6400.

## Typing programs

PC-1261 BASIC drops spaces outside quotes and turns keywords into tokens as you type.

- Keywords must be the PC-1261 ones listed above; `KEY` stays letters (use `ASC`).
- Without `:` between statements, two letters may happen to form a keyword (`ON`, `TO`, `OR`,
  `PI` ...): `IF A=05 O N=01` would read `ON`. Use `:` when in doubt.
- Comments in quotes are not tokenized.

## Differences from the PC-1251 version

| | PC-1251/1255 | PC-1261/1262 |
|---|---|---|
| start | `CALL &C300` | `CALL &5C00` |
| screen | 120 x 7 (00-77) | 240 x 7 on two lines (00-77, 78-EF) |
| PRINT positions | `CALL 00`-`17` | `CALL 00`-`2F` (18-2F = line 2) |
| scrolling | `LEFT$ n`, `RIGHT$ n` | the same for line 1, `LEFT$ n,m` / `RIGHT$ n,m` for both lines |
| `SQR`, `COS` | one line | both lines |
| key groups | `KEY n` | `ASC n` (same groups and bits) |
| machine code call | `COM$` (C5D0) | `MEM` (63C0) |
| character codes | PC-1251 codes (`A`=51, `0`=40, space 11) | ASCII (`A`=41, `0`=30, space 20) |
| `CHR$ 51` | `A` | `Q` (`CHR$ 41` is `A`) |
| array / variables | C600-C685 / C686-C69F | 6400-6485 / 64A4-64BD |
| BEEP | 192000/(74+6p) Hz | higher, see the table |
| GOTO lines | BCD line numbers, read directly | binary line numbers, the 2 hex digits are converted |
| errors without ROM | (sc61box handles them) | message on line 2, then a key |

Programs for the PC-1251 run after replacing `KEY` by `ASC`, the `CALL` address, and any
character codes written as numbers.
