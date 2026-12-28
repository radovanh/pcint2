# title: PC-Interpreter 2 for PC-1403/1403H (pcint2-1403)
# model: 1403,1403H
# Port of pcint2 (https://github.com/woriguchi/pcint2, MIT, (c) 2026 origuchi) to the PC-1403(H).
; Assemble with sc61box's assembler:  python tools/asm61860.py pcint2.asm pcint2.hex
; Code F100-F7xx, start with CALL &F100. Tables F900, MEM code F9E0, data page FA00-FAFA.
; Numbers in operands are DECIMAL unless written with &.
;
; The PC-1251 language on the PC-1403's one-line 120 x 7 dot LCD. Differences from the PC-1251
; version (see ../MANUAL-1403.md):
; - PC-1403 BASIC stores lines like the PC-1261: "hi lo length body.. 0D", ASCII text, the same
;   1-byte tokens. Line numbers are binary, so GOTO/GOSUB read the 2 hex digits as BCD.
; - LCD RAM 3000-307B in six runs (MAP gives the byte of each column); the font is read from ROM
;   bank 1 (4100h + 5 x (code - 20h), right column first) with the bank switched for the read.
; - Keys: ASC n strobes the PC-1403 matrix (80h+n: key strobe register 3E00, n<80h: port IA);
;   INKEY$ and STOP use the ROM's non-blocking scan 0E68 (scan code -> ASCII through KTAB).
; - On entry internal RAM 02h-5Bh is swapped with BUF (back on exit), the stack restarts at 5Ch.
; - Errors and BRK leave through the ROM's own paths: ERROR n IN line / BREAK IN line, CONT goes
;   on after the CALL. Only taken when the CALL came from the ROM revision these addresses were
;   traced in (return address 794C); otherwise pcint2 shows the message itself.

; ---- internal RAM while pcint2 runs ----
PCOL  EQU 0            ; I: next column to draw
IDX   EQU &17          ; next index of a chained array assignment (0B is used by the ROM key scan)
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
XPC   EQU &1E          ; PUTCH, scrolling: X saved (1E,1F)
VARS  EQU &20          ; variables A-Z (20-39)
VW    EQU VARS+22      ; W: GRAD hit bits
VZ    EQU VARS+25      ; Z: lowest 2 digits of the DMS score
CUR   EQU &3A          ; PRINT cursor column (00-77)
FCNT  EQU &3B          ; FOR: loops left
GSP   EQU &3C          ; GOSUB depth x2
GSTK  EQU &3D          ; GOSUB return X, 2 bytes x 5 (3D-46)
SLOTS EQU 11           ; GOTO cache slots

; ---- external RAM ----
DATA  EQU &FA00        ; page-aligned, below the BASIC variables at FB10
ARR   EQU DATA         ; array 00)-85)
BUF   EQU DATA+&86     ; internal RAM 02h-5Bh (A-Z at DATA+A4h..BDh while pcint2 is not running)
SAVR  EQU DATA+&E0     ; R at CALL
ROMF  EQU DATA+&E1     ; 1 = called from the known ROM's CALL statement
ERRN  EQU DATA+&E2     ; error number (0 = BREAK)
ERRP  EQU DATA+&E3     ; X at the error (E3 lo, E4 hi)
CACHE EQU DATA+&E5     ; GOTO cache: 11 x 2 bytes (line address), E5-FA
MAP   EQU &F900        ; column -> LCD RAM low byte (page-aligned, 120 bytes)
KTAB  EQU &F980        ; ROM scan code -> ASCII (84 bytes, same page)
USR   EQU &F9E0        ; MEM calls the machine code here (F9E0-F9FF, RTN to return)

; ---- ROM and BASIC work area (PC-1403/1403H, the PockEmul/MAME ROM dump; byte FC00 = 00) ----
ROMRET EQU &794C       ; return address pushed by the ROM's CALL statement (bank 3 code)
ROMBRK EQU &6734       ; the ROM's "BREAK IN" path of the statement loop (bank 0 code)
KEYSCN EQU &0E68       ; A = scan code (C=1) or FFh (C=0); BRK gives 54h, two keys 55h
PSTART EQU &FF01       ; address of the FF in front of the program
CALLPT EQU &FF2A       ; X of the CALL statement (the ROM restores X from here)
CURPT  EQU &FF58       ; BASIC's statement pointer (BREAK IN line comes from here)
BANK   EQU &3C00       ; ROM bank register (bits 0-1)
KSTRB  EQU &3E00       ; key strobe register (bits 0-6 = matrix groups 0-6)
ERRNO  EQU &34         ; internal RAM: BASIC error number

      ORG  &F100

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
; The ROM switches the LCD off (port C bit 0) while BASIC works; switch it on as the PC-1251
; version does (it calls DISPON)
      LIP  &5F
      ORIM 1
      OUTC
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
      ADIM 1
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

