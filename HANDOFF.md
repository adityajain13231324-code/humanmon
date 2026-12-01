# HANDOFF — where HUMANMON stands (2026-12-01, simple version)

## Owner decisions (2026-12-01, after trying the first version)
The first version was too complex, so it was rebuilt Pokémon-style:
- **1 vs 1** battles (FireRed-style screen).
- **Uses per move** (like PP) instead of Energy.
- **Extras hidden for now:** Gauntlet Charge/Powers, passives and statuses. Add them back one at a time later.

The old 2v2 version is kept in `old_2v2_prototype/`. Godot ignores that folder.

## What works now
- **Arena:** pick a team (#1 fights first) and one of 5 fights: First Fight, Two Blots, Three Blots, Big Blot, and BOSS: Ink Warden.
- **Each turn, pick one:**
  - FIGHT: 4 short-named moves, each showing its uses left.
  - GUARD: half damage this turn, not two turns in a row.
  - TEAM: switch (this uses your turn).
  - GIVE UP.
- **The FIGHT menu** shows each move's Stone, uses left, power, and whether it's SUPER EFFECTIVE on the current enemy.
- **Messages** appear one at a time ("Iron Man used Laser!", "It's super effective!", "Smudge Blot took 105 damage."). Press Z or Enter to continue.
- **Stones:** ×2 / ×½ like Pokémon types, plus ×1.5 when a move matches its user's Stone. Plain moves always do normal damage.
- **Turn order:** switch, then Guard, then the faster fighter attacks first (on a tie, yours goes first).
- **After a knock-out:** the next enemy comes out, or you pick your next Humanmon.
- **Boss:** it "gathers power", and the game tells you to GUARD before its big attack.
- **No luck:** the same choices always give the same result.
- **Tests:** 143 rule checks and 30 UI checks pass. Screenshots are in `docs/screenshots/`.

## Not updated yet
`docs/IMPLEMENTATION_DECISIONS.md`, `docs/TEST_REPORT.md`, `docs/ART_HANDOFF.md`, `CLAUDE.md` and `Humanmon-Game-Plan.md` still describe the old 2v2 version. Update them next.

## Notes
- Balance is a placeholder. Example: the boss knocks out Iron Man in 2 turns, because Soul beats Mind.
- No Windows .exe: Godot's export templates aren't installed.
