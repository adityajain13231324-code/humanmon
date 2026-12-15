# The Pagoda Trial and better Kogane rooms: the plan

Written 2026-12-15 as the plan, before building. **It has since been built** on branch `claude/pagoda-trial`.
What changed from this plan while building (lower fight levels after a climb simulation, no paid inn rest, no bell token,
no rematch climbs) is written down in `docs/IMPLEMENTATION_DECISIONS.md`, section "The Pagoda Trial and the Kogane rooms".
The Gemini prompts for every picture and sound below are in `docs/GEMINI_ASSET_PROMPTS_10.txt`.

---

## Part 1: Kogane interiors (where they stand today)

| Building | Can you go in? | How it looks |
|---|---|---|
| Clinic, tea stall | Yes | Good: these are your Gemini room pictures |
| Mart | Yes | OK: drawn by code |
| Houses 1, 3 and 10 | Yes | Plain: drawn by code, mostly empty tatami floor |
| Inn, mill, dojo, bathhouse, shrine, 9 other houses | No (locked) | n/a |

**Why the homes look plain:** they were drawn by code as a stopgap. The clinic and tea stall look rich because
they are full-room pictures from Gemini. So the fix is the same route: one Gemini picture per room.

**What to do:**
1. **Replace the 3 homes** with Gemini rooms, each with its own character (prompts 1-3):
   - House 1: an old couple and their cat; a sunny window seat.
   - House 3: a family kitchen with a clay stove and a big table.
   - House 10: a lantern maker's workshop with paper lanterns drying.
2. **Open 4 more buildings that matter for the game** (prompts 4-7):
   - **The Inn:** rest here to heal (like a Center, for a small fee), and the innkeeper hints about the Pagoda.
   - **The Dojo:** two dojo trainers to battle and a dojo master. Good for levelling before the Pagoda.
   - **The Bathhouse:** the front room only. Townsfolk chat; a soak heals your team once a day.
   - **The Shrine hall:** the monk who gives you permission to climb the Pagoda (see Part 2).
3. **The other 9 houses stay locked** with a friendly line ("Nobody's home right now."). Fourteen near-empty rooms
   would feel worse than a few full ones. Open more later only when each one has something to do in it.

**How each room goes in without errors** (same steps used for the clinic):
- The picture is turned into a room map at 32 pixels per tile. The walk grid (where you can step) is drawn
  by hand on top of the picture, then a test checks every spot can be reached from the door.
- The door is always at the bottom centre, 2 tiles wide, so leaving drops you outside the drawn door.
- Every room is filmed in the game and looked at before it's merged.

---

## Part 2: The Pagoda Trial (your tower idea, worked out)

### The idea in one line
The five-storey pagoda behind Kogane's shrine is a **trial tower**. You climb it floor by floor, beating one
guardian hero on each floor. You can't catch them. On the roof waits the final hero: **beat them and they
join your team.** Once you start, you must finish. Leave or lose, and next time you start again from the
first floor.

### Name
**The Pagoda Trial** (the tower: "the Kogane Pagoda"). You can rename it.

