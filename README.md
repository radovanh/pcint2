> **This fork** adds ports to the **PC-1261/1262** and the **PC-1403/1403H**: see [PORTS.md](PORTS.md)
> (English). Everything below is the original README of
> [woriguchi/pcint2](https://github.com/woriguchi/pcint2).

# PC-インタープリタ2

SHARPのポケコンPC-1245・PC-1250・PC-1251・PC-1255で動く、ゲーム向けのBASIC風言語のインタープリタです。RAMを18KBに増設したPC-1245のための[増設RAM版](#増設ram版)もあります。プログラムはBASICと同じように行番号を付けて入力し、マシン語のインタープリタが高速に実行します。PiO 1986年8月号の「PC-インタープリタ」(Fan_PC-1251氏作)を設計し直し、実行を速くするとともに、ゲーム向けの命令を加えました。

[![CAVE FLYの画面](videos/fly.gif)](https://sc61box.github.io/?model=1251&load=https://raw.githubusercontent.com/woriguchi/pcint2/main/pc1251/fly.bas&run)

**[ブラウザで実行](https://sc61box.github.io/?model=1251&load=https://raw.githubusercontent.com/woriguchi/pcint2/main/pc1251/fly.bas&run)** ・ [プログラミングマニュアル](manual.md) ・ [音付きの動画](videos/demo.mp4)

処理系のサイズは、PC-1245版が975バイト、PC-1251/1255版が1,240バイトです。PC-1245版は、オリジナル版の976バイトより小さく、計算は約2倍速くなりました。そのうえで、画面全体のスクロール、背景を壊さない重ね描き、当たり判定、キーの同時押し、サブルーチン、得点の計算、数の表示を加えています。

![スクロール、重ね描き、当たり判定の図、ゲームを書きやすくする命令、サイズと速さの比較](images/highlights.png)

- PC-インタープリタのオリジナル版と比べて、代入や計算はPC-1245・1250で約2倍、PC-1251で約3倍、離れた行への`GOTO`は8〜13倍の速さ
- オリジナル版にはなかった、1ドット単位の横スクロール(`LEFT$`・`RIGHT$`)
- 重ね描きと当たり判定(`GRAD`)
- キーの同時押し(`KEY`)
- サブルーチン(`GOSUB`・`RETURN`)
- 変数の値の表示(`PRINT`)と、6桁の得点の計算(`DMS`)
- 0〜9は1桁で書け、負の数も書ける(`A=5`、`D=-1`)

### オリジナル版との比較

オリジナル版は、PC-1245とPC-1251で同じマシン語を使います。

| 項目 | オリジナル版 | PC-1245版 | PC-1251/1255版 | 増設RAM版(PC-1245) |
|---|---:|---:|---:|---:|
| **処理系のサイズ** | **976バイト** | **975バイト** | **1,240バイト** | **1,249バイト** |
| オリジナル版との差 | | −1バイト | +264バイト | +273バイト |
| プログラムの上限(PC-1245) | 510バイト | 511バイト | | 16,621バイト(RAM 18KB) |
| プログラムの上限(PC-1251) | 2,510バイト | | 2,246バイト | |
| プログラムの上限(PC-1255) | 8,654バイト | | 8,390バイト | |
| `A=B`の時間 | 3.1ms | 1.4ms | 0.9ms | 0.9ms |
| `A=A+01`の時間 | 4.8ms | 2.2ms | 1.6ms | 1.6ms |
| 20行先への`GOTO`の時間 | 23.5ms | 2.8ms | 1.8ms | 1.8ms |
| 1ドットのスクロール | なし | あり | あり | あり |
| 重ね描きと当たり判定 | なし | あり | あり | あり |
| キーの同時押し | なし | あり | あり | あり |
| 6桁の得点の計算 | なし | あり | あり | あり |
| サブルーチン | なし | 3段 | 5段 | 5段 |
| `PRINT`で書けるもの | 文字列 | 文字列、16進2桁 | 文字列、16進2桁、10進3桁、文字コードの文字 | 文字列、16進2桁、10進3桁、文字コードの文字 |
| マシン語の呼び出し(`COM$`) | あり | なし | あり | あり |

PC-1250版のサイズと機能はPC-1245版と同じで、プログラムの上限は463バイトです。

### 数の書き方の変更(2026年12月28日)

数は、これまで必ず16進2桁で書く決まりでした。0〜9を1桁で書けるようにし、負の数も書けるようにしました。

| これまでの書き方 | 新しい書き方 |
|---|---|
| `A=05` | `A=5` |
| `A=A-01` | `A=A-1` |
| `D=FF`(−1) | `D=-1` |

これまでの書き方もそのまま使えます。数は今も16進なので、`A=10`は16です。`A=5:B=3`の`:`は省けません(`5B`と読まれます)。詳しくは、マニュアルの[数と変数](manual.md#数と変数)にあります。

この変更で、PC-1245版とPC-1250版は、プログラムの上限が1バイト減りました(511バイトと463バイト)。

## サンプルプログラム

| ゲーム | 機種 | 操作 | デモ | 動画 | カセット音声 |
|---|---|---|---|---|---|
| [CAVE FLY](pc1251/fly.bas) | PC-1251・1255 | 8と2で上下 | [実行](https://sc61box.github.io/?model=1251&load=https://raw.githubusercontent.com/woriguchi/pcint2/main/pc1251/fly.bas&run) | [mp4](videos/fly.mp4) | [wav](pc1251/wav/fly.wav) |
| [UFO SHOT](pc1251/ufo.bas) | PC-1251・1255 | 8と2で上下、ピリオドで発射 | [実行](https://sc61box.github.io/?model=1251&load=https://raw.githubusercontent.com/woriguchi/pcint2/main/pc1251/ufo.bas&run) | [mp4](videos/ufo.mp4) | [wav](pc1251/wav/ufo.wav) |
| [STAR LINE](pc1251/star.bas) | PC-1251・1255 | 8と2で上下、ピリオドで発射 | [実行](https://sc61box.github.io/?model=1251&load=https://raw.githubusercontent.com/woriguchi/pcint2/main/pc1251/star.bas&run) | | [wav](pc1251/wav/star.wav) |
| [CAVE DRIFT](pc1251/drift.bas) | PC-1251・1255 | 8と2で上下、4と6で左右 | [実行](https://sc61box.github.io/?model=1251&load=https://raw.githubusercontent.com/woriguchi/pcint2/main/pc1251/drift.bas&run) | | [wav](pc1251/wav/drift.wav) |
| [JUMP 45](pc1245/jump45.bas) | PC-1245 | 8・2・5・ピリオドで跳ぶ | [実行](https://sc61box.github.io/?model=1245&load=https://raw.githubusercontent.com/woriguchi/pcint2/main/pc1245/jump45.bas&run) | [mp4](videos/jump45.mp4) | [wav](pc1245/wav/jump45.wav) |
| [SQUASH 45](pc1245/squash45.bas) | PC-1245 | 8と2でラケットを上下 | [実行](https://sc61box.github.io/?model=1245&load=https://raw.githubusercontent.com/woriguchi/pcint2/main/pc1245/squash45.bas&run) | [mp4](videos/squash45.mp4) | [wav](pc1245/wav/squash45.wav) |
| [STAR LINE 45](pc1245/star45.bas) | PC-1245 | 8と2で上下、ピリオドで発射 | [実行](https://sc61box.github.io/?model=1245&load=https://raw.githubusercontent.com/woriguchi/pcint2/main/pc1245/star45.bas&run) | | [wav](pc1245/wav/star45.wav) |
| [CAVE LINE 45](pc1245/cave45.bas) | PC-1245 | 8と2で上下 | [実行](https://sc61box.github.io/?model=1245&load=https://raw.githubusercontent.com/woriguchi/pcint2/main/pc1245/cave45.bas&run) | | [wav](pc1245/wav/cave45.wav) |
| [JUMP 50](pc1250/jump50.bas) | PC-1250 | 8・2・5・ピリオドで跳ぶ | [実行](https://sc61box.github.io/?model=1250&load=https://raw.githubusercontent.com/woriguchi/pcint2/main/pc1250/jump50.bas&run) | | [wav](pc1250/wav/jump50.wav) |
| [SQUASH 50](pc1250/squash50.bas) | PC-1250 | 8と2でラケットを上下 | [実行](https://sc61box.github.io/?model=1250&load=https://raw.githubusercontent.com/woriguchi/pcint2/main/pc1250/squash50.bas&run) | | [wav](pc1250/wav/squash50.wav) |
| [CAVE FLY](pc1245x/fly.bas) | PC-1245(増設RAM版) | 8と2で上下 | [実行](https://sc61box.github.io/?model=1245x&load=https://raw.githubusercontent.com/woriguchi/pcint2/main/pc1245x/fly.bas&run) | | [wav](pc1245x/wav/fly.wav) |
| [UFO SHOT](pc1245x/ufo.bas) | PC-1245(増設RAM版) | 8と2で上下、ピリオドで発射 | [実行](https://sc61box.github.io/?model=1245x&load=https://raw.githubusercontent.com/woriguchi/pcint2/main/pc1245x/ufo.bas&run) | | [wav](pc1245x/wav/ufo.wav) |

「実行」のリンクは、ブラウザ版の[sc61box](https://sc61box.github.io/)でゲームをすぐに始めます。sc61boxに残っている前回のプログラムは書き換わります。

### 矢印キーでの操作

sc61boxでサンプルプログラムを読み込むと、パソコンの矢印キーが8・2・4・6のキーになります。テンキーのないパソコンでも、そのまま矢印キーで操作できます。数字キーも使えます。

| ポケコンのキー | 8 | 2 | 4 | 6 |
|---|---|---|---|---|
| パソコンのキー | ↑ | ↓ | ← | → |

プログラムの行を直すときなど、矢印キーを元の↑↓◀▶に戻したいときは、Macでは`Command`+`K`、Windowsでは`Ctrl`+`K`を押します。もう一度押すと8・2・4・6になります。

自分で作ったゲームも、`.bas`ファイルに`# arrows: 8246`の行を書いておくと、読み込んだときに矢印キーが8・2・4・6になります。sc61boxのデスクトップ版では、0.7.14から使えます。

UFO SHOT

![UFO SHOTの画面](videos/ufo.gif)

JUMP 45

![JUMP 45の画面](videos/jump45.gif)

SQUASH 45

![SQUASH 45の画面](videos/squash45.gif)

## pcint2のファイル

| | PC-1245版 | PC-1250版 | PC-1251/1255版 | 増設RAM版(PC-1245) |
|---|---|---|---|---|
| 番地 | C201〜C5CF | C201〜C5CF | C0F8〜C5CF | C0EF〜C5CF |
| サイズ | 975バイト | 975バイト | 1,240バイト | 1,249バイト |
| プログラムの上限 | 511バイト | 463バイト | 2,246バイト・8,390バイト | 16,621バイト(RAM 18KB) |
| ソース | [pcint2.asm](pc1245/pcint2.asm) | [pcint2.asm](pc1250/pcint2.asm) | [pcint2.asm](pc1251/pcint2.asm) | [pcint2.asm](pc1245x/pcint2.asm) |
| 番地・コード・命令を並べたダンプ | [pcint2.hex](pc1245/pcint2.hex) | [pcint2.hex](pc1250/pcint2.hex) | [pcint2.hex](pc1251/pcint2.hex) | [pcint2.hex](pc1245x/pcint2.hex) |
| 番地とコードだけのダンプ(PGP Memory Dump) | [pcint2.dmp](pc1245/pcint2.dmp) | [pcint2.dmp](pc1250/pcint2.dmp) | [pcint2.dmp](pc1251/pcint2.dmp) | [pcint2.dmp](pc1245x/pcint2.dmp) |
| バイナリ | [pcint2.bin](pc1245/pcint2.bin) | [pcint2.bin](pc1250/pcint2.bin) | [pcint2.bin](pc1251/pcint2.bin) | [pcint2.bin](pc1245x/pcint2.bin) |
| カセット音声 | [pcint2.wav](pc1245/wav/pcint2.wav) | [pcint2.wav](pc1250/wav/pcint2.wav) | [pcint2.wav](pc1251/wav/pcint2.wav) | [pcint2.wav](pc1245x/wav/pcint2.wav) |

PC-1250版は、PC-1245版の画面を120列、24桁に広げたものです。使える命令はPC-1245版と同じです。

.hexはIntel HEXではありません。.binには番地の情報がないので、読み込むときに表の先頭の番地を指定します。

![機能、サイズ、プログラムを書ける量を、オリジナル版と各版で比べた図](images/tradeoff.png)

### 増設RAM版

増設RAM版は、RAMを16KB増設して18KBにしたPC-1245のための版です。`MEM`を実行して17870と表示されれば使えます。

- PC-1251/1255版と同じ命令が使えます。`PRINT`の10進3桁の表示、`CHR$`、`;`、5段の`GOSUB`、`COM$`は、PC-1245版にはない機能です。
- 式や命令の速さもPC-1251/1255版と同じです。
- 画面は80列に合わせてあり、`LEFT$`で描いた列は右端にすぐ出ます。1ドットのスクロールは約8msです。

**増設していないPC-1245では使わないでください。** プログラムとpcint2の番地が重なり、暴走します。

sc61boxで動かすときは、機種に「PC-1245(RAM 18KB)」を選びます(デスクトップ版は0.7.15以降で、`--model 1245x`を付けて起動します)。上の表の「実行」のリンクでは、この機種が自動で選ばれます。

## 使い方

### sc61box

[sc61box](https://github.com/woriguchi/sc61box)の0.7.12以降でサンプルプログラムの.basを開くと、同じフォルダのpcint2.hexも読み込まれます。ブラウザ版では、.basとpcint2.hexを一緒に選びます。RUNモードで`DEF`、`A`の順に押すと始まります。

### カセット音声

RUNモードで、pcint2、ゲームの順に読み込みます。

1. `CLOAD M`を実行し、機種に合ったpcint2.wavを再生します。ファイル名はどの版も同じなので、フォルダを確かめてください(PC-1245は`pc1245`、PC-1251・1255は`pc1251`、PC-1250は`pc1250`、増設RAM版は`pc1245x`)。
2. `CLOAD`を実行し、ゲームのwavを再生します。
3. `DEF`、`A`の順に押します。

### 自作のゲーム

pcint2を読み込み、PROモードでゲームのプログラムを行番号付きで入力します。RUNモードで`CALL &C300`を実行すると始まります。書き方は[プログラミングマニュアル](manual.md)にあります。

### ソースのアセンブル

sc61boxのリポジトリにあるアセンブラを使います。sc61boxのフォルダで実行します。

```sh
uv run python tools/asm61860.py <このリポジトリ>/pc1251/pcint2.asm pcint2.hex
```

## ライセンス

[MIT License](LICENSE)

## English

*Full English translation of the Japanese text above.*

### PC-Interpreter 2

PC-Interpreter 2 is an interpreter for a BASIC-like game language that runs on the SHARP pocket computers PC-1245, PC-1250, PC-1251 and PC-1255. There is also an [expanded-RAM version](#expanded-ram-version) for a PC-1245 whose RAM has been expanded to 18 KB. Programs are entered with line numbers, just as in BASIC, and a machine-code interpreter runs them quickly. It is a redesign of "PC-インタープリタ" (PC-Interpreter) by Fan_PC-1251, published in PiO magazine, August 1986, made faster and extended with commands for games.

[![Screen of CAVE FLY](videos/fly.gif)](https://sc61box.github.io/?model=1251&load=https://raw.githubusercontent.com/woriguchi/pcint2/main/pc1251/fly.bas&run)

**[Run in the browser](https://sc61box.github.io/?model=1251&load=https://raw.githubusercontent.com/woriguchi/pcint2/main/pc1251/fly.bas&run)** · [Programming manual](manual.md) (Japanese) · [Video with sound](videos/demo.mp4)

The interpreter is 975 bytes in the PC-1245 version and 1,240 bytes in the PC-1251/1255 version. The PC-1245 version is smaller than the 976 bytes of the original and calculates about twice as fast. On top of that it adds whole-screen scrolling, overlay drawing that does not destroy the background, hit detection, simultaneous key reading, subroutines, score calculation and number display.

![Diagram of scrolling, overlay drawing and hit detection, the commands that make games easier to write, and a comparison of size and speed (text in Japanese)](images/highlights.png)

- Compared with the original PC-Interpreter, assignments and arithmetic are about 2 times as fast on the PC-1245 and PC-1250 and about 3 times as fast on the PC-1251, and a `GOTO` to a distant line is 8 to 13 times as fast
- Horizontal scrolling in 1-dot steps (`LEFT$`, `RIGHT$`), which the original did not have
- Overlay drawing and hit detection (`GRAD`)
- Simultaneous key reading (`KEY`)
- Subroutines (`GOSUB`, `RETURN`)
- Display of variable values (`PRINT`) and calculation of 6-digit scores (`DMS`)
- 0 to 9 can be written with one digit, and negative numbers can be written (`A=5`, `D=-1`)

#### Comparison with the original

The original uses the same machine code on the PC-1245 and the PC-1251.

| Item | Original | PC-1245 version | PC-1251/1255 version | Expanded-RAM version (PC-1245) |
|---|---:|---:|---:|---:|
| **Interpreter size** | **976 bytes** | **975 bytes** | **1,240 bytes** | **1,249 bytes** |
| Difference from the original | | −1 byte | +264 bytes | +273 bytes |
| Program size limit (PC-1245) | 510 bytes | 511 bytes | | 16,621 bytes (18 KB RAM) |
| Program size limit (PC-1251) | 2,510 bytes | | 2,246 bytes | |
| Program size limit (PC-1255) | 8,654 bytes | | 8,390 bytes | |
| Time for `A=B` | 3.1 ms | 1.4 ms | 0.9 ms | 0.9 ms |
| Time for `A=A+01` | 4.8 ms | 2.2 ms | 1.6 ms | 1.6 ms |
| Time for a `GOTO` to a line 20 lines ahead | 23.5 ms | 2.8 ms | 1.8 ms | 1.8 ms |
| 1-dot scrolling | No | Yes | Yes | Yes |
| Overlay drawing and hit detection | No | Yes | Yes | Yes |
| Simultaneous key reading | No | Yes | Yes | Yes |
| 6-digit score calculation | No | Yes | Yes | Yes |
| Subroutines | No | 3 levels | 5 levels | 5 levels |
| What `PRINT` can write | Strings | Strings, 2 hex digits | Strings, 2 hex digits, 3 decimal digits, characters by code | Strings, 2 hex digits, 3 decimal digits, characters by code |
| Machine-code calls (`COM$`) | Yes | No | Yes | Yes |

The PC-1250 version has the same size and features as the PC-1245 version; its program size limit is 463 bytes.

#### Change in how numbers are written (December 28, 2026)

Until now, numbers always had to be written with two hex digits. Now 0 to 9 can be written with one digit, and negative numbers can be written too.

| Old notation | New notation |
|---|---|
| `A=05` | `A=5` |
| `A=A-01` | `A=A-1` |
| `D=FF` (−1) | `D=-1` |

The old notation still works as before. Numbers are still hexadecimal, so `A=10` is 16. The `:` in `A=5:B=3` cannot be left out (it would be read as `5B`). For details, see [Numbers and variables](manual.md#数と変数) in the manual (Japanese).

With this change, the program size limit of the PC-1245 and PC-1250 versions went down by 1 byte (to 511 and 463 bytes).

### Sample programs

| Game | Model | Controls | Demo | Video | Cassette audio |
|---|---|---|---|---|---|
| [CAVE FLY](pc1251/fly.bas) | PC-1251, 1255 | 8 and 2: up and down | [Run](https://sc61box.github.io/?model=1251&load=https://raw.githubusercontent.com/woriguchi/pcint2/main/pc1251/fly.bas&run) | [mp4](videos/fly.mp4) | [wav](pc1251/wav/fly.wav) |
| [UFO SHOT](pc1251/ufo.bas) | PC-1251, 1255 | 8 and 2: up and down, period: fire | [Run](https://sc61box.github.io/?model=1251&load=https://raw.githubusercontent.com/woriguchi/pcint2/main/pc1251/ufo.bas&run) | [mp4](videos/ufo.mp4) | [wav](pc1251/wav/ufo.wav) |
| [STAR LINE](pc1251/star.bas) | PC-1251, 1255 | 8 and 2: up and down, period: fire | [Run](https://sc61box.github.io/?model=1251&load=https://raw.githubusercontent.com/woriguchi/pcint2/main/pc1251/star.bas&run) | | [wav](pc1251/wav/star.wav) |
| [CAVE DRIFT](pc1251/drift.bas) | PC-1251, 1255 | 8 and 2: up and down, 4 and 6: left and right | [Run](https://sc61box.github.io/?model=1251&load=https://raw.githubusercontent.com/woriguchi/pcint2/main/pc1251/drift.bas&run) | | [wav](pc1251/wav/drift.wav) |
| [JUMP 45](pc1245/jump45.bas) | PC-1245 | 8, 2, 5 and period: jump | [Run](https://sc61box.github.io/?model=1245&load=https://raw.githubusercontent.com/woriguchi/pcint2/main/pc1245/jump45.bas&run) | [mp4](videos/jump45.mp4) | [wav](pc1245/wav/jump45.wav) |
| [SQUASH 45](pc1245/squash45.bas) | PC-1245 | 8 and 2: move the racket up and down | [Run](https://sc61box.github.io/?model=1245&load=https://raw.githubusercontent.com/woriguchi/pcint2/main/pc1245/squash45.bas&run) | [mp4](videos/squash45.mp4) | [wav](pc1245/wav/squash45.wav) |
| [STAR LINE 45](pc1245/star45.bas) | PC-1245 | 8 and 2: up and down, period: fire | [Run](https://sc61box.github.io/?model=1245&load=https://raw.githubusercontent.com/woriguchi/pcint2/main/pc1245/star45.bas&run) | | [wav](pc1245/wav/star45.wav) |
| [CAVE LINE 45](pc1245/cave45.bas) | PC-1245 | 8 and 2: up and down | [Run](https://sc61box.github.io/?model=1245&load=https://raw.githubusercontent.com/woriguchi/pcint2/main/pc1245/cave45.bas&run) | | [wav](pc1245/wav/cave45.wav) |
| [JUMP 50](pc1250/jump50.bas) | PC-1250 | 8, 2, 5 and period: jump | [Run](https://sc61box.github.io/?model=1250&load=https://raw.githubusercontent.com/woriguchi/pcint2/main/pc1250/jump50.bas&run) | | [wav](pc1250/wav/jump50.wav) |
| [SQUASH 50](pc1250/squash50.bas) | PC-1250 | 8 and 2: move the racket up and down | [Run](https://sc61box.github.io/?model=1250&load=https://raw.githubusercontent.com/woriguchi/pcint2/main/pc1250/squash50.bas&run) | | [wav](pc1250/wav/squash50.wav) |
| [CAVE FLY](pc1245x/fly.bas) | PC-1245 (expanded-RAM version) | 8 and 2: up and down | [Run](https://sc61box.github.io/?model=1245x&load=https://raw.githubusercontent.com/woriguchi/pcint2/main/pc1245x/fly.bas&run) | | [wav](pc1245x/wav/fly.wav) |
| [UFO SHOT](pc1245x/ufo.bas) | PC-1245 (expanded-RAM version) | 8 and 2: up and down, period: fire | [Run](https://sc61box.github.io/?model=1245x&load=https://raw.githubusercontent.com/woriguchi/pcint2/main/pc1245x/ufo.bas&run) | | [wav](pc1245x/wav/ufo.wav) |

The "Run" links start the game right away in [sc61box](https://sc61box.github.io/), the browser version. Any program previously left in sc61box is overwritten.

#### Operating with the arrow keys

When you load a sample program in sc61box, the arrow keys of your computer act as the 8, 2, 4 and 6 keys. You can play with the arrow keys even on a computer without a numeric keypad. The number keys also work.

| Pocket computer key | 8 | 2 | 4 | 6 |
|---|---|---|---|---|
| Computer key | ↑ | ↓ | ← | → |

If you want the arrow keys back as the original ↑ ↓ ◀ ▶ (for example, to edit program lines), press `Command`+`K` on a Mac or `Ctrl`+`K` on Windows. Press it again to return to 8, 2, 4 and 6.

For a game of your own, put the line `# arrows: 8246` in the `.bas` file, and the arrow keys become 8, 2, 4 and 6 when it is loaded. In the desktop version of sc61box this works from 0.7.14.

UFO SHOT

![Screen of UFO SHOT](videos/ufo.gif)

JUMP 45

![Screen of JUMP 45](videos/jump45.gif)

SQUASH 45

![Screen of SQUASH 45](videos/squash45.gif)

### Files of pcint2

| | PC-1245 version | PC-1250 version | PC-1251/1255 version | Expanded-RAM version (PC-1245) |
|---|---|---|---|---|
| Address range | C201–C5CF | C201–C5CF | C0F8–C5CF | C0EF–C5CF |
| Size | 975 bytes | 975 bytes | 1,240 bytes | 1,249 bytes |
| Program size limit | 511 bytes | 463 bytes | 2,246 bytes / 8,390 bytes | 16,621 bytes (18 KB RAM) |
| Source | [pcint2.asm](pc1245/pcint2.asm) | [pcint2.asm](pc1250/pcint2.asm) | [pcint2.asm](pc1251/pcint2.asm) | [pcint2.asm](pc1245x/pcint2.asm) |
| Dump listing addresses, code and instructions | [pcint2.hex](pc1245/pcint2.hex) | [pcint2.hex](pc1250/pcint2.hex) | [pcint2.hex](pc1251/pcint2.hex) | [pcint2.hex](pc1245x/pcint2.hex) |
| Dump of addresses and code only (PGP Memory Dump) | [pcint2.dmp](pc1245/pcint2.dmp) | [pcint2.dmp](pc1250/pcint2.dmp) | [pcint2.dmp](pc1251/pcint2.dmp) | [pcint2.dmp](pc1245x/pcint2.dmp) |
| Binary | [pcint2.bin](pc1245/pcint2.bin) | [pcint2.bin](pc1250/pcint2.bin) | [pcint2.bin](pc1251/pcint2.bin) | [pcint2.bin](pc1245x/pcint2.bin) |
| Cassette audio | [pcint2.wav](pc1245/wav/pcint2.wav) | [pcint2.wav](pc1250/wav/pcint2.wav) | [pcint2.wav](pc1251/wav/pcint2.wav) | [pcint2.wav](pc1245x/wav/pcint2.wav) |

The PC-1250 version is the PC-1245 version with the screen widened to 120 columns and 24 characters. The commands available are the same as in the PC-1245 version.

The .hex file is not Intel HEX. The .bin file carries no address information, so give the start address from the top of the table when you load it.

![Diagram comparing features, size and the amount of program that can be written, for the original and each version (text in Japanese)](images/tradeoff.png)

#### Expanded-RAM version

The expanded-RAM version is for a PC-1245 whose RAM has been expanded by 16 KB to 18 KB. If `MEM` displays 17870, you can use it.

- It has the same commands as the PC-1251/1255 version. The 3-digit decimal display of `PRINT`, `CHR$`, `;`, 5 levels of `GOSUB` and `COM$` are features the PC-1245 version does not have.
- Expressions and commands run at the same speed as in the PC-1251/1255 version.
- The screen is set up for 80 columns, so a column drawn with `LEFT$` appears at the right edge immediately. A 1-dot scroll takes about 8 ms.

**Do not use it on a PC-1245 without the expansion.** The program and pcint2 would overlap in memory, and the machine would run out of control.

To run it in sc61box, select "PC-1245 (RAM 18KB)" as the model (in the desktop version, from 0.7.15, start it with `--model 1245x`). The "Run" links in the table above select this model automatically.

### How to use

#### sc61box

From [sc61box](https://github.com/woriguchi/sc61box) 0.7.12 on, opening a sample program's .bas also loads the pcint2.hex in the same folder. In the browser version, select the .bas and pcint2.hex together. In RUN mode, press `DEF`, then `A` to start.

#### Cassette audio

In RUN mode, load pcint2 first, then the game.

1. Run `CLOAD M` and play the pcint2.wav for your model. The file name is the same in every version, so check the folder (`pc1245` for the PC-1245, `pc1251` for the PC-1251 and 1255, `pc1250` for the PC-1250, `pc1245x` for the expanded-RAM version).
2. Run `CLOAD` and play the game's wav.
3. Press `DEF`, then `A`.

#### Your own games

Load pcint2, and in PRO mode enter the game program with line numbers. In RUN mode, run `CALL &C300` to start. How to write programs is described in the [programming manual](manual.md) (Japanese).

#### Assembling the source

Use the assembler in the sc61box repository. Run this in the sc61box folder:

```sh
uv run python tools/asm61860.py <this repository>/pc1251/pcint2.asm pcint2.hex
```

### License

[MIT License](LICENSE)
