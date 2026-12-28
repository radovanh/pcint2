# title: PC-Interpreter 2 for PC-1261/1262 (pcint2-1262)
# model: 1261,1262
# Port of pcint2 (https://github.com/woriguchi/pcint2, MIT, (c) 2026 origuchi) to the PC-1261/1262.
; Assemble with sc61box's assembler:  python tools/asm61860.py pcint2.asm pcint2.hex
; Code 5C00-62EC, key table 6300, start with CALL &5C00. MEM code at 63C0. Data page 6400-64FA (see DATA).
; Numbers in operands are DECIMAL unless written with &.
;
; What differs from the PC-1251 version (see ../MANUAL-1262.md for the full list):
; - PC-1261 BASIC stores ASCII text, 1-byte tokens and lines as "hi lo length body.. 0D".
;   Line numbers are binary, so GOTO/GOSUB turn the 2-digit hex value into BCD -> binary
;   (GOTO 20 jumps to line 20).
; - No ROM routines are copied. Two ROM entries are called, both emulated by the ROM-less
;   sc61box: KEYNUM 03C1 (INKEY$, STOP) and GLYPH 135F (PRINT font). The error/BREAK exits
;   jump into the ROM only when the CALL came from the real ROM (return address C1A9).
; - On entry the whole internal RAM 02h-5Bh is swapped with BUF and the stack restarts at 5Ch.
;   The exit swaps it back, so the ROM sees exactly the state it had at CALL. pcint2's own
;   internal RAM (variables A-Z included) is kept in BUF between runs.
; - Errors and BRK: with the real ROM, pcint2 returns through the ROM's own error / BREAK path
;   ("ERROR n IN line", "BREAK IN line", CONT goes on after the CALL). Without the ROM
;   (sc61box ROM-less BASIC) pcint2 prints the message on line 2 itself and waits for a key.

; ---- internal RAM while pcint2 runs ----
PCOL  EQU 0            ; I: next column to draw
IDX   EQU &0B          ; N: next index of a chained array assignment
ACC   EQU &0C          ; value of the expression
TMP   EQU &0D          ; work
GRF   EQU &0E          ; 1 while GRAD draws (XOR + hit bits into W)
REL   EQU &0F          ; IF: accepted outcomes (1 <, 2 =, 4 >)
IFD   EQU &10          ; PRINT: character printed for a leading zero
DIGC  EQU &11          ; message: digit being counted
NUM   EQU &14          ; message: 16-bit line number (14 lo, 15 hi)
DIV   EQU &16          ; message: divisor (16 lo, 17 hi)
FTOP  EQU &18          ; FOR: X of the loop start (18,19)
XSV   EQU &1C          ; GOTO: X saved for error 4 (1C,1D)
XPC   EQU &1E          ; PUTCH: X saved around the ROM font lookup (1E,1F)
VARS  EQU &20          ; variables A-Z (20-39)
VW    EQU VARS+22      ; W: GRAD hit bits
VZ    EQU VARS+25      ; Z: lowest 2 digits of the DMS score
CUR   EQU &3A          ; PRINT cursor column (00-EF)
FCNT  EQU &3B          ; FOR: loops left
GSP   EQU &3C          ; GOSUB depth x2
GSTK  EQU &3D          ; GOSUB return X, 2 bytes x 5 (3D-46)
SLOTS EQU 11           ; GOTO cache slots

; ---- external RAM ----
DATA  EQU &6400        ; page-aligned
ARR   EQU DATA         ; array 00)-85)
BUF   EQU DATA+&86     ; internal RAM 02h-5Bh (A-Z at DATA+A4h..BDh while pcint2 is not running)
SAVR  EQU DATA+&E0     ; R at CALL
ROMF  EQU DATA+&E1     ; 1 = called from the real ROM's CALL statement
ERRN  EQU DATA+&E2     ; error number (0 = BREAK)
ERRP  EQU DATA+&E3     ; X at the error (E3 lo, E4 hi)
CACHE EQU DATA+&E5     ; GOTO cache: 11 x 2 bytes (line address), E5-FA
USR   EQU &63C0        ; MEM calls the machine code here (63C0-63FF, RTN to return)

