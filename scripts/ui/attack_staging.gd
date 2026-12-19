class_name AttackStaging
extends RefCounted
## How a move without its own authored clip is staged on the battle screen.
##
##   melee  - the attacker dashes across to the target, strikes, and dashes home
##   ranged - wind-up, a projectile travels to the target, impact on arrival
##   cast   - no travel: power gathers on the attacker, then lands on the target
##   none   - support moves (power 0) keep the small in-place lunge
##
## Ranged moves also pick a shot shape: orb, bullets, beam or wave.
## Decided from the move id alone, so it is data-free and easy to test.

const BULLETS := ["pistol", "rifle", "ee3", "samurai_edge", "ebony", "vulcan", "knife", "kunai_flick",
	"shuriken", "ki_blast", "web_storm", "missiles", "daggers", "batarang", "sand_volley", "sting_shot",
	"summoned_swords", "missile_pod", "rope_arrow", "explosive_arrow"]
const BEAMS := ["laser", "beam", "kamehameha", "ward", "flamethrower", "hollow_purple", "kirin",
	"lightning", "thunderstorm", "fuga", "space_ripper", "amaterasu", "scepter_blast",
	"hellfire_breath", "kryptonite_cannon", "shazam_strike"]
const WAVES := ["aard", "wave", "quicksand", "ink_flood", "stone_spike", "shockwave", "thunderclap",
	"dismantle", "majestic_destroyer", "desert_burial", "storm",
	"texas_smash", "delaware_smash"]
const ORBS := ["hadoken", "blast", "fireball", "grenade", "rocket", "jetpack_missile", "rasenshuriken",
	"web_shot", "_throw", "boulder", "ink_dart", "ink_splash", "tempest_orb", "lapse_blue", "reversal_red",
	"igni", "gum_gum_pistol", "widows_bite", "sand_shuriken", "sand_coffin", "fireball_sweep", "guiding_thunder",
	"meteor_descent", "lasso",
	"jajanken_paper", "pop_gun", "ice_ball", "kikoken"]
const MELEE := ["lightning_blade", "chidori", "rasengan", "energy_sword",
	"lightning_legs", "lightning_palm"]
const CASTS := ["force_choke", "tsukuyomi", "sharingan", "rulers_authority", "unlimited_void",
	"malevolent_shrine", "za_warudo", "kamui", "arise", "fold_space", "rift_tear", "time_stop", "midnight_toll",
	"mischief_storm", "great_gospel",
	"judgment_cut"]


static func style(move_id: String, power: int) -> String:
	if power <= 0:
		return "none"
	for k in MELEE:
		if move_id.contains(k):
			return "melee"
	for k in CASTS:
		if move_id.contains(k):
			return "cast"
	if shot(move_id) != "":
		return "ranged"
	return "melee"


const LEAPS := ["kick", "slam", "smash", "drop", "stomp", "meteor", "dragon", "shoryuken", "quake", "bazooka",
	"giant_fist", "seismic", "hammer", "peacock", "lotus", "gates", "serious_punch", "demon_god_fist", "devil_trigger",
	"jajanken_rock", "mallet", "demon_scissors", "godfist", "god_fist", "sky_dive", "shoryu", "back_breaker"]
const BLINKS := ["shadow_step", "instant_transmission", "ghost", "flash_intercept", "warp", "speed", "phantom",
	"blur", "raijin", "side_hops", "wesker_jab", "substitution", "crow_feint", "mirror", "clone_feint",
	"godspeed", "teleport", "rapid_slash", "raging_demon"]
const SPINS := ["whirl", "spin", "wheel", "cyclone", "odm", "hell_sweep", "witcher",
	"cartwheel", "spinning_bird"]
const BLADES := ["slash", "sword", "blade", "cut", "cleave", "katana", "kusanagi", "stinger", "omnislash", "braver",
	"dagger", "dismantle", "saber", "captains_fury", "whirl", "odm", "hinokami", "sun_halo", "water_wheel", "rebellion",
	"buster", "kunai", "gunbai", "chaos", "lightning_blade", "energy_sword", "silver_sword", "widows_bite",
	"anti_magic", "bull_thrust", "divider", "axe", "spear", "yamato"]


