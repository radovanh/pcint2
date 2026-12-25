// Minimal DevTools-protocol client (Node 22+: built-in fetch and WebSocket). The browser must run with
// --remote-debugging-port=9333.
export async function connect(urlMatch) {
  const list = await (await fetch("http://127.0.0.1:9333/json")).json();
  const pages = list.filter(x => x.type === "page");
  let t = pages.find(x => urlMatch && x.url.includes(urlMatch)) ||
          pages.find(x => !/^(edge|chrome|devtools):/.test(x.url)) || pages[0];
  const ws = new WebSocket(t.webSocketDebuggerUrl);
  await new Promise(r => ws.addEventListener("open", r));
  let id = 0; const pend = new Map(); const handlers = [];
  ws.addEventListener("message", ev => {
    const m = JSON.parse(ev.data);
    if (m.id && pend.has(m.id)) { pend.get(m.id)(m); pend.delete(m.id); }
    else handlers.forEach(h => h(m));
  });
  const send = (method, params = {}) => new Promise(r => { const i = ++id; pend.set(i, r); ws.send(JSON.stringify({ id: i, method, params })); });
  const evaluate = async (expr) => {
    const r = await send("Runtime.evaluate", { expression: expr, awaitPromise: true, returnByValue: true });
    if (r.result?.exceptionDetails) throw new Error(JSON.stringify(r.result.exceptionDetails).slice(0, 500));
    return r.result?.result?.value;
  };
  return { send, evaluate, on: h => handlers.push(h), close: () => ws.close() };
}
export const sleep = ms => new Promise(r => setTimeout(r, ms));
