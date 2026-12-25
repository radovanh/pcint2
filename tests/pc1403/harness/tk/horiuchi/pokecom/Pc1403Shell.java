package tk.horiuchi.pokecom;

import java.io.BufferedReader;
import java.io.FileInputStream;
import java.io.FileOutputStream;
import java.io.InputStreamReader;
import java.io.ObjectInputStream;
import java.io.ObjectOutputStream;
import java.io.PrintStream;
import java.lang.reflect.Field;

import pokecomwin.compat.Context;

/**
 * pcint2 tests: a PC-1403 (PokeComWin's emulator core) driven line by line over stdin, no window.
 * Derived from SharpPocketLib/scripts/pokecom's SbcHeadless (same core, same ROM files).
 *
 *   java -cp PokeComWin.jar;classes tk.horiuchi.pokecom.Pc1403Shell ROMDIR [H]
 *
 * Commands (one per line, every command answers one line, "ok" or the data):
 *   run N             execute N instructions                         -> ok STEPS PC
 *   until HEX N       run until PC = HEX (at most N instructions)    -> hit|miss PC
 *   press NAME        hold a key (R.id.buttonNAME: A, 8, ENTER, BASIC, SHIFT, SPC, ...)
 *   release NAME | releaseall
 *   brk               ON/BRK: the next 10 TEST 08 see the key (PokeComWin's model)
 *   peek HEX LEN      -> hex bytes            poke HEX HEXBYTES
 *   iram              -> 96 bytes hex         iset HEX HEXBYTES (internal RAM)
 *   regs              -> pc r p q dp c z
 *   setpc HEX | setr HEX | push HEX (2-byte return address, as CALL)
 *   lcd               -> the 120 column bytes in screen order + the 3 symbol bytes (VRAM, also when off)
 *   disp              -> 1 if the LCD is on, 0 if off (port C bit 0, last OUTC: Sc61860Base.disp_on)
 *   cycles            -> iTick
 *   save FILE | load FILE
 *   quit
 * Timing is PokeComWin's: the 2 ms flag comes every 101 instructions, the 500 ms flag every 4000.
 */
public final class Pc1403Shell {
    private static Sc61860Base sc;
    private static KeyboardBase kb;
    private static long steps;