### When it opens
After you beat the Ink Warden (the end of Chapter 1's main story). The monk in the Shrine hall gives you
the Pagoda's bell token. Before that, the Pagoda door is closed and the monk says "Not yet."
*Your call:* open it earlier (after Kaito) if you want it to be part of the main path.

### Six floors, six Stones
Each floor belongs to one of the six Stones, so the climb tests your whole team, not one strong hero.
Each floor's lanterns, banners and floor pattern glow in that Stone's colour.

| Floor | Hall | Stone (colour) | Guardian (can't be caught) | Level |
|---|---|---|---|---|
| 1 | Hall of Stone | Power (purple) | Hulk | 14 |
| 2 | Hall of Distance | Space (blue) | Boba Fett | 15 |
| 3 | Hall of Mirrors | Reality (red) | Loki | 16 |
| 4 | Hall of Embers | Soul (orange) | Darth Vader | 17 |
| 5 | Hall of Still Water | Mind (yellow) | Itachi * | 18 |
| Roof | The Sky Platform | Time (green) | **Minato: the final hero, joins you** | 20 |

All of these heroes already have full battle art and moves, so no new battle art is needed.
\* Itachi is also the rare wild hero in the new Bamboo Grove. If you'd rather the tower used someone else on
floor 5, the other Mind heroes are Kakashi or the Joker.

**Why Minato for the final:** he fits a Japanese-style tower, he has a real ULTIMATE move, he isn't anyone's
trust test or wild hero yet, and his speed makes a memorable last fight. *Your call:* Madara or Gojo instead.

### How a climb goes, step by step
1. **The door.** At the Pagoda door the keeper (a monk) explains the rules once, then asks:
   *"Once you begin, you climb until you win or fall. Begin?"* Yes / No.
   The game saves just before you go in, so a crash can never cost you more than this climb.
2. **Each floor** is one short room (no maze): you walk in, the guardian is in the middle, the stairs up are
   behind them and closed by a rope. A floor banner shows for 2 seconds: "Floor 2: Hall of Distance".
3. **The fight.** Walk up to the guardian, a short line, then the battle. It works like a trainer battle:
   a Stone thrown at a guardian is refused ("This guardian answers to the Pagoda, not to your Stone."),
   and nothing happens to your Stones.
4. **Win:** the guardian bows, the rope drops, the stairs up open, and a lantern lights on the climb meter
   (6 small lanterns in the corner of the screen). Your team keeps its damage: **no healing between floors.**
5. **The one heal.** On floor 5, after you beat its guardian, the keeper waits by the stairs with tea:
   *"Rest. The roof is above us."* Your whole team is healed fully once (HP and move uses).
   This happens **once per climb**, only there.
6. **The roof.** A short scene (wind, the town far below), the final hero speaks, then the battle.
   - **Win:** Minato joins your team (or goes to the storage box if your team is full), at level 20.
     The keeper gives a prize (money and a rare item) and you're walked back down to the door.
   - **Lose:** you wake at the Pagoda door with your team healed. No money lost. The climb resets to floor 1.
7. **Leaving early.** The stairs down on any floor ask: *"Leave the Pagoda? Your climb will start again from
   the first floor."* Yes takes you outside; your team is not healed by leaving.

### Your items during a climb
**Suggested:** you may use items from your bag in battle (potions, cures), but there is no shop or Center
inside. That makes the climb about planning, not about luck. *Your call:* no items at all, for a harder mode.

### After you win
- Minato is in your team. He can't appear again.
- The Pagoda stays open for **rematch climbs**: same floors, guardians 5 levels higher, and a prize of money
  each time. The roof then holds a "mirror" of your own strongest hero instead of Minato.
  (This is a suggestion for later, not needed for the first version.)

### Safety rules so nothing breaks or feels wrong
These are rules the code must follow; each one gets its own automatic test.
- **No saving inside.** The menu's SAVE shows "You can't save during the climb." The game saved at the door.
- **Quit or crash mid-climb:** when you load, you're standing outside the Pagoda door and the climb is reset.
  The free heal and the final hero can't be gained twice by reloading.
- **No stuck states:** the stairs up only open after a win; the stairs down always work; losing always
  returns you to the door. Every floor's walk grid is checked so you can always reach the guardian and both
  stairs.
- **No wild heroes** appear inside the Pagoda. No other people wander in the way.
- **The final hero joins only once,** even if the battle is replayed by a bug or a reload.
- **The rest of the game is untouched:** if anything about the Pagoda fails to load, Kogane still works and
  the door just stays shut.
- **Reduced Motion** and every existing setting work inside the tower (banner and lantern effects respect them).

### What it needs (who makes what)
- **You (Gemini):** pictures and sounds from `docs/GEMINI_ASSET_PROMPTS_10.txt`:
  the five-storey Pagoda, five floor rooms, the roof, two battle backgrounds, the floor banner plaque, the
  climb lanterns icon, the keeper's portrait, plus music and sounds.
- **Claude:** the floor maps from your pictures, the climb rules, the door/keeper/rest scenes, the climb meter,
  the save and reload rules, the guardians' battle setups, tests, and filming every floor.
- **Until your pictures arrive** Claude can build and test the whole climb with simple placeholder rooms,
  then swap your pictures in. Nothing changes for the player except the look.

---

## Part 3: Build order (so nothing breaks along the way)

Each step is its own branch, checked with the full test run before it's merged, and filmed in the game.

1. **Kogane homes 1, 3, 10** with the new Gemini rooms (needs prompts 1-3). Small and safe; a good first step.
2. **Inn, dojo, bathhouse, shrine hall** (needs prompts 4-7). Adds the inn heal, the dojo trainers and the monk.
3. **The Pagoda climb rules with placeholder rooms:** the start question, floors, guardians, the one heal,
   lose/leave reset, save and reload rules, the final hero joining. Tests for every rule in "Safety rules".
4. **Swap in your Pagoda pictures** (needs prompts 8-16): the new five-storey outside, the floor rooms, the
   roof, the backgrounds, banner and lantern icons.
5. **Music and sounds** (prompts 17-22), then a balance run: can a sensible level 15-16 team finish the climb
   with some items? Tune the guardian levels if not.

## Decisions only you can make
1. Does the Pagoda open after the Ink Warden (suggested) or earlier, after Kaito?
2. The final hero: Minato (suggested), Madara or Gojo?
3. Floor 5's guardian: Itachi (suggested), Kakashi or the Joker?
4. Items allowed during a climb (suggested) or not?
5. Which 4 buildings to open first: Inn, Dojo, Bathhouse, Shrine hall (suggested)?
