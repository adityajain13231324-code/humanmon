// Tests for the HUMANMON room server: WebSocket players, polling players, and both in one room.
"use strict";

const test = require("node:test");
const assert = require("node:assert");
const WebSocket = require("ws");
const { createServer, Hub, VERSION } = require("../server.js");

function start(opts = {}) {
  return new Promise((resolve) => {
    const server = createServer(opts);
    server.listen(0, "127.0.0.1", () => resolve({ server, port: server.address().port }));
  });
}

function stop(server) {
  return new Promise((resolve) => { server.closeAllConnections?.(); server.close(() => resolve()); });
}

// A tiny WebSocket player that collects every message.
function wsPlayer(port) {
  return new Promise((resolve, reject) => {
    const ws = new WebSocket(`ws://127.0.0.1:${port}/ws`);
    const inbox = [];
    const waiters = [];
    ws.on("message", (d) => {
      const m = JSON.parse(d.toString());
      inbox.push(m);
      for (const w of [...waiters]) if (w.pred(m)) { waiters.splice(waiters.indexOf(w), 1); w.resolve(m); }
    });
    ws.on("error", reject);
    const p = {
      ws, inbox,
      send: (m) => ws.send(JSON.stringify(m)),
      next: (pred, ms = 3000) => {
        const found = inbox.find(pred);
        if (found) { inbox.splice(inbox.indexOf(found), 1); return Promise.resolve(found); }
        return new Promise((res, rej) => {
          const w = { pred, resolve: (m) => { clearTimeout(timer); inbox.splice(inbox.indexOf(m), 1); res(m); } };
          const timer = setTimeout(() => { waiters.splice(waiters.indexOf(w), 1); rej(new Error("timeout waiting")); }, ms);
          waiters.push(w);
        });
      },
      close: () => ws.close(),
    };
    ws.on("open", () => resolve(p));
  });
}

async function post(port, body) {
  const r = await fetch(`http://127.0.0.1:${port}/poll`, {
    method: "POST", headers: { "Content-Type": "application/json" }, body: JSON.stringify(body),
  });
  return { status: r.status, body: await r.json() };
}

// A polling player: sends with wait=0, receives by long polling.
async function pollPlayer(port) {
  const first = await post(port, { wait: 0 });
  const sid = first.body.sid;
  const inbox = [...first.body.msgs];
  return {
    sid, inbox,
    send: async (m) => { const r = await post(port, { sid, msgs: [m], wait: 0 }); inbox.push(...r.body.msgs); return r; },
    poll: async () => { const r = await post(port, { sid }); inbox.push(...r.body.msgs); return r; },
    next: async (pred, tries = 4) => {
      for (let i = 0; i <= tries; i++) {
        const found = inbox.find(pred);
        if (found) { inbox.splice(inbox.indexOf(found), 1); return found; }
        if (i < tries) await post(port, { sid }).then((r) => inbox.push(...r.body.msgs));
      }
      throw new Error("not received");
    },
  };
}

test("health check answers with the game name", async () => {
  const { server, port } = await start();
  const r = await fetch(`http://127.0.0.1:${port}/health`);
  const j = await r.json();
  assert.equal(j.ok, true);
  assert.equal(j.game, "humanmon");
  assert.equal(r.headers.get("access-control-allow-origin"), "*");
  await stop(server);
});

