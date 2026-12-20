"""Writes data/moves/hero_specials.json: every hero's SPECIAL MOVES (1 PP each, once per battle).

Each row: hero, short name (max 12 letters), full name, style, motif, shape, main colour, hot colour, accent, sky, text.
Styles and motifs are drawn in code by scripts/ui/special_art_fx.gd. Power goes up with the unlock order
(first at Lv 12, second at Lv 24, third at Lv 36, see ContentDB.ART_LEVELS).
Run: python tools/make_hero_specials.py
"""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
POWER = [130, 160, 190]

S = {
 "iron_man": [
  ("Unibeam Max", "Arc Reactor Overload", "beam", "orb", "", "8fe8ff", "ffffff", "ff5a3c", "0b1424", "Every reactor in the suit pours into one chest beam that cuts the whole field in two."),
  ("Missile Rain", "Jericho Swarm", "rain", "bullet", "", "ffb347", "fff2c4", "ff4a2a", "1a0f14", "Sixty micro-missiles hang in the sky over the foe, lock on, and all come down at once."),
  ("Suit Legion", "House Party Protocol", "barrage", "bolt", "", "ff4040", "ffd36a", "8fe8ff", "140a10", "A dozen armors drop out of the clouds and hit from every side at the same time.")],
 "captain_america": [
  ("Ricochet", "Star Ricochet", "barrage", "star", "", "4f8cff", "ffffff", "ff3b3b", "0c1430", "The shield bounces off everything in sight, faster and faster, then comes home with a crash."),
  ("Liberty Rush", "Charge of Liberty", "rush", "star", "", "5fa0ff", "ffffff", "ff4a4a", "0c1430", "Three charges through the foe behind the shield, and a last blow that shakes the ground."),
  ("Last Stand", "Last Stand", "summon", "star", "", "6fa8ff", "ffffff", "ff5a5a", "0a1228", "A giant of blue light rises behind him and brings its fist down on the foe.")],
 "thor": [
  ("Bifrost", "Bifrost Blast", "beam", "star", "", "9fe8ff", "ffffff", "ffb3ff", "0a0a2a", "The rainbow bridge opens in his hand and fires straight through the foe."),
  ("God Thunder", "God of Thunder", "pillar", "bolt", "", "8fd8ff", "ffffff", "ffd36a", "0b1030", "Lightning runs along the ground, five bolts rise, and the sixth swallows the foe."),
  ("Skyfall", "Skyfall Hammer", "meteor", "bolt", "", "9fe8ff", "ffffff", "ffd36a", "081030", "He calls a sphere of storm down from the sky and drops it on the foe.")],
 "spider_man": [
  ("Web Tsunami", "Web Tsunami", "rain", "ring", "", "ffffff", "dff4ff", "ff3b3b", "0b0f22", "Seventy web shots fill the air, hang there, then all hit at once."),
  ("Spider Fury", "Spider Frenzy", "barrage", "star", "", "ff3b3b", "ffffff", "3b6bff", "0b0f22", "He swings in from every angle, too fast to follow, and finishes with a two-handed smash."),
  ("Swing Smash", "Maximum Swing", "rush", "ring", "", "ff4848", "ffffff", "4f7bff", "0b0f22", "Three full-speed swings through the foe and a kick at the bottom of the last one.")],
 "edward_elric": [
  ("Earth Spires", "Earth Spires", "pillar", "shard", "spikes", "c8a878", "fff1cf", "4fd0ff", "1a1410", "He claps, slaps the ground, and a forest of stone spikes runs at the foe."),
  ("Colossus", "Stone Colossus", "summon", "sand", "", "b89a72", "ffeac0", "6fd0ff", "1a1410", "A stone giant pulls itself out of the floor and punches the foe flat."),
  ("Full Circle", "Full Circle", "domain", "ring", "eye", "7fd8ff", "ffffff", "ffd36a", "0b1424", "A transmutation circle covers the whole field and turns it against the foe.")],
 "flash": [
  ("Mass Punch", "Infinite Mass Punch", "rush", "bolt", "", "ffd23f", "ffffff", "ff3b2a", "1a0c06", "He laps the world to build speed and lands one punch with all of it."),
  ("Speed Force", "Speed Force", "barrage", "bolt", "", "ffe04a", "ffffff", "ff5a2a", "1a0c06", "A thousand hits in a second, from every side, in a storm of lightning."),
  ("Speed Twist", "Lightning Twister", "vortex", "bolt", "", "ffd84a", "ffffff", "ff6a3a", "1a0c06", "He runs circles so fast a tornado forms, then throws it at the foe.")],
 "batman": [
  ("Bat Swarm", "Bat Swarm", "rain", "feather", "", "8a8ab0", "ffffff", "ffd23f", "07070f", "He calls a cloud of bats over the foe, and they all dive at once."),
  ("Takedown", "Shadow Takedown", "slash", "blade", "", "9aa0c8", "ffffff", "ffd23f", "07070f", "The lights go out. When they come back, every hit has already landed."),
  ("Gel Blast", "Explosive Gel", "pillar", "flame", "", "ff8a3a", "fff0c0", "ffd23f", "0c0806", "Gel he sprayed across the floor goes off in a chain of blasts.")],
 "black_widow": [
  ("Widow Storm", "Widow's Storm", "barrage", "bolt", "", "6fd8ff", "ffffff", "ff3b4a", "10080c", "Kicks, flips and stun shocks from every direction, then a stinger to finish."),
  ("Red Ledger", "Red Ledger", "slash", "blade", "", "ff4a5a", "ffffff", "6fd8ff", "10080c", "Twenty cuts in the dark, and they all open at once."),
  ("Electro Web", "Electro Web", "vortex", "ring", "", "7fe0ff", "ffffff", "ff4a5a", "10080c", "A spinning net of electric wire wraps the foe and lights up.")],
 "deadpool": [
  ("Bullet Party", "Bullet Bonanza", "rain", "bullet", "", "ffcf3a", "fff6d8", "ff3b3b", "1a0606", "He empties every gun he owns into the air, and somehow every shot comes down on target."),
  ("Katana Show", "Katana Ballet", "slash", "petal", "", "ff4040", "ffffff", "ffcf3a", "140404", "Two katanas, one spin, a lot of cuts. He takes a bow before they land."),
  ("Holy Grenade", "Very Holy Grenade", "meteor", "orb", "", "ff7a2a", "fff0c0", "ff3b3b", "1a0806", "He pulls the pin on something far too big and lobs it into the sky.")],
 "kratos": [
  ("Chaos Fire", "Chaos Inferno", "vortex", "flame", "shuriken", "ff6a2a", "ffe0a0", "ffd36a", "1a0806", "The Blades of Chaos spin into a ring of fire that swallows the foe."),
  ("Frost Rain", "Leviathan Fury", "rain", "shard", "", "9fdcff", "ffffff", "c8f0ff", "0a1424", "He throws the axe into the sky and it brings down a storm of ice."),
  ("Spartan Rage", "Spartan Rage", "rush", "flame", "", "ff4a2a", "ffd36a", "ffffff", "1a0806", "Pure fury: three charges and a final blow that cracks the ground.")],
 "aerith_gainsborough": [
  ("Planet Bloom", "Planet's Bloom", "domain", "petal", "bloom", "ff9ad8", "ffffff", "9fffb0", "1a0c1a", "A field of glowing flowers covers everything, then bursts into light over the foe."),
  ("Lifestream", "Lifestream", "beam", "leaf", "", "8fffb0", "ffffff", "ff9ad8", "06140c", "The green light of the planet rises through her staff and pours out in a river."),
  ("Seraph Rain", "Seraph Rain", "rain", "feather", "", "ffffff", "fff0ff", "ff9ad8", "140c1a", "White feathers of light fill the sky and fall on the foe.")],
 "goku": [
  ("Spirit Bomb", "Spirit Bomb", "meteor", "orb", "", "8fd8ff", "ffffff", "ffe36a", "081430", "He raises both hands and gathers energy from everything alive into one huge sphere."),
  ("Warp Rush", "Instant Transmission Rush", "barrage", "star", "", "ffd23f", "ffffff", "8fd8ff", "100c02", "He blinks in and out around the foe, hitting from everywhere at once."),
  ("Dragon Fist", "Dragon Fist", "summon", "flame", "dragon", "ffcf3a", "fff4c0", "ff6a2a", "140c02", "A golden dragon of energy coils around him and lunges through the foe.")],
 "loki": [
  ("Illusions", "Illusion Legion", "barrage", "shard", "", "4fe08a", "ffffff", "ffd36a", "06140c", "Twenty Lokis appear around the foe. Every one of them stabs."),
  ("Frost Giant", "Frost Giant Wrath", "pillar", "shard", "spikes", "9fdcff", "ffffff", "4fe08a", "0a1424", "His true blood wakes. Spikes of ice tear out of the ground."),
  ("Glory", "Glorious Purpose", "domain", "shard", "eye", "4fe08a", "ffffff", "ffd36a", "06140c", "A green world of watching eyes closes around the foe.")],
 "boba_fett": [
  ("Rocket Storm", "Rocket Barrage", "rain", "bullet", "", "ffb347", "fff2c4", "6fd0ff", "120c08", "Every launcher in the armor fires into the sky, and the rockets curve down on the foe."),
  ("Seismic", "Seismic Charge", "pillar", "ring", "", "6fd0ff", "ffffff", "ffb347", "0a1018", "A charge drops, a beat of silence, then a ring of sound splits the ground."),
  ("Bounty Hunt", "Bounty Hunt", "rush", "flame", "", "ff8a3a", "fff0c0", "6fd0ff", "120c08", "Jetpack at full burn: three passes and a flying kick.")],
 "darth_vader": [
  ("Dark Grip", "Dark Side Grip", "domain", "orb", "void", "ff2a2a", "ffffff", "ff8a8a", "100404", "The dark closes in from every side and crushes the foe in the middle."),
  ("Saber Storm", "Saber Storm", "vortex", "blade", "shuriken", "ff3030", "ffffff", "ffa0a0", "100404", "He throws the saber spinning, and it grows into a red storm around the foe."),
  ("Force Crush", "Force Crush", "meteor", "sand", "rock", "ff3a3a", "ffd0d0", "ffffff", "100404", "He pulls rock out of the ground into one great boulder and drops it.")],
 "dio_brando": [
  ("Road Roller", "Road Roller", "meteor", "star", "rock", "ffd23f", "fff6c0", "8a4aff", "140a20", "Something very heavy falls out of the sky, and he is standing on it."),
  ("Still World", "Stopped World", "domain", "ring", "clock", "ffd23f", "ffffff", "8a4aff", "0a0a1a", "Time stops. Everything happens to the foe at once when it starts again."),
  ("Knife Storm", "Knife Storm", "rain", "blade", "", "dfe8ff", "ffffff", "ffd23f", "0a0a1a", "Hundreds of knives hang frozen in the air around the foe. Then time moves.")],
 "hulk": [
  ("Worldbreaker", "World Breaker", "meteor", "sand", "rock", "6fe04a", "e8ffd0", "ffd23f", "061006", "He tears up a piece of the land the size of a house and throws it."),
  ("Earth Split", "Earth Splitter", "pillar", "sand", "spikes", "a08a5a", "e8ffd0", "6fe04a", "0c0a06", "One stomp, and the ground breaks open in a line all the way to the foe."),
  ("Rage Rush", "Rage Rush", "rush", "shard", "", "6fe04a", "ffffff", "ffd23f", "061006", "The angrier he gets, the faster he goes. Three hits and one huge one.")],
 "gojo_satoru": [
  ("Hollow Pulse", "Hollow Purple", "beam", "orb", "", "b06aff", "ffffff", "4f8cff", "0a0618", "Blue and red meet in his hand and fire as a purple light that erases a line through the field."),
  ("Endless Void", "Endless Void", "domain", "star", "void", "4f8cff", "ffffff", "b06aff", "02020a", "His domain opens: endless stars, endless information, and the foe can't move."),
  ("Blue Crush", "Blue Collapse", "vortex", "orb", "", "4f8cff", "dff0ff", "ff4a4a", "02020a", "A point of blue pulls everything in, the foe first.")],
 "luffy": [
  ("Gatling Max", "Gatling Storm", "barrage", "star", "", "ff4a3a", "ffffff", "ffd23f", "140806", "A hundred stretching punches, from a hundred angles, all at once."),
  ("Giant Pistol", "Giant Pistol", "summon", "star", "", "ff6a4a", "ffffff", "ffd23f", "140806", "He blows his arm up to giant size and drops a fist the size of a ship."),
  ("King Haki", "King's Haki", "domain", "bolt", "void", "c03aff", "ffffff", "ff4a3a", "0c0418", "His will spreads out like a storm, and the foe can't stay standing.")],
 "saitama": [
  ("Serious Fury", "Serious Flurry", "barrage", "star", "", "ffd23f", "ffffff", "ff4a4a", "100c02", "Serious punches. So many, so fast, that the air turns white."),
  ("Big Sneeze", "Serious Sneeze", "vortex", "orb", "", "dff4ff", "ffffff", "ffd23f", "0a0c14", "He sneezes. Seriously. The clouds over the whole field are gone."),
  ("One Punch", "One Punch", "rush", "star", "", "fff0a0", "ffffff", "ff4a4a", "100c02", "He stops being bored for a second and walks through the foe with one punch.")],
 "wonder_woman": [
  ("Godkiller", "Godkiller", "slash", "blade", "", "ffd36a", "ffffff", "ff3b3b", "140a04", "The god-slaying sword moves once. The cuts appear everywhere."),
  ("Lasso Storm", "Lasso Storm", "vortex", "ring", "", "ffd23f", "fff6c0", "ff4a4a", "140a04", "The golden lasso spins into a burning ring that pulls the foe in."),
  ("Amazon Bolt", "Amazon Thunder", "pillar", "bolt", "", "9fe8ff", "ffffff", "ffd36a", "0b1030", "She crosses her bracers, and lightning answers from the ground up.")],
 "sukuna": [
  ("World Slash", "World Slash", "slash", "blade", "", "ff3b3b", "ffffff", "ffd36a", "0c0202", "One cut that splits the space itself. Then the rest arrive."),
  ("Furnace", "Open Furnace", "beam", "flame", "", "ff6a2a", "fff0c0", "ff3b3b", "140604", "A bow of fire forms in his hands and fires a burning line across the field."),
  ("Shrine", "Cursed Shrine", "domain", "blade", "shrine", "ff3b3b", "ffffff", "ffd36a", "0c0202", "A shrine of blades rises, and everything inside it is cut, over and over.")],
 "levi_ackerman": [
  ("Titan Hunt", "Titan Hunter", "slash", "blade", "", "dff0ff", "ffffff", "6fd08a", "0a100c", "Steel wire, two blades and one blur. The cuts open a second later."),
  ("Spear Volley", "Thunder Spears", "rain", "bullet", "", "ffb347", "fff2c4", "6fd08a", "0a100c", "Thunder spears fill the air over the foe, and they all go off."),
  ("Cyclone", "Ackerman Cyclone", "cyclone", "blade", "", "dff0ff", "ffffff", "6fd08a", "0a100c", "He fires his wires and spins around the foe, faster and faster, until he is a storm of blades. Then one last diving cross-cut. His most powerful attack.", 200)],
 "geralt": [
  ("Igni Blaze", "Igni Inferno", "pillar", "flame", "", "ff7a2a", "fff0c0", "ffd36a", "140806", "The sign of fire, cast at full strength: columns of flame race to the foe."),
  ("Aard Storm", "Aard Tempest", "vortex", "orb", "", "9fd8ff", "ffffff", "dff0ff", "0a1018", "A wall of force spins into a storm and slams the foe."),
  ("Silver Dance", "Silver Dance", "slash", "blade", "", "dff0ff", "ffffff", "ff4a4a", "0a0a0c", "A witcher's whirl, too fast to see. The silver shines once.")],
 "master_chief": [
  ("Orbit Drop", "Orbital Drop", "meteor", "shard", "rock", "6fd0ff", "ffffff", "4fe08a", "06101a", "A drop pod falls from orbit, and it is aimed at the foe."),
  ("Grenade Rain", "Grenade Storm", "rain", "bullet", "", "6fd8ff", "ffffff", "ffb347", "06101a", "Plasma grenades, everywhere, sticking to everything."),
  ("Spartan Rush", "Spartan Charge", "rush", "shard", "", "4fe08a", "ffffff", "6fd0ff", "06101a", "Half a ton of armor at full sprint, three times, then a shoulder that ends it.")],
 "tanjiro": [
  ("Fire Wheel", "Fire Wheel", "vortex", "flame", "", "ff6a2a", "ffe0a0", "4f8cff", "140806", "His blade turns in a wheel of fire that rolls straight into the foe."),
  ("Water Dragon", "Constant Flux", "summon", "bubble", "dragon", "4fa8ff", "ffffff", "9fe8ff", "06101a", "His water form grows into a dragon that winds across the field."),
  ("Sun Dance", "Dance of the Sun", "slash", "flame", "", "ffb347", "fff6d8", "ff4a2a", "140a04", "Thirteen forms in one breath, each a line of burning sunlight.")],
 "sung_jinwoo": [
  ("Shadow Army", "Shadow Legion", "barrage", "shard", "", "8a4aff", "ffffff", "4f8cff", "06040e", "His soldiers rise from his shadow and pile onto the foe."),
  ("Monarch Void", "Monarch's Void", "domain", "star", "void", "8a4aff", "ffffff", "4f8cff", "02020a", "The shadow realm opens around the foe, and it has no way out."),
  ("Shadow Wyrm", "Shadow Wyrm", "summon", "shard", "dragon", "6a3aff", "e0d8ff", "4f8cff", "06040e", "A dragon made of shadow rises behind him and dives at the foe.")],
 "cloud_strife": [
  ("Meteorain", "Meteorain", "rain", "shard", "", "8fd8ff", "ffffff", "ffd36a", "0a1018", "He leaps, and a rain of glowing meteors follows him down."),
  ("Climhazzard", "Climhazzard", "pillar", "shard", "", "8fe8ff", "ffffff", "ffd36a", "0a1018", "One upward cut through the foe that lights the field from below."),
  ("Final Touch", "Finishing Touch", "vortex", "orb", "", "9fd8ff", "ffffff", "ffd36a", "0a1018", "The Buster Sword spins up a tornado and sends the foe into it.")],
 "ryu": [
  ("Denjin Hado", "Denjin Hadoken", "beam", "orb", "", "4fa8ff", "ffffff", "ffd36a", "06101a", "He charges with lightning around his hands and fires one huge fireball."),
  ("Tatsu Storm", "Tatsumaki Storm", "vortex", "orb", "", "dff0ff", "ffffff", "4fa8ff", "06101a", "A hurricane kick so fast it becomes a real hurricane."),
  ("Rise Dragon", "Rising Dragon", "rush", "flame", "", "ff8a3a", "fff0c0", "4fa8ff", "120804", "Three uppercuts that each go higher, the last one into the clouds.")],
 "dante": [
  ("Million Stab", "Million Stab", "barrage", "blade", "", "ff3b3b", "ffffff", "ffd36a", "140404", "His sword is everywhere at once."),
  ("Jackpot", "Jackpot", "rain", "bullet", "", "ffd23f", "fff6c0", "ff3b3b", "140404", "Ebony and Ivory, a whole sky of bullets, and a last shot. Jackpot."),
  ("Sin Trigger", "Sin Devil Trigger", "summon", "blade", "sword", "ff3b3b", "ffffff", "8a4aff", "140404", "His devil form rises behind him with a sword the length of a street.")],
 "wesker": [
  ("Uroboros", "Black Uroboros", "vortex", "leaf", "", "ff8a2a", "fff0c0", "4a3a2a", "0c0806", "Black tendrils whip out of the ground and wind into a storm around the foe."),
  ("Phantom Wave", "Phantom Strike", "barrage", "star", "", "ff8a2a", "ffffff", "ffd23f", "0c0806", "He moves faster than the eye, and the hits arrive before he does."),
  ("Burst Kill", "Burst Kill", "rush", "shard", "", "ffd23f", "ffffff", "ff8a2a", "0c0806", "Three dashes through the foe and a palm strike that ends it.")],
 "kazuya": [
  ("Devil Beam", "Devil Beam", "beam", "orb", "", "b06aff", "ffffff", "ff3b3b", "0a0418", "His devil eye charges and fires a purple beam across the field."),
  ("Thunder God", "Thunder God Gate", "pillar", "bolt", "", "8a6aff", "ffffff", "ff3b3b", "0a0418", "Purple lightning comes up out of the ground under the foe."),
  ("Devil Rising", "Devil Rising", "summon", "bolt", "", "8a4aff", "ffffff", "ff3b3b", "0a0418", "His devil form rises behind him, huge, and brings a fist down.")],
 "gon": [
  ("Limit Rock", "Limit Rock", "rush", "orb", "", "ffd23f", "ffffff", "4fe08a", "100c02", "He gives everything to one punch, and it is a lot."),
  ("Paper Storm", "Paper Storm", "rain", "orb", "", "ffe04a", "ffffff", "4fe08a", "100c02", "Nen bullets fill the air, then he lets go of all of them."),
  ("Vow of Rage", "Vow of Rage", "meteor", "orb", "", "ffd23f", "ffffff", "ff4a4a", "100c02", "A promise made in anger: a sphere of aura the size of a house.")],
 "killua": [
  ("Narukami", "Narukami", "pillar", "bolt", "", "9fd8ff", "ffffff", "dff0ff", "06101a", "Lightning walks along the ground and climbs into the sky under the foe."),
  ("Thunderclaw", "Thunderclaw", "slash", "bolt", "", "9fd8ff", "ffffff", "ffd36a", "06101a", "Sharp hands and lightning speed. The cuts glow white."),
  ("Bolt Run", "Speed of Lightning", "barrage", "bolt", "", "9fe8ff", "ffffff", "4f8cff", "06101a", "He moves as fast as his own lightning and hits from every side.")],
 "deku": [
  ("Delaware Max", "Delaware Burst", "vortex", "orb", "", "4fe08a", "ffffff", "ffd23f", "061006", "A finger flick at full power, and the wind becomes a storm."),
  ("One For All", "One For All", "summon", "bolt", "", "4fe08a", "ffffff", "ffd23f", "061006", "The power of every holder before him rises up and strikes at once."),
  ("Blackwhip", "Blackwhip", "rain", "bolt", "", "2adf7a", "e8ffe8", "ffd23f", "020a04", "Dark whips fill the sky over the foe and lash down together.")],
 "all_might": [
  ("United Smash", "United Smash", "rush", "star", "", "ffd23f", "ffffff", "4f8cff", "0c0c14", "He tells you it is fine now, because he is here. Then he hits the foe very hard."),
  ("Symbol Fist", "Symbol of Peace", "summon", "star", "", "ffd23f", "ffffff", "ff4a4a", "0c0c14", "A giant fist of light rises behind him, and it comes down with him."),
  ("Typhoon", "Typhoon Smash", "vortex", "orb", "", "dff4ff", "ffffff", "ffd23f", "0c0c14", "One punch at the air makes a typhoon.")],
 "asta": [
  ("Meteorite", "Black Meteorite", "meteor", "shard", "rock", "6fffa0", "ffffff", "2a2a2a", "020a04", "He leaps into the sky and comes down as a black meteor with his sword first."),
  ("Demon Slayer", "Demon Dweller", "slash", "blade", "", "6fffa0", "ffffff", "2a2a2a", "020a04", "The anti-magic sword cuts through everything, magic included."),
  ("Anti Storm", "Anti-Magic Storm", "vortex", "blade", "shuriken", "6fffa0", "ffffff", "2a2a2a", "020a04", "Five swords spin into a black storm that eats the foe's power.")],
 "bane": [
  ("Venom Rage", "Venom Rage", "rush", "shard", "", "6fe04a", "ffffff", "ffd23f", "060c04", "Full venom pump: three charges and a body slam that shakes the city."),
  ("Breaker", "The Breaker", "summon", "sand", "", "6fe04a", "ffffff", "ffd23f", "060c04", "He grows twice his size and brings both fists down."),
  ("Earthshaker", "Earthshaker", "pillar", "sand", "spikes", "a08a5a", "ffffff", "6fe04a", "0c0a06", "He punches the ground and it breaks in a line to the foe.")],
 "harley_quinn": [
  ("Confetti", "Confetti Bomb", "rain", "card", "", "ff4ab0", "ffffff", "4f8cff", "140612", "Party time! Bombs shaped like presents rain down on the foe."),
  ("Mega Mallet", "Mega Mallet", "summon", "card", "", "ff4ab0", "ffffff", "4f8cff", "140612", "Where did she keep a mallet that big? It doesn't matter."),
  ("Puddin Pop", "Pop Pop Pop", "barrage", "star", "", "ff4ab0", "ffffff", "4f8cff", "140612", "Cartwheels, bat swings and a pop gun from every side.")],
 "vergil": [
  ("Sword Spiral", "Spiral Swords", "rain", "blade", "", "6fa8ff", "ffffff", "dff0ff", "040814", "Blue phantom swords form a ring over the foe and fall like rain."),
  ("World Sever", "Severed World", "slash", "blade", "", "6fa8ff", "ffffff", "dff0ff", "040814", "He sheathes the Yamato. Only then does the world fall apart."),
  ("Doppelganger", "Doppelganger", "barrage", "blade", "", "6fa8ff", "ffffff", "dff0ff", "040814", "His shadow fights beside him, and they strike from both sides at once.")],
 "heihachi": [
  ("Sky Hammer", "Heaven's Hammer", "pillar", "bolt", "", "9fd8ff", "ffffff", "ffd36a", "06101a", "His fist hits the ground and pillars of lightning rise up."),
  ("Wind God", "Wind God Rush", "rush", "star", "", "ffd23f", "ffffff", "9fd8ff", "06101a", "A chain of wind god fists, each one faster, the last one the hardest."),
  ("Mishima Fury", "Mishima Wrath", "summon", "bolt", "", "9fd8ff", "ffffff", "ffd36a", "06101a", "A giant of lightning rises behind him and punches like he does.")],
 "scorpion": [
  ("Netherrealm", "Netherrealm Gate", "pillar", "flame", "", "ff6a2a", "fff0c0", "ffd23f", "140602", "The floor opens to the realm of fire, and it comes up in columns."),
  ("Kunai Storm", "Kunai Storm", "rain", "blade", "", "ffd23f", "fff6c0", "ff6a2a", "140602", "Kunai on chains fill the air over the foe. Get over here."),
  ("Hell Blink", "Hell Blink", "barrage", "flame", "", "ff6a2a", "ffe0a0", "ffd23f", "140602", "He teleports again and again, a burst of fire at every hit.")],
 "green_lantern": [
  ("Green Legion", "Green Legion", "barrage", "ring", "", "4fff7a", "ffffff", "e8ffe8", "021004", "Constructs of soldiers, planes and fists hit from every side."),
  ("Mega Fist", "Mega Construct", "summon", "ring", "", "4fff7a", "ffffff", "e8ffe8", "021004", "His ring builds a green giant, and the giant swings."),
  ("Willpower", "Willpower Beam", "beam", "ring", "", "4fff7a", "ffffff", "e8ffe8", "021004", "All of his will in one green beam.")],
 "black_adam": [
  ("Shazam Storm", "Shazam Storm", "pillar", "bolt", "", "ffd23f", "ffffff", "9fe8ff", "100c02", "He calls the old lightning, and it comes down in columns."),
  ("God Descent", "God's Descent", "meteor", "bolt", "", "ffd23f", "ffffff", "9fe8ff", "100c02", "He flies up out of sight and comes back down like a falling star."),
  ("Champion", "Champion's Rush", "rush", "bolt", "", "ffd23f", "ffffff", "9fe8ff", "100c02", "Three strikes at the speed of lightning and one that ends it.")],
 "lex_luthor": [
  ("Satellite", "Satellite Strike", "pillar", "orb", "", "4fe08a", "ffffff", "8a4aff", "040c06", "His satellite fires down from orbit, again and again."),
  ("Warsuit Fire", "Warsuit Barrage", "rain", "bullet", "", "8a4aff", "ffffff", "4fe08a", "06040e", "Every weapon in the warsuit fires at once."),
  ("Kryptonova", "Kryptonite Nova", "domain", "shard", "void", "4fe08a", "ffffff", "8a4aff", "020a04", "A field of green radiation opens around the foe.")],
 "sub_zero": [
  ("Polar Blast", "Polar Blast", "beam", "shard", "", "9fe8ff", "ffffff", "dff0ff", "06101a", "A beam of cold that freezes the air it passes through."),
  ("Glacier", "Glacier Spikes", "pillar", "shard", "spikes", "9fe8ff", "ffffff", "dff0ff", "06101a", "Ice tears out of the ground in a line of spikes."),
  ("Zero Domain", "Absolute Zero", "domain", "shard", "void", "9fe8ff", "ffffff", "dff0ff", "02060c", "Everything goes still and white, and the foe freezes in place.")],
 "jotaro": [
  ("Stop Time", "Star Platinum: Stop", "domain", "ring", "clock", "b06aff", "ffffff", "ffd23f", "0a0418", "Time stops for everyone but him. A lot happens in that second."),
  ("Ora Storm", "Ora Storm", "barrage", "star", "", "b06aff", "ffffff", "ffd23f", "0a0418", "His stand punches faster than the eye can follow, from every side."),
  ("Star Smash", "Star Smash", "rush", "star", "", "b06aff", "ffffff", "ffd23f", "0a0418", "Three huge punches, then a fourth that sends the foe through the floor.")],
 "raiden": [
  ("Storm God", "God of Storms", "pillar", "bolt", "", "9fe8ff", "ffffff", "ffffff", "06101a", "He raises his hand and the lightning answers in columns."),
  ("Electric Fly", "Electric Fly", "rush", "bolt", "", "9fe8ff", "ffffff", "ffd36a", "06101a", "He flies through the foe as a bolt of lightning, three times."),
  ("Elder Storm", "Elder Storm", "meteor", "bolt", "", "9fe8ff", "ffffff", "ffd36a", "06101a", "He gathers the storm into one sphere and drops it on the foe.")],
 "chun_li": [
  ("Kikosho", "Kikosho", "vortex", "orb", "", "6fb0ff", "ffffff", "ffd36a", "06101a", "A sphere of chi swells around her and catches the foe in it."),
  ("Phoenix Kick", "Phoenix Kick", "rush", "flame", "", "ff8a3a", "fff0c0", "6fb0ff", "120804", "She flips through the foe on a trail of fire."),
  ("1000 Kicks", "Thousand Kick", "barrage", "star", "", "6fb0ff", "ffffff", "ffd36a", "06101a", "So many kicks it looks like a hundred legs.")],
 "lara_croft": [
  ("Firestorm", "Firestorm Volley", "rain", "flame", "", "ff7a2a", "fff0c0", "ffd36a", "140806", "She fills the sky with fire arrows and lets them fall."),
  ("Lost Relic", "Lost Relic", "domain", "star", "eye", "ffd36a", "ffffff", "4fe08a", "100c02", "An old relic wakes up and the tomb's power fills the field."),
  ("Gun Kata", "Gun Kata", "barrage", "bullet", "", "ffd23f", "ffffff", "ff7a2a", "100c02", "Two pistols, flips and rolls, and bullets from every angle.")],
 "shao_kahn": [
  ("Emperor Fall", "Emperor's Wrath", "meteor", "sand", "rock", "ff3b3b", "ffd0a0", "ffd23f", "140202", "The sky over Outworld drops a mountain on the foe."),
  ("Soul Harvest", "Soul Harvest", "vortex", "orb", "", "8aff6a", "ffffff", "ff3b3b", "060c04", "A storm of souls swirls around the foe and pulls at its strength."),
  ("Kahn Hammer", "Kahn's Hammer", "summon", "sand", "", "ff3b3b", "ffd0a0", "ffd23f", "140202", "A giant emperor of fire rises and swings a hammer.")],
 "akuma": [
  ("Armageddon", "Demon Armageddon", "meteor", "flame", "", "ff3b3b", "ffd0a0", "8a4aff", "140206", "A sphere of dark power falls from the sky and the ground opens."),
  ("Messatsu", "Messatsu Rush", "barrage", "star", "", "ff3b3b", "ffffff", "8a4aff", "140206", "A demon's fists, too many to count, too fast to see."),
  ("Tenma Fire", "Tenma Fireballs", "rain", "orb", "", "8a4aff", "ffffff", "ff3b3b", "0a0414", "From high in the air he throws dark fireballs, dozens of them.")],
 "naruto": [
  ("Beast Bomb", "Tailed Beast Bomb", "meteor", "orb", "", "ff8a3a", "ffffff", "8a4aff", "140a04", "A sphere of chakra so big and so bright it turns night to day."),
  ("Clone Army", "Clone Army", "barrage", "star", "", "ff8a3a", "ffffff", "4f8cff", "140a04", "A thousand clones, a thousand punches."),
  ("Nine Tails", "Nine Tails Chakra", "summon", "flame", "", "ff8a3a", "ffe0a0", "ffd23f", "140a04", "The fox's chakra rises behind him like a giant and strikes.")],
 "sasuke": [
  ("Indra Arrow", "Indra's Arrow", "beam", "bolt", "", "b06aff", "ffffff", "4f8cff", "0a0418", "A bow of purple flame, an arrow of lightning, and one shot across the field."),
  ("Black Blaze", "Blaze Release", "pillar", "flame", "", "8a4aff", "ffffff", "ff4a4a", "06020c", "Black-purple flames climb out of the ground and do not go out."),
  ("Susanoo", "Perfect Susanoo", "summon", "flame", "sword", "b06aff", "ffffff", "4f8cff", "0a0418", "A purple armored giant rises around him and swings its sword.")],
 "kakashi": [
  ("Violet Bolt", "Purple Lightning", "slash", "bolt", "", "b8a0ff", "ffffff", "9fd8ff", "0a0818", "Lightning cuts from every angle in the time it takes to blink."),
  ("Kamui Rift", "Kamui Rift", "domain", "star", "void", "8a6aff", "ffffff", "9fd8ff", "02020a", "A swirling hole in space opens around the foe."),
  ("Hound Rush", "Lightning Hound", "rush", "bolt", "", "9fd8ff", "ffffff", "b8a0ff", "06101a", "A hound made of lightning runs through the foe three times.")],
 "itachi": [
  ("Totsuka", "Totsuka Seal", "summon", "flame", "sword", "ff4a4a", "ffffff", "ffd36a", "140404", "A red giant rises around him with a sword that seals what it cuts."),
  ("Crow Storm", "Crow Storm", "rain", "feather", "", "8a8aa8", "ffffff", "ff4a4a", "06060c", "The sky fills with crows, and they all dive."),
  ("Moon Dream", "Moon Dream", "domain", "orb", "eye", "ff3b3b", "ffffff", "1a1a1a", "0c0202", "A red moon world where one second lasts three days.")],
 "madara": [
  ("Susanoo Cut", "Susanoo Cleave", "summon", "flame", "sword", "6fa8ff", "ffffff", "8a4aff", "040814", "A giant blue armored warrior rises and brings its sword down."),
  ("Twin Meteors", "Twin Meteors", "meteor", "sand", "rock", "ff8a3a", "ffe0a0", "ff3b3b", "140804", "One meteor would be enough. He brings two."),
  ("Fire Sea", "Fire Annihilation", "pillar", "flame", "", "ff6a2a", "fff0c0", "ffd23f", "140602", "The whole field becomes a sea of fire.")],
 "minato": [
  ("Flash Dance", "Flash Formation", "barrage", "bolt", "", "ffe04a", "ffffff", "4f8cff", "100c02", "He teleports to every marker at once. Each one is a hit."),
  ("Reaper Seal", "Reaper Seal", "domain", "ring", "void", "8a8aa8", "ffffff", "ffe04a", "02020a", "A sealing world closes around the foe."),
  ("Spiral Flash", "Spiral Flash", "rush", "orb", "", "4f8cff", "ffffff", "ffe04a", "06101a", "A spinning sphere in his hand, delivered from three directions.")],
 "rock_lee": [
  ("Night Guy", "Night Guy", "rush", "flame", "", "ff3b3b", "ffd0a0", "ffd23f", "140202", "The eighth gate. A red trail of steam and a kick that bends the air."),
  ("Hidden Lotus", "Hidden Lotus", "barrage", "star", "", "4fe08a", "ffffff", "ff3b3b", "061006", "He opens the gates and kicks the foe into the air, again and again."),
  ("Leaf Cyclone", "Leaf Cyclone", "vortex", "leaf", "", "4fe08a", "ffffff", "ffd23f", "061006", "He spins so hard the leaves around him become a cyclone.")],
 "gaara": [
  ("Sand Tsunami", "Sand Tsunami", "pillar", "sand", "spikes", "c8a060", "fff0c0", "8a6a4a", "140c06", "The sand rises in waves and spikes and crashes onto the foe."),
  ("Sand Meteor", "Desert Meteor", "meteor", "sand", "rock", "c8a060", "fff0c0", "8a6a4a", "140c06", "All the sand in the field packs into one ball and falls from the sky."),
  ("Sand Spears", "Sand Spears", "rain", "sand", "", "c8a060", "fff0c0", "ff6a4a", "140c06", "Spears of hard sand form over the foe and fall.")],
 "joker": [
  ("Last Laugh", "Last Laugh", "domain", "petal", "bloom", "8aff6a", "ffffff", "b06aff", "060c04", "Green gas, purple flowers, and a laugh you hear in your bones."),
  ("Wild Cards", "Wild Cards", "rain", "card", "", "ffffff", "ffffff", "ff3b3b", "06060c", "A whole deck of razor cards hangs in the air, then flies."),
  ("Joy Buzz", "Joy Buzzer", "barrage", "bolt", "", "8aff6a", "ffffff", "b06aff", "060c04", "A handshake, a buzz, another handshake, another buzz.")],
 "superman": [
  ("Heat Vision", "Heat Vision", "beam", "orb", "", "ff3b3b", "ffffff", "ffd23f", "140404", "His eyes glow red and burn a line across the field."),
  ("Arctic Blow", "Arctic Breath", "pillar", "shard", "spikes", "9fe8ff", "ffffff", "4f8cff", "06101a", "One breath, and the field freezes into spikes of ice."),
  ("Solar Flare", "Solar Flare", "meteor", "orb", "", "ffd23f", "ffffff", "ff3b3b", "100c02", "He lets out every bit of sunlight he has stored, all at once.")],
 "miles_morales": [
  ("Venom Strike", "Venom Strike", "beam", "bolt", "", "ffe04a", "ffffff", "ff3b3b", "0a0806", "His venom charge builds until it bursts out as a bolt."),
  ("Camo Strike", "Camo Strike", "barrage", "bolt", "", "ffe04a", "ffffff", "ff3b3b", "0a0806", "He vanishes, and the hits come from nowhere.")],
 "spider_man_2099": [
  ("Talon Storm", "Talon Storm", "slash", "blade", "", "ff3b3b", "ffffff", "4f8cff", "06081a", "Talons from the future, a hundred cuts in a second."),
  ("Future Web", "Future Web", "rain", "ring", "", "4f8cff", "ffffff", "ff3b3b", "06081a", "Webs from the year 2099 fill the sky and fall.")],
 "batman_arkham": [
  ("Freeflow", "Freeflow Combo", "barrage", "star", "", "9aa0c8", "ffffff", "ffd23f", "07070f", "He moves from blow to blow and never stops."),
  ("Silent Hit", "Silent Knight", "slash", "blade", "", "9aa0c8", "ffffff", "ffd23f", "07070f", "Smoke, silence, and then every hit at once.")],
}

