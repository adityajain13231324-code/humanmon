"""Writes data/moves/hero_new_moves.json: two new NORMAL moves for every Story hero, plus the Transform
upgrades (form stats, an aura and, for the plain-looking forms, one powered-up move).

Normal moves: regular PP, shown in FIGHT next to the old four. The first unlocks at Lv 3, the second at Lv 8
(see LEVELS). Each one has its own staged animation, drawn in code by scripts/ui/move_choreo.gd from the
"stage" recipe here:

  chor    the choreography (see CHORS below)
  c1, c2  main colour and hot core colour
  hits    how many blows or shots (combo, volley, rain, bolt, spin_dash)
  shape   what flies or rises (volley / rain / eruption / bind)
  motion  how a combo gets in: run (default) or blink

Run: python tools/make_hero_new_moves.py
"""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
LEVELS = [3, 8]

# The choreographies scripts/ui/move_choreo.gd knows.
CHORS = ["combo", "uppercut", "dash_through", "ground_wave", "volley", "eruption", "bolt", "vortex",
         "grab_slam", "beam_sweep", "rain", "bind", "spin_dash", "dive", "burst"]
SHAPES = ["", "orb", "blade", "arrow", "star", "shard", "flame", "disc", "bolt", "petal", "rock", "bullet",
          "chain", "rope", "glyph", "web", "spear", "water", "dark", "smoke", "fist"]

# hero: [(id, name, full name, stone, power, pp, effect or None, text, stage), x2]
# effect: ("stat", "spd", -1, "foe", 30) or ("status", "burn", 15)
def st(chor, c1, c2="ffffff", hits=1, shape="", motion=""):
    d = {"chor": chor, "c1": c1, "c2": c2}
    if hits != 1:
        d["hits"] = hits
    if shape:
        d["shape"] = shape
    if motion:
        d["motion"] = motion
    return d


