import { connect, sleep } from "./cdp.mjs";
import fs from "fs";
export async function open() {
  const c = await connect("calc-u.org");
  await c.send("Page.enable"); await c.send("DOM.enable");
  await c.send("Emulation.setFocusEmulationEnabled", { enabled: true });
  await c.send("Page.bringToFront");
  await c.send("Page.setInterceptFileChooserDialog", { enabled: true });
  c.pendingFile = null;
  c.on(async m => {
    if (m.method === "Page.fileChooserOpened" && c.pendingFile) {
      await c.send("DOM.setFileInputFiles", { files: [c.pendingFile], backendNodeId: m.params.backendNodeId });
      c.pendingFile = null;
    }
  });
  return c;
}
export async function clickText(c, sel, text) {
  return c.evaluate(`(()=>{const e=[...document.querySelectorAll(${JSON.stringify(sel)})].find(b=>b.innerText.trim()==${JSON.stringify(text)}); if(!e) return false; e.click(); return true})()`);
}
export async function menu(c, top, item) {
  await clickText(c, "button", top); await sleep(300);
  // menu items: find smallest element with exact text
  return c.evaluate(`(()=>{const els=[...document.querySelectorAll('[role=menuitem], button, li, div, span')].filter(e=>e.innerText && e.innerText.trim()==${JSON.stringify(item)}); const e=els[els.length-1]; if(!e) return false; e.click(); return true})()`);
}
export async function shot(c, f) {
  const s = await c.send("Page.captureScreenshot", { format: "png" });
  fs.writeFileSync(f, Buffer.from(s.result.data, "base64"));
}
export async function key(c, label, hold = 120, gap = 120) {
  // press an on-screen key by its aria-label/text via pointer events
  const ok = await c.evaluate(`(()=>{const b=[...document.querySelectorAll('button')].find(e=>(e.getAttribute('aria-label')||e.innerText||'').trim()==${JSON.stringify(label)}); if(!b) return false; const r=b.getBoundingClientRect(); window.__k=[r.x+r.width/2,r.y+r.height/2]; return window.__k})()`);
  if (!ok) throw new Error("no key " + label);
  const [x, y] = ok;
  await c.send("Input.dispatchMouseEvent", { type: "mousePressed", x, y, button: "left", clickCount: 1 });
  await sleep(hold);
  await c.send("Input.dispatchMouseEvent", { type: "mouseReleased", x, y, button: "left", clickCount: 1 });
  await sleep(gap);
}
export { sleep };
export async function clickSel(c, sel) {
  const r = await c.evaluate(`(()=>{const e=document.querySelector(${JSON.stringify(sel)}); if(!e) return null; e.scrollIntoView({block:'center'}); const r=e.getBoundingClientRect(); return [r.x+r.width/2,r.y+r.height/2]})()`);
  if (!r) return false;
  for (const type of ["mouseMoved", "mousePressed", "mouseReleased"])
    await c.send("Input.dispatchMouseEvent", { type, x: r[0], y: r[1], button: "left", clickCount: 1 });
  return true;
}
export async function loadProgram(c, path) {
  if (!(await c.evaluate(`!!document.querySelector('[data-calcu=item-load-program]')`))) {
    await clickText(c, "button", "File"); await sleep(300);
  }
  c.pendingFile = path;
  return clickSel(c, "[data-calcu=item-load-program]");
}
export async function dialogs(c) {
  return c.evaluate(`[...document.querySelectorAll('dialog, [role=dialog], [role=alertdialog]')].map(d=>d.innerText.slice(0,800)).join('\\n----\\n')`);
}
export async function lcd(c, f) {
  const url = await c.evaluate(`document.querySelector('canvas.calcu-lcd').toDataURL('image/png')`);
  fs.writeFileSync(f, Buffer.from(url.split(",")[1], "base64"));
}