def main():
    chars = {}
    for f in ["humanmons", "new_heroes", "shinobi_fighters", "arena_guest_fighters", "arena_alternate_looks", "batman_arena_variants"]:
        for c in json.load(open(ROOT / f"data/characters/{f}.json"))["characters"]:
            chars[c["id"]] = c
    moves, heroes = [], {}
    for hid, rows in S.items():
        assert hid in chars, hid
        ids = []
        for i, r in enumerate(rows):
            name, full, style, motif, shape, c1, c2, c3, sky, text = r[:10]
            power = r[10] if len(r) > 10 else POWER[i]
            assert len(name) <= 12, name
            mid = "art_%s_%d" % (hid, i + 1)
            art = {"style": style, "motif": motif, "c1": c1, "c2": c2, "c3": c3, "sky": sky}
            if shape:
                art["shape"] = shape
            moves.append({"id": mid, "name": name, "full_name": full, "stone": chars[hid]["stone"], "power": power, "pp": 1,
                          "description": text, "art": art})
            ids.append(mid)
        heroes[hid] = ids
    missing = [h for h, c in chars.items() if c.get("kind", "humanmon") == "humanmon" and h not in heroes]
    assert not missing, missing
    out = {"_about": "Made by tools/make_hero_specials.py. SPECIAL MOVES: 1 PP each, once per battle.", "moves": moves, "hero_specials": heroes}
    (ROOT / "data/moves/hero_specials.json").write_text(json.dumps(out, indent=1, ensure_ascii=False) + "\n")
    print(len(heroes), "heroes,", len(moves), "specials")

if __name__ == "__main__":
    main()