test("host a room, a friend joins with the code, steps pass between them", async () => {
  const { server, port } = await start();
  const a = await wsPlayer(port);
  const b = await wsPlayer(port);
  await a.next((m) => m.t === "welcome");
  await b.next((m) => m.t === "welcome");
  a.send({ t: "join", v: VERSION, room: "", name: "Adi", s: { map: "hopewell_town", cell: [8, 19] } });
  const joined = await a.next((m) => m.t === "joined");
  assert.match(joined.room, /^[A-HJ-NP-Z]{4}$/);
  assert.deepEqual(joined.peers, []);
  b.send({ t: "join", v: VERSION, room: joined.room.toLowerCase(), name: "Friend", s: { map: "lab" } });
  const bj = await b.next((m) => m.t === "joined");
  assert.equal(bj.peers.length, 1);
  assert.equal(bj.peers[0].name, "Adi");
  assert.deepEqual(bj.peers[0].state.cell, [8, 19]);
  const pj = await a.next((m) => m.t === "peer_join");
  assert.equal(pj.name, "Friend");
  b.send({ t: "say", d: { k: "step", to: [9, 19], dir: "right" } });
  const say = await a.next((m) => m.t === "say");
  assert.equal(say.from, bj.id);
  assert.deepEqual(say.d.to, [9, 19]);
  b.send({ t: "state", s: { map: "hopewell_town", cell: [9, 19] } });
  const st = await a.next((m) => m.t === "peer_state");
  assert.equal(st.s.map, "hopewell_town");
  b.close();
  const left = await a.next((m) => m.t === "peer_leave");
  assert.equal(left.id, bj.id);
  a.close();
  await stop(server);
});

test("wrong codes, full rooms and old versions get clear errors", async () => {
  const { server, port } = await start();
  const host = await wsPlayer(port);
  host.send({ t: "join", v: VERSION, room: "", name: "Host" });
  const { room } = await host.next((m) => m.t === "joined");
  const lost = await wsPlayer(port);
  lost.send({ t: "join", v: VERSION, room: "ZZZZ", name: "X" });
  assert.equal((await lost.next((m) => m.t === "error")).code, "no_room");
  lost.send({ t: "join", v: 999, room, name: "X" });
  assert.equal((await lost.next((m) => m.t === "error")).code, "version");
  const others = [];
  for (let i = 0; i < 3; i++) {
    const p = await wsPlayer(port);
    p.send({ t: "join", v: VERSION, room, name: "P" + i });
    await p.next((m) => m.t === "joined");
    others.push(p);
  }
  lost.send({ t: "join", v: VERSION, room, name: "Fifth" });
  assert.equal((await lost.next((m) => m.t === "error")).code, "room_full");
  for (const p of [host, lost, ...others]) p.close();
  await stop(server);
});

test("names are cleaned and kept short", async () => {
  const { server, port } = await start();
  const a = await wsPlayer(port);
  a.send({ t: "join", v: VERSION, room: "", name: "<b>VeryLongName1234567</b>" });
  const { room } = await a.next((m) => m.t === "joined");
  const b = await wsPlayer(port);
  b.send({ t: "join", v: VERSION, room, name: "" });
  const bj = await b.next((m) => m.t === "joined");
  assert.ok(bj.peers[0].name.length <= 12);
  assert.ok(!bj.peers[0].name.includes("<"));
  assert.equal((await a.next((m) => m.t === "peer_join")).name, "Trainer");
  a.close(); b.close();
  await stop(server);
});

test("a polling player (WebSockets blocked) plays in the same room as a WebSocket player", async () => {
  const { server, port } = await start();
  const ws = await wsPlayer(port);
  ws.send({ t: "join", v: VERSION, room: "", name: "OnWifi", s: { map: "route1" } });
  const { room } = await ws.next((m) => m.t === "joined");
  const pl = await pollPlayer(port);
  assert.ok(pl.inbox.some((m) => m.t === "welcome" && m.transport === "poll"));
  await pl.send({ t: "join", v: VERSION, room, name: "OnCollege", s: { map: "route1", cell: [3, 4] } });
  const pj = await pl.next((m) => m.t === "joined");
  assert.equal(pj.peers[0].name, "OnWifi");
  assert.equal((await ws.next((m) => m.t === "peer_join")).name, "OnCollege");
  // WebSocket -> poll: the long poll is answered as soon as the message arrives
  const waiting = post(port, { sid: pl.sid });
  await new Promise((r) => setTimeout(r, 100));
  const t0 = Date.now();
  ws.send({ t: "say", d: { k: "step", to: [4, 4] } });
  const got = await waiting;
  assert.ok(Date.now() - t0 < 2000, "long poll should return quickly");
  assert.ok(got.body.msgs.some((m) => m.t === "say" && m.d.to[0] === 4));
  // poll -> WebSocket
  await pl.send({ t: "say", d: { k: "step", to: [5, 4] } });
  const say = await ws.next((m) => m.t === "say");
  assert.deepEqual(say.d.to, [5, 4]);
  ws.close();
  await stop(server);
});

