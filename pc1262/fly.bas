# title: CAVE FLY (pcint2-1262, side scroller)
# model: 1261,1262
# norom: basic
# hex: pcint2.hex
# pad: dpup=8 dpdown=2 a=8 b=2 start=ENTER back=BRK
# arrows: 8246
# run: RUN 900
# help: Up (8) and down (2). Fly through the cave without touching ceiling or floor. The distance is shown at the end
# Ported from the PC-1251 sample of pcint2 (https://github.com/woriguchi/pcint2): KEY -> ASC, CALL &5C00.
1 CLEAR:COS:P=04:O=04:T=40
2 GRAD 20,03*P,02*P,02*P
3 GOSUB 10:GOSUB 20:GOSUB 30:DMS 01:WAIT 04:IF W=00 THEN GOTO 03
4 SQR:BEEP 40,20:SQR:GOSUB 40:STOP:GOTO 01
9 "MOVE
10 K=ASC 84:IF K AND 02>00 THEN IF P>01 THEN P=P/02
11 IF K AND 04>00 THEN IF P<20 THEN P=P*02
12 RETURN
19 "CAVE
20 I=RND 04:IF I=00 THEN IF T>10 THEN T=T/02
21 IF I=01 THEN IF T<80 THEN T=T*02
22 C=T/10-01:N=80-T+C:RETURN
29 "SCROLL
30 LEFT$ N:LEFT$ N:LEFT$ N:GRAD 1D,03*O,02*O,02*O
31 W=00:GRAD 20,03*P,02*P,02*P:O=P:RETURN
39 "SCORE
40 CALL 1F:PRINT " SCORE ";&Y;&Z;" ":RETURN
900 "A" CALL &5C00