## How a melee attacker gets there: run, leap (arcs up and lands hard), blink (vanishes and
## reappears beside the target) or spin (spins in like a top).
static func motion(move_id: String) -> String:
	for k in BLINKS:
		if move_id.contains(k):
			return "blink"
	for k in SPINS:
		if move_id.contains(k):
			return "spin"
	for k in LEAPS:
		if move_id.contains(k):
			return "leap"
	return "run"


## What the hit looks like where it lands: blade (slash marks), blunt (shock ring and dust),
## or the shot / cast kind.
static func impact(move_id: String, power: int) -> String:
	var st := style(move_id, power)
	if st == "ranged":
		return shot(move_id)
	if st == "cast":
		return "cast"
	if st == "none":
		return ""
	for k in BLADES:
		if move_id.contains(k):
			return "blade"
	return "blunt"


## "" for a move that is not ranged.
static func shot(move_id: String) -> String:
	for k in BEAMS:
		if move_id.contains(k):
			return "beam"
	for k in BULLETS:
		if move_id.contains(k):
			return "bullets"
	for k in WAVES:
		if move_id.contains(k):
			return "wave"
	for k in ORBS:
		if move_id.contains(k):
			return "orb"
	return ""


## Draws one travelling shot. s = {from, to, t, dur, col, kind, big, hold}
static func draw_shot(ci: CanvasItem, s: Dictionary) -> void:
	var from: Vector2 = s["from"]
	var to: Vector2 = s["to"]
	var dur := maxf(float(s["dur"]), 0.001)
	var t := float(s["t"])
	var k := clampf(t / dur, 0.0, 1.0)
	var col: Color = s["col"]
	var big := bool(s.get("big", false))
	var fade := 1.0 if t <= dur else clampf(1.0 - (t - dur) / maxf(float(s.get("hold", 0.15)), 0.01), 0.0, 1.0)
	var dir := (to - from).normalized()
	var side := Vector2(-dir.y, dir.x)
	match str(s["kind"]):
		"beam":
			var head := from.lerp(to, k)
			var w := (16.0 if big else 8.0) * (0.75 + 0.25 * sin(t * 60.0))
			ci.draw_line(from, head, Color(col, 0.35 * fade), w * 2.2)
			ci.draw_line(from, head, Color(col, 0.9 * fade), w)
			ci.draw_line(from, head, Color(1, 1, 1, fade), w * 0.38)
			ci.draw_circle(from, w * 0.9, Color(1, 1, 1, 0.8 * fade))
			ci.draw_circle(head, w * 1.1, Color(col, 0.8 * fade))
			ci.draw_circle(head, w * 0.6, Color(1, 1, 1, fade))
		"charge":
			var g := (6.0 + 10.0 * k) * (1.3 if big else 1.0)
			ci.draw_circle(from, g * 1.8, Color(col, 0.25 * k))
			ci.draw_circle(from, g, Color(col, 0.8))
			ci.draw_circle(from, g * 0.45, Color(1, 1, 1, 0.95))
			for j in 6:
				var ang := t * 9.0 + TAU * float(j) / 6.0
				var rr := lerpf(34.0, g, k)
				ci.draw_circle(from + Vector2.from_angle(ang) * rr, 2.0, Color(col.lerp(Color.WHITE, 0.5), 0.9))
		"bullets":
			for i in 3:
				var kk := clampf((t - float(i) * dur * 0.22) / (dur * 0.56), 0.0, 1.0)
				if kk <= 0.0 or kk >= 1.0:
					continue
				var p := from.lerp(to, kk) + side * (float(i) - 1.0) * 6.0
				ci.draw_line(p - dir * 14.0, p, Color(col, 0.7 * fade), 3.0)
				ci.draw_circle(p, 2.6, Color(1, 1, 1, fade))
		"wave":
			var p := from.lerp(to, k)
			var r := (26.0 if big else 18.0) * (0.6 + 0.4 * k)
			var a0 := dir.angle()
			for j in 3:
				var rr := r - float(j) * 5.0
				ci.draw_arc(p - dir * float(j) * 7.0, rr, a0 - 1.1, a0 + 1.1, 12, Color(col, (0.85 - 0.25 * j) * fade), 4.0 - j)
		_:
			# orb: a glowing ball with a short comet tail, slight arc for thrown things
			var arc := sin(k * PI) * (-30.0 if bool(s.get("lob", false)) else 0.0)
			var p := from.lerp(to, k) + Vector2(0, arc)
			var r := (22.0 if big else 13.0) * (0.85 + 0.15 * sin(t * 40.0))
			for j in 5:
				var tail := p - dir * float(j + 1) * r * 0.55
				ci.draw_circle(tail, r * (0.8 - j * 0.13), Color(col, (0.4 - j * 0.07) * fade))
			ci.draw_circle(p, r * 1.35, Color(col, 0.35 * fade))
			ci.draw_circle(p, r, Color(col, 0.95 * fade))
			ci.draw_circle(p, r * 0.5, Color(1, 1, 1, fade))