test("a server that refuses WebSockets still serves polling (strict network)", async () => {
  const { server, port } = await start({ noWebSocket: true });
  await assert.rejects(wsPlayer(port));
  const pl = await pollPlayer(port);
  await pl.send({ t: "join", v: VERSION, room: "", name: "Strict" });
  const j = await pl.next((m) => m.t === "joined");
  assert.equal(j.room.length, 4);
  await stop(server);
});

test("an unknown poll session is told it is gone", async () => {
  const { server, port } = await start();
  const r = await post(port, { sid: "nope" });
  assert.equal(r.status, 410);
  await stop(server);
});

test("flooding is cut off without crashing the room", async () => {
  const { server, port } = await start();
  const a = await wsPlayer(port);
  a.send({ t: "join", v: VERSION, room: "", name: "A" });
  const { room } = await a.next((m) => m.t === "joined");
  const b = await wsPlayer(port);
  b.send({ t: "join", v: VERSION, room, name: "B" });
  await b.next((m) => m.t === "joined");
  for (let i = 0; i < 200; i++) b.send({ t: "say", d: { i } });
  await new Promise((r) => setTimeout(r, 400));
  const got = a.inbox.filter((m) => m.t === "say").length;
  assert.ok(got > 0 && got <= 40, `got ${got}`);
  a.close(); b.close();
  await stop(server);
});

test("a game that lost its connection gets its room code back", async () => {
  const { server, port } = await start();
  const a = await wsPlayer(port);
  a.send({ t: "join", v: VERSION, room: "", name: "A" });
  const { room } = await a.next((m) => m.t === "joined");
  a.close();
  await new Promise((r) => setTimeout(r, 100));
  const again = await wsPlayer(port);
  again.send({ t: "join", v: VERSION, room, name: "A" });
  assert.equal((await again.next((m) => m.t === "joined")).room, room, "an empty room stays open for a while");
  again.close();
  await stop(server);
});

test("an empty room waits for its host, then closes with its own message", () => {
  const hub = new Hub({ graceMs: 0 });
  const sent = [];
  const mk = (id) => ({ id, kind: "ws", room: "", send: (m) => sent.push([id, m]), allow: () => true });
  const a = mk("a");
  hub.add(a);
  hub.join(a, { v: VERSION, room: "", name: "A" });
  const room = sent.find(([, m]) => m.t === "joined")[1].room;
  hub.leaveRoom(a);
  const b = mk("b");
  hub.add(b);
  hub.join(b, { v: VERSION, room, name: "B" });
  assert.equal(sent.filter(([id, m]) => id === "b" && m.t === "error").pop()[1].code, "room_closed");
  hub.join(b, { v: VERSION, room: "ZZZZ", name: "B" });
  assert.equal(sent.filter(([id, m]) => id === "b" && m.t === "error").pop()[1].code, "no_room");
});

test("a browser preflight may ask for any header", async () => {
  const { server, port } = await start();
  const r = await fetch(`http://127.0.0.1:${port}/`, { method: "OPTIONS", headers: { "Access-Control-Request-Method": "GET", "Access-Control-Request-Headers": "cache-control,x-godot" } });
  assert.equal(r.status, 204);
  assert.equal(r.headers.get("access-control-allow-headers"), "cache-control,x-godot");
  await stop(server);
});