; ---- ROM and BASIC work area (PC-1260/1261/1262, BASIC ROM 54h, the only known dump) ----
ROMRET EQU &C1A9       ; return address pushed by the ROM's CALL statement
ROMBRK EQU &B372       ; the ROM's "BREAK IN" path of the statement loop
KEYNUM EQU &03C1       ; A = key number (C=1) or FFh (C=0); BRK gives 34h
GLYPH  EQU &135F       ; X = end+1 of the 5-byte glyph of A (bytes right column first). J=1
PSTART EQU &6619       ; address of the FF in front of the current program
CALLPT EQU &6635       ; X of the CALL statement (the ROM restores X from here)
CURPT  EQU &6700       ; BASIC's current-statement pointer (BREAK IN line comes from here)
ERRNO  EQU &34         ; internal RAM: BASIC error number

      ORG  &5C00

; ==== entry ====
START: LDR
      LIDP SAVR
      STD
      LIDP BUF
      LP   2
      LII  &59
      EXWD
      LIA  &5C
      STR
      LIJ  1
      LIB  0
      LIDP BUF+&54
      LDD
      CPIA lo(ROMRET)
      JRNZ ST1
      LIDP BUF+&55
      LDD
      CPIA hi(ROMRET)
      JRNZ ST1
      LIB  1
ST1:  EXAB
      LIDP ROMF
      STD
      CLRA
      LP   CUR
      LII  2
      FILM
      LP   GRF
      EXAM
      CLRA
      LIDP CACHE
      LII  SLOTS*2-1
      FILD
      LIDP PSTART
      LP   4
      MVBD

; ==== main loop ====
; End of a line: FF ends the program; skip line number low byte and length
NEOL: IXL
      INCA
      JPZ  EXIT
      IX
      IX

; Commands return here (PTC). BRK is checked here.
XQ1:  TEST 8
      JPNZ BRK
NEXT: IXL

; Statement start: token, letter (assignment) or other
NEXTD: CPIA &5B
      JRNC TOK
      CPIA &41
      JRC  LOWN

; Assignment. Left side is a variable or variable) for the array
LETV: SBIA &41-VARS
      PUSH
      IXL
      CPIA &3D
      JRNZ NOEQ
      IXL
LET1: CALL EVALD
      EXAB
      POP
      STP
      EXAB
      EXAM
      LDD
      CPIA &3A
      JRZ  NEXT
      JR   NEXTD

; No "=": ")" makes it an array, anything else starts the right side
NOEQ: CPIA &29
      JRNZ LET1
      POP
      STP
      LDM
      LP   IDX
      EXAM
      IXL
      CALL ASG
; Write the value to array element N, then N+1 while "," follows
LI2:  LIDP LI3+2
      LP   IDX
      MVDM
      INCN
LI3:  LIDP ARR
      STD
      DX
      IXL
      CPIA &2C
      JRNZ NEXTD
      CALL EVAL
      JR   LI2

; ":" next statement, 0D next line, the rest goes to the command table ('"' = comment)
LOWN: CPIA &3A
      JRZ  NEXT
      CPIA &0D
      JRZ  NEOL

; Commands. The most frequent ones are compared directly, the rest go through DTC
TOK:  PTC  12,XQ1
      CPIA &D4
      JRZ  HIF
      CPIA &C6
      JRZ  GOT
      CPIA &D9
      JRZ  HNEX
      CPIA &E0
      JRZ  GSB
      CPIA &E3
      JRZ  HRET
      DTC
      DB   &22,hi(SKN),lo(SKN)
      DB   &A3,hi(SKN),lo(SKN)
      DB   &DE,hi(HPRI),lo(HPRI)
      DB   &96,hi(HCOS),lo(HCOS)
      DB   &94,hi(HSQR),lo(HSQR)
      DB   &D6,hi(HLET),lo(HLET)
      DB   &AF,hi(HCOM),lo(HCOM)
      DB   &C9,hi(HCLE),lo(HCLE)
      DB   &DA,hi(HSTO),lo(HSTO)
      DB   &D8,hi(HEND),lo(HEND)
      DB   &9B,hi(HDEG),lo(HDEG)
      DB   &C3,hi(HGRA),lo(HGRA)
      DB   hi(WITH),lo(WITH)

