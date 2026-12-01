# Background music prompts for Google Flow

Paste one prompt at a time into Google Flow's music generator. Each prompt asks for **instrumental only, no vocals**.

## HUMANMON's own sound
Every track uses the same small band, so the whole game sounds like one world:
- **a soft 8-bit lead** (the retro handheld feel)
- **warm piano**
- **a round, simple bass**
- light drums only where a track needs energy

Each track has **one clear melody you could hum**, few instruments and room to breathe. Hopeful, warm, a little nostalgic.

**How to use the results**
1. Download each track and rename it to the **file name** in that track's heading.
2. Put it in `Humanmon/assets/music/`. `.mp3` or `.ogg` is best: those win over the built-in chiptune `.wav` versions.
3. For looping tracks, pick a take whose ending flows back into its beginning. Tell Claude if one clicks or jumps, and it can trim the loop point.

**Tips**
- Don't put game or composer names in the prompt. We want our own music, not a copy.
- If a take is too busy, add "fewer instruments, simpler". If it sounds generic, generate again and keep the take with the catchiest melody.
- About 1–2 minutes per loop is plenty.

---

## Start with these 3

### A. Inside every building in town: `indoors`
One song for your house, the lab, the Humanmon Center and the Mart.
> Cozy indoor theme for a retro handheld RPG. Warm piano and a soft 8-bit lead share a simple, gentle melody over a slow round bass. Calm and homely, the feeling of being safe inside while the town goes on outside. Only these three instruments, no drums, lots of space. G major, about 84 BPM, instrumental, no vocals, seamless loop, 1.5 minutes.

### B. Battle: `battle`
> Energetic battle theme for a retro handheld monster-battling RPG. A bright 8-bit lead plays a catchy, heroic melody over a driving bass line and punchy drums, with piano chords hitting on the off-beats. Exciting and brave, fun rather than scary. Just these instruments, clear and tight. A minor, about 150 BPM, instrumental, no vocals, seamless loop, 1.5 minutes.

### C. Boss battle (the Ink Warden): `boss`
> Intense boss-battle theme for a retro handheld RPG. A low, menacing piano ostinato and heavy drums under a fast, determined 8-bit lead melody, with a deep pulsing bass. A giant ink monster; the stakes are high, but the melody stays heroic. Keep it to these four instruments. D minor, about 160 BPM, instrumental, no vocals, seamless loop, 2 minutes.

Put the files in `assets/music/` as `indoors`, `battle` and `boss`. The game picks them up by itself: `indoors` inside every building, `battle` in Blot fights, `boss` in the Ink Warden fight.

---

## The rest of the soundtrack

### 1. Title screen: `title`
> Hopeful title-screen theme for a retro handheld RPG. A soft 8-bit lead plays a simple, heroic melody over warm piano chords and a steady bass pulse. The feeling of a starry night when an adventure is about to begin. D major, about 96 BPM, instrumental, no vocals, seamless loop, 1 minute.

### 2. Hopewell Town (day): `town`
> Cheerful hometown theme for a cozy retro handheld RPG. A bouncy 8-bit lead melody over light piano chords, a walking bass and soft brushed drums. A sunny small town, kids playing, neighbors waving. C major, about 116 BPM, instrumental, no vocals, seamless loop, 1.5 minutes.

### 3. Hopewell Town (night): `town_night`
> Calm night version of a cozy retro RPG town theme. Gentle piano plays the melody slowly over a soft held bass, with a quiet 8-bit lead echoing a few notes. Streetlights glowing, a peaceful starry sky. No drums. F major, about 76 BPM, instrumental, no vocals, seamless loop, 1.5 minutes.

### 4. Town in the rain: `town_rain`
> Mellow rainy-day theme for a retro handheld RPG town. Soft piano with a slightly wistful melody, a gentle bass and very light brushed drums. Cozy and reflective, not sad. A minor to C major, about 88 BPM, instrumental, no vocals, seamless loop, 1.5 minutes.

### 5. Route 1: `route1`
> Adventurous route theme for a retro handheld RPG, leaving your hometown for the first time. A confident 8-bit lead melody over galloping bass, bright piano chords and lively drums. Open fields and blue skies. D major, about 128 BPM, instrumental, no vocals, seamless loop, 1.5 minutes.

### 6. Victory: `victory` (short, does not loop)
> Short triumphant victory jingle for a retro RPG battle win. A bright 8-bit lead plays a rising run over piano, ending on a proud chord. C major, 6 seconds, instrumental, no vocals, clear ending.

### 7. Healed: `heal_jingle` (short, does not loop)
> Short, gentle "your team is healed" jingle for a retro RPG. Soft piano and a sparkling 8-bit lead rise to a calm, warm chord. 3 seconds, instrumental, no vocals, clear ending.

### 8. Opening cutscene, the wish at night: `cutscene_night` (does not loop)
> Dreamy, magical opening for a retro pixel RPG. A boy looks out his window at the stars and makes a wish. A music box plays a simple lullaby with soft piano underneath, slowly swelling, ending in a rising shimmer as a shooting star appears. About 70 BPM, instrumental, no vocals, 45 seconds, clear ending.

### 9. Opening cutscene, the morning after: `cutscene_morning` (does not loop)
> Bright, surprised morning theme for a retro RPG. The hero wakes up and finds a glowing golden gauntlet on his hand. Starts with light piano, then a heroic 8-bit lead and drums build to a proud swell. G major, about 104 BPM, instrumental, no vocals, 40 seconds, clear ending.

---

**Where each file plays**
- `indoors`: inside every building in Hopewell Town.
- `town` / `town_night` / `town_rain`: outside, changing with the clock and the weather.
- `battle`: Blot battles. `boss`: the Ink Warden fight. `title`: the title screen.
- `route1`, `victory`, `heal_jingle`, `cutscene_night`, `cutscene_morning`: their moments, as they get connected.