; ASC n (KEY of the PC-1251 version): 80h+m strobes matrix groups m (bits 0-6) through the key
; strobe register 3E00, n<80h strobes groups through port IA. Restores the strobe afterwards
FKEY: CALL OPND
      CPIA &80
      JRC  FK1
      ANIA &7F
      LIDP KSTRB
      STD
      WAIT &10
      INA
      EXAB
      CLRA
      STD
      EXAB
      DX
      IX
      RTN
FK1:  LIP  &5C
      EXAM
      OUTA
      EXAB
      WAIT &10
      INA
      EXAB
      EXAM
      OUTA
      EXAB
      RTN

; INKEY$: ROM scan code -> ASCII (KTAB). No key, BRK or several keys give FFh
FKEYIN: CAL KEYSCN
      JRNC FKX
      CPIA &54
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

; Column 00-77 -> DP = 3000h + MAP[column] (both LIDPs patched in their low byte)
C2D:  LIDP C2M+2
      STD
C2M:  LIDP MAP
      LDD
      LIDP C2P+2
      STD
C2P:  LIDP &3000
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

; Draw pattern A at column I and advance I. Columns 78h+ are dropped (C2D inlined for speed).
; GRAD: new = old XOR pattern, W |= old AND pattern
PUT:  LP   TMP
      EXAM
      LP   PCOL
      LDM
      CPIA 120
      JRNC PUR
      INCI
      LIDP PUM+2
      STD
PUM:  LIDP MAP
      LDD
      LIDP PUA+2
      STD
PUA:  LIDP &3000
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

; COS: clear the screen (the two 60-byte runs 3000-303B and 3040-307B, not the symbol bytes)
HCOS: CLRA
      LII  59
      LIDP &3000
      FILD
      LIDP &3040
      FILD
      LP   CUR
      EXAM
      RTN

; SQR: invert the screen
HSQR: LIA  &FF
      LIB  &2F
      CALL SQY
      LIA  &3F
      LIB  &30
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

; RIGHT$ n / LEFT$ n: the line moves one dot, n enters at the left / right. The runs of LCD RAM
; are walked in column order (RTAB) or backwards (LTAB); each byte takes the one before it.
HRIG: LIA  lo(RTAB-1)
      JR   SCR
HLEF: LIA  lo(LTAB-1)
SCR:  LP   XPC
      LIQ  4
      MVB
      LP   4
      EXAM
      LP   5
      LIA  hi(RTAB)
      EXAM
      LP   ACC
      LDM
      LP   TMP
      EXAM
; table row: pairs-1 (FFh ends), Y low, Y high, flags (bit 0: run goes down, bit 1: one byte more
; before the pairs). A carries the byte pushed out; ACC and A take turns, so no exchange is needed
SC1:  IXL
      CPIA &FF
      JRZ  SCX
      PUSH
      IXL
      LP   6
      EXAM
      IXL
      LP   7
      EXAM
      IXL
      LP   REL
      EXAM
      LP   TMP
      LDM
      LP   REL
      TSIM 1
      JRNZ SDN
      TSIM 2
      LP   ACC
      JRZ  SU1
      IY
      MVMD
      STD
      LDM
SU1:  IY
      MVMD
      STD
      IY
      LDD
      MVDM
      LOOP SU1
      JR   SCE
SDN:  TSIM 2
      LP   ACC
      JRZ  SD1
      DY
      MVMD
      STD
      LDM
SD1:  DY
      MVMD
      STD
      DY
      LDD
      MVDM
      LOOP SD1
SCE:  LP   TMP
      EXAM
      JR   SC1
SCX:  LP   4
      LIQ  XPC
      MVB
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

; Character A at column I (5 columns): glyph from ROM bank 1 at 4100h + 5 x (A - 20h), read
; backwards (the table stores the right column first). Codes outside 20h-7Fh print a space. X kept
PUTCH: LP  XPC
      LIQ  4
      MVB
      SBIA &20
      JRNC PCH1
      CLRA
