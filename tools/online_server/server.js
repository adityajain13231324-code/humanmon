// HUMANMON room server.
//
// Friends join a room with a 4 letter code. Each game keeps its own story and save;
// this server only passes small messages between the players in a room (where they
// stand, each step they take, later battle moves and trades). It never runs the game.
//
// Two ways in, on the same port, so it works on strict networks (college wifi):
//   1. WebSocket at /ws          (fast; used whenever the network allows it)
//   2. HTTP long polling at /poll (plain HTTPS requests; for networks or proxies that
//      block WebSockets). Both kinds of player can share one room.
// Hosted behind HTTPS (Render gives it for free), both go over port 443 and TCP only,
// which is the one thing almost every network lets through.
//
// Run locally:  node server.js            (port 8080, or PORT)
// Test:         npm test
"use strict";

const http = require("http");
const crypto = require("crypto");
const { WebSocketServer } = require("ws");

const VERSION = 1;                 // protocol version; games with another number are told to update
const MAX_PLAYERS = 4;             // like Union Circle
const MAX_ROOMS = 500;
const ROOM_GRACE_MS = 10 * 60 * 1000;     // an empty room waits this long for its players to come back
const CLOSED_MEMORY_MS = 3 * 60 * 60 * 1000;
const MAX_MSG_BYTES = 4096;
const MAX_MSGS_PER_SEC = 40;       // running sends about 8 steps a second; plenty of headroom
const NAME_MAX = 12;
const CODE_LETTERS = "ABCDEFGHJKLMNPQRSTUVWXYZ";   // no I or O (they look like 1 and 0)
const CODE_LEN = 4;
const WS_IDLE_MS = 30000;          // a WebSocket player silent this long is dropped (games ping every 5 s)
const POLL_HOLD_MS = 20000;        // a long poll waits up to this long for news
const POLL_GONE_MS = 30000;        // a polling player who stops asking this long is dropped
const QUEUE_MAX = 400;             // messages kept for a polling player between polls

function now() { return Date.now(); }

function cleanName(n) {
  let s = typeof n === "string" ? n : "";
  s = s.replace(/[\u0000-\u001f\u007f<>]/g, "").trim().slice(0, NAME_MAX);
  return s || "Trainer";
}

function cleanCode(c) {
  return typeof c === "string" ? c.toUpperCase().replace(/[^A-Z]/g, "").slice(0, CODE_LEN) : "";
}

// Keeps a player's shared state small and plain (map, cell, facing, busy, look...).
function cleanState(s) {
  if (!s || typeof s !== "object" || Array.isArray(s)) return {};
  const out = {};
  for (const [k, v] of Object.entries(s)) {
    if (Object.keys(out).length >= 24) break;
    if (typeof k !== "string" || k.length > 24) continue;
    out[k] = v;
  }
  if (JSON.stringify(out).length > 2048) return {};
  return out;
}

class Hub {
  constructor(opts = {}) {
    this.rooms = new Map();        // code -> Set<Session>
    this.sessions = new Map();     // id -> Session
    this.log = opts.log || (() => {});
    this.random = opts.random || ((n) => crypto.randomInt(n));
    // An empty room stays open for a while, so a host whose connection is waking or reconnecting doesn't make a
    // friend's code fail as "no room" (playtest review, Dec 21 2026). Codes of rooms that did close are remembered
    // for a while too, so the friend hears "that room has closed" instead of "check the letters".
    this.graceMs = opts.graceMs ?? ROOM_GRACE_MS;
    this.emptySince = new Map();   // code -> time the room became empty
    this.closedCodes = new Map();  // code -> time the room closed
  }

  sweepRooms() {
    const t = now();
    for (const [code, since] of this.emptySince) {
      if (t - since >= this.graceMs) {
        this.emptySince.delete(code);
        const members = this.rooms.get(code);
        if (members && members.size === 0) {
          this.rooms.delete(code);
          this.closedCodes.set(code, t);
        }
      }
    }
    for (const [code, when] of this.closedCodes) if (t - when >= CLOSED_MEMORY_MS) this.closedCodes.delete(code);
  }

  newCode() {
    for (let tries = 0; tries < 200; tries++) {
      let c = "";
      for (let i = 0; i < CODE_LEN; i++) c += CODE_LETTERS[this.random(CODE_LETTERS.length)];
      if (!this.rooms.has(c)) return c;
    }
    return null;
  }

  add(session) {
    this.sessions.set(session.id, session);
    session.send({ t: "welcome", id: session.id, v: VERSION, transport: session.kind });
  }

  remove(session, why) {
    if (!this.sessions.has(session.id)) return;
    if (session.pending) session.flush();
    this.leaveRoom(session);
    this.sessions.delete(session.id);
    session.closed = true;
    this.log(`bye ${session.id} (${why})`);
  }

  peerInfo(s) { return { id: s.id, name: s.name, state: s.state }; }

  broadcast(room, from, msg) {
    const members = this.rooms.get(room);
    if (!members) return;
    for (const m of members) if (m !== from) m.send(msg);
  }