    public static void main(String[] args) throws Exception {
        AppEnv.old_rom_path = args[0];
        boolean h = args.length > 1 && args[1].equalsIgnoreCase("H");
        SubActivityBase.cpuClockWait = 0;
        SubActivityBase.beep_enable = false;
        SubActivityBase.debug_info = false;
        Context ctx = new Context();
        MainLoop1403.digi = new byte[120];
        kb = new KeyBoard1403();
        sc = h ? new Sc61860_1403H(ctx) : new Sc61860_1403(ctx);
        PrintStream out = new PrintStream(System.out, true);
        if (sc.halt) {
            out.println("norom");
            return;
        }
        sc.setListener(() -> { });
        sc.CpuReset();
        BufferedReader in = new BufferedReader(new InputStreamReader(System.in));
        out.println("ready");
        String line;
        while ((line = in.readLine()) != null) {
            String[] p = line.trim().split("\\s+");
            try {
                switch (p[0]) {
                    case "run": {
                        long n = Long.parseLong(p[1]);
                        for (long k = 0; k < n; k++) step();
                        out.printf("ok %d %04X%n", steps, sc.pc);
                        break;
                    }
                    case "until": {
                        int t = Integer.parseInt(p[1], 16);
                        long n = Long.parseLong(p[2]);
                        boolean hit = false;
                        for (long k = 0; k < n; k++) {
                            if (sc.pc == t) { hit = true; break; }
                            step();
                        }
                        if (sc.pc == t) hit = true;
                        out.printf("%s %04X%n", hit ? "hit" : "miss", sc.pc);
                        break;
                    }
                    case "press": kb.setBtnStatus(keyId(p[1]), true); out.println("ok"); break;
                    case "release": kb.setBtnStatus(keyId(p[1]), false); out.println("ok"); break;
                    case "releaseall":
                        for (int i = 0; i < KeyboardBase.mBtnStatus.length; i++) KeyboardBase.mBtnStatus[i] = 0;
                        out.println("ok");
                        break;
                    case "brk": Sc61860Base.kon_cnt = 10; out.println("ok"); break;
                    case "peek": {
                        int a = Integer.parseInt(p[1], 16), n = Integer.parseInt(p[2]);
                        StringBuilder sb = new StringBuilder();
                        for (int j = 0; j < n; j++) sb.append(String.format("%02X", sc.memr((a + j) & 0xffff)));
                        out.println(sb);
                        break;
                    }
                    case "poke": {
                        int a = Integer.parseInt(p[1], 16);
                        for (int j = 0; j < p[2].length() / 2; j++)
                            Sc61860Base.mainram[(a + j) & 0xffff] = Integer.parseInt(p[2].substring(2 * j, 2 * j + 2), 16);
                        out.println("ok");
                        break;
                    }
                    case "iram": {
                        StringBuilder sb = new StringBuilder();
                        for (int j = 0; j < 0x60; j++) sb.append(String.format("%02X", sc.iram[j] & 0xff));
                        out.println(sb);
                        break;
                    }
                    case "iset": {
                        int a = Integer.parseInt(p[1], 16);
                        for (int j = 0; j < p[2].length() / 2; j++)
                            sc.iram[a + j] = Integer.parseInt(p[2].substring(2 * j, 2 * j + 2), 16);
                        out.println("ok");
                        break;
                    }
                    case "regs":
                        out.printf("pc=%04X r=%02X p=%02X q=%02X dp=%04X c=%d z=%d%n", sc.pc, sc.rreg, sc.preg, sc.qreg,
                                sc.dp, sc.cflag, sc.zflag);
                        break;
                    case "setpc": sc.pc = Integer.parseInt(p[1], 16); out.println("ok"); break;
                    case "setr": sc.rreg = Integer.parseInt(p[1], 16); out.println("ok"); break;
                    case "push": {
                        int ret = Integer.parseInt(p[1], 16);
                        sc.rreg = sc.decr8(sc.rreg);
                        sc.iramw(sc.rreg, (ret >> 8) & 0xff);
                        sc.rreg = sc.decr8(sc.rreg);
                        sc.iramw(sc.rreg, ret & 0xff);
                        out.println("ok");
                        break;
                    }
                    case "lcd": {
                        StringBuilder sb = new StringBuilder();
                        for (int j = 0; j < 120; j++) sb.append(String.format("%02X", MainLoop1403.digi[j] & 0xff));
                        for (int j = 0; j < 3; j++) sb.append(String.format("%02X", MainLoop1403.state[j] & 0xff));
                        out.println(sb);
                        break;
                    }
                    case "disp": out.println(Sc61860Base.disp_on); break;
                    case "cycles": out.println(sc.iTick); break;
                    case "save":
                        try (ObjectOutputStream o = new ObjectOutputStream(new FileOutputStream(line.trim().substring(5)))) {
                            o.writeObject(sc.saveParam());
                            o.writeObject(Sc61860Base.mainram);
                            o.writeLong(steps);
                            o.writeInt(sc.iTick);
                        }
                        out.println("ok");
                        break;
                    case "load":
                        try (ObjectInputStream o = new ObjectInputStream(new FileInputStream(line.trim().substring(5)))) {
                            sc.restoreParam((Sc61860params) o.readObject());
                            int[] ram = (int[]) o.readObject();
                            System.arraycopy(ram, 0, Sc61860Base.mainram, 0, ram.length);
                            steps = o.readLong();
                            sc.iTick = o.readInt();
                        }
                        out.println("ok");
                        break;
                    case "trace": {
                        // trace N FILE: run N instructions, write "bank pc" per instruction
                        long n = Long.parseLong(p[1]);
                        String f = line.trim().split("\\s+", 3)[2];
                        try (PrintStream t = new PrintStream(new FileOutputStream(f))) {
                            for (long k = 0; k < n; k++) {
                                t.printf("%d %04X %02X%n", Sc61860Base.mainram[0x3C00] & 3, sc.pc, sc.rreg);
                                step();
                            }
                        }
                        out.println("ok");
                        break;
                    }
                    case "quit": return;
                    default: out.println("err unknown " + p[0]);
                }
            } catch (Exception e) {
                out.println("err " + e);
            }
        }
    }

    private static void step() {
        if (steps % 4000 == 0) sc.ticTac();
        sc.CpuRun();
        steps++;
    }

    private static int keyId(String name) throws Exception {
        Field f = R.id.class.getField("button" + name.toUpperCase());
        return f.getInt(null);
    }
}
