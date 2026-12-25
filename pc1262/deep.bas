# title: DEEP CAVE (pcint2-1262, 14-dot tall cave over both LCD lines)
# model: 1261,1262
# norom: basic
# hex: pcint2.hex
# pad: dpup=8 dpdown=2 start=ENTER back=BRK
# arrows: 8246
# run: RUN 900
# help: Up (8) and down (2). The cave is 14 dots tall: line 1 is the upper half, line 2 the lower half, and the ship flies from one line into the other. The gap narrows every 100 steps
# New sample for the PC-1261/1262. Rows 0-6 are line 1, rows 7-13 line 2 (columns +78).
1 CLEAR:COS:PRINT "DEEP CAVE":CALL 18:PRINT "8 UP  2 DOWN    ANY KEY":STOP:COS
2 I)=00,01,03,07,0F,1F,3F,7F:P=01:L=78:G=05:S=07:Q=P:O=L:GRAD 20+L,P,P,P
3 K=ASC 84:IF K AND 02>00 THEN GOSUB 30
4 IF K AND 04>00 THEN GOSUB 35
5 A=RND 03:IF A=00 THEN IF G>00 THEN G=G-01
6 IF A=01 THEN IF G+S<0E THEN G=G+01
7 E=G+S:A=G:IF A>07 THEN A=07
8 B=E:IF B>07 THEN B=07
9 N=7F-B) OR A):A=00:IF G>07 THEN A=G-07
10 B=00:IF E>07 THEN B=E-07
11 M=7F-B) OR A)
12 LEFT$ N,M:LEFT$ N,M:GRAD 1E+O,Q,Q,Q:W=00:GRAD 20+L,P,P,P:Q=P:O=L:DMS 01
13 IF Z=00 THEN IF S>04 THEN S=S-01:BEEP 08,10
14 IF W=00 THEN GOTO 03
15 SQR:BEEP 40,20:SQR:COS:PRINT "DEEP CAVE   CRASHED":CALL 18:PRINT "DISTANCE ";&X;&Y;&Z
16 WAIT 80:STOP:GOTO 01
29 "UP: ONE ROW UP, FROM THE TOP OF LINE 2 INTO THE BOTTOM OF LINE 1
30 IF P>01 THEN P=P/02:RETURN
31 IF L=78 THEN L=00:P=40
32 RETURN
34 "DOWN
35 IF P<40 THEN P=P*02:RETURN
36 IF L=00 THEN L=78:P=01
37 RETURN
900 "A" CALL &5C00