; Commands that start with an expression: evaluate it into ACC, then choose
WITH: PUSH
      CALL EVAL
      POP
      DX
      PTC  7,HLET
      DTC
      DB   &D5,hi(HFOR),lo(HFOR)
      DB   &CC,hi(HCAL),lo(HCAL)
      DB   &C4,hi(HBEE),lo(HBEE)
      DB   &9C,hi(HDMS),lo(HDMS)
      DB   &C5,hi(HWAI),lo(HWAI)
      DB   &AB,hi(HLEF),lo(HLEF)
      DB   &AC,hi(HRIG),lo(HRIG)
      DB   hi(ERR1),lo(ERR1)

; FOR n: one level. Remember X and the count
HFOR: LDM
      LP   FCNT
      EXAM
      LP   FTOP
      LIQ  4
      MVB
      RTN

; NEXT: count 0 ends the loop, otherwise jump back
HNEX: LP   FCNT
      LDM
      DECA
      JRC  HLET
      EXAM
      LIQ  FTOP
      LP   4
      MVB
; LET is skipped; also the return of the WITH table
HLET: RTN

; IF a rel b [THEN] ... The relation becomes a mask of the accepted outcomes
HIF:  CALL EVAL
      PUSH
      LDD
      LIB  2
      CPIA &3D
      JRZ  IF2
      LIB  1
      CPIA &3C
      JRZ  IF1
      LIB  4
      CPIA &3E
      JRNZ IFER
IF1:  IXL
      CPIA &3D
      JRNZ IF3
      INCB
      INCB
      JR   IF2
IF3:  CPIA &3E
      JRNZ IF4
      LIB  5
      JR   IF2
IF4:  DX
IF2:  EXAB
      LP   REL
      EXAM
      CALL EVAL
      POP
      CPMA
      LIA  4
      JRC  IF5
      LIA  2
      JRZ  IF5
      LIA  1
IF5:  LP   REL
      ANMA
      JRZ  SKN
      LDD
      CPIA &D2
      JRNZ DXR
      RTN
IFER: JP   ERR1
DXR:  DX
      RTN

; Skip to the next NOT or to the end of the line. 0D and A3h are the only ones with
; (c AND 50h)=0 that matter here
SKN:  IXL
      TSIA &50
      JRNZ SKN
      CPIA &0D
      JRZ  DXR
      CPIA &A3
      JRNZ SKN
      RTN

; GOSUB: push X (end of the expression), then the same as GOTO
GSB:  CALL EVAL
      DX
      LP   GSP
      LDM
      CPIA 10
      JRZ  ERR5J
      ADIM 2
      ADIA GSTK
      STP
      LIQ  4
      MVB
      JR   GO1
ERR5J: JP  ERR5

; RETURN
HRET: LP   GSP
      SBIM 2
      JRC  IFER
      LDM
      ADIA GSTK
      STQ
      LP   4
      MVB
      RTN

GOT:  CALL EVAL
      DX
; The 2-digit hex value is read as BCD: line = v - 6 x (v / 16). Probe the cache first
GO1:  LP   XSV
      LIQ  4
      MVB
      LP   ACC
      LDM
      SWP
      ANIA &0F
      RC
      SL
      SBM
      SBM
      SBM
      LDM
      RC
      SL
      ANIA &0E
      ADIA lo(CACHE)-1
      LP   6
      EXAM
      LP   7
      LIA  hi(CACHE)
      EXAM
      LIB  SLOTS
; A slot holds the address of a line (high byte 0 = empty). Its 2nd byte is the line number
PROBE: IY
      LP   4
      MVBD
      TSID &FF
      JRZ  MISS
      IXL
      LP   ACC
      CPMA
      JRZ  HIT
      DECB
      JRZ  MISS
      IY
      LP   6
      CPIM lo(CACHE)+SLOTS*2-1
      JRC  PROBE
      LIA  lo(CACHE)-1
      EXAM
      JR   PROBE
HIT:  IX
      RTN

; Not cached: walk the lines with their length byte. Y stays on the slot to fill
MISS: LIDP PSTART
      LP   4
      MVBD