M = {
 "iron_man": [
  ("repulsor_jab", "Repulsor Jab", "Repulsor Jab Combo", "power", 44, 15, None,
   "Four quick jabs, each one with a repulsor blast in the palm.", st("combo", "8fd8ff", hits=4, shape="fist")),
  ("flight_dive", "Flight Dive", "Afterburner Dive", "space", 54, 10, None,
   "Rockets up out of sight and comes down on the foe at full burn.", st("dive", "ffb347", "fff2c4"))],
 "captain_america": [
  ("star_uppercut", "Star Upper", "Star-Spangled Uppercut", "power", 44, 15, None,
   "A rising uppercut that lifts the foe off its feet.", st("uppercut", "4f8cff")),
  ("shield_bounce", "Shield Hop", "Triple Shield Bounce", "time", 54, 10, ("stat", "def", -1, "foe", 20),
   "The shield bounces off the ground and hits three times. Can lower the foe's DEF.",
   st("volley", "d8e4ff", "ff3b3b", hits=3, shape="disc"))],
 "thor": [
  ("storm_call", "Storm Call", "Call of the Storm", "soul", 44, 15, ("status", "stun", 10),
   "Two bolts drop out of a clear sky onto the foe. Can stun.", st("bolt", "9fd0ff", hits=2)),
  ("storm_dive", "Storm Dive", "Mjolnir Storm Dive", "space", 54, 10, None,
   "Flies high on the hammer and crashes down in a ring of lightning.", st("dive", "8fd8ff", "ffffff"))],
 "spider_man": [
  ("zip_kick", "Zip Kick", "Web-Zip Kick", "time", 44, 15, None,
   "Zips past on a web line and kicks on the way through.", st("dash_through", "ff4848", shape="web")),
  ("web_yank", "Web Yank", "Web Yank Slam", "reality", 54, 10, None,
   "Snags the foe with two webs and slams it into the ground.", st("grab_slam", "ffffff", "ff3b3b", shape="web"))],
 "edward_elric": [
  ("spear_craft", "Spear Craft", "Transmuted Spear Lunge", "power", 44, 15, None,
   "Claps, pulls a spear out of the ground and lunges straight through.", st("dash_through", "7fd8ff", shape="spear")),
  ("cannon_craft", "Stone Cannon", "Alchemic Stone Cannon", "space", 54, 10, None,
   "Builds a stone cannon and fires three heavy shots.", st("volley", "c8a878", "4fd0ff", hits=3, shape="rock"))],
 "flash": [
  ("speed_tornado", "Twister", "Speed Tornado", "space", 44, 15, ("stat", "spd", -1, "foe", 30),
   "Runs circles round the foe until a twister lifts it. Can lower the foe's SPD.",
   st("vortex", "ffd23a", "ffffff", shape="bolt")),
  ("lightning_rush", "Blur Rush", "Lightning Blur Rush", "reality", 54, 10, None,
   "Crosses the field in a blink and leaves a trail of lightning through the foe.",
   st("dash_through", "ffe04a", "ff5a2a", shape="bolt"))],
 "batman": [
  ("smoke_strike", "Smoke Strike", "Smoke Pellet Strike", "time", 44, 15, ("stat", "spd", -1, "foe", 20),
   "Vanishes in smoke and hits three times from the dark. Can lower the foe's SPD.",
   st("combo", "8a8ab0", "ffd23f", hits=3, shape="smoke", motion="blink")),
  ("cape_dive", "Cape Dive", "Gliding Cape Dive", "power", 54, 10, None,
   "Glides down from above with the cape spread and lands knees first.", st("dive", "5a5a80", "ffd23f"))],
 "black_widow": [
  ("thigh_throw", "Thigh Throw", "Widow's Thigh Throw", "reality", 44, 15, None,
   "Wraps her legs round the foe and flips it to the floor.", st("grab_slam", "ff5a5a")),
  ("baton_shock", "Baton Shock", "Shock Baton Combo", "power", 54, 10, ("status", "stun", 15),
   "Four fast hits with charged batons. Can stun.", st("combo", "5fc8ff", "ffffff", hits=4, shape="bolt"))],
 "deadpool": [
  ("grenade_juggle", "Grenade Toss", "Grenade Juggle", "space", 44, 15, ("status", "burn", 10),
   "Juggles three grenades, then throws them all. Can burn.",
   st("volley", "ff8a3a", "ffe08a", hits=3, shape="orb")),
  ("katana_spin", "Twin Spin", "Twin Katana Spin", "time", 54, 10, None,
   "Spins through the foe with both katanas out, there and back.", st("spin_dash", "ff3b3b", hits=2, shape="blade"))],
 "kratos": [
  ("rage_stomp", "Rage Stomp", "Spartan Rage Stomp", "reality", 44, 15, ("stat", "def", -1, "foe", 20),
   "Stamps the ground and a line of broken rock bursts under the foe. Can lower its DEF.",
   st("ground_wave", "ff7a3a", "ffd08a", shape="rock")),
  ("chain_pull", "Chain Pull", "Blades of Chaos Pull", "soul", 54, 10, None,
   "Hooks the foe on burning chains, drags it in and slams it down.", st("grab_slam", "ff5a2a", "ffd36a", shape="chain"))],
 "aerith_gainsborough": [
  ("staff_pulse", "Staff Pulse", "Holy Staff Pulse", "mind", 44, 15, ("stat", "atk", -1, "foe", 20),
   "Taps the foe with her staff and a ring of light bursts out. Can lower its ATK.",
   st("burst", "9fffb0", "ffffff", shape="petal")),
  ("planet_bind", "Planet Bind", "Planet's Bind", "time", 54, 10, ("stat", "spd", -1, "foe", 30),
   "Rings of green light wrap round the foe and squeeze. Can lower its SPD.",
   st("bind", "7cf0a0", "ffffff", shape="glyph"))],
 "goku": [
  ("afterimage_combo", "Afterimage", "Afterimage Combo", "time", 44, 15, None,
   "Leaves afterimages everywhere and lands five hits from the real one.",
   st("combo", "ffb347", "ffffff", hits=5, shape="fist", motion="blink")),
  ("destructo_disc", "Destructo", "Destructo Disc", "reality", 54, 10, None,
   "A spinning disc of ki that cuts through whatever it hits.", st("volley", "ffe28a", "ffffff", shape="disc"))],
 "loki": [
  ("frost_grasp", "Frost Grasp", "Jotun Frost Grasp", "time", 44, 15, ("stat", "spd", -1, "foe", 30),
   "Ice bursts up from under the foe. Can lower its SPD.", st("eruption", "8fd8ff", "ffffff", shape="shard")),
  ("serpent_coil", "Serpent Coil", "Serpent Coil", "mind", 54, 10, ("stat", "atk", -1, "foe", 20),
   "A green illusion snake wraps the foe and bites. Can lower its ATK.",
   st("bind", "4fd070", "ffd36a", shape="rope"))],
 "boba_fett": [
  ("whipcord", "Whipcord", "Whipcord Snare", "time", 44, 15, ("stat", "spd", -1, "foe", 30),
   "A cable from the gauntlet wraps the foe tight. Can lower its SPD.", st("bind", "c8c8b0", "ffffff", shape="rope")),
  ("jet_ram", "Jet Ram", "Jetpack Ram", "reality", 54, 10, None,
   "Fires the jetpack and rams straight through the foe.", st("dash_through", "ff8a3a", "fff2c4", shape="flame"))],
 "darth_vader": [
  ("force_hurl", "Force Hurl", "Force Debris Hurl", "space", 44, 15, None,
   "Lifts broken rubble with the Force and hurls it.", st("volley", "a89a88", "ff3b3b", hits=3, shape="rock")),
  ("saber_flurry", "Saber Flurry", "Lightsaber Flurry", "time", 54, 10, None,
   "Four heavy saber cuts, one after another.", st("combo", "ff3b3b", "ffffff", hits=4, shape="blade"))],
 "dio_brando": [
  ("vampire_grip", "Vampire Grip", "Vampire Grip", "soul", 44, 15, ("stat", "atk", -1, "foe", 20),
   "Grabs the foe by the neck, lifts it and throws it down. Can lower its ATK.",
   st("grab_slam", "c0182a", "ffd36a")),
  ("freeze_touch", "Freeze Touch", "Vaporization Freeze", "reality", 54, 10, ("stat", "spd", -1, "foe", 30),
   "Freezes the foe solid with one touch. Can lower its SPD.", st("bind", "9fe0ff", "ffffff", shape="shard"))],
 "hulk": [
  ("gamma_uppercut", "Gamma Upper", "Gamma Uppercut", "space", 44, 15, None,
   "One huge uppercut that sends the foe flying.", st("uppercut", "6fdc4a", "eaffd0")),
  ("hulk_toss", "Hulk Toss", "Hulk Grab and Toss", "time", 54, 10, None,
   "Grabs the foe, swings it overhead and smashes it into the ground.", st("grab_slam", "6fdc4a", "ffffff", shape="rock"))],
 "gojo_satoru": [
  ("infinity_blink", "Blink Strike", "Infinity Blink Strike", "mind", 44, 15, None,
   "Blinks in and out of reach and lands three strikes.",
   st("combo", "6fb8ff", "ffffff", hits=3, shape="fist", motion="blink")),
  ("blue_vortex", "Blue Pull", "Lapse Blue Vortex", "power", 54, 10, ("stat", "spd", -1, "foe", 20),
   "A small sphere of blue pulls everything around the foe into a spin. Can lower its SPD.",
   st("vortex", "4f8cff", "dff0ff", shape="orb"))],

 "luffy": [
  ("gum_stamp", "Gum Stamp", "Gum-Gum Stamp", "space", 44, 15, None,
   "Leaps up and stretches a stamping foot down onto the foe.", st("dive", "ff4a3a", "ffe08a")),
  ("gum_rocket", "Gum Rocket", "Gum-Gum Rocket", "reality", 54, 10, None,
   "Grabs the foe, slingshots himself in and slams it down.", st("grab_slam", "ff4a3a", "ffffff", shape="rope"))],
 "saitama": [
  ("normal_kick", "Normal Kick", "Normal Kick", "power", 44, 15, None,
   "A normal kick. The foe goes straight up anyway.", st("uppercut", "ffe28a")),
  ("table_flip", "Table Flip", "Serious Table Flip", "time", 54, 10, None,
   "Flips the ground like a table and a wave of rock runs at the foe.", st("ground_wave", "d8b088", "ffffff", shape="rock"))],
 "wonder_woman": [
  ("tiara_toss", "Tiara Toss", "Tiara Boomerang", "space", 44, 15, None,
   "Throws her tiara like a blade and it whistles back.", st("volley", "ffd23f", "ffffff", shape="disc")),
  ("amazon_lunge", "Amazon Lunge", "Amazon Sword Lunge", "power", 54, 10, None,
   "Lunges straight through the foe with her sword.", st("dash_through", "ffd23f", "4f8cff", shape="blade"))],
 "sukuna": [
  ("black_flash", "Black Flash", "Black Flash", "power", 44, 15, None,
   "A punch so precise the air flashes black and red around it.", st("burst", "ff2a4a", "1a0a12", shape="dark")),
  ("spiderweb", "Spiderweb", "Dismantle: Spiderweb", "reality", 54, 10, ("stat", "def", -1, "foe", 20),
   "Slaps the ground and cuts spread out under the foe like a web. Can lower its DEF.",
   st("eruption", "ff3b5a", "ffffff", shape="blade"))],
 "levi_ackerman": [
  ("nape_strike", "Nape Strike", "Nape Strike", "reality", 44, 15, None,
   "Zips past the foe and cuts at the back of its neck.", st("dash_through", "cfe0f0", shape="blade")),
  ("hook_snare", "Hook Snare", "ODM Hook Snare", "space", 54, 10, ("stat", "spd", -1, "foe", 20),
   "Fires both hooks round the foe, reels in tight and cuts. Can lower its SPD.",
   st("bind", "cfe0f0", "ffffff", shape="chain"))],
 "geralt": [
  ("yrden", "Yrden", "Yrden Sign", "time", 44, 15, ("stat", "spd", -1, "foe", 30),
   "A violet glyph traps the foe and slows it down. Can lower its SPD.", st("bind", "b080ff", "ffffff", shape="glyph")),
  ("rend", "Rend", "Rend", "power", 54, 10, None,
   "Charges a heavy swing and drives it straight through.", st("dash_through", "dfe6f0", "b080ff", shape="blade"))],
 "master_chief": [
  ("rifle_butt", "Rifle Butt", "Rifle Butt Melee", "power", 44, 15, None,
   "Rams the rifle stock up under the foe's chin.", st("uppercut", "8fd060", "ffffff")),
  ("grav_hammer", "Grav Hammer", "Gravity Hammer", "reality", 54, 10, None,
   "Jumps in and brings the gravity hammer down in a blue shock ring.", st("dive", "6fb8ff", "ffffff"))],
 "tanjiro": [
  ("striking_tide", "Tide Strike", "Water Breathing: Striking Tide", "time", 44, 15, None,
   "Four flowing cuts like waves on a shore.", st("combo", "4fb8ff", "dff4ff", hits=4, shape="water")),
  ("clear_sky", "Clear Sky", "Sun Breathing: Clear Blue Sky", "power", 54, 10, ("status", "burn", 15),
   "Spins through the foe in a ring of sun fire. Can burn.", st("spin_dash", "ff8a3a", "ffe08a", hits=2, shape="flame"))],
 "sung_jinwoo": [
  ("shadow_bind", "Shadow Bind", "Shadow Bind", "time", 44, 15, ("stat", "spd", -1, "foe", 30),
   "Black shadow hands rise and grip the foe. Can lower its SPD.", st("bind", "8a5aff", "1a0a2a", shape="dark")),
  ("mutilation", "Mutilation", "Mutilation", "reality", 54, 10, None,
   "Six dagger cuts too fast to see.", st("combo", "a07aff", "ffffff", hits=6, shape="blade", motion="blink"))],
 "cloud_strife": [
  ("blade_beam", "Blade Beam", "Blade Beam", "space", 44, 15, None,
   "Swings the Buster Sword and a wave of energy sweeps across the foe.", st("beam_sweep", "8fffb0", "ffffff")),
  ("rough_divide", "Rough Divide", "Rough Divide", "reality", 54, 10, None,
   "Dashes through the foe with the sword low and flicks it up.", st("dash_through", "8fd8ff", "ffffff", shape="blade"))],
 "ryu": [
  ("collarbone_chop", "Collarbone", "Collarbone Breaker", "power", 44, 15, None,
   "Steps in with a heavy overhead chop.", st("dive", "4f8cff", "ffffff")),
  ("hashogeki", "Hashogeki", "Hashogeki", "time", 54, 10, None,
   "A palm strike that bursts with ki.", st("burst", "6fb8ff", "ffffff", shape="orb"))],
 "dante": [
  ("high_time", "High Time", "High Time", "power", 44, 15, None,
   "Launches the foe into the air with a rising sword cut.", st("uppercut", "ff3b3b", "ffffff")),
  ("rainstorm", "Rainstorm", "Rainstorm", "space", 54, 10, None,
   "Spins upside down in the air and rains bullets on the foe.", st("rain", "ffd23f", "ffffff", hits=10, shape="bullet"))],
 "wesker": [
  ("tiger_uppercut", "Tiger Upper", "Tiger Uppercut", "power", 44, 15, None,
   "A rising punch that throws the foe skyward.", st("uppercut", "ffb347", "1a1a1a")),
  ("cobra_strike", "Cobra Strike", "Cobra Strike", "reality", 54, 10, None,
   "A palm strike that lands faster than the foe can see.", st("burst", "ff8a3a", "ffffff", shape="dark"))],
 "kazuya": [
  ("spinning_demon", "Spin Demon", "Spinning Demon", "time", 44, 15, None,
   "Three spinning kicks in a row, each lower than the last.", st("spin_dash", "a050ff", "ffffff", hits=3)),
  ("demon_paw", "Demon Paw", "Demon's Paw", "mind", 54, 10, ("status", "stun", 10),
   "A purple lightning blast from an open hand. Can stun.", st("burst", "a050ff", "ffffff", shape="bolt"))],
 "gon": [
  ("leaping_fist", "Leap Fist", "Leaping Fist", "space", 44, 15, None,
   "Jumps high and comes down fist first.", st("dive", "8fd060", "ffffff")),
  ("nen_burst", "Nen Burst", "Nen Aura Burst", "reality", 54, 10, None,
   "Lets his aura flare all at once in the foe's face.", st("burst", "ffe08a", "ffffff", shape="orb"))],
 "killua": [
  ("thunderbolt_drop", "Thunder Drop", "Thunderbolt Drop", "power", 44, 15, ("status", "stun", 15),
   "Drops lightning on the foe from above. Can stun.", st("bolt", "8fd8ff", "ffffff", hits=1)),
  ("yoyo_strike", "Yo-Yo Strike", "Yo-Yo Strike", "reality", 54, 10, None,
   "Two heavy steel yo-yos whip out and back.", st("volley", "c0c8d8", "8fd8ff", hits=2, shape="orb"))],
 "deku": [
  ("st_louis_smash", "St. Louis", "St. Louis Smash", "power", 44, 15, None,
   "Flips over and drops a heel on the foe.", st("dive", "6fdc4a", "ffffff")),
  ("shoot_style", "Shoot Style", "Shoot Style Kicks", "time", 54, 10, None,
   "Three lightning-fast kicks from Full Cowl.", st("combo", "6fdc4a", "ffffff", hits=3, shape="bolt"))],
 "all_might": [
  ("missouri_smash", "Missouri", "Missouri Smash", "soul", 44, 15, None,
   "Charges past and smashes the foe with a straight arm.", st("dash_through", "ffd23f", "ffffff")),
  ("air_smash", "Air Smash", "New Hampshire Smash", "space", 54, 10, None,
   "Punches the air so hard the blast knocks the foe over.", st("burst", "dff0ff", "ffffff"))],
 "asta": [
  ("dweller_slash", "Dweller Cut", "Demon-Dweller Slash", "time", 44, 15, None,
   "Dashes through the foe with the demon-dweller sword.", st("dash_through", "2a2a2a", "c0c0c0", shape="dark")),
  ("black_hurricane", "Black Storm", "Black Hurricane", "power", 54, 10, None,
   "Spins the anti-magic blade into a black whirlwind round the foe.", st("vortex", "3a3a3a", "8a8a8a", shape="dark"))],
 "bane": [
  ("brutal_grab", "Brutal Grab", "Brutal Grab", "power", 44, 15, None,
   "Picks the foe up off the ground and drives it down.", st("grab_slam", "6fdc4a", "ffffff")),
  ("venom_charge", "Venom Charge", "Venom Charge", "space", 54, 10, ("stat", "atk", 1, "self", 20),
   "Runs through the foe with the Venom pumping. Can raise his ATK.",
   st("dash_through", "6fdc4a", "eaffd0"))],
 "harley_quinn": [
  ("jack_bomb", "Jack Bomb", "Jack-in-the-Box Bomb", "time", 44, 15, ("status", "burn", 10),
   "Lobs a jack-in-the-box that pops and blows up. Can burn.", st("volley", "ff5ab0", "ffe08a", shape="star")),
  ("mallet_spin", "Mallet Spin", "Mallet Spin", "power", 54, 10, None,
   "Spins in with the mallet out like a top.", st("spin_dash", "ff5ab0", "4f8cff", hits=2))],
 "vergil": [
  ("upper_slash", "Upper Slash", "Upper Slash", "time", 44, 15, None,
   "A rising draw from the sheath that lifts the foe.", st("uppercut", "6fb8ff", "ffffff")),
  ("lunar_phase", "Lunar Phase", "Lunar Phase", "space", 54, 10, None,
   "Spins forward in a wheel of kicks and cuts.", st("spin_dash", "6fb8ff", "ffffff", hits=3, shape="blade"))],
 "heihachi": [
  ("hell_axle", "Hell Axle", "Hell Axle", "time", 44, 15, None,
   "A flying spin kick that hits twice.", st("spin_dash", "8fd8ff", "ffffff", hits=2)),
  ("demon_upper", "Demon Upper", "Demon Uppercut", "power", 54, 10, ("status", "stun", 10),
   "A lightning uppercut that leaves the foe dazed. Can stun.", st("uppercut", "8fd8ff", "ffffff"))],
 "scorpion": [
  ("hellfire_pit", "Hellfire Pit", "Hellfire Pit", "power", 44, 15, ("status", "burn", 15),
   "The ground opens and hellfire roars up. Can burn.", st("eruption", "ff7a2a", "ffe08a", shape="flame")),
  ("hell_drag", "Hell Drag", "Hellfire Drag", "space", 54, 10, None,
   "A burning chain wraps the foe, drags it in and slams it.", st("grab_slam", "ff7a2a", "ffd36a", shape="chain"))],
 "green_lantern": [
  ("ring_chains", "Ring Chains", "Construct Chains", "time", 44, 15, ("stat", "spd", -1, "foe", 30),
   "Green chains wrap the foe. Can lower its SPD.", st("bind", "4fe070", "ffffff", shape="chain")),
  ("jet_construct", "Jet Strafe", "Jet Fighter Construct", "space", 54, 10, None,
   "Builds two green jets that strafe the foe from above.", st("rain", "4fe070", "ffffff", hits=8, shape="bolt"))],
 "black_adam": [
  ("thunder_dash", "Thunder Dash", "Thunder Dash", "time", 44, 15, None,
   "Flies through the foe wrapped in golden lightning.", st("dash_through", "ffd23f", "ffffff", shape="bolt")),
  ("divine_bolt", "Divine Bolt", "Lightning of the Gods", "soul", 54, 10, ("status", "stun", 15),
   "Calls three golden bolts down on the foe. Can stun.", st("bolt", "ffd23f", "ffffff", hits=3))],
 "lex_luthor": [
  ("gauntlet_beam", "Gauntlet Ray", "Gauntlet Ray", "power", 44, 15, None,
   "A green ray from the warsuit's palm sweeps across the foe.", st("beam_sweep", "6fdc4a", "ffffff")),
  ("drone_swarm", "Drone Swarm", "Drone Swarm", "reality", 54, 10, None,
   "Small drones fly over the foe and fire down.", st("rain", "9fe0ff", "ffffff", hits=8, shape="orb"))],
 "sub_zero": [
  ("frost_spikes", "Frost Spikes", "Frost Spikes", "power", 44, 15, ("stat", "spd", -1, "foe", 30),
   "Spikes of ice burst up under the foe. Can lower its SPD.", st("eruption", "9fe0ff", "ffffff", shape="shard")),
  ("kori_flurry", "Kori Flurry", "Kori Blade Flurry", "space", 54, 10, None,
   "Four cuts with a blade of ice.", st("combo", "9fe0ff", "ffffff", hits=4, shape="shard"))],
 "jotaro": [
  ("ora_uppercut", "Ora Upper", "Star Platinum Uppercut", "power", 44, 15, None,
   "Star Platinum's fist comes up under the foe.", st("uppercut", "8a5aff", "ffffff")),
  ("ball_bearing", "Ball Bearing", "Ball Bearing Shot", "space", 54, 10, None,
   "Flicks three ball bearings faster than bullets.", st("volley", "dfe6f0", "8a5aff", hits=3, shape="bullet"))],
 "raiden": [
  ("storm_rise", "Storm Rise", "Raiden's Ascension", "power", 44, 15, None,
   "Rises in a column of lightning that lifts the foe.", st("uppercut", "8fd8ff", "ffffff")),
  ("shock_grip", "Shock Grip", "Electric Grab", "time", 54, 10, ("status", "stun", 10),
   "Grabs the foe and pours lightning through it. Can stun.", st("grab_slam", "8fd8ff", "ffffff", shape="bolt"))],
 "chun_li": [
  ("hazanshu", "Hazanshu", "Hazanshu", "power", 44, 15, None,
   "Flips forward and drops an axe kick on the foe.", st("dive", "4f8cff", "ffffff")),
  ("tenshokyaku", "Tenshokyaku", "Tenshokyaku", "reality", 54, 10, None,
   "Rising kicks that carry the foe up with her.", st("uppercut", "6fb8ff", "ffffff"))],
 "lara_croft": [
  ("shotgun_blast", "Shotgun", "Shotgun Blast", "power", 44, 15, None,
   "One blast of buckshot spread wide.", st("volley", "ffd08a", "ffffff", hits=5, shape="bullet")),
  ("trap_snare", "Trap Snare", "Rope Trap Snare", "time", 54, 10, ("stat", "spd", -1, "foe", 30),
   "A hidden rope trap snaps shut round the foe. Can lower its SPD.", st("bind", "c8a878", "ffffff", shape="rope"))],
 "shao_kahn": [
  ("kahn_spear", "Kahn Spear", "Emperor's Spear", "space", 44, 15, None,
   "Hurls a heavy spear with a cruel laugh.", st("volley", "c8c8b0", "ff3b3b", shape="spear")),
  ("gut_punch", "Gut Punch", "Kahn's Gut Punch", "reality", 54, 10, None,
   "Grabs the foe, punches it in the stomach and throws it down.", st("grab_slam", "ff3b3b", "ffd36a"))],
 "akuma": [
  ("demon_flip", "Demon Flip", "Demon Flip Palm", "power", 44, 15, None,
   "Flips through the air and comes down palm first.", st("dive", "ff3b3b", "ffffff")),
  ("zanku_hadoken", "Zanku", "Zanku Hadoken", "space", 54, 10, None,
   "Fires two dark fireballs down from the air.", st("volley", "c040ff", "ff3b3b", hits=2, shape="orb"))],
}

