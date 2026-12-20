# Online play (friends on the same maps)

You and up to 3 friends walk the same maps, see each other, battle each other and trade heroes. Each of you keeps
your own story, team, bag and save. Nothing about the story is shared, so nobody can skip or break anyone else's
progress. Only the clock is shared: everyone in a room sees the host's day, time and weather.

## How to play

1. **Multiplayer** on the title screen (it explains how it works, then ENTER YOUR WORLD loads your story with
   the room open), or Esc menu, **ONLINE** (PLAY WITH FRIENDS) while playing.
2. One player picks **HOST A ROOM** and gets a 4 letter code (like `SUZY`).
3. The other picks **JOIN A ROOM** and types the code.
4. When you're on the same map you see each other walk, with the name over their head. A friend never blocks
   your way and never starts anything in your story. "..." over a friend means they're in a menu, talking or
   in a battle.
5. Click or tap a friend (anywhere on screen), or stand next to them and press Z: **WAVE / BATTLE / TRADE / CANCEL**.
   (A person or sign from your own story in front of you comes first for Z.) While you're in a room the corner
   shows `ONLINE  SUZY  2 players`.
6. **BATTLE** asks the friend; they get YES / NO. A friend battle is your team against theirs, each hero at its
   own level. Everyone may TRANSFORM once and fire an ULTIMATE; no items. GUARD and TEAM work as usual, and after
   a knock-out each player picks their own next hero. YIELD gives up (the friend wins); a friend who leaves the
   room loses. **Nothing in either save changes**: no XP, no lost HP, no used items. "Back to your world" returns
   you to where you stood.
7. **TRADE** asks the friend the same way. You each pick one hero from your team or your PC (a hero the friend
   already has is greyed out, since each hero exists once per save). Both see both offers; nothing swaps until
   both press CONFIRM on the same two heroes, and changing your pick takes both CONFIRMs back. The hero you get
   takes the exact slot of the hero you gave (same team slot, or same PC box slot), with its level, XP and four
   moves, at full HP, so a team never overflows or empties. The game saves straight after. CANCEL, or a friend
   leaving, trades nothing.

A request runs out after 30 s. The asker's game starts only when the other side said YES and the asker answered
`vs_go`; a YES to an old request gets `vs_gone`. A friend in a menu sees the question when they close it; a friend
not on a map answers "away" by itself. Both asking at once: the lower player id keeps its request.

The free server naps after 15 minutes with nobody online and takes about a minute to wake. The game starts
waking it the moment the game opens (and again when an online menu opens), and waits up to 150 s, counting the
seconds on screen.

## Friend battles (how they stay in step)

`scripts/battle/versus_battle.gd` holds the rules and one turn; `scripts/net/versus_link.gd` runs one battle over
the room. Lockstep: both games keep the same "canon" battle (the challenger is side 0), each player's pick is
sent with `say` (`vs_in`, step number, pick, checksum), and when a game has every pick for a step it plays the
step itself. Same seed, same picks, same code: same result. Each screen shows its own turned-around copy (you
are always bottom left). Ties in speed go by a coin from the seed, never to the host. Challenge messages:
`vs_ask` (version, game data fingerprint, team, seed), `vs_yes` (team), `vs_no` (busy, version, team, no),
`vs_quit`. Two games only battle when the hero and move lists match (`content_version`).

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
- `scripts/net/online_screen.gd`: `OnlineScreen`, the PLAY WITH FRIENDS box from the Esc menu, and the title
  screen's MULTIPLAYER box (`lobby = true`).
- `scripts/battle/versus_battle.gd`, `scripts/net/versus_link.gd`: friend battles.
- `scripts/game/trade.gd` (the swap in the save), `scripts/net/trade_screen.gd` (the TRADE screen): trading.
- `scripts/game/world_time.gd`: the shared room clock (`WorldTime.share`, set by `OnlineLayer.sync_clock`).
- `data/online.json`: the server address.
- `--save-file=name` after `--` makes the game use `user://name.json` (main.gd), for a second window.

## Tests

All need Node.js.

- `cd tools/online_server && npm install && npm test`: the server (9 tests).
- `"$G" --headless --path . -s res://tests/online_test.gd`: two connections through the real server, including a
  pretend college network that blocks WebSockets, a sleeping server and a wifi drop (25 checks).
- `"$G" --headless --path . -s res://tests/online_overworld_test.gd`: a friend on the real town map, Z and
  clicking a friend open WAVE / BATTLE / TRADE, shared day, time and weather (49 checks).
- `"$G" --headless --path . -s res://tests/versus_test.gd`: friend battles. 40 random battles played on two
  copies must always agree, then whole battles, giving up and leaving over the real server, then the real
  battle screen plays one to the end and the save is unchanged, and every request path (63 checks).
- `"$G" --headless --path . -s res://tests/trade_test.gd`: the swap (team slot, PC slot, only hero, no
  duplicates), then whole trades over the real server: confirm, changed offers, cancel, friend leaving (33 checks).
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

A trade centre building, as in the plan doc. Trades work anywhere for now.

Known edge: the swap happens on each side when it sees both CONFIRMs. If a game is closed in the exact moment
between the two CONFIRM messages, one side may have swapped and the other not. Nothing is ever duplicated or lost
inside one save.