PCH1: CPIA &60
      JRC  PCH2
      CLRA
PCH2: LP   4
      EXAM
      LP   5
      ANIM 0
      LP   4
      LDM
      LIB  0
      RC
      SL
      SL
      JRNC PCH3
      LIB  1
PCH3: LP   4
      ADB
      LIA  &05
      LIB  &41
      LP   4
      ADB
      LIDP BANK
      LDD
      PUSH
      LIA  1
      STD
      LIA  4
      PUSH
PC1:  DXL
      CALL PUT
      LOOP PC1
      POP
      LIDP BANK
      STD
      LP   4
      LIQ  XPC
      MVB
      RTN

; CALL n: PRINT cursor = 5n (00-17)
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
HSTO: CAL  KEYSCN
      JRC  HSTO
STO1: CAL  KEYSCN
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

; Real ROM, BRK: the ROM's BREAK path (bank 0). FF58 = pcint2 position (shown line),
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
      LIA  8
      LIDP BANK
      STD
      JP   ROMBRK

; Unknown ROM revision (the exits above would jump to wrong addresses): show the message on
; the LCD, wait for a key, return normally
NOROM: LP  GRF
      ANIM 0
      CALL HCOS
      CLRA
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

CODEND:                ; must stay below F900 (hex2bin.py checks it)

; Rows for LEFT$/RIGHT$ (same page as each other): pairs-1, Y low, Y high, flags. 30-byte runs are
; 15 pairs, 15-byte runs one byte + 7 pairs
RTAB: DB   14,&FF,&2F,0, 6,&2C,&30,2, 6,&1D,&30,2, 6,&6D,&30,3, 6,&7C,&30,3, 14,&5E,&30,1, &FF
LTAB: DB   14,&3F,&30,0, 6,&6C,&30,2, 6,&5D,&30,2, 6,&2D,&30,3, 6,&3C,&30,3, 14,&1E,&30,1, &FF

      ORG  MAP
; LCD RAM low byte (3000h + n) of each column 00-77h: 3000-301D, 302D-303B, 301E-302C ascending,
; 306C-305E, 307B-306D, 305D-3040 descending
      DB   &00,&01,&02,&03,&04,&05,&06,&07,&08,&09,&0A,&0B,&0C,&0D,&0E
      DB   &0F,&10,&11,&12,&13,&14,&15,&16,&17,&18,&19,&1A,&1B,&1C,&1D
      DB   &2D,&2E,&2F,&30,&31,&32,&33,&34,&35,&36,&37,&38,&39,&3A,&3B
      DB   &1E,&1F,&20,&21,&22,&23,&24,&25,&26,&27,&28,&29,&2A,&2B,&2C
      DB   &6C,&6B,&6A,&69,&68,&67,&66,&65,&64,&63,&62,&61,&60,&5F,&5E
      DB   &7B,&7A,&79,&78,&77,&76,&75,&74,&73,&72,&71,&70,&6F,&6E,&6D
      DB   &5D,&5C,&5B,&5A,&59,&58,&57,&56,&55,&54,&53,&52,&51,&50,&4F
      DB   &4E,&4D,&4C,&4B,&4A,&49,&48,&47,&46,&45,&44,&43,&42,&41,&40

      ORG  KTAB
; ROM scan code 00h-53h -> ASCII (unshifted). FFh: function keys, SHIFT, DEF, SML, BASIC, CAL...
; Arrows: down 05, up 04, left 0F, right 0E; ENTER 0D, C-CE 02
      DB   &4E,&48,&59,&05,&FF,&FF,&02,&4D,&4A,&55,&04,&FF,&29,&20
      DB   &4B,&49,&0F,&28,&0D,&4C,&4F,&0E,&FF,&2C,&50,&FF,&FF,&FF
      DB   &FF,&FF,&FF,&FF,&2F,&39,&38,&37,&FF,&FF,&FF,&FF,&2A,&36
      DB   &35,&34,&5A,&41,&51,&FF,&2D,&33,&32,&31,&58,&53,&57,&3D
      DB   &2B,&2E,&FF,&30,&43,&44,&45,&FF,&FF,&FF,&FF,&FF,&56,&46
      DB   &52,&FF,&FF,&FF,&FF,&FF,&42,&47,&54,&FF,&FF,&FF,&FF,&FF

      ORG  USR
      RTN