  leaveRoom(s) {
    if (!s.room) return;
    const code = s.room;
    const members = this.rooms.get(code);
    s.room = "";
    if (!members) return;
    members.delete(s);
    if (members.size === 0) {
      this.emptySince.set(code, now());
    } else {
      for (const m of members) m.send({ t: "peer_leave", id: s.id });
    }
  }

  // One message from a game. Returns nothing; replies go through session.send.
  handle(s, raw) {
    s.lastSeen = now();
    if (!s.allow()) return;   // too many messages: drop quietly
    let msg = raw;
    if (typeof raw === "string") {
      if (Buffer.byteLength(raw) > MAX_MSG_BYTES) return s.send({ t: "error", code: "too_big" });
      try { msg = JSON.parse(raw); } catch { return s.send({ t: "error", code: "bad_json" }); }
    }
    if (!msg || typeof msg !== "object") return;
    switch (msg.t) {
      case "ping":
        return s.send({ t: "pong" });
      case "join":
        return this.join(s, msg);
      case "leave":
        this.leaveRoom(s);
        return s.send({ t: "left" });
      case "state":
        if (!s.room) return;
        s.state = cleanState(msg.s);
        return this.broadcast(s.room, s, { t: "peer_state", id: s.id, s: s.state });
      case "say": {
        if (!s.room) return;
        const d = msg.d && typeof msg.d === "object" ? msg.d : {};
        const out = { t: "say", from: s.id, d };
        if (typeof msg.to === "string" && msg.to) {
          const target = this.sessions.get(msg.to);
          if (target && target.room === s.room && target !== s) target.send(out);
          return;
        }
        return this.broadcast(s.room, s, out);
      }
      default:
        return s.send({ t: "error", code: "unknown" });
    }
  }

  join(s, msg) {
    if (Number(msg.v) !== VERSION) return s.send({ t: "error", code: "version", need: VERSION });
    this.leaveRoom(s);
    s.name = cleanName(msg.name);
    s.state = cleanState(msg.s);
    this.sweepRooms();
    let code = cleanCode(msg.room);
    if (code === "") {
      if (this.rooms.size >= MAX_ROOMS) return s.send({ t: "error", code: "server_full" });
      code = this.newCode();
      if (!code) return s.send({ t: "error", code: "server_full" });
      this.rooms.set(code, new Set());
    } else if (code.length === CODE_LEN && !this.rooms.has(code) && msg.make === true && this.rooms.size < MAX_ROOMS) {
      // a game coming back after its connection dropped: it gets its old room code back, even if it was empty
      this.rooms.set(code, new Set());
    } else if (code.length !== CODE_LEN || !this.rooms.has(code)) {
      return s.send({ t: "error", code: this.closedCodes.has(code) ? "room_closed" : "no_room", room: code });
    }
    this.emptySince.delete(code);
    this.closedCodes.delete(code);
    const members = this.rooms.get(code);
    if (members.size >= MAX_PLAYERS) return s.send({ t: "error", code: "room_full", room: code });
    const peers = [...members].map((m) => this.peerInfo(m));
    members.add(s);
    s.room = code;
    s.send({ t: "joined", room: code, id: s.id, peers });
    this.broadcast(code, s, { t: "peer_join", ...this.peerInfo(s) });
    this.log(`${s.id} (${s.name}, ${s.kind}) joined ${code} [${members.size}]`);
  }

  sweep() {
    const t = now();
    for (const s of [...this.sessions.values()]) {
      if (s.kind === "ws" && t - s.lastSeen > WS_IDLE_MS) { s.close(); this.remove(s, "silent"); }
      if (s.kind === "poll" && !s.pending && t - s.lastSeen > POLL_GONE_MS) this.remove(s, "stopped polling");
    }
    this.sweepRooms();
  }

  stats() {
    let players = 0;
    for (const m of this.rooms.values()) players += m.size;
    return { rooms: this.rooms.size, players, connected: this.sessions.size };
  }
}

class Session {
  constructor(kind) {
    this.id = crypto.randomBytes(6).toString("hex");
    this.kind = kind;
    this.room = "";
    this.name = "Trainer";
    this.state = {};
    this.lastSeen = now();
    this.closed = false;
    this._window = now();
    this._count = 0;
  }
  allow() {
    const t = now();
    if (t - this._window >= 1000) { this._window = t; this._count = 0; }
    this._count += 1;
    return this._count <= MAX_MSGS_PER_SEC;
  }
  send() {}
  close() {}
}

class WsSession extends Session {
  constructor(ws) { super("ws"); this.ws = ws; }
  send(msg) {
    if (this.ws.readyState === 1) this.ws.send(JSON.stringify(msg));
  }
  close() { try { this.ws.close(); } catch { /* already gone */ } }
}

