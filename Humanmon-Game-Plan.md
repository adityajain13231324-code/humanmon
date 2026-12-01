# HUMANMON: Game Plan
*A six-Stone, character-collecting pixel RPG in the style of Pokémon FireRed. Planning document v2, 1 December 2026: name, story, gauntlet and starters updated.*

> **Note (2026-12-01):** battles are now 1 vs 1 with uses per move, and levels/move unlocks replace the shared Gauntlet Rank. Where they differ, `docs/PLAN_V2.md` wins.


---

## 0. Project setup, and a note on rights

**Project setup (confirmed 1 Dec 2026).**

| Setup | Value | What it means for the plan |
|---|---|---|
| Code | You don't code. Claude writes all the code in Godot 4 (GDScript). You play, test and make the design calls | The engine stays Godot. Every system must be easy to check just by playing |
| Art | AI-generated (ChatGPT or Gemini), then cleaned into true pixel art with a script | Each character gets one battle pose, one attack pose and a portrait. Movement comes from code effects, not hand-drawn frames |
| Style | The look of Pokémon FireRed (GBA era), with original art | See section 9 |
| Platform | PC only | No web or mobile work |
| Release | Private project, no publishing | See the rights note below |
| Schedule | No target date | Effort ranges are a guide only. They were written for someone coding by hand, so programming time will be much lower with Claude writing the code. Art and playtesting become most of the work |

**Private crossover prototype vs. public release (not legal advice).**
- Iron Man, Goku, Link, Darth Vader, and the others are copyrighted characters and trademarks owned by different companies. The **Infinity Gauntlet and Infinity Stones are Marvel properties too.** Drawing your own sprites, giving the game away for free, or calling it a "fan game" **does not give you permission** to use them. Rights holders have shut down free fan games before, and Nintendo has done so repeatedly.
- **A private prototype** (just you and a few testers, never distributed publicly, never monetized) is the realistic scope for the crossover version as written. Even sharing a public download link or itch.io page counts as distribution.
- **A public release** needs either licenses (not realistic for a solo developer across 15 rights holders) or an **original-IP conversion**: original characters filling the same roster slots, a renamed Gauntlet and Stones (for example "the Sixfold Gauntlet" and "Sigils"), and original names everywhere.
- **The name and the look:** "Humanmon" and the FireRed style deliberately mirror Pokémon. That's fine for a private project, but both would also need to change for any public release.
- **This plan is built so that conversion is cheap.** All systems (the Stone wheel, Trust Trials, Gauntlet Powers, intents) are original. The main antagonist (the Unwritten), the hub, the regions, the enemy Blots, and the mentor are original. Every character is a data entry plus a sprite sheet. Converting means replacing roster data and art. No systems change.

---

## 1. Game identity

### Pitch
*Every kid has wished their heroes were real. One night in quiet Hopewell Town, a boy makes that wish on a falling star, and wakes up wearing a strange gauntlet set with six empty stones. Heroes and villains from movies, comics, anime and games are appearing across the region as **Humanmons**: real, but fragile, and fading unless a stone anchors them. At Professor Hale's lab he picks his first partner: **Iron Man, Captain America or Thor**. Then he sets out to earn Spider-Man's trust, strike a wary bargain with Loki, free a corrupted Darth Vader, and fill all six stones with a team of his own. But his wish opened a door for more than heroes. A story-eating darkness called the Unwritten slipped through too. Every battle is a readable tactical puzzle: you see what the enemy will do next, you know exactly how hard each attack lands, and the Stone wheel decides who hits whom hardest.*

### Name
**HUMANMON** (decided). The collectible characters are called **Humanmons**.

### Player experience and audience
- **Feel:** the joy of collecting and assembling a team from Pokémon, combined with the "I see your move, here's my answer" satisfaction of *Into the Breach* and *Slay the Spire*, and the fan delight of crossover banter.
- **Audience:** ages 12 and up. Fans of monster-collector RPGs who want more tactical depth with less grinding, and crossover fans who enjoy seeing unlikely pairs fight side by side.
- **Session shape:** play in 20–40 minute sittings, with a Waypoint (rest point) every 10–15 minutes. A wild battle takes 1.5–3 minutes and a boss 6–10 minutes.

### Design pillars
1. **Every fight is a readable puzzle.** Enemy intents are visible, damage is exact (no random rolls), and one wheel explains every matchup.
2. **Characters, not creatures.** Recruits are people with opinions. You win them over with Trust Trials, villains make Pacts, and everyone comments on the action.
3. **Your team, your rules.** Six flexible slots, a shared progression rank, no grinding, and every recruit is usable the moment they join.
4. **Small and polished.** Reusable animations, effects tied to each Stone, one signature move per character, and strict control of scope.
5. **A crossover with a reason.** The story explains why these characters share a world, why their power levels are comparable, and why villains cooperate.

### Main gameplay loop
```
Explore a region (visible enemies, secrets, side quests)
   → Fight Blots (Energy, switching, matchup tactics → earn Gauntlet Charge)
   → Meet a named Humanmon → Trust Trial battle (meet their conditions)
   → Anchor them (party or Archive) → retune your six at a Waypoint
   → Reach the region's Warden → free the corrupted Humanmon, unlock a Gauntlet Power
   → The new Gauntlet ability opens shortcuts and secrets, then the next region opens
```

### What makes it more than "Pokémon with heroes"
- **Readable intents plus exact damage previews.** Switching becomes a skill-based answer to information you can see, not a guessing game.
- **Trust Trials.** Recruiting happens during battle through character-specific goals, not by luck.
- **Gauntlet Powers.** A shared resource earned by *exploiting* the Stone wheel, then spent on tactical powers unlocked through the story.
- **A symmetric Stone wheel.** One relationship covers both directions of a matchup: if your Stone beats theirs, you hit them hard *and* their Stone hits you softly.
- **No experience grind.** One shared Gauntlet Rank for the whole roster. New recruits join at full strength.
- **A final boss that changes affinity** each phase, so your whole team-building knowledge is tested in one fight.

### The first 15–20 minutes
- **0:00, the wish.** Hopewell Town, at night. The boy (the player) lies in a bedroom full of comics and action figures. A shooting star crosses the window, and he wishes his heroes were real. A short **dream sequence** follows: hero silhouettes against a burning sky, and something dark and faceless watching from behind them. Then a flash.
- **2:00, waking up.** It's morning. A strange gauntlet is on his arm, set with six clear, empty stones. It won't come off, and his mom thinks it's a toy. He's free to explore a small FireRed-style town.
- **3:00, slowly learning it's real.** Talking to people builds the picture one piece at a time:
  - The TV news reports "costumed figures" sighted across the region overnight.
  - A neighbor swears a man in red-and-gold armor flew over the hills.
  - A girl at the pond found a huge hammer that nobody can lift.
  - The gauntlet's stones flicker whenever someone mentions a hero.
- **6:00, Professor Hale's lab.** The professor (an original character) studies strange energy readings and has been tracking "rift signals" all night. Three heroes landed near town: **Iron Man, Captain America and Thor**. They're in the lab's stabilizer pods, flickering and fading. Hale explains that they're **Humanmons**, heroes pulled out of their stories, and they'll fade away unless something anchors them. Then he notices the gauntlet. "Six stones... each one could hold a Humanmon. That's an anchor!"
- **8:00, choosing your first Humanmon.** Each pod shows a short card:
  - **Iron Man:** aggressive genius, big single-target damage.
  - **Captain America:** steady leader who protects the team. Recommended for new players.
  - **Thor:** god of thunder, hits every enemy at once.

  Pressing the gauntlet to a pod pulls the hero into the first stone, which glows in that hero's Stone color.
- **9:00, first battle (1 vs 1).** Ink-black creatures called **Blots** pour out of a crack in the lab floor. The tutorial highlights the **intent icon** above the Blot ("Lash → you, about 18 damage") and teaches **Strike** and the first Energy-costing move. Your hero banters ("So this is what a tutorial feels like.").
- **12:00, Spider-Man.** Spider-Man swings through town fighting Blots. He sees the glowing gauntlet and decides it's part of the ink invasion. **Tutorial Trust Trial:** "Guard when I target you," "Show me a real move (spend Energy)," plus "Prove you can hold your own (get me below half HP)." He pulls his punches and can't knock you out. When his Trust bar fills: "Okay, okay! You're not ink. Need a friendly neighborhood anything?" He fills the second stone.
- **15:00, two at once.** Hale explains the six stones (your party of six), the **Archive** (storage for extra Humanmons, run from his lab computer), and the first **Gauntlet Power**, **Mend**. Your first **2 vs 2** battle follows, against a Brute Blot and a Wisp. Landing a STRONG hit fills a Charge pip, and you spend it on Mend.
- **18:00, the first rift.** A rift tears open on the road out of town, leading to **Rustbelt Reach**. Through it you glimpse a red streak racing along a broken highway (the Flash) and, far off, an armored bounty hunter standing perfectly still, dripping ink. Hale says: "That one's a **Warden** now. The darkness has its hooks in him. Free him, and your gauntlet should grow stronger." The boy realizes his wish didn't only bring heroes. It let something else in too.

---

## 2. The six-Stone affinity system

### Core principle: "What wins their fights?"
The Gauntlet doesn't hand out actual Stones. When it anchors an Humanmon, it **resonates with the source of their strength**. A character's affinity is **what wins their fights in their best-known portrayal**, not how their attacks look.

**Three concepts kept strictly separate:**
| Concept | What it is | Example (Iron Man) |
|---|---|---|
| **Stone affinity** | The matchup category (like a Pokémon type) | Mind |
| **Combat role** | Their job in a team | Striker |
| **Franchise** | Where they come from (flavor and banter only, no rules) | Marvel (MCU) |

### Tiebreak rules for classification (apply in order)
1. **What wins their fights** in the version we depict (for example, MCU Iron Man).
2. **Source over surface.** A laser from a suit someone *invented* is Mind. A beam from their *body* is Power.
3. **Fixed family rules,** so players can predict a character's Stone before seeing it:
   - Speedsters → **Time**
   - Telepaths, telekinetics, and genius inventors → **Mind**
   - Sorcerers, alchemists, illusionists, shapeshifters → **Reality**
   - Willpower, spirit, life-force, and courage users → **Soul**
   - Teleporters, flyers, portal and gravity users, marksmen, and gear *operators* → **Space**
   - Superhuman strength and raw bodily energy → **Power**
4. If two Stones still fit, pick the one that gives the clearer combat kit, and **write the reason down** in the character's data (a "classification note") so the choice stays consistent later.

### The six Stones

| Stone | Color | Icon / badge shape | Gameplay meaning | Includes | Excludes (and where those go) | Example characters | Roles it supports |
|---|---|---|---|---|---|---|---|
| **Power** | Purple | ✊ Fist on a **square** badge | Overwhelming force: hits hard and endures | Super strength and durability, rage, raw body energy (ki blasts, eye beams), giant or monstrous forms | Strength from invented tech → Mind. Speed as the main trait → Time. Conviction as the source → Soul | Hulk, Goku, Kratos, Thanos, *(also: All Might, Wonder Woman, Vegeta)* | Bruiser, Striker, Guardian |
| **Space** | Blue | ◯ Portal ring on a **circle** badge | Controlling where things are: range, mobility, positioning | Flight, teleportation, portals, gravity, webs and grapples, marksmen, ranged arsenals, distance barriers | Speedsters → Time. Inventors of the gear → Mind. Spell-portals as part of a sorcerer's kit → Reality | Spider-Man, Samus Aran, Gojo Satoru, Boba Fett, *(also: Nightcrawler, Hawkeye, Levi Ackerman)* | Controller, Striker, Guardian |
| **Reality** | Red | ◆ Shard on a **diamond** badge | Rewriting the rules: magic, transformation, deception | Sorcery, alchemy, illusions, shapeshifting, reality warping, luck and chaos | Psychic powers → Mind. Spirit energy → Soul. Time magic as the defining trait → Time | Doctor Strange, Loki, Edward Elric, Frieren, *(also: Scarlet Witch, Zatanna, Gandalf)* | Support, Controller, Guardian, Striker |
| **Soul** | Orange | 🔥 Flame-heart on a **teardrop** badge | Spirit and conviction: endurance, protection, life force | Willpower constructs, the Force, spirits and curses, healing and draining, power drawn from courage and bonds | Telepathy → Mind. Raw strength, even in a good-hearted character → Power | Green Lantern, Link, Aerith, Darth Vader, *(also: Ichigo, Ghost Rider, Tanjiro)* | Guardian, Striker, Support, Controller |
| **Time** | Green | ⧗ Hourglass on an **hourglass** badge | Tempo: acting first, acting more, undoing | Speedsters, stopping or rewinding time, precognition, timing and counter-based martial artists, aging and decay | Teleporters → Space. Regeneration alone doesn't decide anything | The Flash, Dio Brando, Tracer, Spike Spiegel, *(also: Quicksilver, Sonic, Rock Lee)* | Striker, Support, Controller |
| **Mind** | Yellow | ◉ Eye on a **triangle** badge | Intellect and psyche: outthinking, manipulating, adapting | Genius inventors and their tech, tacticians, detectives, telepathy, telekinesis, fear and manipulation, AI | Operators of gear they didn't build → Space. Illusions → Reality | Iron Man, Batman, Eleven, the Joker, *(also: Professor X, Lex Luthor, GLaDOS)* | Striker, Support, Controller |

Every Stone supports at least three roles in the 26-character pool, so **Power is not "the attacker Stone" and Soul is not "the healer Stone."** Captain America is a Soul Guardian. Darth Vader is a Soul Controller.

