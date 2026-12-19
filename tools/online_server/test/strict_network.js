// Pretends to be a strict network between a game and the room server, for testing.
//
//   node strict_network.js <listen port> <server port> [--no-upgrade] [--sleep=<seconds>] [--cut-after=<seconds>]
//
// --no-upgrade   refuses every WebSocket upgrade, like a college or office proxy that only allows plain HTTPS
// --sleep=N      answers 503 for the first N seconds after the first request, like a free server waking up
// --cut-after=N  drops every open connection once, N seconds after start (a wifi hiccup)
"use strict";

const http = require("http");
const net = require("net");

const [listenPort, targetPort] = process.argv.slice(2, 4).map(Number);
const noUpgrade = process.argv.includes("--no-upgrade");
const sleepArg = process.argv.find((a) => a.startsWith("--sleep="));
const sleepS = sleepArg ? Number(sleepArg.split("=")[1]) : 0;
const cutArg = process.argv.find((a) => a.startsWith("--cut-after="));
const cutS = cutArg ? Number(cutArg.split("=")[1]) : 0;
let firstSeen = 0;
const sockets = new Set();

function asleep() {
  if (!sleepS) return false;
  if (!firstSeen) firstSeen = Date.now();
  return Date.now() - firstSeen < sleepS * 1000;
}

const server = http.createServer((req, res) => {
  if (asleep()) { res.writeHead(503, { "Content-Type": "text/plain" }); return res.end("waking up"); }
  const up = http.request({ host: "127.0.0.1", port: targetPort, method: req.method, path: req.url, headers: req.headers }, (r) => {
    res.writeHead(r.statusCode, r.headers);
    r.pipe(res);
  });
  up.on("error", () => { res.writeHead(502); res.end(); });
  req.pipe(up);
});

server.on("connection", (s) => { sockets.add(s); s.on("close", () => sockets.delete(s)); });

server.on("upgrade", (req, socket, head) => {
  if (noUpgrade || asleep()) {
    socket.write("HTTP/1.1 403 Forbidden\r\nConnection: close\r\n\r\n");
    return socket.destroy();
  }
  const up = net.connect(targetPort, "127.0.0.1", () => {
    let raw = `${req.method} ${req.url} HTTP/1.1\r\n`;
    for (let i = 0; i < req.rawHeaders.length; i += 2) raw += `${req.rawHeaders[i]}: ${req.rawHeaders[i + 1]}\r\n`;
    up.write(raw + "\r\n");
    if (head && head.length) up.write(head);
    socket.pipe(up).pipe(socket);
  });
  sockets.add(up);
  up.on("close", () => { sockets.delete(up); socket.destroy(); });
  up.on("error", () => socket.destroy());
  socket.on("error", () => up.destroy());
});

if (cutS) {
  setTimeout(() => {
    console.log(`strict network: cutting ${sockets.size} connections`);
    for (const s of sockets) s.destroy();
  }, cutS * 1000);
}

server.listen(listenPort, "127.0.0.1", () => console.log(`strict network on ${listenPort} -> ${targetPort}${noUpgrade ? " (no WebSockets)" : ""}${sleepS ? ` (asleep ${sleepS}s)` : ""}`));