GO3:  IXL
      INCA
      JRZ  GOE
      DECA
      IXL
      JRNZ GO2
      LP   ACC
      CPMA
      JRZ  FILL
GO2:  IXL
      LIB  0
      LP   4
      ADB
      JR   GO3
FILL: DX
      DY
      IY
      LP   4
      MVDM
      IY
      INCP
      MVDM
      IX
      IX
      RTN
GOE:  LP   4
      LIQ  XSV
      MVB
      JP   ERR4

; ==== expressions ====
; Value in A and ACC, P = ACC, X and DP on the character after the expression.
; Strictly left to right, operators + - * / AND OR.
ASG:  CPIA &3D
      JRNZ EVALD
EVAL: IXL
EVALD: CALL OPD
      LP   ACC
      EXAM
; ":" ";" "<=>" letters digits THEN: (c AND 50h)<>0 ends at once
EV2:  LDD
      TSIA &50
      JRNZ EVX
      SBIA &2A
      JRZ  EMUL
      CPIA 6
      JRNC EVHI
      DECA
      JRZ  EADD
      SBIA 2
      JRZ  ESUB
      SBIA 2
      JRZ  EDIV
EVX:  LDM
      RTN
EVHI: SBIA &77
      JRZ  EAND
      DECA
      JRZ  EOR
      LDM
      RTN

; + - AND OR write ADM, SBM, ANMA or ORMA into EVO
EADD: LIA  &44
      JR   EVP
ESUB: LIA  &45
      JR   EVP
EAND: LIA  &46
      JR   EVP
EOR:  LIA  &47
EVP:  LIDP EVO
      STD
      CALL OPND
      LP   ACC
EVO:  ADM
      JR   EV2

; Multiply: the smaller one in A is shifted right, the larger one doubled (as in pcint2)
EMUL: CALL OPND
      LP   ACC
      CPMA
      JRC  MSC
      EXAM
MSC:  EXAB
      LDM
      SBM
ML:   SR
      EXAB
      JRNC ML1
      ADM
      RC
ML1:  SL
      EXAB
      CPIA 0
      JRNZ ML
      JR   EV2

EDIV: CALL OPND
      CPIA 0
      JPZ  ERR2
      CALL DIVA
      EXAB
      EXAM
      JR   EV2

; (ACC) / A: B = quotient, ACC = remainder - A
DIVA: LP   ACC
      LIB  &FF
DV:   INCB
      SBM
      JRNC DV
      RTN

; ==== operands ====
; Variable, var), 2-digit hex number, nn), "c", &x, ASC n, INKEY$, RND n, PEEK n
OPND: IXL
OPD:  CPIA &5B
      JRNC FUNC
      SBIA &41
      JRC  NUMQ
      ADIA VARS
      STP
      CPIA VARS+6
      IXL
      JRC  HEXV
VTEST: CPIA &29
      LDM
      JRZ  AX
      RTN
; A-F followed by 0-9 or A-F is a number
HEXV: CPIA &47
      JRNC VTEST
      CPIA &41
      JRNC HEXN
      CPIA &3A
      JRNC VTEST
      CPIA &30
      JRC  VTEST
HEXN: EXAB
      LDP
      SBIA VARS-10
      SWP
      LP   TMP
      EXAM
      EXAB
      JR   SECOND
; Not a letter: digit (number), & or "
NUMQ: ADIA &11
      CPIA 10
      JRNC SPEC
      SWP
      LP   TMP
      EXAM
      IXL
SECOND: SBIA &30
      CPIA 10
      JRC  LOW
      SBIA &11
      CPIA 6
      JRNC ONE
      ADIA 10
LOW:  ADM
      IXL
NTEST: CPIA &29
      LDM
      JRZ  AX
      RTN

; Array element A (low byte written into AX1)
AX:   LIDP AX1+2
      STD
AX1:  LIDP ARR
      LDD
      IX
      RTN
OPER: JP   ERR1

; One digit: move it to the low nibble of TMP; the character after it is still at DP
ONE:  LDM
      SWP
      EXAM
      LDD
      JR   NTEST

; A "-" where an operand starts gives 0 without reading on, so the subtraction follows
NEG:  CLRA
      RTN