# Transform upgrades. Every Transform gets form stats (stat stage changes the moment it transforms) and an
# aura drawn round the hero for the rest of the battle (scripts/ui/move_choreo.gd). The plain-looking forms
# (their transformed art is close to the base art) also get one powered-up move while transformed.
# aura kinds (MoveChoreo.AURAS): lightning, flame, gamma, stars, glyph, armor, jets, sparks, frost, dark, petals, ki, void
T = {
 "iron_man": {"stats": {"def": 1}, "aura": {"kind": "armor", "c1": "c8d0e0", "c2": "8fd8ff"}, "title": "WAR MACHINE!"},
 "captain_america": {"stats": {"def": 1, "spd": 1}, "aura": {"kind": "stars", "c1": "ffd23f", "c2": "ffffff"},
   "title": "SUPER-SOLDIER!",
   "upgrade": ("shield_throw", "golden_ricochet", "Gold Shield", "Golden Shield Ricochet", "space", 64, None,
     "The glowing shield hits three times and comes back to his hand.",
     st("volley", "ffd23f", "ffffff", hits=3, shape="disc"))},
 "thor": {"stats": {"spd": 1}, "aura": {"kind": "lightning", "c1": "8fd8ff", "c2": "ffffff"}, "title": "THUNDER GOD!"},
 "spider_man": {"stats": {"atk": 1}, "aura": {"kind": "dark", "c1": "1a1a2a", "c2": "ffffff"}, "title": "SYMBIOTE!"},
 "edward_elric": {"stats": {"atk": 1, "def": 1}, "aura": {"kind": "glyph", "c1": "7fd8ff", "c2": "ffffff"},
   "title": "AUTOMAIL BLADE!",
   "upgrade": ("headbutt", "automail_blade_cut", "Blade Arm", "Automail Blade Arm", "reality", 56, None,
     "His automail arm becomes a blade and cuts three times.",
     st("combo", "dfe6f0", "7fd8ff", hits=3, shape="blade"))},
 "flash": {"stats": {"spd": 2}, "aura": {"kind": "lightning", "c1": "ffd23f", "c2": "ff5a2a"}, "title": "SPEED FORCE!",
   "upgrade": ("quick_hit", "lightning_toss", "Light Toss", "Lightning Toss", "power", 56, ("status", "stun", 20),
     "Throws a bolt of Speed Force lightning. Can stun.",
     st("volley", "ffd23f", "ffffff", hits=2, shape="bolt"))},
 "batman": {"stats": {"def": 2, "spd": -1}, "aura": {"kind": "armor", "c1": "8a8ab0", "c2": "ffd23f"},
   "title": "ARMOURED!",
   "upgrade": ("punch", "armored_fist", "Armor Fist", "Armoured Haymaker", "mind", 56, ("stat", "def", -1, "foe", 20),
     "A heavy armoured haymaker. Can lower the foe's DEF.",
     st("combo", "ffd23f", "ffffff", hits=2, shape="fist"))},
 "black_widow": {"stats": {"spd": 1}, "aura": {"kind": "sparks", "c1": "5fc8ff", "c2": "ffffff"},
   "title": "OVERCHARGE!",
   "upgrade": ("widows_bite", "bite_overload", "Bite Surge", "Widow's Bite Overload", "time", 60, ("status", "stun", 30),
     "Both bracelets fire at once in a storm of blue bolts. Can stun.",
     st("bolt", "5fc8ff", "ffffff", hits=3))},
 "deadpool": {"stats": {"atk": 1}, "aura": {"kind": "sparks", "c1": "ff3b3b", "c2": "c8c8d8"}, "title": "X-FORCE!",
   "upgrade": ("katana_slash", "xforce_slash", "X Slash", "X-Force Cross Slash", "reality", 60, None,
     "Two katanas cut an X through the foe.",
     st("combo", "c8c8d8", "ff3b3b", hits=2, shape="blade"))},
 "kratos": {"stats": {"atk": 1}, "aura": {"kind": "flame", "c1": "ff5a2a", "c2": "ffd36a"}, "title": "SPARTAN RAGE!"},
 "aerith_gainsborough": {"stats": {"def": 1}, "aura": {"kind": "petals", "c1": "9fffb0", "c2": "ffb3d8"}, "title": "PLANET'S CHOSEN!"},
 "goku": {"stats": {"spd": 1}, "aura": {"kind": "ki", "c1": "ffd23f", "c2": "ffffff"}, "title": "SUPER SAIYAN!"},
 "loki": {"stats": {"spd": 1}, "aura": {"kind": "glyph", "c1": "4fd070", "c2": "ffd36a"}, "title": "GOD OF MISCHIEF!"},
 "boba_fett": {"stats": {"spd": 1, "def": 1}, "aura": {"kind": "jets", "c1": "ff8a3a", "c2": "fff2c4"},
   "title": "OVERDRIVE!",
   "upgrade": ("ee3_burst", "overdrive_burst", "Overdrive", "EE-3 Overdrive Burst", "power", 54, None,
     "Hovers on the jetpack and empties the blaster.",
     st("volley", "ff8a3a", "fff2c4", hits=5, shape="bullet"))},
 "darth_vader": {"stats": {"atk": 1}, "aura": {"kind": "dark", "c1": "2a0a10", "c2": "ff3b3b"}, "title": "SITH UNLEASHED!"},
 "dio_brando": {"stats": {"spd": 1}, "aura": {"kind": "void", "c1": "ffd23f", "c2": "c0182a"}, "title": "THE WORLD!"},
 "hulk": {"stats": {"def": 1}, "aura": {"kind": "gamma", "c1": "6fdc4a", "c2": "eaffd0"}, "title": "WORLDBREAKER!",
   "upgrade": ("boulder_hurl", "mountain_hurl", "Slab Hurl", "Slab Hurl", "power", 60, None,
     "Tears up a slab of the ground and hurls it.",
     st("volley", "a89a88", "6fdc4a", shape="rock"))},
 "gojo_satoru": {"stats": {"spd": 1}, "aura": {"kind": "void", "c1": "6fb8ff", "c2": "ffffff"}, "title": "SIX EYES!"},
}