## Converging rings on the target, for cast moves. r = {at, t, dur, col}
static func draw_cast(ci: CanvasItem, r: Dictionary) -> void:
	var t := float(r["t"])
	var dur := maxf(float(r["dur"]), 0.001)
	var k := clampf(t / dur, 0.0, 1.0)
	var at: Vector2 = r["at"]
	var col: Color = r["col"]
	var fade := 1.0 if t <= dur else clampf(1.0 - (t - dur) / 0.2, 0.0, 1.0)
	for j in 3:
		var kk := fposmod(k + float(j) / 3.0, 1.0)
		var rad := lerpf(70.0, 6.0, kk)
		ci.draw_arc(at, rad, 0.0, TAU, 24, Color(col, (0.3 + 0.6 * kk) * fade), 3.0)
	ci.draw_circle(at, 6.0 + 10.0 * k, Color(col, 0.5 * k * fade))


## An expanding ring where a hit lands. r = {at, t, dur, col, r0, r1, w}
static func draw_ring(ci: CanvasItem, r: Dictionary) -> void:
	var k := clampf(float(r["t"]) / maxf(float(r["dur"]), 0.001), 0.0, 1.0)
	var e := 1.0 - pow(1.0 - k, 3.0)
	var rad := lerpf(float(r["r0"]), float(r["r1"]), e)
	var col: Color = r["col"]
	draw_ellipse_ring(ci, r["at"], rad, float(r.get("squash", 1.0)), Color(col, 1.0 - k), float(r["w"]) * (1.0 - 0.6 * k))


static func draw_ellipse_ring(ci: CanvasItem, at: Vector2, rad: float, squash: float, col: Color, w: float) -> void:
	var pts := PackedVector2Array()
	for i in 33:
		var a := TAU * float(i) / 32.0
		pts.append(at + Vector2(cos(a) * rad, sin(a) * rad * squash))
	ci.draw_polyline(pts, col, maxf(w, 1.0))


## A slash mark that cuts across and fades. s = {a, b, t, dur, col}
static func draw_slash(ci: CanvasItem, s: Dictionary) -> void:
	var k := clampf(float(s["t"]) / maxf(float(s["dur"]), 0.001), 0.0, 1.0)
	var a: Vector2 = s["a"]
	var b: Vector2 = s["b"]
	var grow := clampf(k * 4.0, 0.0, 1.0)
	var tip := a.lerp(b, grow)
	var fade := 1.0 - clampf((k - 0.25) / 0.75, 0.0, 1.0)
	var col: Color = s["col"]
	ci.draw_line(a, tip, Color(col, 0.5 * fade), 9.0)
	ci.draw_line(a, tip, Color(col.lerp(Color.WHITE, 0.4), 0.9 * fade), 4.0)
	ci.draw_line(a, tip, Color(1, 1, 1, fade), 1.5)