SPEC: CPIA &FD
      JRZ  NEG
      CPIA &F6
      JRZ  OPND
      CPIA &F2
      JRNZ OPER
      IXL
      IX
      IX
      RTN

FUNC: CPIA &A4
      JRZ  FKEY
      CPIA &AD
      JRZ  FKEYIN
      CPIA &A0
      JRZ  FRND
      CPIA &A7
      JRZ  FPEE
      JP   ERR1

; ASC n (KEY of the PC-1251 version): strobe n (80h+ = IB lines), read IA, restore the port
FKEY: CALL OPND
      LIP  &5C
      CPIA &80
      JRC  FK1
      INCP
      ANIA 7
FK1:  EXAM
      OUTA
      OUTB
      EXAB
      WAIT &10
      INA
      EXAB
      EXAM
      OUTA
      OUTB
      EXAB
      RTN

; INKEY$: ROM key number -> ASCII (KTAB). No key, BRK or several keys give FFh
FKEYIN: CAL KEYNUM
      JRNC FKX
      CPIA &34
      JRNC FKN
      ADIA lo(KTAB)
      LIDP FKP+2
      STD
FKP:  LIDP KTAB
      LDD
      JR   FKX
FKN:  LIA  &FF
FKX:  IX
      RTN

; RND n: 0..n-1 (same algorithm as pcint2: mask, retry, 2 ms timer as entropy)
FRND: CALL OPND
      DECA
      LP   TMP
      EXAM
      LDM
      LIB  &FF
      SC
RN1:  EXAB
      SR
      EXAB
      SL
      JRNC RN1
RN2:  LP   &13
      LDM
      SWP
      TEST 2
RN3:  INCA
      TEST 2
      JRZ  RN3
      ADM
      LP   &12
      ADIM &71
      LDM
      LP   &13
      ADM
      LDM
      LP   3
      EXAB
      ANMA
      EXAB
      LP   TMP
      CPMA
      JRC  RN2
      RTN

; PEEK n: dot pattern of column n
FPEE: CALL OPND
      CALL C2D
      LDD
      DX
      IX
      RTN

; Column 00-EF -> DP. Line 1 = 00-77, line 2 = 78-EF. 60 columns per half:
; 2000/2800 (line 1), 2040/2840 (line 2), addresses rising left to right.
; Only the low byte of one of two LIDP instructions is patched
C2D:  CPIA &78
      JRNC C2L2
      CPIA &3C
      JRNC C2R
C20:  LIDP C2P+2
      STD
C2P:  LIDP &2000
      RTN
C2L2: SBIA &38
      CPIA &7C
      JRC  C20
C2R:  SBIA &3C
      LIDP C2Q+2
      STD
C2Q:  LIDP &2800
      RTN

; ==== drawing ====
HGRA: LP   GRF
      ORIM 1
HDEG: CALL EVAL
      LP   PCOL
      EXAM
      LDD
      JR   DG1
DGR:  CALL EVAL
      CALL PUT
      DX
      IXL
DG1:  CPIA &2C
      JRZ  DGR
      LP   GRF
      ANIM 0
      DX
      RTN

; Draw pattern A at column I and advance I. Columns F0+ are dropped (C2D inlined for speed).
; GRAD: new = old XOR pattern, W |= old AND pattern
PUT:  LP   TMP
      EXAM
      LP   PCOL
      LDM
      CPIA &78
      JRNC PUL2
      INCI
      CPIA &3C
      JRNC PUR1
PU20: LIDP PUA+2
      STD
PUA:  LIDP &2000
      JR   PUG
PUL2: CPIA &F0
      JRNC PUR
      INCI
      SBIA &38
      CPIA &7C
      JRC  PU20
PUR1: SBIA &3C
      LIDP PUB+2
      STD
PUB:  LIDP &2800
PUG:  LP   GRF
      TSIM 1
      JRZ  PU2
      LP   TMP
      LDM
      EXAB
      LDD
      LP   3
      ANMA
      LP   TMP
      ORMA
      EXAB
      SBM
      LP   VW
      ORMA
PU2:  LP   TMP
      MVDM
PUR:  RTN

