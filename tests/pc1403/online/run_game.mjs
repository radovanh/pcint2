// pcint2-1403 in the online Calc-U-1600 (https://calc-u.org/1600/play/), driven through a headless
// Edge/Chrome over the DevTools protocol:
//
//   msedge --headless=new --remote-debugging-port=9333 --user-data-dir=<temp folder> about:blank
//   node run_game.mjs <program.bas> [key|hold:key:ms|waitMS ...]       (env MODEL=PC-1403H|PC-1403)
//
// Loads pc1403/pcint2.bin at &F100 and the program with File > Load Program..., presses BASIC (RUN
// mode), types RUN 900 and ENTER, then the given keys. The LCD canvas is written as frame-NN.png after
// every step (dark dots on a transparent background). Key names are the emulator's button labels:
// basic, enter, spc, brk, cce, dot, a-z, 0-9, up, down, left, right ...
import { open, sleep, key, lcd, loadProgram, dialogs, clickText } from "./lib.mjs";
import path from "path";
import { fileURLToPath } from "url";
const here = path.dirname(fileURLToPath(import.meta.url));
const BIN = path.resolve(here, "..", "..", "..", "pc1403", "pcint2.bin");
const bas = path.resolve(process.argv[2]);
const c = await open();
await c.send("Page.navigate", { url: "https://calc-u.org/1600/play/?model=" + (process.env.MODEL || "PC-1403H") });
await sleep(8000);
let i = 0;
const snap = async () => lcd(c, `frame-${String(i++).padStart(2, "0")}.png`);
await loadProgram(c, BIN); await sleep(1500);
await c.evaluate(`(()=>{const i=[...document.querySelectorAll('[role=dialog] input, dialog input')].find(i=>i.type=='text'); i.focus(); i.select()})()`);
await c.send("Input.insertText", { text: "&F100" }); await sleep(300);
await clickText(c, "button", "Load"); await sleep(1500);
await loadProgram(c, bas); await sleep(2000);
const d = await dialogs(c);
if (d) { console.log("dialog:", d); process.exit(1); }
for (const k of ["cce", "basic", "r", "u", "n", "spc", "9", "0", "0", "enter", ...process.argv.slice(3)]) {
  if (k.startsWith("wait")) await sleep(+k.slice(4));
  else if (k.startsWith("hold:")) { const [, name, ms] = k.split(":"); await key(c, name, +ms, 200); }
  else await key(c, k, 150, 350);
  await snap();
}
console.log(`${i} frames written`);
c.close(); process.exit(0);