def effect(e):
    if e is None:
        return None
    if e[0] == "stat":
        return {"stat": e[1], "stages": e[2], "target": e[3], "chance": e[4]}
    return {"status": e[1], "chance": e[2]}


def move(mid, name, full, stone, power, pp, eff, text, stage):
    assert len(name) <= 12, (mid, name)
    assert stage["chor"] in CHORS, (mid, stage)
    assert stage.get("shape", "") in SHAPES, (mid, stage)
    d = {"id": mid, "name": name, "full_name": full, "stone": stone, "power": power, "pp": pp, "description": text}
    e = effect(eff)
    if e:
        d["effect"] = e
    d["stage"] = stage
    return d


def base_pp(mid):
    for f in (ROOT / "data" / "moves").glob("*.json"):
        if f.name == "hero_new_moves.json":
            continue
        for m in json.loads(f.read_text(encoding="utf-8")).get("moves", []):
            if m["id"] == mid:
                return m["pp"]
    raise KeyError(mid)


def all_moves():
    out = {}
    for f in (ROOT / "data" / "moves").glob("*.json"):
        if f.name == "hero_new_moves.json":
            continue
        for m in json.loads(f.read_text(encoding="utf-8")).get("moves", []):
            out[m["id"]] = m
    return out


def hero_stones():
    """Each hero's own Stone and the Stones its first four moves already use."""
    known = all_moves()
    out = {}
    for f in (ROOT / "data" / "characters").glob("*.json"):
        d = json.loads(f.read_text(encoding="utf-8"))
        for c in d.get("characters", []) if isinstance(d, dict) else []:
            if not isinstance(c, dict) or "id" not in c:
                continue
            own = c.get("stone", "")
            used = [known[m]["stone"] for m in c.get("moves", []) if m in known and known[m].get("stone")]
            out[c["id"]] = (own, used)
    return out