; COS: clear both lines (only the 4 x 60 dot bytes, not the symbol bytes)
HCOS: CLRA
      LII  59
      LIDP &2000
      FILD
      LIDL &40
      FILD
      LIDP &2800
      FILD
      LIDL &40
      FILD
      LP   CUR
      EXAM
      RTN

; SQR: invert both lines
HSQR: LIA  &FF
      LIB  &1F
      CALL SQY
      LIA  &3F
      LIB  &20
      CALL SQY
      LIA  &FF
      LIB  &27
      CALL SQY
      LIA  &3F
      LIB  &28
SQY:  CALL SETY
      LIA  59
      PUSH
      LP   3
SQ2:  IY
      LDD
      LIB  &FF
      SBM
      MVDM
      LOOP SQ2
      RTN

; Y = BA
SETY: LP   6
      EXAM
      LP   7
      EXAB
      EXAM
      RTN

; RIGHT$ n[,m]: line 1 one dot right, n enters at the left. With ,m line 2 too
HRIG: LIA  &FF
      LIB  &1F
      CALL SETY
      LP   ACC
      LDM
      CALL SFWD
      LP   6
      ADIM &C4
      LP   7
      ADIM 7
      CALL SFWD
      IXL
      CPIA &2C
      JRNZ DXR3
      CALL EVAL
      LIA  &3F
      LIB  &20
      CALL SETY
      LP   ACC
      LDM
      CALL SFWD
      LP   6
      ADIM &C4
      LP   7
      ADIM 8
      CALL SFWD
      DX
      RTN

; LEFT$ n[,m]: line 1 one dot left, n enters at the right. With ,m line 2 too
HLEF: LIA  &3C
      LIB  &28
      CALL SETY
      LP   ACC
      LDM
      CALL SBWD
      LP   7
      SBIM 8
      LP   6
      ADIM &3C
      CALL SBWD
      IXL
      CPIA &2C
      JRNZ DXR3
      CALL EVAL
      LIA  &7C
      LIB  &28
      CALL SETY
      LP   ACC
      LDM
      CALL SBWD
      LP   7
      SBIM 8
      LP   6
      ADIM &3C
      CALL SBWD
      DX
      RTN

DXR3: DX
      RTN

; 60 bytes from Y+1 upward: each byte takes the value on its left (A = value entering).
; ACC and A take turns, so no exchange is needed. A leaves with the byte pushed out.
SFWD: EXAB
      LIA  14
      PUSH
      EXAB
      LP   ACC
SF1:  IY
      MVMD
      STD
      IY
      LDD
      MVDM
      IY
      MVMD
      STD
      IY
      LDD
      MVDM
      LOOP SF1
      RTN

; The same from Y-1 downward
SBWD: EXAB
      LIA  14
      PUSH
      EXAB
      LP   ACC
SB1:  DY
      MVMD
      STD
      DY
      LDD
      MVDM
      DY
      MVMD
      STD
      DY
      LDD
      MVDM
      LOOP SB1
      RTN

; ==== text ====
; PRINT "text", n (3 decimal digits), &n (2 hex digits), CHR$ n, joined with ";"
HPRI: LP   CUR
      LDM
      LP   PCOL
      EXAM
PR1:  IXL
      CPIA &22
      JRZ  PRS
      CPIA &26
      JRZ  PRH
      CPIA &A8
      JRZ  PRC
      CPIA &0D
      JRZ  PRK
      CPIA &3A
      JRZ  PRK
      CALL EVALD
      LIA  &20
      LP   IFD
      EXAM
      LIA  100
      CALL PRD
      LIA  10
      CALL PRD
PRLAST: LP ACC
      LDM
      CALL DIG
PRE:  DX
PRE0: IXL
      CPIA &3B
      JRZ  PR1
      DX
      RTN
PRS:  IXL
      CPIA &22
      JRZ  PRE0
      CPIA &0D
      JRZ  DXR2
      CALL PUTCH
      JR   PRS
PRC:  CALL EVAL
      CALL PUTCH
      JR   PRE
PRH:  CALL EVAL
      SWP
      CALL DIG
      JR   PRLAST
; A ";" at the end keeps the advanced cursor
PRK:  LP   PCOL
      LDM
      LP   CUR
      EXAM
DXR2: DX
      RTN

