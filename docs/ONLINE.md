# Online play (friends on the same maps)

You and up to 3 friends walk the same maps and see each other. Each of you keeps your own story, team, bag and
save. Nothing about the story is shared, so nobody can skip or break anyone else's progress. Battles and trading
with friends come later (see the plan doc "HUMANMON multiplayer plan").

## How to play

1. Esc menu, **ONLINE** (PLAY WITH FRIENDS).
2. One player picks **HOST A ROOM** and gets a 4 letter code (like `SUZY`).
3. The other picks **JOIN A ROOM** and types the code.
4. When you're on the same map you see each other walk, with the name over their head. A friend never blocks
   your way and never starts anything in your story. "..." over a friend means they're in a menu, talking or
   in a battle.
5. Face a friend and press Z to wave. They see it over your head too. (A person or sign from your own story
   in that spot comes first.) While you're in a room the corner shows `ONLINE  SUZY  2 players`.

The first connection of the day can take up to a minute while the free server wakes up. The screen says so.

## Strict wifi (college, hostel, office)

It is built for this. Everything goes over normal HTTPS on port 443 (the same as any website), TCP only, no
UDP and no odd ports. It first tries a WebSocket (fast). If the network or a proxy blocks WebSockets, it
switches by itself to plain HTTPS requests ("safe mode for strict wifi" on the ONLINE screen). Both kinds of
player can be in one room. If the wifi drops for a moment, the game reconnects to the same room by itself.

If it still can't connect: open any website in a browser first. Many college networks need you to sign in on a
wifi page before anything else works.

## The server

`tools/online_server/server.js` (Node.js, one file). It only passes small messages between players in a room
(where they stand, each step, name, look). It never runs the game and keeps nothing after a room empties.

The game finds the server in this order: `--online-server=URL` after `--` on the command line, the
`HUMANMON_SERVER` environment variable, `?server=URL` on the web page, then `"server"` in `data/online.json`.
Empty means online play is off and the ONLINE screen says so.

### The live server

Running on Render (free plan, Singapore) at `https://humanmon-online.onrender.com`, set up from `render.yaml`
on Dec 20 2026. It deploys from `main` and only redeploys when files in `tools/online_server/` change.
`data/online.json` points the game at it. `/` and `/health` answer with the number of rooms and players. The game wakes the server with `/`, because Brave's shields block requests to another site's `/health`.

Free plan limits: it sleeps after 15 minutes with nobody connected and takes about a minute to wake. 750 free
hours a month are shared by every free service in the Render workspace.

### Try it on one PC

Double-click `Play-Online-Test.bat` (needs Node.js from nodejs.org). It starts the server and opens two game
windows. The second window plays from its own save (`online_friend.json`), so your real save is safe.

## Files

- `tools/online_server/server.js`: the room server. `render.yaml`: Render setup.
- `scripts/net/online_client.gd`: `OnlineClient`, the connection (WebSocket, then HTTPS polling, waking,
  reconnecting). One copy under the scene tree's root: `OnlineClient.shared()`.
- `scripts/net/online_layer.gd`: `OnlineLayer`, friends on the current map (mounted by the overworld screen).
- `scripts/net/online_screen.gd`: `OnlineScreen`, the PLAY WITH FRIENDS box from the Esc menu.
- `data/online.json`: the server address.
- `--save-file=name` after `--` makes the game use `user://name.json` (main.gd), for a second window.

## Tests

All need Node.js.

- `cd tools/online_server && npm install && npm test`: the server (9 tests).
- `"$G" --headless --path . -s res://tests/online_test.gd`: two connections through the real server, including a
  pretend college network that blocks WebSockets, a sleeping server and a wifi drop (25 checks).
- `"$G" --headless --path . -s res://tests/online_overworld_test.gd`: a friend on the real town map (31 checks).
  Without `--headless` it saves a picture to `user://online_friend.png`.
- `GODOT="$G" bash tools/online_server/test/two_games.sh`: two separate copies of the game, one on "home wifi"
  and one behind the pretend strict network, each checking the other ends up where they really are.
  `--window` saves a picture from each.

The pretend networks are `tools/online_server/test/strict_network.js` (`--no-upgrade` blocks WebSockets,
`--sleep=N` acts like a waking server, `--cut-after=N` drops every connection once).

## What's shared (protocol version 1)

Messages are small JSON. To the server: `join` (room code or "" for a new room, name, state), `state` (map, cell,
facing, busy, look), `say` (steps: map, from, to, direction, ticks, hop), `leave`, `ping`. From the server:
`welcome`, `joined` (code and everyone's state), `peer_join`, `peer_leave`, `peer_state`, `say`, `error`
(`no_room`, `room_full`, `version`, `server_full`).

## Next

The look from the character creator goes in `story["look"]` and is already sent with your state; the friend's
ghost should use it instead of the tinted default sprite once the creator lands. Then PvP battles (lockstep: both
games run the same seeded battle and only send moves) and the trade centre, as in the plan doc.