def fit_stones(hero, rows, stones):
    """New moves only use Stones the hero can already hit with, so no hero gains
    new super effective coverage and the balance of every fight stays as it was.
    The animation and name stay; only the Stone may move to the nearest fit."""
    own, used = stones[hero]
    allowed = [own] + [s for s in used if s != own]
    out = []
    taken = []
    for r in rows:
        r = list(r)
        if r[3] not in allowed:
            spare = [s for s in allowed if s not in taken] or allowed
            r[3] = spare[0]
        taken.append(r[3])
        out.append(tuple(r))
    return out


VARIANTS = {"batman_arkham": "batman", "miles_morales": "spider_man", "spider_man_2099": "spider_man"}


def main():
    moves = []
    hero_moves = {}
    stones = hero_stones()
    known = all_moves()
    for hero, rows in M.items():
        assert len(rows) == 2, hero
        rows = fit_stones(hero, rows, stones)
        hero_moves[hero] = []
        for i, r in enumerate(rows):
            moves.append(move(*r))
            hero_moves[hero].append([r[0], LEVELS[i]])
    # Look-alikes share their base hero's whole kit, so they learn the same new moves.
    for alt, base in VARIANTS.items():
        hero_moves[alt] = [list(r) for r in hero_moves[base]]
    transforms = {}
    for hero, t in T.items():
        d = {"stats": t["stats"], "aura": t["aura"], "title": t["title"]}
        if "upgrade" in t:
            base, mid, name, full, stone, power, eff, text, stage = t["upgrade"]
            stone = known[base]["stone"]   # a stronger version of the same move keeps its Stone
            moves.append(move(mid, name, full, stone, power, base_pp(base), eff, text, stage))
            d["upgrade"] = {base: mid}
        transforms[hero] = d
    ids = [m["id"] for m in moves]
    assert len(ids) == len(set(ids)), "duplicate ids"
    out = {
        "_comment": "Made by tools/make_hero_new_moves.py. Edit the tables there and run it again.",
        "moves": moves,
        "hero_moves": hero_moves,
        "hero_transforms": transforms,
    }
    path = ROOT / "data" / "moves" / "hero_new_moves.json"
    path.write_text(json.dumps(out, indent=1, ensure_ascii=False) + "\n", encoding="utf-8")
    print("wrote %s: %d moves for %d heroes, %d transforms" % (path.relative_to(ROOT), len(moves), len(hero_moves), len(transforms)))


if __name__ == "__main__":
    main()