// A player on plain HTTP: messages wait in a queue until their next poll picks them up.
class PollSession extends Session {
  constructor() {
    super("poll");
    this.queue = [];
    this.pending = null;   // { res, timer }
  }
  send(msg) {
    if (this.closed) return;
    this.queue.push(msg);
    if (this.queue.length > QUEUE_MAX) this.queue.splice(0, this.queue.length - QUEUE_MAX);
    if (this.pending) this.flush();
  }
  flush() {
    if (!this.pending) return;
    const { res, timer } = this.pending;
    this.pending = null;
    clearTimeout(timer);
    this.lastSeen = now();
    sendJson(res, 200, { sid: this.id, msgs: this.queue.splice(0) });
  }
}

function corsHeaders() {
  return {
    "Access-Control-Allow-Origin": "*",
    "Access-Control-Allow-Methods": "GET, POST, OPTIONS",
    "Access-Control-Allow-Headers": "Content-Type",
    "Access-Control-Max-Age": "86400",
  };
}

function sendJson(res, code, body) {
  if (res.writableEnded) return;
  res.writeHead(code, { "Content-Type": "application/json", "Cache-Control": "no-store", ...corsHeaders() });
  res.end(JSON.stringify(body));
}

function readBody(req, limit, done) {
  let size = 0;
  const chunks = [];
  req.on("data", (c) => {
    size += c.length;
    if (size > limit) { req.destroy(); return; }
    chunks.push(c);
  });
  req.on("end", () => done(Buffer.concat(chunks).toString("utf8")));
  req.on("error", () => done(null));
}

// opts.noWebSocket: refuse WebSocket upgrades (used by the tests to act like a strict network).
function createServer(opts = {}) {
  const hub = new Hub({ log: opts.log });
  const started = now();

  const server = http.createServer((req, res) => {
    const url = (req.url || "/").split("?")[0];
    if (req.method === "OPTIONS") {
      // allow whatever headers the browser asks about (games and engines add their own)
      const asked = req.headers["access-control-request-headers"];
      const h = corsHeaders();
      if (asked) h["Access-Control-Allow-Headers"] = String(asked).slice(0, 500);
      res.writeHead(204, h);
      return res.end();
    }
    if (req.method === "GET" && (url === "/" || url === "/health")) {
      return sendJson(res, 200, { ok: true, game: "humanmon", v: VERSION, up_s: Math.round((now() - started) / 1000), ...hub.stats() });
    }
    if (req.method === "POST" && url === "/poll") {
      return readBody(req, 64 * 1024, (text) => {
        if (text === null) return sendJson(res, 400, { error: "bad_body" });
        let body;
        try { body = JSON.parse(text || "{}"); } catch { return sendJson(res, 400, { error: "bad_json" }); }
        let s = typeof body.sid === "string" ? hub.sessions.get(body.sid) : null;
        if (body.sid && (!s || s.kind !== "poll")) return sendJson(res, 410, { error: "gone" });
        if (!s) { s = new PollSession(); hub.add(s); }
        s.lastSeen = now();
        const msgs = Array.isArray(body.msgs) ? body.msgs.slice(0, 50) : [];
        for (const m of msgs) hub.handle(s, m);
        if (s.closed) return sendJson(res, 410, { error: "gone" });
        const wait = body.wait === false || body.wait === 0 ? 0 : POLL_HOLD_MS;
        if (s.queue.length > 0 || wait === 0) return sendJson(res, 200, { sid: s.id, msgs: s.queue.splice(0) });
        if (s.pending) s.flush();   // an older poll still open: answer it (empty) and keep the new one
        const timer = setTimeout(() => s.flush(), wait);
        s.pending = { res, timer };
        // res "close" fires when the player's connection drops before we answer (req "close" fires too early)
        res.on("close", () => {
          if (s.pending && s.pending.res === res) { clearTimeout(s.pending.timer); s.pending = null; }
        });
      });
    }
    sendJson(res, 404, { error: "not_found" });
  });

  const wss = new WebSocketServer({ noServer: true, maxPayload: MAX_MSG_BYTES });
  server.on("upgrade", (req, socket, head) => {
    const url = (req.url || "/").split("?")[0];
    if (opts.noWebSocket || (url !== "/ws" && url !== "/")) {
      socket.write("HTTP/1.1 403 Forbidden\r\nConnection: close\r\n\r\n");
      return socket.destroy();
    }
    wss.handleUpgrade(req, socket, head, (ws) => {
      const s = new WsSession(ws);
      hub.add(s);
      ws.on("message", (data, isBinary) => { if (!isBinary) hub.handle(s, data.toString("utf8")); });
      ws.on("close", () => hub.remove(s, "closed"));
      ws.on("error", () => hub.remove(s, "error"));
    });
  });

  const sweeper = setInterval(() => hub.sweep(), 5000);
  sweeper.unref();
  server.on("close", () => clearInterval(sweeper));
  server.hub = hub;
  return server;
}

module.exports = { createServer, Hub, VERSION, CODE_LETTERS, cleanName, cleanCode };

if (require.main === module) {
  const port = Number(process.env.PORT) || 8080;
  const quiet = process.argv.includes("--quiet");
  const server = createServer({
    noWebSocket: process.argv.includes("--no-websocket"),
    log: quiet ? undefined : (m) => console.log(new Date().toISOString(), m),
  });
  server.listen(port, () => console.log(`HUMANMON room server on port ${port}`));
}