; One decimal digit, a leading 0 printed as IFD
PRD:  CALL DIVA
      ADM
      EXAB
      LP   IFD
      ADIA &30
      CPIA &30
      JRNZ PRD1
      LDM
      JR   PUTCH
PRD1: ANIM 0
      ADIM &30
      JR   PUTCH

; Low nibble as a hex digit
DIG:  ANIA &0F
      ADIA &30
      CPIA &3A
      JRC  PUTCH
      ADIA 7

; Character A at column I (5 columns). X is kept
PUTCH: LP  XPC
      LIQ  4
      MVB
      CAL  GLYPH
      LIA  4
      PUSH
PC1:  DXL
      CALL PUT
      LOOP PC1
      LP   4
      LIQ  XPC
      MVB
      RTN

; CALL n: PRINT cursor = 5n (00-17 line 1, 18-2F line 2)
HCAL: LDM
      LP   CUR
      EXAM
      LDM
      RC
      SL
      SL
      ADM
      RTN

; ==== sound, time, keys ====
; BEEP pitch,length: half periods timed by FILD on the ROM area (writes are ignored)
HBEE: IX
      LDM
      LP   PCOL
      EXAM
      CALL EVAL
      PUSH
BE1:  LIDP 0
      LIA  &51
      LIP  &5F
      EXAM
      OUTC
      FILD
      LIA  &41
      LIP  &5F
      EXAM
      OUTC
      FILD
      LOOP BE1
      DX
      RTN

; WAIT n: n x 4 ms (two 2 ms timer ticks), BRK works while waiting
HWAI: LDM
      PUSH
      JR   WA2
WA1:  TEST 2
      JRZ  WA1
WA1B: TEST 2
      JRZ  WA1B
WA2:  TEST 8
      JRNZ BRK
      LOOP WA1
      RTN

; STOP: wait until all keys are up, then for a key
HSTO: CAL  KEYNUM
      JRC  HSTO
STO1: CAL  KEYNUM
      JRNC STO1
      RTN

; DMS n: X,Y,Z as a 6-digit decimal number, add n (BCD)
HDMS: LDM
      LP   VZ
      LII  2
      ADN
      RTN

; CLEAR: array and variables to 0
HCLE: CLRA
      LIDP ARR
      LII  &85
      FILD
      LP   VARS
      LII  25
      FILM
      RTN

; MEM: call the machine code at USR (variables at internal 20h-39h, array at ARR)
HCOM: LP   4
      LDM
      PUSH
      LP   5
      LDM
      PUSH
      CALL USR
      LIJ  1
      POP
      LP   5
      EXAM
      POP
      LP   4
      EXAM
      RTN

; ==== leaving ====
HEND:
EXIT: LIJ  1
      LIDP SAVR
      LDD
      STR
      LIDP BUF
      LP   2
      LII  &59
      EXWD
      RTN

; BRK: number 0. Each DB &10 (LIDP) swallows the following LIA n
BRK:  CLRA
      DB   &10
ERR5: LIA  5
      DB   &10
ERR4: LIA  4
      DB   &10
ERR2: LIA  2
      DB   &10
ERR1: LIA  1
      LIDP ERRN
      STD
      LIDP ERRP
      LP   4
      EXBD
      LIDP ROMF
      LDD
      CPIA 0
      JRZ  NOROM
      LIDP ERRN
      LDD
      CPIA 0
      JRZ  BROM

; Real ROM, error: back to the statement loop with C=1, error number in 34h, X in the line
      LIJ  1
      LIDP SAVR
      LDD
      INCA
      INCA
      STR
      LIDP BUF
      LP   2
      LII  &59
      EXWD
      LIDP ERRN
      LDD
      LP   ERRNO
      EXAM
      LIDP ERRP
      LP   4
      MVBD
      SC
      RTN

; Real ROM, BRK: the ROM's BREAK path. 6700 = pcint2 position (shown line),
; X = after the CALL statement (where CONT goes on)
BROM: LIJ  1
      LIDP SAVR
      LDD
      ADIA 4
      STR
      LIDP BUF
      LP   2
      LII  &59
      EXWD
      LIDP ERRP
      LP   4
      MVBD
      LIDP CURPT
      LP   4
      EXBD
      LIDP CALLPT
      LP   4
      MVBD
      IX
      JP   ROMBRK

