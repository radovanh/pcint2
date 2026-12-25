# PC-Interpreter 2 for more SHARP pocket computers (this fork)

This fork of **PC-Interpreter 2** ([woriguchi/pcint2](https://github.com/woriguchi/pcint2), MIT, by
origuchi) adds ports to SHARP pocket computers beyond the original PC-1245, PC-1250, PC-1251 and
PC-1255. The original versions, their manual ([manual.md](manual.md), Japanese) and the
[README](README.md) are unchanged. pcint2 is a
fast machine-code interpreter for a small BASIC-like game language: two-digit hex numbers,
variables A-Z, an array, overlay drawing with hit detection, scrolling and reading several keys
at once. Each port keeps the language; the differences are the screen, the key groups and the
addresses.

| Port | Machines | Screen | Start | Manual | Tested in |
|---|---|---|---|---|---|
| [pc1262/](pc1262/) | PC-1261, PC-1262 | 240 x 7 on two lines | `CALL &5C00` | [MANUAL-1262.md](MANUAL-1262.md) | sc61box (real ROM and ROM-less) |
| [pc1403/](pc1403/) | PC-1403, PC-1403H | 120 x 7, one line (as the PC-1251) | `CALL &F100` | [MANUAL-1403.md](MANUAL-1403.md) | [Calc-U-1600 online](https://calc-u.org/1600/play/?model=PC-1403H) and PokeComWin's PC-1403 core (real ROM) |

None of the ports has been tested on real hardware yet.

## PC-1261 / PC-1262

- Both LCD lines: columns 00-77 are line 1, 78-EF line 2; `PRINT` positions 00-2F
- `LEFT$ n` / `RIGHT$ n` scroll line 1 (line 2 can hold a fixed score), `LEFT$ n,m` /
  `RIGHT$ n,m` both lines
- Runs in the ROM-less [sc61box](https://sc61box.github.io/?model=1262) too

| File | |
|---|---|
| [pc1262/pcint2.asm](pc1262/pcint2.asm), [.hex](pc1262/pcint2.hex), [.bin](pc1262/pcint2.bin) | source, listing (sc61box format, not Intel HEX), binary 5C00-63C0 |
| [fly](pc1262/fly.bas), [ufo](pc1262/ufo.bas), [star](pc1262/star.bas), [drift](pc1262/drift.bas) | the PC-1251 samples (`KEY` -> `ASC`, one `WAIT` per frame so they run at the PC-1251's speed) |
| [twin.bas](pc1262/twin.bas) | TWIN CAVE - new 2-player game on both lines (Q/A and 8/2) |
| [deep.bas](pc1262/deep.bas) | DEEP CAVE - new: a 14-dot tall cave over both lines (8/2) |

In sc61box choose the PC-1262, open a sample `.bas` together with `pcint2.hex` and press `DEF`
`A`. Your own program: load `pcint2.hex`/`.bin` (at &5C00), type it in PRO mode, end it with
`900 "A" CALL &5C00`. Keep `MEM` at 2304 or more and use no `DIM` arrays.

## PC-1403 / PC-1403H

- The PC-1251 version's one-line screen, 120 x 7 dots, on the PC-1403's LCD (six runs of LCD RAM,
  mapped by a table); the font comes from the PC-1403's ROM
- `ASC n` reads the PC-1403's key groups (8 and 2 are in different groups, see the manual)
- The games run at about the PC-1251's speed without extra `WAIT`s

| File | |
|---|---|
| [pc1403/pcint2.asm](pc1403/pcint2.asm), [.hex](pc1403/pcint2.hex), [.bin](pc1403/pcint2.bin) | source, listing, binary F100-F9E0 |
| [fly](pc1403/fly.bas), [ufo](pc1403/ufo.bas), [star](pc1403/star.bas), [drift](pc1403/drift.bas) | the PC-1251 samples with the PC-1403 key groups |

Quickest try: [Calc-U-1600 online](https://calc-u.org/1600/play/?model=PC-1403H), **File ▸ Load
Program…** `pcint2.bin` at `&F100`, then a game `.bas`, press BASIC and type `RUN 900` (step by
step in the manual); offline, the Windows program Calc-U-1403 from <https://calc-u.org> is the
same emulator. On a real machine load `pcint2.bin` at &F100, type the program in PRO mode,
end it with `900 CALL &F100` and run `RUN 900`. The BASIC program must end below F100 (about
4.3 KB on the PC-1403); no `DIM` arrays. Typed lines are limited to 80 characters.

![CAVE FLY on the PC-1403H in Calc-U-1600 online](images/pc1403-fly.png)

## Errors and BRK

With the ROM the code was traced in, pcint2 hands errors to BASIC (`ERROR n IN line` with the
ERROR mark, `BREAK IN line`, `CONT` goes on after the `CALL`). It takes these exits only when the
`CALL` came from that ROM's address; otherwise (sc61box without ROM, another ROM revision) it
writes the message on the LCD itself and waits for a key.

## Building and testing

```sh
SC61BOX=path/to/sc61box PY="uv run python" sh pc1262/asm.sh     # or pc1403/asm.sh
```

The source uses sc61box's assembler (`tools/asm61860.py`); `asm.sh` also writes the `.bin`.

| Tests | Emulator | Command |
|---|---|---|
| [tests/pc1262/](tests/pc1262/) | sc61box (Python) | `SC61BOX=... SC61BOX_ROM=folder/with/cpu-1260.rom+bas-1260.rom python tests/pc1262/run_tests.py` |
| [tests/pc1403/](tests/pc1403/) | PokeComWin's PC-1403 core, driven by `Pc1403Shell.java` | `POKECOM_JAR=.../PokeComWin.jar POKECOM_ROMS=.../rom python tests/pc1403/run_tests.py` |
| [tests/pc1403/online/](tests/pc1403/online/) | Calc-U-1600 online in a headless Edge/Chrome (DevTools protocol) | `node tests/pc1403/online/run_game.mjs pc1403/fly.bas ...` (see its header) |

ROMs are not included (Sharp's copyright). The tests cover the manuals' examples, drawing and
reading every column, scrolling, all error messages, BRK and CONT, `ASC`/`INKEY$`, `RND` and a
random-key run of every sample.

## License

[MIT](LICENSE), as the original pcint2. pcint2 and the sample games (c) 2026 origuchi; the ports
(c) 2026 Radovan Hrebicek.

The ports were made from upstream's PC-1251 version of 2026-12-25. Its PC-1251 code has not
changed since 6063c61; later upstream commits only added the expanded-RAM PC-1245 build to it.