### Ambiguous cases, resolved
- **Iron Man → Mind.** His repulsors *look* like Power blasts, but what wins his fights is invention and adaptation: a new suit for every problem. Source over surface. His one off-affinity move (Hulkbuster Fist, Power) is where the brute-force look shows up.
- **A speedster (the Flash) → Time.** Fixed family rule. He wins by acting before you can react. He isn't about controlling distance; that would be Space, which is where Nightcrawler goes.
- **A martial artist (Spike Spiegel) → Time.** His Jeet Kune Do wins through timing, flow, and counters. **But martial artists aren't automatically Time:** Goku's style wins through raw ki power (Power), and a fighter whose art is spiritual discipline (for example, Tanjiro's breathing) would be Soul. The rule is "what wins," not "what genre."
- **A sorcerer (Doctor Strange) → Reality,** even though he canonically guards the Time Stone. Affinity is how the Gauntlet channels him, not which Stone he owns in his films. What wins his fights is spellcraft. This is the clearest demonstration that affinity isn't a canon claim.
- **A cosmic villain (Thanos) → Power.** What wins his fights is overwhelming physical might and endurance. Cosmic scale isn't a category; the *method* is.
- **Watch-list cases** (would need a classification note): Spider-Man (Space for webs and mobility, versus Time for spider-sense, so Space), Loki (Reality for illusions, versus Mind for trickery, so Reality because the trick is literally altering what you see), Darth Vader (the Force as life energy, so Soul, versus telekinesis as Mind; the Force rule says Soul).

### Single affinity, primary/secondary, or off-affinity moves?
**Recommendation for v1: one affinity per character, plus at most one off-affinity move equipped.**
- Dual types multiply matchup math (6 × 6 × 6 combinations) and make previews harder to read. Not worth it in v1.
- One off-affinity move gives characters coverage options and keeps them in character (Iron Man's Hulkbuster, Kratos's Leviathan recall).
- **Later expansion:** let **Ascension** (section 7) grant some characters a secondary affinity (defending as two Stones). Add this only if playtests show players have mastered the base wheel.

### The Stone wheel and matchup chart

**The rule:** arrange the Stones clockwise: **Soul → Time → Mind → Space → Power → Reality → back to Soul.**
- **Each Stone is STRONG (×1.5) against the next two clockwise.**
- **Each Stone is WEAK (×0.75) against the two before it.**
- **The Stone directly across the wheel is neutral (×1.0).**
- **Mirror matches (same Stone) are neutral (×1.0).** There's no self-resistance, so mirror fights stay fair and the wheel stays the only thing to learn.

Mnemonic, read clockwise: **"*S*ome *T*imes *M*y *S*pace *P*owers *R*eality."**

```
                 SOUL ♥
          REALITY ◆      TIME ⧗
          POWER ✊       MIND ◉
                 SPACE ◯
   Clockwise: Soul → Time → Mind → Space → Power → Reality → Soul
   Each Stone beats the next two clockwise. The one straight across is neutral.
   Opposite pairs (neutral): Soul–Space, Time–Power, Mind–Reality
```

**Full 6×6 chart (rows = attacking move's Stone, columns = defender's Stone):**

| ATK ↓ / DEF → | Power | Space | Reality | Soul | Time | Mind |
|---|---|---|---|---|---|---|
| **Power** | 1.0 | 0.75 | **1.5** | **1.5** | 1.0 | 0.75 |
| **Space** | **1.5** | 1.0 | **1.5** | 1.0 | 0.75 | 0.75 |
| **Reality** | 0.75 | 0.75 | 1.0 | **1.5** | **1.5** | 1.0 |
| **Soul** | 0.75 | 1.0 | 0.75 | 1.0 | **1.5** | **1.5** |
| **Time** | 1.0 | **1.5** | 0.75 | 0.75 | 1.0 | **1.5** |
| **Mind** | **1.5** | **1.5** | 1.0 | 0.75 | 0.75 | 1.0 |

### The thematic rule behind each advantage

| Advantage | Rule players remember | Notes |
|---|---|---|
| Soul > Time | **"Spirit outlasts the clock."** Conviction doesn't fade with time. | Strong |
| Soul > Mind | **"Will resists control."** A strong will shrugs off manipulation and clever plans. | Strong |
| Time > Mind | **"No time to think."** Speed punishes deliberation. | Strong |
| Time > Space | **"Speed closes any distance."** | Strong |
| Mind > Space | **"Predict the angle."** Calculation reads every trajectory. | Good |
| Mind > Power | **"Brains beat brawn."** | Strong |
| Space > Power | **"Can't hit what you can't reach."** | Strong |
| Space > Reality | **"Spells need a fixed target, and Space never stays put."** | *Balance compromise:* thematically weaker, but it gives Space a second prey and Reality a natural predator. |
| Power > Reality | **"Force shatters illusions."** | Strong |
| Power > Soul | **"Force breaks the vessel."** Spirits still fight through bodies. | *Balance compromise:* the hardest to justify. It exists so Soul, a sturdy Stone, has a physical counter. If playtesters find it unintuitive, the flavor text should lean on "overwhelm" imagery. |
| Reality > Soul | **"Rewrite the self."** Curses and transformations twist who you are. | Good |
| Reality > Time | **"Rewrite what already happened."** | Strong |

**Verification of the chart against the written rules (checked by hand and with a script):**
- Every row contains exactly two ×1.5, two ×0.75, and two ×1.0 (self plus opposite). Every row sums to 6.5.
- Every column contains exactly two ×1.5 (weak to), two ×0.75 (resists), and two ×1.0. Every column sums to 6.5.
- **Symmetry check:** whenever cell (A attacks B) is 1.5, cell (B attacks A) is 0.75. All 12 advantage pairs pass. The 3 opposite pairs (Soul–Space, Time–Power, Mind–Reality) are 1.0 in both directions.
- **Per-Stone summary:**

| Stone | Strong vs | Weak vs (deals ×0.75 to) | Takes ×1.5 from | Neutral with |
|---|---|---|---|---|
| Power | Reality, Soul | Space, Mind | Space, Mind | Time, Power |
| Space | Power, Reality | Time, Mind | Time, Mind | Soul, Space |
| Reality | Soul, Time | Power, Space | Power, Space | Mind, Reality |
| Soul | Time, Mind | Power, Reality | Power, Reality | Space, Soul |
| Time | Space, Mind | Reality, Soul | Reality, Soul | Power, Time |
| Mind | Power, Space | Soul, Time | Soul, Time | Reality, Mind |

- **No universally superior Stone:** every Stone has an identical structure, so balance comes down to individual characters, not Stones.
- **No immunities.** The largest swing is 1.5 ÷ 0.75 = 2× between your best and worst matchup. A resisted on-affinity move (30 × 0.75 × 1.2 = 27) still beats a neutral basic Strike (15), so bad matchups are a penalty, not a dead end.

### How affinity affects attacks
| Question | Decision |
|---|---|
| Whose Stone sets the matchup? | **The move's Stone.** This makes off-affinity coverage and the Rewrite Gauntlet Power meaningful. |
| Bonus for matching? | **Attunement ×1.2** when the move's Stone equals the user's Stone. It's the reason to use on-affinity moves. |
| Off-affinity moves | Max **one equipped**. Normal power, but no Attunement. |
| Neutral damage tag? | **Yes, as a move tag only, never a character category.** The universal **Strike** action and a few items are "Neutral": always ×1.0 and no Attunement. There is no seventh Stone. |
| Healing, buffs, statuses | **Unaffected by matchups.** They always apply in full. Only damage uses the wheel. This keeps supports viable against any team. |
| Seeing effectiveness before committing | Every move button shows the Stone badge, the cost, a label (**STRONG ▲▲ / NEUTRAL / WEAK ▼**), and the **exact damage number** against the selected target. Enemy intents also show the exact damage they'll do to their target. Because damage has no randomness, the preview is the outcome. |

### Damage formula (starting values for playtesting)
```
Damage = round( MovePower × (Attacker ATK ÷ Defender DEF) × Matchup × Attunement × Modifiers )

Matchup:     1.5 STRONG / 1.0 NEUTRAL / 0.75 WEAK
Attunement:  1.2 if move Stone = user's Stone, else 1.0
Modifiers:   multiply together: Empower ×1.25, Weaken ×0.75, Expose ×1.25, Fortify ×0.75, Guard ×0.5
Rounding:    one rounding at the end, .5 rounds up; minimum 1 damage
No random variance, no critical hits, no accuracy rolls in v1.
```
*(Implementation note: compute with a tiny epsilon or in fixed-point, so a value like 49.5 doesn't become 49.4999 and round down.)*

**Worked examples** (stats from section 7; Boba Fett's playable stats are HP 105, ATK 13, DEF 11, SPD 10):
1. **On-affinity STRONG.** Iron Man's *Repulsor Blast* (Mind, power 30) hits Boba Fett (Space, DEF 11). Iron Man's ATK is 14.
   30 × (14/11) × 1.5 (Mind > Space) × 1.2 (Attuned) = 68.7 → **69 damage** (about 66% of Boba's 105 HP).
2. **Off-affinity coverage.** Iron Man's *Hulkbuster Fist* (Power, power 30) hits Aerith (Soul, DEF 10).
   30 × (14/10) × 1.5 (Power > Soul) × 1.0 (no Attunement) = **63 damage**. Without this move, Iron Man's Mind attacks would do only ×0.75 to Aerith.
3. **Resisted while Weakened.** A Weakened Kratos uses *Leviathan Axe Throw* (Power, power 30) on Spider-Man (Space, DEF 10). Kratos's ATK is 13.
   30 × (13/10) × 0.75 (Space resists Power) × 1.2 × 0.75 (Weaken) = 26.3 → **26 damage**.

### Overcoming a bad matchup
- **Switch** to a teammate who resists the incoming attack. Switching resolves before attacks, and the enemy's locked intent hits whoever is now in that slot.
- **Guard** (halves damage for the round and builds Energy).
- **Coverage:** an off-affinity move, or the **Rewrite** Gauntlet Power (change a move's Stone for one round).
- **Team support:** a Guardian's **Taunt** pulls attacks away from a weak ally. A Controller's **Weaken** or **Stagger** blunts or delays the threat.
- **Tempo:** **Haste** lets your ally act first and knock out or debuff an enemy before it attacks.

---

## 3. The Gauntlet: party building and progression

**The core idea: six stones = six Humanmons.** The gauntlet is set with six clear stones, and each stone holds one Humanmon, so the gauntlet carries a party of six. An empty stone is clear. A filled stone **glows in the color of its Humanmon's Stone affinity**: Iron Man lights his stone yellow (Mind), and Thor lights his purple (Power).

**Three ideas kept separate, so players never mix them up:**
| Idea | What it is | Where you see it |
|---|---|---|
| **Stone affinity** | A property of each Humanmon (Power, Space, Reality, Soul, Time or Mind) | A badge on their card, and the color their stone glows |
| **The six stones (party) and the Archive** | Who you carry, and where everyone else waits | Party screen: the gauntlet with six stones, each showing its Humanmon |
| **Gauntlet Powers** | Battle and exploration powers unlocked by the story | A separate Powers menu, plus the Charge meter in battle |

*A stone has no fixed affinity of its own. Any Humanmon can sit in any stone, and the stone takes on their color.*

### Party rules compared
| Approach | Strategic freedom | Clarity | Recruitment pacing | Implementation cost |
|---|---|---|---|---|
| **A. One Humanmon per affinity (strict)** | Low. Forces one of each, bans doubling up, and benches favorites | High | Poor. Stones stay empty until you own all six affinities, and a second recruit of an affinity you already have is useless | Low–medium |
| **B. Any six Humanmons** | High | High | Good. Every recruit is usable right away | Lowest |
| **C. Any six, with a reward for six different colors** | High, plus a gentle nudge | High (you can see it on the gauntlet) | Good | Low (one check at battle start) |

**Recommendation: C, with a small reward.**
- Duplicate affinities are allowed. Two Mind Humanmons (two yellow stones) is a legitimate team.
- **"Full Gauntlet" bonus:** when all six stones glow six *different* colors, every battle starts with **+1 Gauntlet Charge** (normally 0). It's readable at a glance, it rewards variety, and it never blocks your favorites.
- *Why not A:* a strict one-per-affinity rule guarantees you always have an answer, which makes the wheel *less* important, and it slows down recruiting. It's a restriction, not a strategy.

### How the gauntlet works in play
- **Party:** six stones. Two Humanmons fight at a time (section 6), and the other four wait in their stones as reserves.
- **New recruits:** fill the next empty stone. When all six are full: "Swap one out, or send to the Archive?"
- **The Archive (storage):** Professor Hale's storage system for extra Humanmons, used from **Archive Terminals** (PCs) at every Waypoint and in his lab. No capacity limit.
- **Party changes:** reorder the stones and change your lead anywhere. Swap with the Archive only at Waypoints, which appear every 10–15 minutes.
- **Affinities from the start:** you can recruit any affinity from minute one. Only Gauntlet Powers unlock over time.

### Gauntlet Powers (the limited battle ability)
- **Gauntlet Charge:** a shared team resource, **0–3 pips**, reset after each battle.
  - **+1** when one of your Humanmons lands a STRONG hit (**maximum +1 per round**).
  - **+1** when one of your Humanmons is knocked out (a comeback cushion).
- **Use:** at most **one power per round**, chosen during action selection. It doesn't use a Humanmon's action.
- **Where powers come from:** each Warden you free releases a burst of energy that the gauntlet absorbs, unlocking a new power themed on one of the six Stones.
- **Why it isn't an emergency win button:** Charge is earned by playing the wheel well, it caps at 3, there's no full revive, and bosses are protected from the strongest effects.

| Power | Unlocked by | Cost | Effect | Also opens in the overworld |
|---|---|---|---|---|
| **Mend** (Soul) | Prologue | 2 | Heal one ally 30% of max HP and remove 1 debuff (resolves at round start) | — |
| **Haste** (Time) | Region 1 Warden | 1 | One ally acts first this round, before even Quick moves | **Restore:** repair broken bridges and machines |
| **Rewrite** (Reality) | Region 2 Warden | 2 | One ally's damaging move this round uses a Stone you choose (no Attunement) | **Reveal:** illusory walls and hidden paths |
| **Disrupt** (Mind) | Region 3 Warden | 3 | Cancel one enemy's intent this round (on bosses: not a charged attack) | — |
| **Surge** (Power) | Thanos (Act 3) | 2 | One ally gains Empower for 2 rounds and +2 Energy | — |
| **Swap** (Space) | Optional side quest for Professor Hale (regions 2–3) | 1 | Switch an ally in without spending an action. The incoming ally *can* act this round | — |

---

## 4. World and story

### The premise (answers the "why" questions)
| Question | Answer |
|---|---|
| Why do these characters share a world? | One night a boy in Hopewell Town wished on a falling star for his heroes to be real. The "star" was a shard of the wall between stories, and his wish cracked that wall open. Heroes and villains from movies, comics, anime and games spilled into his world as **Humanmons**. |
| Why are their power levels comparable? | **The resonance ceiling.** A real world can only hold so much of a story. Every Humanmon arrives capped at the same limit, so Thor and Spider-Man land within shouting distance of each other. |
| Why would heroes and villains cooperate? | **Survival.** A Humanmon with no anchor fades within days, or gets corrupted by the Unwritten into an ink-drenched puppet. Even villains need a world to exist in. *"Even the Joker needs an audience."* |
| Why does the player have the gauntlet? | The gauntlet formed from the same wish. It answers to **belief**: it bonds with whoever believed hardest that heroes could be real. Adults can't use it. To them it's just a toy. |
| What does being in a stone mean? | A Humanmon in a stone is stable and conscious, resting until called out to fight. Extras wait in the Archive. At the end, Humanmons can be **sent home** to their own stories, which for them is the happy ending. |
| Why can't powerful characters just solve everything? | They're capped, they're fragile outside a stone, and **only an anchored Humanmon can touch a Rift Anchor**, the places where the Unwritten has taken hold. Big displays of raw power also attract more Blots. |

### Conflict, motivation, and cast
- **Central conflict:** the boy's wish opened a door, and the **Unwritten**, a darkness that eats stories, came through it too. It spreads across the region from **Rift Anchors**, each guarded by a **Warden**: a powerful Humanmon corrupted into its servant.
- **Player motivation:** fix what his wish broke, protect his town, and help the Humanmons get home. A kid's dream becomes a kid's responsibility.
- **Original cast:** Professor Hale (the mentor who studies the rifts), the boy's mom and the townsfolk, the Unwritten (the antagonist), and Blots (generic enemies). *All of this survives an original-IP conversion untouched.*
- **Thanos's role:** a rival who wants the gauntlet. He believes the flood of Humanmons is *feeding* the Unwritten, and he wants the gauntlet to "balance" things by erasing half of them. He attacks Hopewell Town in Act 3, which makes the fight personal and awards the Surge power. He becomes recruitable after the main story.

### Hometown and regions (no region per franchise)
| Location | Feel | Blot Stones | Named Humanmons | Warden (instead of gyms) |
|---|---|---|---|---|
| **Hopewell Town (hometown and hub)** | A small FireRed-style town: the player's home, Professor Hale's lab, an Archive Terminal, a Waypoint, a shop, and the Rift Board (quests) | — | Starter choice (Iron Man / Captain America / Thor), Spider-Man (tutorial) | — |
| **R1: Rustbelt Reach** | Colliding industrial worlds: scrap canyons, a dead factory, a starship graveyard | Space, Reality, Time | The Flash, Edward Elric, Captain America\* | **Corrupted Boba Fett** (Space) |
| **R2: Mirewood** | Enchanted marsh-forest, shrines, a grove of mirrors | Soul, Reality, Mind | Loki, Kratos, Aerith, Thor\* | **Corrupted Darth Vader** (Soul) |
| **R3: Clockspire Ruins** | A city frozen in time loops around a broken clocktower | Time, Mind, Power | Batman, Goku, Iron Man\* | **Corrupted Dio Brando** (Time) |
| **Act 3: Hopewell Town under siege → the Blank** | The erased zone, white and silent | Mixed | — | **Thanos**, then **the Unwritten** |

\* The two starters you didn't pick show up here as Trust Trial recruits, so **no hero is ever permanently missed**.

- **Wardens replace gyms.** Each Warden fight is a story boss with phases. Beating one frees the Humanmon (who joins you), unlocks a Gauntlet Power, and raises the Gauntlet Rank.
- **Campaign structure:** prologue in Hopewell Town (about 20–30 min) → three regions (1.5–2 h each) → Act 3 (about 1 h). **Total: 6–8 hours.**
- **The final boss, the Unwritten,** changes affinity each phase (Power → Mind → shifting every round), so the climax tests your whole team rather than one counter-pick.
- **Losing ("Unraveling"):** return to the last Waypoint fully healed and lose 10% of carried Shards (currency). Recruits, items and progress are kept. **Boss fights offer an instant "Retry battle"** with no loss at all.
- **Ending:** the Unwritten is sealed and the crack in the sky closes. The epilogue returns to the boy's bedroom, where he chooses which Humanmons stay and which go home (cosmetic and emotional; it doesn't lock any content).
- **Modest postgame:** the Rift Board offers 5 **Remix Trials** (Warden rematches with new rules), a Thanos Trust Trial and Pact, and an Archive completion reward (a cosmetic gauntlet skin).

---

## 5. Recruitment

### Systems considered
| System | What the player does | In or out of combat | Success / failure | Heroes vs villains | Repeatability | Difficulty to build |
|---|---|---|---|---|---|---|
| **1. Trust Trials** | Meet 2 character-specific conditions plus the universal one ("get them below 50% HP") in a battle against them | In combat | Full Trust bar → they offer to join. KO them first → they retreat, and conditions already met are remembered | Heroes value protection and fair play. Villains value power and the Gauntlet. Antiheroes mix both | High: conditions come from a template library of about 15 entries with per-character settings and lines | **Medium** (condition tracker plus UI) |
| **2. Free the Corrupted** | Defeat a Warden's corruption in a boss fight | In combat | A win frees them and they join | Any alignment; story-driven | Low (one per region by design) | **Low** (it's a boss fight with a join flag) |
| **3. Personal Quests** | Solve their problem in the overworld | Outside combat | Quest complete → they join | Heroes ask for help. Villains ask for leverage | Low; each is hand-made | **High** (unique content per character) |
| **4. Pacts (negotiation)** | Accept a villain's terms: Shards, a relic, or a favor | Dialogue after a Trust Trial | Pay → joins. Refuse → available again later at a Waypoint | Villains and some antiheroes only | Medium | **Low** (dialogue plus inventory check) |
| 5. Stabilization mini-game | A timing or rhythm game to "tune" an Humanmon | Separate screen | Score threshold | No difference | Low; repetitive | Medium, and it's off-theme for a tactics game |
| 6. Faction reputation | Raise standing with groups through quests | Outside combat | Reputation thresholds | Factions by alignment | Medium | High, and grind-prone |

**Decision:**
- **Main: Trust Trials.** Recruiting becomes a battle with goals, it uses every combat system you already built, it shows personality through the conditions and their reactions, and it never asks you to "throw a ball" at a person.
- **Secondary (uncommon): Free the Corrupted,** for the three Wardens. It's guaranteed, story-driven, and dramatic.
- **Villain layer: Pacts.** A short dialogue step after a villain's Trust Trial. It gives villains agency ("I don't serve. I *negotiate*.").
- Personal Quests are **Later**, except as light *access* gates (for example, you restore power to reach Edward, but recruiting him is still a Trust Trial).

**Rules for uniqueness and repeats:**
- **Every named character is unique.** One Iron Man. No duplicates. *Expansion idea:* "Variant" Humanmons (for example, a symbiote Spider-Man) as separate roster entries.
- **Once recruited,** a character no longer appears as a wild encounter. Regions keep generic **Blots** for routine fights.
- **Nothing is permanently missable.** If a Trial fails, the character retreats to their spot and returns after you rest at a Waypoint, with progress kept. Anyone you skipped appears later on the Rift Board.
- **Agency:** recruits comment in battle, sometimes disagree with you in dialogue, and villains keep their Pacts as part of their characterization. They aren't items.

### Universal Trust Trial rules
- The opponent's portrait shows a **3-segment Trust bar**: two conditions plus "Prove yourself: bring them below 50% HP."
- At most one condition can depend on a particular Stone. **The other must be achievable with any team.**
- When the bar is full, the battle ends immediately. If you KO them before then, they retreat, and conditions already met **stay met**.
- Conditions come from **templates**: *land a STRONG hit*, *survive move X*, *apply status Y to them*, *spend Gauntlet Charge*, *no ally knocked out*, *deal ≥ N damage in one hit*, *defeat their summons within N rounds*, *Guard while targeted*, *win in ≤ N rounds*, *use a Support move*. Each Humanmon gets two templates, plus their own dialogue lines.

### Example 1: Iron Man (hero, Mind). Clockspire Ruins, if he wasn't your starter
- **Setup:** Tony has holed up in a clocktower workshop, rebuilding armor out of time-frozen tech. He sees your glove: *"Another glove. Last time one of those showed up, half the universe had a really bad day."*
- **Battle:** Iron Man plus a *Prototype Drone* (a weak Mind construct).
- **Conditions:**
  1. **"Show me something new":** land a STRONG hit on Iron Man (any Soul or Time move). *Stone-dependent condition.*
  2. **"Take the Unibeam":** in round 3 he telegraphs a charged *Unibeam*. The targeted character must still be standing afterward (by Guarding, using a Shield, or switching to a resisting ally). *Achievable with any team.*
  3. Get him below 50% HP.
- **Success:** *"Okay. I'm convinced. And honestly? I need to know how that thing works. From the inside."* He joins and hands over **3 Energy Cells**.
- **Failure:** he's KO'd before full Trust → *"Rebooting!"* and he seals the workshop. It reopens after you rest at a Waypoint, with conditions met so far kept.

### Example 2: Loki (villain, Reality). Mirewood's mirror grove
- **Setup:** Loki has made the mirror grove his throne room. *"A mortal with a glove. How delightfully familiar."*
- **Battle:** Loki plus **two Illusions** (1 HP each). Each one shows its own intents, but those intents are **fake**. They shimmer faintly, so sharp-eyed players can tell them apart.
- **Conditions:**
  1. **"See through me":** dispel both Illusions before Loki's third action (any damage pops them). *Achievable with any team.*
  2. **"Show me its power":** spend Gauntlet Charge during the battle. He covets the Gauntlet.
  3. Get him below 50% HP.
- **Pact (villain step):** *"Very well. But a god does not serve for free."* Choose one:
  - (a) Pay **300 Shards**.
  - (b) Hand over the **Mirror Relic** from a hidden Mirewood path, which you find with Reveal or by exploring carefully.
  - (c) Refuse. Loki bows and vanishes. He waits at the Mirewood Waypoint indefinitely.
- **Failure:** KO him early and "Loki" crumbles: *it was an illusion all along*. The real one reappears after you rest. The failure state is part of who he is.
- *Extra development:* fake-intent summons are an **exceptional mechanic** (a "decoy" flag on enemy intents). It's a small build, but the only one of its kind in v1.

### Example 3: Goku (hero, Power, Dragon Ball). A Clockspire training plateau
- **Setup:** Goku is happily punching Blots. *"Whoa, that glove's got crazy energy! Wanna spar?"* No hostility at all. He just wants a good fight.
- **Conditions:**
  1. **"Hit me with your best shot!":** deal at least 50 damage in a single hit (Strong matchups, Empower, and ultimates make this reachable).
  2. **"Here it comes!":** he telegraphs a charged *Kamehameha*. Either **Stagger him while he's charging** or **survive it**. Mind and Space characters resist Power, which is a natural lesson in switching.
  3. Get him below 50% HP.
- **Success:** *"That was awesome! Wait, I can come with you? There's gonna be so many strong guys!"* He joins, with no Pact needed.
- **Repeatable flavor:** in the postgame he offers rematches on the Rift Board.

---

## 6. Turn-based combat

### Battle format: 1v1, 2v2, or 3v3
| Format | Pros | Cons |
|---|---|---|
| 1v1 | Simplest UI and AI. Lowest animation load | Supports, Guardians, and Taunt are nearly pointless. Matchups get swingy |
| **2v2** | Every role matters: Taunt, healing, focus fire, spread moves. Still easy to read | About 30% more UI and targeting work than 1v1 |
| 3v3 | Rich synergies | Crowded screen at pixel resolution, slow rounds, three times the intents to read |

**Decision: 2v2 for v1.** The battle engine supports *N per side* from day one: 1v1 is used before your second recruit in the prologue, and bosses are 1 boss vs 2.
**The party (six) is separate from active fighters (two):** two active, four in reserve.

### Round structure
1. **Round start:** every party member (active *and* reserve) gains **+1 Energy** (max 5). Start-of-round status effects trigger. **Enemy intents are revealed**: move, target, and exact predicted damage.
2. **Planning:** choose one action per active character, plus an optional Gauntlet Power. The turn-order bar updates live as you choose.
3. **Resolution order:**
   1. Gauntlet Power
   2. Switches (player side, then enemy)
   3. Guard takes effect
   4. Hasted ally
   5. Quick moves, fastest first
   6. Normal moves, fastest first (Slowed characters go after everyone who isn't Slowed)
   - Ties: player side first, then the left slot.
4. **End of round:** Burn damage, durations tick down, KO replacements chosen (free), boss phase checks.

**Intent rules:** an intent is locked to a **slot**. If you switch, the newcomer takes the hit. If the target is knocked out before the attack lands, it moves to the other active foe. If nobody is left, it fizzles. Taunt redirects single-target intents immediately, and the arrow visibly moves.

### Actions
| Action | Cost | Notes |
|---|---|---|
| **Move** (one of 4 equipped) | 0–4 Energy | Stone-tagged or status |
| **Strike** | 0 | Neutral, power 15, **+1 Energy**. Always available |
| **Guard** | 0 | Take ×0.5 damage this round, **+1 Energy**. Not usable two rounds in a row |
| **Switch** | The character's action | Resolves first. The incoming ally can't act this round |
| **Item** | The character's action | One item per character per round |
| **Gauntlet Power** | Gauntlet Charge | Doesn't use an action. Maximum one per round |

### Resources, stats, and defense
- **Stats:** HP, ATK, DEF, SPD. No physical/special split.
- **Energy:** 0–5 per character. Battles start at 1, plus 1 each round, plus 1 for Strike or Guard. Reserves gain Energy too, so switching never wastes a character's resources.
- **Gauntlet Charge:** shared, 0–3 (section 3).
- **Defense:** the DEF stat in the formula, plus Guard, Fortify, and Shield.

### Status effects (nine, each with an icon and a letter code)
| Effect | Type | Rule | Duration |
|---|---|---|---|
| **Empower** (EMP) | Buff | Deals ×1.25 | 2 rounds |
| **Fortify** (FOR) | Buff | Takes ×0.75 | 2 rounds |
| **Shield** (SHD) | Buff | Absorbs X damage before HP. Doesn't stack; the larger shield wins | 2 rounds |
| **Taunt** (TAU) | Buff | Enemy single-target attacks against your side go to this character | 1–2 rounds |
| **Weaken** (WKN) | Debuff | Deals ×0.75 | 2 rounds |
| **Expose** (EXP) | Debuff | Takes ×1.25 | 2 rounds |
| **Slow** (SLW) | Debuff | Acts after everyone who isn't Slowed | 2 rounds |
| **Burn** (BRN) | Debuff | Loses 8% of max HP at end of round | 3 rounds |
| **Stagger** (STG) | Debuff | Loses its next action, then can't be Staggered for 1 round. **Bosses:** the action is delayed to the end of the round instead | 1 action |

*"2 rounds" means the rest of the current round plus the next one. Reapplying an effect refreshes its duration and never stacks it. Opposite effects (Empower and Weaken) multiply together.*

### Knockouts, victory, and recovery
- At 0 HP a character is **knocked out**. You choose a replacement at the end of the round for free.
- **Victory:** every enemy is knocked out, or a Trust bar fills.
- **Defeat:** your whole party is knocked out.
- **After every battle:** knocked-out allies return at 1 HP, then **everyone heals 20% of max HP**. Waypoints fully heal. This cuts down on item-juggling and backtracking.

### Move loadouts
Four equipped from a pool of 4–5 (the 5th unlocks through Mastery, section 7). Maximum one off-affinity move equipped. Change loadouts anywhere outside battle.

### Boss rules (deliberate exceptions, listed in one place)
- **Two actions per round** (two intents), resolved at the boss's SPD.
- **A scripted pattern with cooldowns instead of Energy.** It's readable, and easier to design and tune.
- **Phases:** at 50% HP (checked at end of round), the boss gets a new pattern and may **charge** an attack (a one-round warning, then a big hit).
- **Stagger delays** a boss action to the end of the round rather than cancelling it. **Disrupt** can't cancel charged attacks.

### Reserve contribution
In v1, reserves contribute by **switching** and by gaining Energy while waiting. *Later:* "Assist" passives.

### Distinctive mechanics: three proposed, two selected
| Mechanic | Player's decision | Cost | Counterplay | UI needs | Implementation and animation cost | Verdict |
|---|---|---|---|---|---|---|
| **Readable Intents** | "Who's about to get hit, and how do I answer?" Switch, Guard, Taunt, Haste, Stagger, or race | Enemies lose surprise. Bosses add charged attacks and hidden "?" intents later | Enemies **target slots**, so your answer is real. Some enemies retarget dynamically (Taunt) | An icon above each enemy (Stone, move name, target arrow, exact damage) and a turn-order bar | **Medium code, no animation cost.** AI chooses at round start; UI draws it | ✅ **Selected** |
| **Gauntlet Powers** | When to spend scarce Charge, and on what (Mend vs Haste vs Rewrite...) | Charge must be *earned* with STRONG hits. One per round. Capped at 3 | Enemies with high resistance coverage starve you of Charge. Bosses are protected from Disrupt on charged attacks | Charge pips and an Gauntlet Power button with 1–6 options | **Low code. Animation:** one shared "Gauntlet flare" effect with a Stone-colored tint | ✅ **Selected** |
| Cross-universe Team-Ups | Coordinate both actives on one target to trigger a combo | Both characters' actions | Kill or Stagger one partner | Combo indicator | **High.** Unique pair animations multiply fast. Even with role-based rules, it's another layer on top | ❌ **Later** (as one reusable rule, for example "Guardian Taunts, then a Striker hits the same target for +25%") |

*Also considered:* character-specific resources (Iron Man's suit heat). **Rejected for v1.** Everyone uses Energy, and character flavor lives in **passives** (for example, Iron Man's Adaptive Armor). One shared resource keeps 2v2 readable. Environmental effects: **Later.**

### Sample battle: Mirewood Warden, Corrupted Darth Vader
*Follows every rule above. Numbers use the section 7 stats at Rank 1 scale for readability.*

**Player party:** Spider-Man (left slot) and Iron Man (right slot) active. Reserves: Kratos, Edward, Flash, Boba Fett. Stones present: Space, Mind, Power, Reality, Time, Space. **No Soul**, so no Full Gauntlet bonus: Charge starts at **0**. Unlocked Gauntlet Powers: **Mend** and **Haste**.

**Vader (boss):** Soul. HP 320, ATK 12, DEF 12, SPD 8. Two actions per round. Phase 2 at ≤ 160 HP.
- *Saber Strike* (Soul, power 30): targets the active foe with the lowest HP %.
- *Force Choke* (Soul, power 20, applies Weaken; cooldown 2): targets whoever dealt him the most damage last round (round 1: the highest ATK).
- *Saber Throw* (Soul, power 18, hits both; cooldown 2).
- *Dark Side Surge* (Soul, power 45, both, charged; phase 2 only).

Everyone starts with 1 Energy and gains +1 at each round start.

**Round 1**
- **Intents:** *Force Choke → Iron Man (43, STRONG)* and *Saber Strike → Spider-Man (43)*.
- **Read:** Mind is weak to Soul, and Kratos (Power) resists Soul. **Switch Iron Man → Kratos.** Spider-Man has 2 Energy and uses *Web Swing Kick* (Space vs Soul is neutral).
- **Resolution:**
  1. The switch happens first. Kratos takes Iron Man's slot, so the Choke now targets Kratos.
  2. Spider-Man (SPD 13): 30 × 11/12 × 1.0 × 1.2 = **33** → Vader 287.
  3. Choke → Kratos: 20 × 12/13 × 0.75 × 1.2 = 16.6 → **17** → Kratos 118/135, Weakened (2 rounds). *(It would have dealt 43 to Iron Man, almost half his 95 HP.)*
  4. Saber Strike → Spider-Man: **43** → 57/100.
- **Charge: 0** (no STRONG hits).

**Round 2**
- **Intents:** *Saber Strike → Spider-Man (43)* and *Saber Throw → both (26 to Spider-Man, 15 to Kratos)*.
- **Read:** Spider-Man would take 69 and be knocked out (57 HP). Guarding would leave him at 22. Instead: **switch Spider-Man → Edward** (Reality resists Soul, and has DEF 14). Kratos (3 Energy, Weakened) uses *Leviathan Axe Throw*.
- **Resolution:**
  1. Switch.
  2. Strike → Edward: 30 × 12/14 × 0.75 × 1.2 = **23**.
  3. Throw → Edward **14** and Kratos **15**. Edward is at 83/120, Kratos at 103.
  4. Kratos (SPD 7): 30 × 13/12 × 1.5 × 1.2 × 0.75 (Weaken) = 43.9 → **44**, STRONG → **Charge 1**. Vader 243.
- End of round: Kratos's Weaken expires.

**Round 3**
- **Intents:** *Force Choke → Kratos (17, and Weaken)* (he dealt the most damage last round) and *Saber Strike → Edward (23)* (lowest HP %: 69%).
- **Read:** Kratos is slower than Vader, so the Choke will Weaken him *before* he swings. **Spend 1 Charge on Haste for Kratos.** Edward (SPD 9, faster than Vader) uses *Transmute Blade* (Reality > Soul).
- **Resolution:**
  1. Haste: Kratos goes first. Full-power Axe Throw: 30 × 13/12 × 1.5 × 1.2 = 58.5 → **59** → Vader 184. **Charge 0 → 1.**
  2. Edward: 30 × 11/12 × 1.5 × 1.2 = 49.5 → **50** → Vader 134. Still Charge 1 (only +1 per round).
  3. Choke → Kratos **17** → 86, Weakened.
  4. Strike → Edward **23** → 60.
- **End of round:** Vader at 134 ≤ 160, so **phase 2 begins.**

**Round 4**
- **Intents:** *Saber Strike → Edward (23)* and **⚠ Charging *Dark Side Surge*: next round, 35 to Edward and 37 to Kratos.**
- **Read:** both keep attacking. Vader must not reach his next action.
- **Resolution:**
  1. Edward's Blade: **50** → Vader 84. **Charge 2.**
  2. Strike → Edward → 37.
  3. Vader charges.
  4. Kratos (Weakened) Axe: **44** → **Vader 40.**

**Round 5**
- **Intents:** *Dark Side Surge → both* and *Saber Strike → Edward*. Together these would knock Edward out (37 HP).
- **Read:** the preview shows Edward's Blade dealing **50**, more than Vader's **40** remaining, and Edward (SPD 9) acts before Vader (SPD 8). No Charge needed.
- **Resolution:** Edward's Blade → **Vader defeated** before the Surge. The corruption breaks, and **Darth Vader joins** ("Free the Corrupted"). Reward: the **Rewrite** Gauntlet Power (plus Reveal in the overworld).

**Why Haste mattered:** without it, Kratos's round 3 hit is Weakened (44 instead of 59). Vader then survives into round 5 with 5 HP and acts, and the Surge plus Strike knocks Edward out. **One Charge turned a costly win into a clean one, and the player could see that from the previews.**

---

## 7. Character roster

### Planning pool: 26 characters (24, plus Thor and Captain America as starters)
*Roles: **Striker** (damage), **Bruiser** (durable damage), **Guardian** (protects: Taunt, Shield), **Support** (heals and buffs), **Controller** (debuffs, Stagger, disruption). Sprite difficulty: E = easy, M = medium, H = hard.*

| # | Character (franchise) | Alignment | Stone: reason | Role | Signature ability | Weakness / counterplay | Recruitment | Sprite | Priority |
|---|---|---|---|---|---|---|---|---|---|
| 1 | Hulk (Marvel) | Hero | Power: raw strength and rage | Bruiser | *Worldbreaker Smash* (heavy hit on both enemies). Passive: +1 ATK each time he's hit (max +4) | SPD 5. Mind/Space. Expose. Kiting | Trust Trial | H (huge) | Expansion |
| 2 | Goku (Dragon Ball) | Hero | Power: wins by raw ki and training | Striker | *Kamehameha* (charge one round, then a huge hit) | Charge is telegraphed: Stagger him or switch in Mind/Space | Trust Trial (R3) | M | **First release** |
| 3 | Kratos (God of War) | Antihero | Power: brute force and rage | Bruiser | *Spartan Rage* | Slow. Mind/Space. Expose | Trust Trial (R2) | M | **First release** |
| 3b | Thor (Marvel) | Hero | Power: godly strength and thunder | Bruiser (spread damage) | *God of Thunder* (lightning on both enemies) | Mind/Space. Less efficient against one sturdy target | **Starter** / Trust Trial (R2) | M | **Prototype** |
| 4 | Thanos (Marvel) | Villain | Power: overwhelming might, not the Stones | Bruiser (boss) | *Titan's Resolve*: Stagger only delays him | Mind/Space. Weaken | Act 3 boss → postgame Trust Trial + Pact | H | Release (boss), Expansion (recruit) |
| 5 | Spider-Man (Marvel) | Hero | Space: webs and mobility control positioning | Controller | *Web Trap* (Stagger) | Fragile. Time/Mind | Tutorial Trust Trial | M | **Prototype** |
| 6 | Samus Aran (Metroid) | Hero | Space: ranged arsenal and mobility | Striker | *Charge Beam* (charge, then next shot ×2) | Charge telegraph. Time/Mind | Trust Trial | M | Expansion |
| 7 | Gojo Satoru (Jujutsu Kaisen) | Hero | Space: Infinity controls distance itself | Guardian | *Infinity* (Shield on both allies) | Expose and Burn get through. Time/Mind | Trust Trial | E–M | Expansion |
| 8 | Boba Fett (Star Wars) | Antihero | Space: jetpack, ranged gear, positioning (operator) | Striker | *Wrist Rocket*, *Flame Projector* (Burn) | Time/Mind. Taunt | **Free the Corrupted** (R1 Warden) | M | **First release** |
| 9 | Doctor Strange (Marvel) | Hero | Reality: spellcraft (not his canon Time Stone) | Support | *Shields of Seraphim* (Shield on both) | Low HP. Power/Space | Trust Trial | M | Expansion |
| 10 | Loki (Marvel) | Villain | Reality: illusions and shapeshifting | Controller | *Illusory Double* (a decoy absorbs one attack) | Spread attacks pop decoys. Power/Space | Trust Trial + **Pact** (R2) | M | **First release** |
| 11 | Edward Elric (Fullmetal Alchemist) | Hero | Reality: alchemy | Support | *Stone Wall* (Shield an ally), *Alchemic Analysis* (Expose) | Power/Space | Trust Trial (R1, reached through a quest) | M | **Prototype** |
| 12 | Frieren (Frieren) | Hero | Reality: magic | Striker | *Zoltraak* (ignores Fortify) | Fragile, slow. Power/Space | Trust Trial | E | Expansion |
| 13 | Green Lantern (Hal Jordan, DC) | Hero | Soul: willpower constructs | Guardian | *Construct Barrier* (Shield plus Taunt) | Power/Reality. Weaken | Trust Trial | M | Expansion |
| 14 | Link (Zelda) | Hero | Soul: courage | Striker | *Spin Attack* (both enemies) | Power/Reality | Trust Trial | E–M | Expansion |
| 15 | Aerith (Final Fantasy VII) | Hero | Soul: Cetra life force | Support | *Planet's Blessing*, *Healing Wind* | Low damage. Power/Reality. Expose | Trust Trial (R2) | E | **First release** |
| 15b | Captain America (Marvel) | Hero | Soul: will and leadership ("I can do this all day") | Guardian (leader) | *Shield Wall* (Taunt plus Fortify), *Avengers Assemble* | Low damage. Power/Reality | **Starter** / Trust Trial (R1) | M | **Prototype** |
| 16 | Darth Vader (Star Wars) | Villain | Soul: the Force as life energy | Controller | *Force Choke* (Weaken) | Slow. Power/Reality | **Free the Corrupted** (R2 Warden) | M | **First release** |
| 17 | The Flash (DC) | Hero | Time: speedster rule | Striker (tempo) | *Speed Lend* (an ally gets Quick and Energy) | Fragile. Soul/Reality. Slow | Trust Trial (R1) | M | **Prototype** |
| 18 | Dio Brando (JoJo's Bizarre Adventure) | Villain | Time: stops time | Controller | *The World* (Stagger both foes, once per battle) | Soul/Reality. Stagger-immunity window | **Free the Corrupted** (R3 Warden) | M–H (Stand partner) | **First release** |
| 19 | Tracer (Overwatch) | Hero | Time: blink and recall | Striker | *Recall* (restore HP to its value 2 rounds ago) | Fragile. Soul/Reality | Trust Trial | E–M | Expansion |
| 20 | Spike Spiegel (Cowboy Bebop) | Antihero | Time: martial-arts timing | Striker (counter) | *Flow Counter* (hits back if struck by a single-target attack) | Spread attacks and statuses bypass the counter. Soul/Reality | Trust Trial | E | Expansion |
| 21 | Iron Man (Marvel) | Hero | Mind: invention, source over surface | Striker | *Unibeam*, *Adaptive Armor* | Fragile. Soul/Time | **Starter** / Trust Trial (R3) | M | **Prototype** |
| 22 | Batman (DC) | Hero | Mind: preparation and tactics | Support (tactician) | *Detective Mode* (Expose plus reveal hidden intents) | Modest damage. Soul/Time | Trust Trial (R3) | M | **First release** |
| 23 | Eleven (Stranger Things) | Hero | Mind: telekinesis | Striker | *Telekinetic Slam* (big hit, then she's Weakened) | Fragile. Soul/Time | Trust Trial | E | Expansion |
| 24 | The Joker (DC) | Villain | Mind: schemes and fear | Controller | *Laughing Gas* (Weaken plus Burn on both) | Cleanses. Soul/Time | Trust Trial + Pact | E–M | Expansion |

**Balance check.**
- **Franchises:** Marvel 8 (the starters are deliberately the Avengers' big three), DC 4, anime/manga 6, games 5, film/TV 3.
- **Alignment:** 17 heroes, 6 villains, 3 antiheroes. The first release adds more villain weight through the Wardens.
- **Roles:** every Stone covers 3–4 roles.
- **No forced classifications.** Wonder Woman was considered for Soul and dropped because "what wins her fights" is really Power. Green Lantern replaced her, since willpower is literally his source.

### Starters: Iron Man, Captain America, Thor
The Avengers' big three, chosen for instant appeal. On the wheel they form a perfect triangle: **Soul (Captain America) > Mind (Iron Man) > Power (Thor) > Soul**.

| Starter | Stone | Playstyle | Opening fairness |
|---|---|---|---|
| **Captain America** | Soul | *Safe leader.* High defense, Taunt, and buffs for his partner. Recommended for new players | His Space move (Shield Ricochet) covers his Power/Reality weaknesses |
| **Iron Man** | Mind | *Aggressive genius.* Single-target burst, fragile | His Power move (Hulkbuster Fist) covers his Soul/Reality gaps |
| **Thor** | Power | *Storm on two fronts.* Hits both enemies and snowballs on knockouts | His Time move (Lightning Bolt) covers his Space/Mind weaknesses |

Every starter has one coverage move. Region 1's Blots (Space / Reality / Time) give each starter one good, one bad and one neutral matchup (section 8), and the tutorial Trust Trial uses conditions any starter can meet. The two starters you don't pick appear later as Trust Trial recruits: Captain America in Rustbelt Reach, Thor in Mirewood, Iron Man in Clockspire Ruins.

### Prototype roster (one per Stone)
**Iron Man (Mind), Thor (Power), Spider-Man (Space), Edward Elric (Reality), Captain America (Soul), the Flash (Time).**
Roles: Striker, Bruiser, Controller, Support, Guardian, tempo Striker. These six are also the first to get final art.

### First-release roster: 14 recruitable
| Stone | Characters |
|---|---|
| Mind | Iron Man, Batman |
| Power | Thor, Kratos, Goku |
| Space | Spider-Man, Boba Fett |
| Reality | Edward, Loki |
| Soul | Captain America, Aerith, Darth Vader |
| Time | The Flash, Dio |

Thanos appears as a boss only. If the work ever needs trimming, Goku and Kratos are the first cuts (back to 12, two per Stone).

### Character sheets: the prototype six, plus Kratos and Aerith
*Stat budget guide: (HP ÷ 10) + ATK + DEF + SPD is about 45 for most characters, and about 40 for Supports, whose kits carry their value. Rank 1 values.*

#### Iron Man: Mind Striker, "adaptive burst"
- **Stats:** HP 95, ATK 14, DEF 10, SPD 11. *Strengths:* ATK, good speed. *Weaknesses:* HP, DEF.
- **Passive: Adaptive Armor.** The first time each battle he's hit by a STRONG attack, he gains Fortify (2 rounds).

| Move | Stone | Cost | Power | Effect | Purpose |
|---|---|---|---|---|---|
| Repulsor Blast | Mind | 1 | 30 | — | Reliable damage |
| Smart Missiles | Mind | 2 | 18 ×2 | Hits both enemies | Spread pressure |
| Hulkbuster Fist | **Power** (off) | 2 | 30 | — | Coverage vs Soul/Reality |
| Unibeam | Mind | 4 | 55 | Iron Man is Slowed next round | Finisher. An Energy-management decision |

- **Identity:** bank Energy, then burst. Deletes Space and Power teams.
- **Allies:** Edward (Taunt protects him), Aerith (sustain), Kratos (soaks Soul hits).
- **Counters:** the Flash and Time Quick moves (Time > Mind, and they act first), Soul attackers (Vader, Aerith).

#### Thor: Power Bruiser, "storm on two fronts" *(starter)*
- **Stats:** HP 115, ATK 14, DEF 12, SPD 9. *Strengths:* ATK, solid bulk. *Weaknesses:* average speed, and much of his damage is spread across two targets.
- **Passive: Storm Surge.** When Thor knocks out an enemy, he gains +2 Energy.

| Move | Stone | Cost | Power | Effect | Purpose |
|---|---|---|---|---|---|
| Mjolnir Strike | Power | 1 | 30 | — | Reliable single-target damage |
| Thunderclap | Power | 2 | 18 ×2 | Hits both enemies | Spread pressure |
| Lightning Bolt | **Time** (off) | 1 | 25 | **Quick** | Coverage vs Mind/Space. Lightning strikes first |
| God of Thunder | Power | 4 | 30 ×2 | Hits both enemies | Big finisher on pairs. A knockout refunds Energy through Storm Surge |

- **Identity:** clears pairs of enemies and snowballs on knockouts. Less efficient against a lone boss.
- **Allies:** Captain America (Taunt keeps Thor swinging), Spider-Man (Slow lets Thor act first), Edward (Expose makes spread hits land harder).
- **Counters:** Iron Man and other Mind attackers, Space attackers, single sturdy bosses.

#### Captain America: Soul Guardian, "the leader" *(starter, recommended for new players)*
- **Stats:** HP 120, ATK 11, DEF 14, SPD 10. *Strengths:* DEF, HP, team support. *Weaknesses:* low damage.
- **Passive: I Can Do This All Day.** Once per battle, when Cap drops below 25% HP, he heals 25% of max HP and gains Fortify (2 rounds).

| Move | Stone | Cost | Power | Effect | Purpose |
|---|---|---|---|---|---|
| Patriot Strike | Soul | 1 | 30 | — | Reliable damage. Good vs Time/Mind |
| Shield Wall | Soul (status) | 2 | — | Taunt self and Fortify self (2 rounds) | Pull attacks away from a fragile partner |
| Avengers Assemble | Soul (status) | 2 | — | An ally gains Empower (2 rounds) and +1 Energy | Lead the team's damage |
| Shield Ricochet | **Space** (off) | 2 | 15 ×2 | Hits both enemies | Coverage vs Power/Reality |

- **Identity:** makes himself the target and makes his partner hit harder. The safest starter.
- **Allies:** Iron Man and the Flash (fragile damage dealers he protects and empowers), Thor (Avengers Assemble before God of Thunder).
- **Counters:** Power and Reality attackers, spread attacks (Taunt only redirects single-target moves), Expose.

#### Kratos: Power Bruiser, "the wall that hits back" *(first-release recruit, designed early)*
- **Stats:** HP 135, ATK 13, DEF 13, SPD 7. *Strengths:* HP, DEF. *Weaknesses:* SPD.
- **Passive: Spartan Rage.** The first time he drops below 50% HP, he gains Empower (3 rounds) and +2 Energy.

| Move | Stone | Cost | Power | Effect | Purpose |
|---|---|---|---|---|---|
| Leviathan Axe Throw | Power | 1 | 30 | — | Bread-and-butter damage |
| Guardian Shield | Power (status) | 2 | — | Fortify self (2 rounds) and Taunt (1 round) | Protect a fragile partner |
| Blades of Chaos | Power | 3 | 20 ×2 | Hits both, applies Burn | Spread damage over time |
| Leviathan Recall | **Time** (off) | 1 | 25 | **Quick** | Coverage vs Mind/Space, and acts first |

- **Identity:** outlasts, then turns the fight around with Rage. Strong into Soul and Reality.
- **Allies:** Aerith (heals keep him in the Rage window), Spider-Man (Slow and Stagger cover his low speed).
- **Counters:** Iron Man and Batman (Mind), Space Strikers, Expose.

#### Spider-Man: Space Controller, "web control"
- **Stats:** HP 100, ATK 11, DEF 10, SPD 13. *Strengths:* SPD. *Weaknesses:* modest damage.
- **Passive: Spider-Sense.** The first single-target attack against him each battle deals half damage.

| Move | Stone | Cost | Power | Effect | Purpose |
|---|---|---|---|---|---|
| Web Shot | Space | 1 | 15 | Slow (2 rounds) | Change the turn order |
| Web Swing Kick | Space | 1 | 30 | — | Reliable damage |
| Web Trap | Space (status) | 3 | — | Stagger | Delete one enemy action (or delay a boss's) |
| Responsibility | **Soul** (off) | 2 | 30 | — | Coverage vs Time/Mind |

- **Identity:** decides *when* enemies act. Pairs with slow hitters.
- **Allies:** Kratos and Edward (slow characters who benefit), Iron Man (Stagger the Flash before he hits Iron Man).
- **Counters:** Time and Mind attackers. Stagger-immune bosses reduce his value.

#### Edward Elric: Reality Support, "the alchemist's wall"
- **Stats:** HP 120, ATK 11, DEF 14, SPD 9. *Strengths:* DEF, HP. *Weaknesses:* damage, speed.
- **Passive: Equivalent Exchange.** When one of his Shields absorbs damage, he gains +1 Energy (once per round).

| Move | Stone | Cost | Power | Effect | Purpose |
|---|---|---|---|---|---|
| Transmute Blade | Reality | 1 | 30 | — | Damage. Excellent vs Soul/Time |
| Stone Wall | Reality (status) | 2 | — | Shield 30 on self or an ally (2 rounds) | Pre-empt a telegraphed hit |
| Spear Rain | Reality | 2 | 20 ×2 | Hits both enemies | Spread damage |
| Alchemic Analysis | **Mind** (off) | 2 | 25 | Expose (2 rounds) | Coverage vs Power/Space, and sets up burst |

- **Identity:** reads the intents, puts a Shield exactly where the next hit will land, then Exposes the enemy for his teammates.
- **Allies:** Iron Man and the Flash (fragile damage dealers).
- **Counters:** Power and Space attackers, spread attacks (one Shield can't cover both allies), Expose.

#### Aerith: Soul Support, "the last line" *(first-release recruit, designed early)*
- **Stats:** HP 95, ATK 10, DEF 10, SPD 10. *Strengths:* kit. *Weaknesses:* low stat total, low damage.
- **Passive: Planet's Blessing.** Once per battle, while Aerith is active, an ally who would be knocked out survives at 1 HP.

| Move | Stone | Cost | Power | Effect | Purpose |
|---|---|---|---|---|---|
| Rod Strike | Soul | 1 | 25 | — | Chip damage. Good vs Time/Mind |
| Cure | Soul (status) | 2 | — | Heal an ally 35% of max HP | Sustain |
| Seal Evil | Soul (status) | 2 | — | Weaken the target and remove one of its buffs | Defang a threat |
| Healing Wind | Soul (status) | 4 | — | Heal both actives 25% and cleanse 1 debuff each | Recovery after a big hit |

- **Identity:** turns lost exchanges into survivable ones.
- **Allies:** Kratos and Edward (long fights), Iron Man (the clutch save covers his fragility).
- **Counters:** Power and Reality burst, Expose, and long-fight denial (a fast knockout).

#### The Flash: Time Striker, "first and fastest"
- **Stats:** HP 90, ATK 12, DEF 9, SPD 16. *Strengths:* SPD. *Weaknesses:* HP, DEF.
- **Passive: Speed Force.** +1 Energy whenever he's the first character to act in a round.

| Move | Stone | Cost | Power | Effect | Purpose |
|---|---|---|---|---|---|
| Mach Jab | Time | 1 | 20 | **Quick** | Finish weakened foes before they act |
| Speed Blitz | Time | 2 | 12 ×2 | **Quick**, hits both | Spread chip damage |
| Speed Lend | Time (status) | 2 | — | **Quick.** An ally gets +2 Energy, and their move this round becomes Quick | Tempo support. Enables burst |
| Infinite Mass Punch | **Power** (off) | 4 | 50 | — | Coverage vs Soul/Reality |

- **Identity:** wins rounds before the enemy gets to act.
- **Allies:** Iron Man (Speed Lend into an early Unibeam), Kratos (makes the slow Bruiser act first).
- **Counters:** Slow, Soul and Reality attackers, spread damage on his low HP.

**Mechanics needing extra development** (all built on one generic trigger/effect system):
- *Speed Lend* changes another character's action priority (small).
- *Planet's Blessing* intercepts lethal damage (small).
- *Spider-Sense* checks for the first single-target hit (trivial).
- *Unibeam* self-Slow, *Spartan Rage* HP threshold (trivial).
- Outside the prototype: **Loki's decoy intents** and **charged moves** (Goku, bosses) are the only notable extra builds in the first release.

### Progression that replaces evolution
Options considered: suit upgrades (Iron Man Marks), transformations (Super Saiyan, Hulk), training arcs, and ability unlocks. **Chosen for the first release:**
1. **Gauntlet Rank (shared, 1–10).** Raised by Wardens, story beats, and side quests (not experience). Every character's stats scale by **+8% per Rank**, so **new recruits join at full strength.**
2. **Mastery (per character, two milestones).** Earned from battles: active = 1 point, party reserve = 0.5, Archive = 0.25, so benched characters never fall far behind.
   - **Mastery 1 (about 4 battles):** a **5th move** unlocks. You still equip 4.
   - **Mastery 2, Ascension (about 10 battles):** an **upgraded passive, +5% stats, and a palette/accessory sprite variant.** That's one recolor plus a small detail, not a new sprite sheet.

| Character | 5th move (Mastery 1) | Ascension (Mastery 2) |
|---|---|---|
| Iron Man | Nano Shield (Mind, 2: Shield 25 on self) | "Nanotech Mark": Adaptive Armor triggers twice |
| Thor | Stormbreaker Throw (Power, 3: 40 power plus Stagger) | "Stormbreaker": Storm Surge also triggers on a STRONG hit (once per round) |
| Captain America | Shield Bash (Soul, 2: 20 power plus Stagger) | "Worthy": I Can Do This All Day triggers at 40% HP |
| Kratos | Shoulder Charge (Power, 3: 25 power plus Stagger) | "Ghost of Sparta": Rage triggers at 60% HP and grants +3 Energy |
| Spider-Man | Impact Webbing (Space, 3: 20 to both plus Slow) | "Iron Spider": Spider-Sense covers the first two hits |
| Edward | "Who You Calling Short?!" (Reality, 1: Taunt self, 2 rounds) | Equivalent Exchange also heals 5% |
| Aerith | Barrier (Soul, 3: Shield 20 on both allies) | The saved ally also heals 25% |
| The Flash | Speed Mirage (Time, 1, Quick: Shield 20 on self) | Speed Force also triggers when he knocks out an enemy |

---

## 8. Exploration and progression

| Topic | Recommendation |
|---|---|
| Perspective and maps | Top-down 3/4 view, **grid-based 4-direction movement** (simpler collision and tile art). The hub plus regions are built from 3–5 connected areas (about 40×30 tiles each). |
| Encounters | **Visible, no random encounters.** Blots wander and briefly chase you. You can avoid them. They respawn when you rest. Named Humanmons stand in fixed spots with a shimmering "flicker" effect. |
| NPCs and quests | Original townsfolk NPCs. **2–3 side quests per region** (fetch, find, or defeat), tracked as simple flags. The Rift Board in the hub lists them. |
| Secrets | Shard caches, **Comic Pages** (lore collectibles; every 5 grants +1 Rank, up to a cap), Relics (Pact items), and shortcuts opened by **Restore** and **Reveal**. Earlier regions hide secrets that later Gauntlet Powers open. |
| Healing and rest | **Waypoints:** full heal, save, Archive Terminal. One at each region entrance, one mid-region, one before the Warden. Plus the 20% post-battle heal. |
| Currency and items | **Shards.** Four consumables: *Restorative* (heal 40%), *Re-anchor* (revive at 30%), *Energy Cell* (+2 Energy), *Clarity* (cleanse). Carry limit of 5 each. Key items and Relics are separate. **No equipment in v1.** |
| Storage and party | Section 3. Swap with the Archive at Waypoints. Reorder anywhere. |
| Saving | **Save at Waypoints**, **autosave** on entering a region and after every boss or recruit, and a **quick-suspend** save on quit. 3 slots plus an autosave slot. |
| Difficulty without grinding | Enemy strength is fixed per region. Your power comes from **story Rank, Mastery, and secrets**, not repeated fights. Optional **Story / Standard / Hard** setting (Should Have). |
| Keeping new recruits useful | They join at the current Rank, with Archive Mastery catch-up. Later regions use Blot Stones that favor recently available recruits. |
| Traversal abilities | **They belong to the Gauntlet, not to characters** (Restore, Reveal). No party member is ever required in your six to progress. Characters may *comment* when relevant ("Ed: I could've transmuted that bridge, you know."), and that's purely cosmetic. |

### Example region: Rustbelt Reach (Region 1)
**Your available Stones on arrival:** your starter (Mind, Power, or Soul) plus Spider-Man (Space). The region adds the Flash (Time) and Edward (Reality).

**Blot Stones: Space, Reality, Time.** This is chosen so each starter gets one good, one bad, and one neutral matchup:
| | vs Space Blots | vs Reality Blots | vs Time Blots |
|---|---|---|---|
| Iron Man (Mind) | ✅ Strong | Neutral | ❌ Weak (covers with Power) |
| Thor (Power) | ❌ Weak (covers with Time) | ✅ Strong | Neutral |
| Captain America (Soul) | Neutral | ❌ Weak (covers with Space) | ✅ Strong |
| Spider-Man (Space) | Neutral | ✅ Strong | ❌ Weak (covers with Soul) |

**Areas:**
1. **Overpass Gate** (Waypoint 1). Tutorial signage, 2 Blot packs. *If Captain America wasn't your starter, he's here holding back Blots alone. Trust Trial: "Stand your ground" (survive his charged Shield Charge) and "Fight with honor" (never hit him while he's Staggered), plus below 50%.*
2. **Scrap Canyon.** 4 Blot packs (Space Wisps, Reality Mimics). A **Brute** mini-boss guards a Shard cache. **The Flash** races along the broken highway: **Trust Trial** with the conditions "Slow me down" (apply Slow or Stagger to him; Spider-Man guarantees this is possible) and "Nobody on your side goes down" (no knockouts), plus below 50% HP.
3. **Dead Factory** (Waypoint 2). **Side quest, "Lost Courier":** a local courier's drone broke into 3 parts scattered around the factory. Reward: 3 Energy Cells, an Comic Page, and 200 Shards. Also the **access quest:** restore 3 generators (each guarded by a Blot pack) to open the sealed foundry where **Edward Elric** is trapped. Then his **Trust Trial**: "Hit me where it counts" (land a STRONG hit, via Power or Space; this is the Stone-dependent condition) and "Survive my big one" (he telegraphs a charged *Earthen Spire*, and the targeted ally must still be standing afterward; achievable with any team), plus below 50%. *A locked Restore-only door hides a cache for your return trip later.*
4. **Starship Graveyard** (Waypoint 3, then the Warden arena).

**Boss: Corrupted Boba Fett, Warden of Rustbelt Reach** (Space). HP 280, two actions per round.
- *Phase 1:* Wrist Rocket (Space 30, single target, aimed at the lowest DEF), Flame Projector (Space 10 to both plus Burn, cooldown 2).
- *Phase 2 (≤ 50%):* **Thermal Detonator.** It charges for one round, then deals 40 to both. This teaches Guard, switching, and Stagger-delay.
- *Fair counters available:* the Flash (Time > Space, recruited in this region by design), Iron Man (Mind > Space). Thor players use Lightning Bolt (Time). Captain America players fight neutral and outlast him with Shield Wall.

**Rewards:** Boba Fett joins (Free the Corrupted), the **Haste** Gauntlet Power (plus Restore in the overworld), **Rank +1**, and 500 Shards.

---

## 9. Art, animation, audio, and UI

### Target look: Pokémon FireRed (GBA era) — *decided 1 Dec 2026*
- **Overworld:** top-down 3/4 view on a 16×16 tile grid, bright pastel ground colors (sandy paths, mint grass), buildings with soft highlights, dark colored outlines, and a chunky, readable GBA feel.
- **Characters:** GBA RPG proportions (big heads, small bodies) on the overworld, and clean, slightly larger battle sprites.
- **Screen density:** show about as much world as a GBA screen (roughly 15–20 tiles across). The final resolution gets picked during setup: native 240×160, or a 16:9 widescreen version at the same zoom, such as 320×180.
- **Rule:** imitate the *style* with original art only (AI-generated, then cleaned up). Never use ripped Nintendo sprites or tiles.

### A unified pixel style (the key to making 15 franchises feel like one game)
- **One master palette** of about 48 colors for *everything*. Lospec's palette library is a good starting point. Each character uses at most 12 colors from it.
- **Same rules everywhere:** colored outlines that are darker versions of the fill (never pure black), light from the top-left, 2–3 shading steps, no anti-aliasing to the background.
- **Translate each character into the house style:** keep their *iconic silhouette shapes and 2–3 signature colors* and drop fine detail. Every character must be **recognizable as a solid black silhouette** at battle size. That's the readability test.

| Spec | Value |
|---|---|
| Base resolution | **480×270**, scaled by whole numbers (4× = 1920×1080). Use integer scaling with letterboxing at other sizes |
| Tiles | 16×16 |
| Overworld characters | 16×24 px, chibi proportions (about 2.5 heads tall) |
| Battle sprites | 64×64 canvas (characters 44–56 px tall, about 3.5–4 heads, heroic). Bosses 96×96 |
| Battle view | **Side view. Your team faces right, enemies face left.** The same sprite is mirrored for both sides, so there's no separate "back sprite." This halves battle art |
| Portraits | 48×48 bust, 2 expressions (neutral and reaction) |

**Tilesets and reuse:** 5 tilesets (Hopewell Town, Rustbelt, Mirewood, Clockspire, the Blank). The "patchwork" concept *is* your reuse strategy: borrow tiles between regions and recolor them freely. The Blank is mostly white space plus inverted tiles from earlier regions.

### Minimum animations per character
| Set | Frames |
|---|---|
| Overworld walk, 4 directions (left = mirrored right) | 9 |
| Battle idle (breathing bob) | 2 |
| Attack pose (anticipation → strike → recover), shared by all their moves | 3 |
| Special or cast pose (used for status moves and the ultimate) | 2 |
| Hurt / Guard / KO | 1 / 1 / 1 |
| **Total** | **19 frames + 2 portraits + 1 signature effect** |

### Effects
- **Reusable library (about 22 effects):**
  - 6 Stone impact bursts (6–8 frames each)
  - 6 Stone projectiles (2–4 frame loops; tint-able)
  - Slash, punch impact, beam (a stretchable sprite)
  - Shield bubble, heal sparkle, buff arrows, debuff arrows
  - Burn flame, Stagger stars, Taunt shout, Gauntlet flare (tinted per Gauntlet Power)
- **Signature effects:** exactly **one per character** (their ultimate), plus a **portrait cut-in** (a static bust sliding across the screen: cheap and dramatic).

### Making combat feel good without heavy animation
- **Hit-stop:** freeze both sprites for 60 ms on a normal hit and 100 ms on a STRONG hit.
- **Screen shake** scaled to the matchup: none for WEAK, small for neutral, strong for STRONG.
- **A 2-frame white flash** on the target, a 4 px knockback, and a lunge of 8–12 px toward the target.
- **Squash and stretch** using scale tweens (no new frames needed).
- **Damage numbers** that bounce, plus a **"STRONG!" popup and a Stone-colored background flash.**
- **Layered sound:** base impact + Stone layer + STRONG sting. WEAK gets a dull thud.
- **Ultimates:** portrait cut-in, a 5% camera punch-zoom, and the signature effect.
- **Knockouts:** a 0.3 s slow-motion moment.
- **Timing:** anticipation of 0.15 s → impact → recovery of 0.2 s. A battle-speed option of ×1/×2.

### Interfaces
| Screen | Must show |
|---|---|
| **Battle HUD** | Intent bubbles above enemies (Stone badge, move name, target arrow, exact damage). Turn-order bar of portraits. Each ally's HP bar, 5 Energy pips, and status icons. Gauntlet Charge (3 pips) |
| **Move menu** | Per move: Stone badge, cost, power, effect line, **effectiveness label and arrows**, and **exact damage on the highlighted target** |
| **Trust panel** | The Humanmon's portrait, a 3-segment bar, and condition checklist lines that tick off with a chime |
| **"Anchored!" card** | Portrait, Stone badge, role, signature move, and a one-line quote |
| **Party (Gauntlet)** | The gauntlet with six stones, each glowing in its Humanmon's Stone color and showing their portrait. Drag to reorder, plus a lead marker. The Full Gauntlet bonus lights up when all six colors differ |
| **Archive** | Grid with filters by Stone, role, and franchise. Compare panel |
| **Gauntlet Powers screen** | Unlocked powers with descriptions, and the **Stone wheel reference** |

### How Stones are shown (not by color alone)
**Color + glyph + badge shape + 3-letter code** (PWR ✊ square, SPC ◯ circle, RLT ◆ diamond, SOL ♥ teardrop, TIM ⧗ hourglass, MND ◉ triangle). Reality (red) and Time (green), the classic colorblind conflict, are distinguished by both glyph and shape. Effectiveness is always shown as **text and arrows and a number**.

### Controls and accessibility
- **Keyboard:** arrows/WASD to move, Z/Enter to confirm, X/Esc to cancel, Tab for the matchup wheel.
- **Controller:** works through the engine's input map.
- **Touch:** Later. Menus are already tap-friendly, and only the overworld would need a virtual d-pad.
- **Accessibility:** no timed inputs, remappable keys, screen-shake and flash toggles, text size and speed settings, battle speed, and colorblind-safe icon sets.

### Audio
- **Music (about 10 tracks in the first release):** title/hub, 3 regions, the Blank, battle, Warden boss, final boss, plus 3 jingles (victory, Anchored, Trust segment).
- **SFX (about 50):** UI (4), 6 Stone hits with pitch variants plus a STRONG sting and a WEAK thud, switch, Guard, buff, debuff, heal, Charge pip, Gauntlet Power flare, KO, footsteps (3 surfaces), rift and door.
- **No voice acting.** Each character gets a pitched "text blip" voice.

### Prototype asset checklist
**Stage 1 (proof of concept):** colored rectangles with name labels, 6 Stone glyphs, 9 status icons (letters are fine), gray UI boxes. *No sound needed.*

**Stage 2 (vertical slice):**
- [ ] 7 full character sets (6 prototype characters plus Boba Fett): overworld, battle, portraits, signature effect
- [ ] 3 Blot body types (Wisp, Mimic, Brute) × palettes for Space, Reality, Time (plus the prologue palette)
- [ ] Professor Hale plus 6 townsfolk NPCs (overworld only; palette-swap 2–3 bodies)
- [ ] Tilesets: Hopewell Town (small) and Rustbelt Reach
- [ ] UI kit: frames, buttons, bars, pips, badges, cursor, fonts (a pixel font with an open license)
- [ ] The reusable effects library (about 22) and the Gauntlet flare
- [ ] Music: hub, Rustbelt, battle, boss, plus 3 jingles. About 40 SFX

### How workload grows per character (intermediate solo artist-developer)
| Task | Hours |
|---|---|
| Overworld sprite (9 frames) | 3–5 |
| Battle sprite (10 frames) | 6–10 |
| Portraits (2) | 1.5–2 |
| Signature effect and cut-in | 2–4 |
| Data entry and balancing (sim runs) | 2–3 |
| Trust Trial design and dialogue lines | 2–3 |
| Ascension palette variant | 0.5–1 |
| **Total per character** | **about 17–28 hours** (the first one takes 30–40 h while you set the style) |

The 14-character first release comes to about 240–390 h of character work. Each additional region costs about 120–200 h (tileset, maps, Blot palettes, quests, Warden). **Characters are cheaper than regions, so grow the roster before the map.**

---

## 10. Engine comparison and recommendation

*Verified through web search on 1 Dec 2026 (sources at the end). Anything marked "verify" came from secondary sources or couldn't be confirmed officially.*

| Criterion | **Godot 4** | GameMaker | RPG Maker MZ | Unity 6 | Phaser 4 |
|---|---|---|---|---|---|
| Learning curve | Moderate. GDScript is Python-like | Gentle for 2D | **Easiest:** RPG systems built in | Steep (C#, large editor) | Moderate–steep (JavaScript/TypeScript, code-only) |
| 2D exploration RPG fit | Excellent | Excellent | Excellent for *standard* RPGs | Good (heavier than needed) | Good |
| Custom combat (2v2 slots, intents, Stone wheel) | Excellent: full control | Excellent | **Weak:** you'd fight the default battle system with JS plugins | Excellent | Excellent |
| Tilemaps and animation | Built-in tilemap and animation editors | Built-in | Built-in (fixed tile size and conventions) | Built-in (Tilemap, 2D Animation) | Needs an external map tool (Tiled) |
| Data-driven characters and moves | **Custom Resources** edited in the Inspector, or JSON | Structs/JSON | Database UI (rigid fields) | ScriptableObjects | JSON (you build the tooling) |
| Save systems | Simple file and JSON API | Simple | Built in | You build or buy one | You build one (localStorage or files) |
| Desktop / browser / mobile | All three. **Use GDScript for web builds** (C# web export not confirmed for Godot 4; verify) | All (console needs Enterprise) | Desktop, web, mobile (with wrapping) | All, plus consoles | **Browser-first.** Desktop/mobile through wrappers |
| License and cost | **Free, MIT license**, no royalties | Free for non-commercial use. **Professional (commercial) US$99.99 one-time.** The new GMRT runtime is announced free for commercial use from **1 Jan 2027** | Paid. About **US$79.99** list price on Steam, often deeply discounted (61% off in Aug–Sep 2026) | **Personal free** under **US$200K** revenue/funding in the prior 12 months. Pro from **US$2,310/yr** (+5% from 12 Jan 2026) | **Free, MIT license** |
| Current version | **4.6** (Jan 2026; official). 4.6.x maintenance through May 2026. **4.7.x** (June–Aug 2026) reported by third parties; verify on godotengine.org | GMS2 with the GMRT transition | MZ (no newer mainline RPG Maker found) | Unity 6.x | **4.0.0 (April 2026)**, now 4.2.x |
| Long-term maintenance | Strong open-source community. Pin one 4.x version | Stable company product | Narrow ecosystem | Big ecosystem, but past licensing turbulence | Active, but you maintain your own tooling |

**Recommendation: Godot 4 (latest stable 4.x), using GDScript.**
- *Decided 1 Dec 2026: Claude writes all the code, so the learning-curve row doesn't apply to you.*
- It's free and permissive (no licensing questions as the project grows).
- 2D tools are first-class, custom Resources make the data-driven roster natural, there's one language, and it exports everywhere you might want, including a browser build for sharing tests.
- **Pin a single stable version** for the whole project and upgrade only between stages.

**When another engine is better:**
- **RPG Maker MZ:** if you *refuse to program* and will accept something closer to standard RPG combat (simplify intents and 2v2 slots into plugins someone else wrote).
- **GameMaker:** if you already know GML, or want the fastest 2D iteration and like its workflow (and the 2027 runtime change removes its commercial cost).
- **Unity:** if you already know C#/Unity or plan console ports with a team.
- **Phaser 4:** if you're a confident web developer, want instant browser links for every build, and are comfortable building your own tools.

### Supporting toolchain (keep it this small)
| Need | Tool |
|---|---|
| Pixel art and animation | **Aseprite** (paid, low cost; verify current price). Free alternatives: **Pixelorama**, LibreSprite |
| Maps | **Godot's built-in TileMap editor.** No separate map tool needed |
| SFX | **jsfxr** or **ChipTone** (free, browser-based) plus **Audacity** for editing |
| Music | **BeepBox** (free, browser-based), or commission 4–10 tracks (the best budget spend after art) |
| Dialogue | **Dialogue Manager** (a free Godot add-on; check it supports your Godot version) |
| Automated tests | **GUT** or **gdUnit4** (Godot test add-ons) |
| Balance numbers | One spreadsheet (Google Sheets or LibreOffice). **The single source of truth** for stats and moves, exported to CSV when needed |
| Version control and tasks | **Git + a private GitHub repository + GitHub Projects board** (code and tasks in one place) |
| Palette | A Lospec palette as the starting point for the master palette |

---

## 11. Technical structure (no code)

### Guiding principles
1. **The battle core is pure logic.** It contains no graphics. It takes a battle state plus chosen actions and returns the new state plus an **event list** ("Switch: slot 2, Iron Man → Kratos", "Damage: Vader −33, neutral", "Status applied: Weaken on Kratos"...). The **presentation layer** only plays those events back as animations. This means damage and turn outcomes are **testable automatically**, battles can be **simulated thousands of times** without graphics, and visuals can change without breaking rules.
2. **Determinism.** Damage has no randomness. Enemy AI choices use a **seeded random generator** so any battle can be replayed exactly (great for bug reports).
3. **Data first.** Adding a character should mean adding **one data file and one sprite folder**, plus code only if they have a genuinely new passive.

### Major systems
| System | Responsibility | Data or code |
|---|---|---|
| **Stones and matchups** | 6 Stone definitions (name, color, glyph, shape, code) and the 6×6 table | Data (one chart file) |
| **Move definitions** | id, name, Stone or Neutral, power, cost, targeting (one / both / ally / self), priority (Quick), effect list (status, amount, duration), charged flag | Data |
| **Character definitions** | id, name, franchise, alignment, Stone, role, classification note, base stats, passive (id + parameters), move pool, default loadout, 5th move, Ascension, Trust conditions, sprite references, dialogue lines | Data |
| **Statuses** | The 9 effects and their rules | Data plus a small rules module |
| **Passives** | A **generic trigger → effect system.** Triggers: battle start, hit taken, STRONG hit taken, HP below X, ally would be KO'd, acted first, hit while Taunting, knocked out an enemy | Data for most. **Code** only for new trigger types |
| **Battle state and resolution** | Round phases, action ordering, intents, switching, KO and replacement, Charge, Gauntlet Powers, victory and defeat | **Code** (the heart of the game; heavily tested) |
| **Enemy AI** | Picks intents at round start: weighted rules (prefer STRONG targets, finish low HP, use buffs). Bosses use scripts with cooldowns and phases | Rules as data. Evaluator in code |
| **Encounters** | Visible Blot packs (enemy list, Stones, Rank), named Humanmon encounters, boss definitions | Data |
| **Recruitment** | Trust condition **templates** (code) configured per character (data). Pact options (data). Join flow | Templates in code, uses in data |
| **Gauntlet, party, Archive** | Six slots, Archive list, Full Gauntlet check, Gauntlet Power unlocks, Gauntlet Powers | Code plus data (Gauntlet Powers) |
| **Progression** | Gauntlet Rank, stat scaling, Mastery points and milestones | Data (tables) plus small code |
| **Exploration** | Grid movement, collisions, area transitions, interactables, Restore/Reveal objects | Code plus map scenes |
| **Quests and dialogue** | Quest flags (named booleans and counters), dialogue files that read and set flags | Data (dialogue files), with small code hooks |
| **Inventory** | 4 consumables, key items, Relics, Shards | Data plus small code |
| **Save/load** | One JSON file per slot with a **version number**. Stores: Rank, Shards, party order, the Archive (each character's Mastery and loadout), Trust progress, quest flags, opened objects, unlocked Gauntlet Powers, inventory, position, play time | Code (tested with round-trip tests) |
| **UI, animation, audio** | Plays battle events back. Menus, HUD. An audio manager with music crossfades | Code plus assets |

### Build order and dependencies
```
1. Stones and matchup data ─┐
2. Move, character, and status data ─┼─▶ 3. Damage calculation (tests) ─▶ 4. Battle core (rounds, intents, switching, KO)
                              │                                            │
                              └──────────────────────────────▶ 5. Passives, statuses, Charge, Gauntlet Powers
                                                                           │
6. Enemy AI and boss scripts ◀──────────────────────────────────────────────┘
7. Battle presentation (gray box → final)  ◀── consumes the event list
8. Simulation harness (balance) ─── uses 4–6
9. Recruitment (Trust templates) ── needs 4, 5, 7
10. Party, Archive, Gauntlet ── needs 2, 9
11. Exploration, encounters, Waypoints ── needs 7, 10
12. Quests, dialogue, inventory ── needs 11
13. Save/load ── needs 10–12 (design the format early, finish it last)
14. Progression (Rank, Mastery) ── needs 10, 13
```

**Configurable data:** everything numeric, every move, every character, Stone chart cells, Blot packs, boss patterns, Trust condition settings, Gauntlet Powers, item effects, Rank tables, dialogue.

**Custom code is justified only for:** new passive trigger types, new Trust condition templates, exceptional mechanics (decoy intents, charged attacks, Speed Lend priority changes), and boss phase transitions.

**Architecture to avoid:** entity-component frameworks, plugin systems, networking, procedural generation, generic "modding" layers, and complex event buses. A handful of plain manager scripts is enough.

---

## 12. Development roadmap

**Definitions:**
- **Proof of concept (PoC):** ugly, isolated, answers *"Is the core fun and readable?"*
- **Vertical slice:** a short stretch of the game at *near-final quality across every system*. It answers *"Can I make the whole thing, and does the loop work?"*
- **Complete release:** the full planned content, polished, with no blocking bugs.

*Effort assumes 10–15 h/week of hand-coding. With Claude writing the code, programming time drops sharply, while AI art generation, cleanup and playtesting stay about the same.*

### Stage 1: Combat proof of concept
- **Goal:** prove that 2v2 Stone combat with intents and Charge is fun and readable.
- **Included:**
  - Battle core and the full round structure
  - The 6 prototype characters (data only)
  - 3 Blot types, plus Boba Fett and Vader boss scripts
  - Strike, Guard, switching, 9 statuses, Energy, Charge, Mend and Haste
  - Gray-box battle UI with intents, previews, and turn order
  - A "test arena" to pick any 2v2
  - The headless simulator
- **Excluded:** overworld, recruitment, saving, art, audio, story, progression.
- **Content and assets:** placeholder rectangles, 6 glyphs, status letters.
- **Dependencies:** the balance spreadsheet; Godot installed and the repository set up.
- **Deliverables:** a playable desktop build, an automated test suite, a simulation report (CSV), and an updated balance sheet.
- **Acceptance criteria:**
  - [ ] Automated tests pass for **all 36 matchup cells**, the **3 worked examples** (69 / 63 / 26), and a **full replay of the section 6 sample battle** reproducing every number.
  - [ ] 10 scripted ordering scenarios pass: switch-first, Quick before normal, Haste before Quick, Slow last, ties, KO retargeting, Taunt redirect, Stagger and boss delay, Burn at end of round, Guard not usable twice in a row.
  - [ ] The simulator runs 1,000 AI-vs-AI battles in under 2 minutes with zero errors.
  - [ ] **No prototype character's win rate falls outside 40–60%** in round-robin pair simulations.
  - [ ] 3–5 playtesters: median wild battle lasts 3–6 rounds, boss 6–10 rounds; at least 4 of 5 correctly explain why a hit was STRONG; at least 3 of 5 ask to play another battle.
- **Main risks:** combat feels "solved" (too predictable); Energy is too tight or too loose; 2v2 UI feels cramped at 480×270.
- **Effort:** **50–110 hours (about 1–2.5 months).**

### Stage 2: Playable vertical slice
- **Goal:** 60–90 minutes covering the whole loop at near-final quality.
- **Included:**
  - Prologue, a small Hopewell Town, and all of Rustbelt Reach
  - 3 starters plus Spider-Man, the Flash, Edward, and Boba Fett (7 final-art characters)
  - The Trust Trial system (about 8 templates) and Free the Corrupted
  - Party and Archive, Waypoints, Restore, 1 side quest, dialogue
  - Rank and Mastery 1
  - Save/load (1 slot plus autosave)
  - Final battle presentation and juice, 4 music tracks, about 40 SFX, controller support
- **Excluded:** Pacts, Regions 2–3, Ascension, multiple save slots, the full options menu, web build (optional).
- **Content and assets:** the Stage 2 checklist in section 9.
- **Dependencies:** a Stage 1 pass; the art style locked from the first character.
- **Deliverables:** a slice build, a 2-minute capture video, playtest notes, and an updated roadmap.
- **Acceptance criteria:**
  - [ ] **From a new game: choose a starter, recruit Spider-Man, the Flash, Edward, and Boba Fett, change the party at a Waypoint, defeat the Warden, save, quit to desktop, reload, and confirm** that party order, Archive contents, Trust progress, quest flags, Shards, unlocked Gauntlet Powers, opened shortcuts, and position all match exactly (an automated save-diff test plus a manual check).
  - [ ] 5 outside testers: at least 4 finish without help, with a median time of 60–90 minutes.
  - [ ] **Matchup quiz:** at least 70% of testers score 7/10 or better predicting STRONG/WEAK pairs *without the chart* at the end of the slice.
  - [ ] Average "battle fun" rating of 4/5 or higher, and at least 3 of 5 testers name a Trust Trial as a highlight.
  - [ ] Zero crashes or blockers across 5 full runs, and a steady 60 fps on a 5-year-old laptop.
- **Main risks:** art throughput (7 characters is the real test of your pace), Trust Trials feeling like chores, scope creep in the hub.
- **Effort:** **180–350 hours (about 4–7 months).**

### Stage 3: Small complete game
- **Goal:** a 6–8 hour polished campaign.
- **Included:**
  - 14 recruitable characters
  - Regions 2–3, Act 3, Thanos and the Unwritten
  - Pacts, all 6 Gauntlet Powers, Ascension
  - 3 save slots, options and accessibility, difficulty modes
  - The modest postgame
  - Windows/Mac/Linux builds (plus a web build for testers)
- **Excluded:** characters 13–24, Team-Ups, dual affinity, mobile, any online features.
- **Content and assets:** 7 new characters and the Thanos/Unwritten bosses, 3 tilesets, about 6 more music tracks, about 10 more SFX.
- **Dependencies:** slice feedback incorporated; the save format frozen (with versioning).
- **Deliverables:** release-candidate builds, a credits and attribution file, a known-issues list.
- **Acceptance criteria:**
  - [ ] 5 testers finish the campaign (median 6–8 h) with no progression blockers across 3 full QA passes.
  - [ ] Every Trust Trial is completed in testing by at least 3 different party compositions.
  - [ ] Simulation: no team archetype beats the field more than 60% of the time; every character's pair win rate is between 40% and 60%.
  - [ ] Tester final parties: no character appears in more than 80% of them, and every character appears in at least 15%.
  - [ ] 50 randomized save/load round trips pass. A save from the previous build version loads correctly.
- **Main risks:** content fatigue in the middle of production, balance drift as characters are added, motivation.
- **Effort:** **450–900 hours (about 9–18 months).**

### Stage 4: Optional expansion
- **Goal:** depth and breadth, *only* if Stage 3 evidence supports it (section 13).
- **Included:** characters 13–24, 1–2 regions, the reusable Team-Up rule, dual-affinity Ascensions, Variant Humanmons, a postgame tower, touch controls and mobile.
- **Acceptance criteria:** each new character passes the **character checklist** (classification note, silhouette test, pair win rate 45–55%, Trust Trial playtested by 3 people).
- **Effort:** about 17–28 h per character and 120–200 h per region.

### The first ten tasks, in order
1. Install the latest stable Godot 4.x. Create the Git repository and GitHub Project. Set 480×270 with integer scaling and pixel-perfect rendering.
2. Build the **balance spreadsheet**: Stone chart, formula, 6 characters, 3 Blots, 2 bosses, statuses. Lock version 1.
3. Define the data formats for Stone, Move, Character, and Status, and enter the 6×6 chart.
4. Implement the damage calculation, plus tests for **all 36 cells** and the 3 worked examples.
5. Implement the battle core: round phases, intents on slots, switching, speed order, Quick, KO replacement. Test it with text output only.
6. Add Energy, Strike, Guard, the 9 statuses, and the passive trigger system, each with tests.
7. Enter the prototype characters, Blots, and boss scripts. Write simple intent AI.
8. Build the gray-box battle UI: intent bubbles, a move menu with exact previews, turn-order bar, Charge pips.
9. Add Charge with Mend and Haste. Write the **sample battle replay test** and the **headless simulator** with CSV output.
10. Run gray-box playtests with 3–5 people, using the section 13 questions. Tune the numbers. Make the go/no-go call for Stage 2.

### Backlog
**Must Have (first release):**
- 2v2 battle core with intents
- The Stone wheel with previews
- Energy, Strike, Guard, switching
- The 9 statuses
- Charge plus at least 4 Gauntlet Powers
- Trust Trials and Free the Corrupted
- Party, Archive, Waypoints
- Save/load with versioning
- 14 characters, 3 regions plus finale
- Rank and Mastery 1
- Controller support, accessibility basics (icons not color, shake/flash toggles)

**Should Have:**
- Pacts
- Ascension (passive plus palette)
- Swap power side quest (Swap)
- Difficulty modes
- Battle speed ×2
- Lore Fragments
- Postgame Remix Trials
- Web build for testers
- An Archive "lounge" room where stored Humanmons idle and banter

**Later:** Team-Ups, dual affinity, Variant Humanmons, characters 13–24, extra regions, touch controls and mobile, environmental battle effects, Assist passives, a rival character, New Game+.

**Cut first if progress is slow (in this order):**
1. The Swap power side quest (ship with 5 Gauntlet Powers)
2. The Archive lounge and postgame
3. Ascension sprite variants (keep the passive upgrade)
4. Loki's decoy intents (make it a normal Trust Trial)
5. Difficulty modes
6. Region 3 shrinks to 2 areas
7. The roster drops to 12 (cut Goku and Kratos)

**Never cut:** intents, previews, the wheel, save integrity.

---

## 13. Validate before expanding

### Risks and cheap tests
| Risk | Cheap early test | Decision it informs |
|---|---|---|
| **Combat enjoyment** | A paper prototype (cards plus dice-free math) in week 1, then gray-box Stage 1 sessions | Keep deterministic damage, or add light variance (±5%) if fights feel solved |
| **Stone-category clarity** | Show 20 unknown characters with a one-line bio and ask testers to guess their Stone (target: 60% correct) | Refine family rules and classification notes, or rename Stones |
| **Matchup balance** | Simulator round-robins plus spreadsheet checks | Adjust multipliers (1.5/0.75 → 1.4/0.75) or character stats, *not* the wheel order |
| **Restricted vs flexible party** | A/B test: half of testers play a strict one-per-Stone rule, half flexible with the bonus. Compare fun ratings and recruit usage | Confirms approach C, or raises or lowers the bonus |
| **Recruitment satisfaction** | Run Trust Trials with 2 conditions vs 1 condition plus a Pact. Ask "Did it feel earned? Like this character?" | Condition count, template list, how often Pacts appear |
| **Character identity** | A silhouette test at 64 px, and "name the character from their move list" | Sprite edits, kit rewrites |
| **Animation and content workload** | Time-box character #1 and character #3 (fully finished) and measure the hours | Recalculate the roster size for Stage 3 |
| **Technical complexity** | Build the battle core and save round-trip *first* (Stage 1 and early Stage 2) | Whether to simplify systems before adding content |
| **Public-release permissions** | Decide early: a private prototype, or plan an original-IP conversion. Keep the naming data-driven | Whether to start designing original replacement characters during Stage 3 |

### Mandatory checks (automated where marked ⚙)
- ⚙ **Every matchup cell** (36) against the table. ⚙ Row and column counts (2 strong, 2 weak, 2 neutral) and the symmetry rule.
- **Classification consistency:** every character has a written classification note citing a family rule. Review all notes together whenever a Stone gets 2 or more new members.
- ⚙ **Switching and turn order:** the 10 scripted scenarios from Stage 1.
- ⚙ **Resource costs and statuses:** Energy never goes above 5 or below 0. Durations tick correctly. Reapplying refreshes and doesn't stack. Stagger immunity works. Bosses only delay.
- ⚙ **Recruitment and storage:** a recruit with a full party goes to the Archive. No duplicate characters. Retreat keeps Trust progress. A Pact refusal leaves the character available.
- ⚙ **Save/load integrity:** randomized round-trips, version upgrade, a corrupted file handled with a clear message (never a crash), and the autosave never overwrites a manual slot.
- ⚙ **Dominant teams:** the simulator tests every party combination from the current roster against a varied field. Flag any team above 60% or any character above 60% pair win rate.

### Playtest questions
1. After this battle, what was the enemy going to do, and how did you respond? *(Tests intent readability.)*
2. Without looking, which Stones beat Mind? Which does Mind beat? *(Tests wheel learning.)*
3. Was there a moment you switched because of a matchup? Did it pay off?
4. When did you spend Gauntlet Charge? Did you ever feel you had nothing worth spending it on?
5. Did recruiting [character] feel like winning them over, or like a chore?
6. Which character felt most like *themselves*? Which felt least like it?
7. Was any fight unfair or confusing? Where?
8. Did you ever feel you needed to grind? Did you ever bench someone because they were "underleveled"?
9. On a scale of 1–5, how much did you want to play the next battle or region?

**Practical success criteria:**
- Wheel quiz: 70% or more of testers score 7/10.
- Fun: an average of 4/5.
- At least 60% of testers use a deliberate matchup switch in boss fights.
- Fewer than 20% feel any grind.
- At least 3 of 5 recall a character's personality moment.

### Evidence to expand vs. fix the core first
**Expand (more characters, then more regions) when:**
- Slice and complete-game testers hit the criteria above.
- Pair win rates stay within 40–60%.
- Players can predict most matchups.
- Your measured hours per character fit the plan.
- Testers ask for *more characters*, not *better fights*.

**Fix the core first when:**
- Battles feel solved or samey after an hour.
- Testers ignore switching and Gauntlet Powers.
- The wheel quiz is under 50%.
- One team archetype dominates.
- Trust Trials are described as chores.
- A character takes more than 1.5 times the estimated hours.

**Adding content can't fix a weak core, so solve these before building more.**

---

## Recommended direction

**Build Humanmon as a small, readable, tactical crossover RPG:**
- 2v2 turn-based battles with **visible enemy intents and exact damage previews**
- A **symmetric six-Stone wheel** (each Stone beats the next two clockwise)
- **Six flexible party slots** with a small Full Gauntlet bonus
- **Gauntlet Powers** paid for with Charge earned by exploiting matchups
- Recruiting through **in-battle Trust Trials** (with Pacts for villains and freed Wardens for bosses)
- A shared Gauntlet Rank so no one is ever "underleveled"

Make it in **Godot 4 with GDScript**, with a pure-logic battle core driven by data. Keep the private crossover as the prototype, and design the systems and story to survive an original-IP conversion.

## The smallest version worth building
**The Stage 2 vertical slice:**
- The prologue and **Rustbelt Reach** (60–90 minutes)
- **7 characters** in final art: Iron Man, Captain America, Thor, Spider-Man, the Flash, Edward Elric, and Boba Fett
- 2v2 battles with intents, previews, Energy, switching, 9 statuses, and Charge with **Mend and Haste**
- **Trust Trials** (3 recruits) plus **Free the Corrupted** (Boba Fett)
- Party and Archive at Waypoints, one side quest, Restore
- Save and reload that keep exact state

It's built on a Stage 1 proof of concept that has already passed its acceptance tests.

## Decisions
**Already decided (1 Dec 2026):**
- The name is **Humanmon**.
- Godot 4, with Claude writing all the code.
- AI-generated art in a Pokémon FireRed style.
- PC only, private, no deadline.
- Starters: Iron Man, Captain America and Thor.
- The six stones on the gauntlet hold the six Humanmons in your party.

**Still open:**
1. **Lock the Stone wheel and numbers** (Soul → Time → Mind → Space → Power → Reality; ×1.5/×0.75; Attunement ×1.2) as the testing baseline.
2. **Confirm the rest of the prototype six:** Spider-Man, Edward Elric and the Flash.
3. **Pick the screen size:** native GBA 240×160, or 16:9 widescreen at the same zoom (for example 320×180).
4. **Name the player and the places:** "the boy", Hopewell Town and Professor Hale are placeholders.
5. **Run the art test:** generate Iron Man, clean him up and put him in a battle before making the rest.

---

### Sources (engine facts, checked 1 Dec 2026)
- Godot release posts: [Godot 4.6.1 maintenance](https://godotengine.org/article/maintenance-release-godot-4-6-1/), [Godot 4.6.3 maintenance](https://godotengine.org/article/maintenance-release-godot-4-6-3/), [Godot 4.5 release page](https://godotengine.org/releases/4.5/), [4.7.2 report (third-party)](https://gamedev.net/news/5172-godot-engine-472-stable-released/)
- GameMaker: [official "Get GameMaker" page](https://gamemaker.io/zh-CN/get), [GMRT free for commercial use from 2027 (Game Developer)](https://www.gamedeveloper.com/programming/gamemaker-s-gmrt-runtime-will-soon-be-free-for-all-commercial-devs), [PocketGamer.biz](https://www.pocketgamer.biz/gamemaker-makes-gmrt-free-for-commercial-use-from-2027/)
- Unity: [Plans & Pricing](https://unity.com/products), [Pricing updates](https://unity.com/products/pricing-updates)
- RPG Maker MZ: [official 2026 sale post](https://rpgmakerweb.com/blog/rpg-maker-special-sale-2026), [SteamDB](https://steamdb.info/app/1096900)
- Phaser: [license page](https://phaser.io/download/license), [Phaser 4 download](https://phaser.io/download/phaser4), [v4.0.0 changelog](https://raw.githubusercontent.com/phaserjs/phaser/HEAD/changelog/v4/4.0/CHANGELOG-v4.0.0.md)
- *Not verified in this pass:* the current Aseprite price, Dialogue Manager/GUT/gdUnit4 compatibility with the latest Godot, Godot 4 C# web export status, and Apple and Steam publishing fees. Check these before relying on them.