; No ROM (sc61box ROM-less BASIC cannot take errors from machine code): show the message
; on line 2, wait for a key, return normally
NOROM: LP  GRF
      ANIM 0
      CLRA
      LII  59
      LIDP &2040
      FILD
      LIDP &2840
      FILD
      LIA  &78
      LP   PCOL
      EXAM
      LIDP ERRN
      LDD
      CPIA 0
      JRZ  NRB
      LIA  lo(MERR-1)
      LIB  hi(MERR-1)
      CALL PSTR
      LIDP ERRN
      LDD
      ADIA &30
      CALL PUTCH
      LIA  lo(MIN-1)
      LIB  hi(MIN-1)
      CALL PSTR
      JR   NRL
NRB:  LIA  lo(MBRK-1)
      LIB  hi(MBRK-1)
      CALL PSTR
NRL:  CALL FINDL
      CALL PN16
      CALL HSTO
      JP   EXIT

; Text from Y+1 up to a 0 byte
PSTR: CALL SETY
PS1:  IY
      LDD
      CPIA 0
      JRZ  PS2
      CALL PUTCH
      JR   PS1
PS2:  RTN

; NUM = number of the line that holds ERRP (the ROM finds the line the same way)
FINDL: LP  NUM
      ANIM 0
      LP   NUM+1
      ANIM 0
      LIDP PSTART
      LP   4
      MVBD
FL1:  IXL
      INCA
      JRZ  FLX
      DECA
      LP   NUM+1
      EXAM
      IXL
      LP   NUM
      EXAM
      IXL
      LIB  0
      LP   4
      ADB
      IX
      LP   2
      LIQ  4
      MVB
      DX
      LIDP ERRP
      LP   DIV
      MVBD
      LP   DIV
      SBB
      JRNC FL1
FLX:  RTN

; NUM in decimal without leading zeros
PN16: LP   IFD
      ANIM 0
      LIA  lo(P10T-1)
      LIB  hi(P10T-1)
      CALL SETY
      LIA  3
      PUSH
PN1:  IY
      LDD
      LP   DIV
      EXAM
      IY
      LDD
      LP   DIV+1
      EXAM
      LIA  &2F
      LP   DIGC
      EXAM
PN2:  LP   DIGC
      ADIM 1
      LP   2
      LIQ  DIV
      MVB
      LP   NUM
      SBB
      JRNC PN2
      LP   2
      LIQ  DIV
      MVB
      LP   NUM
      ADB
      LP   DIGC
      LDM
      CPIA &30
      JRNZ PN3
      LP   IFD
      TSIM 1
      JRZ  PN4
      LIA  &30
PN3:  LP   IFD
      ORIM 1
      CALL PUTCH
PN4:  LOOP PN1
      LP   NUM
      LDM
      ADIA &30
      JP   PUTCH

; ==== tables ====
P10T: DB   &10,&27,&E8,&03,&64,&00,&0A,&00
MERR: DB   &45,&52,&52,&4F,&52,&20,0
MIN:  DB   &20,&49,&4E,&20,0
MBRK: DB   &42,&52,&45,&41,&4B,&20,&49,&4E,&20,0

CODEND:                ; must stay below 6300 (hex2bin.py checks it)

; ROM key number 00h-33h -> ASCII (as the ROM's INKEY$ without SHIFT). FFh: SHIFT, DEF, unused.
; Arrows: up 04, down 05, right 0E, left 0F. ENTER 0D, CL 02. FKEYIN patches only the low byte,
; so the table sits at the start of its own page.
      ORG  &6300
KTAB: DB   &56,&46,&52,&04,&34,&31,&37,&42,&47,&54,&0F,&50,&3D,&4E,&48,&59
      DB   &0E,&4F,&4D,&4A,&55,&FF,&20,&4B,&49,&0D,&4C,&30,&43,&44,&45,&05
      DB   &2F,&2A,&02,&2D,&58,&53,&57,&FF,&36,&33,&39,&2B,&5A,&41,&51,&FF
      DB   &35,&32,&38,&2E
KEND:

      ORG  USR
      RTN
