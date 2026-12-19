extends RefCounted
## Metadata for the selected HUMANMON move strips. Filenames are generated from
## game ids, not display names. Unknown fighters/moves intentionally use Row 1.

const DIR := "res://assets/battle/move_strips/"
const FRAME := Vector2i(384, 128)
const COLUMNS := 8
const NATIVE_SQUARE_FRAME := Vector2i(128, 128)
const NATIVE_SQUARE_COLUMNS := 6
const BASE_ONLY_SQUARE_ACTORS := {"luffy": true, "saitama": true, "wonder_woman": true, "sukuna": true, "levi_ackerman": true, "geralt": true, "master_chief": true, "tanjiro": true, "sung_jinwoo": true, "cloud_strife": true, "ryu": true, "dante": true, "wesker": true, "kazuya": true, "gon": true, "killua": true, "deku": true, "all_might": true, "asta": true, "bane": true, "harley_quinn": true, "vergil": true, "heihachi": true, "scorpion": true, "green_lantern": true, "black_adam": true, "lex_luthor": true, "sub_zero": true, "jotaro": true, "raiden": true, "chun_li": true, "lara_croft": true, "shao_kahn": true, "akuma": true}
const CONTACT_SEC := 0.3
const MOVES := {
	"iron_man": {
		"punch": Vector2i(14, 7),
		"laser": Vector2i(16, 7),
		"mega_beam": Vector2i(28, 9),
		"missiles": Vector2i(20, 10),
	},
	"batman": {
		"punch": Vector2i(14, 6),
		"batarang": Vector2i(16, 9),
		"dark_knight": Vector2i(24, 12),
		"grapple_kick": Vector2i(18, 9),
	},
	"black_widow": {
		"kick": Vector2i(14, 7),
		"red_room_flurry": Vector2i(22, 7),
		"sting_shot": Vector2i(20, 8),
		"widows_bite": Vector2i(16, 7),
	},
	"captain_america": {
		"hero_charge": Vector2i(20, 9),
		"kick": Vector2i(14, 7),
		"shield_bash": Vector2i(16, 8),
		"shield_throw": Vector2i(20, 9),
	},
	"deadpool": {
		"katana_slash": Vector2i(16, 6),
		"maximum_effort": Vector2i(24, 6),
		"pistol_volley": Vector2i(18, 4),
		"slam": Vector2i(14, 6),
	},
	"edward_elric": {
		"clever_trap": Vector2i(18, 9),
		"giant_fist": Vector2i(24, 12),
		"headbutt": Vector2i(14, 6),
		"stone_spike": Vector2i(18, 8),
	},
	"flash": {
		"bolt_jab": Vector2i(16, 7),
		"quick_hit": Vector2i(14, 6),
		"speed_blur": Vector2i(18, 5),
		"super_speed": Vector2i(24, 6),
	},
	"spider_man": {
		"flip_kick": Vector2i(16, 8),
		"spider_punch": Vector2i(14, 7),
		"web_shot": Vector2i(16, 7),
		"web_storm": Vector2i(24, 9),
	},
	"thor": {
		"hammer_throw": Vector2i(20, 9),
		"lightning": Vector2i(18, 7),
		"slam": Vector2i(16, 8),
		"thunderstorm": Vector2i(26, 9),
	},
	"aerith_gainsborough": {
		"arcane_ward": Vector2i(18, 9),
		"great_gospel": Vector2i(20, 11),
		"healing_wind": Vector2i(16, 8),
		"tempest_orb": Vector2i(14, 8),
	},
	"boba_fett": {
		"ee3_burst": Vector2i(14, 7),
		"jetpack_missile": Vector2i(16, 9),
		"seismic_charge": Vector2i(20, 13),
		"wrist_flamethrower": Vector2i(18, 9),
	},
	"darth_vader": {
		"force_choke": Vector2i(20, 10),
		"imperial_cleave": Vector2i(16, 8),
		"saber_throw": Vector2i(18, 9),
		"sith_storm": Vector2i(20, 11),
	},
	"dio_brando": {
		"knife_barrage": Vector2i(14, 7),
		"muda_barrage": Vector2i(18, 9),
		"space_ripper": Vector2i(18, 9),
		"za_warudo_road_roller": Vector2i(22, 13),
	},
	"gojo_satoru": {
		"hollow_purple": Vector2i(24, 15),
		"lapse_blue": Vector2i(24, 16),
		"reversal_red": Vector2i(24, 15),
		"unlimited_void": Vector2i(24, 14),
	},
	"goku": {
		"instant_transmission_strike": Vector2i(16, 8),
		"kamehameha": Vector2i(22, 12),
		"ki_blast_volley": Vector2i(14, 7),
		"meteor_rush": Vector2i(16, 8),
	},
	"hulk": {
		"boulder_hurl": Vector2i(16, 9),
		"gamma_charge": Vector2i(14, 7),
		"thunderclap": Vector2i(18, 9),
		"worldbreaker_smash": Vector2i(20, 11),
	},
	"kratos": {
		"blades_of_chaos_cyclone": Vector2i(20, 11),
		"frost_throw": Vector2i(18, 9),
		"leviathan_cleave": Vector2i(16, 8),
		"spartan_shield_bash": Vector2i(14, 7),
	},
	"loki": {
		"arcane_scepter_blast": Vector2i(18, 9),
		"illusion_daggers": Vector2i(14, 7),
		"jotun_mischief_storm": Vector2i(20, 11),
		"mirror_ambush": Vector2i(16, 8),
	},
	"batman_arkham": {
		"batmobile_emp_shockwave": Vector2i(20, 10),
		"batmobile_pursuit_ram": Vector2i(18, 9),
		"batmobile_self_destruction": Vector2i(24, 14),
		"batmobile_vulcan_barrage": Vector2i(20, 11),
		"batarang": Vector2i(16, 8),
		"dark_knight": Vector2i(24, 13),
		"grapple_kick": Vector2i(18, 9),
		"punch": Vector2i(16, 8),
	},
	# the 14 new heroes and villains (Gemini art, docs/CHAPTER3.md "New heroes"): ultimates only
	"luffy": {"jet_gatling": Vector2i(24, 12)},
	"saitama": {"serious_punch": Vector2i(24, 12)},
	"wonder_woman": {"bracer_blast": Vector2i(24, 12)},
	"sukuna": {"malevolent_shrine": Vector2i(24, 12)},
	"levi_ackerman": {"captains_fury": Vector2i(24, 12)},
	"geralt": {"witcher_whirl": Vector2i(24, 12)},
	"master_chief": {"spartan_laser": Vector2i(24, 12)},
	"tanjiro": {"sun_halo_dragon": Vector2i(24, 12)},
	"sung_jinwoo": {"arise": Vector2i(24, 12)},
	"cloud_strife": {"omnislash": Vector2i(24, 12)},
	"ryu": {"shinku_hadoken": Vector2i(24, 12)},
	"dante": {"devil_trigger": Vector2i(24, 12)},
	"wesker": {"phantom_rush": Vector2i(24, 12)},
	"kazuya": {"electric_wind_god_fist": Vector2i(24, 12)},
	"gon": {"jajanken_rock": Vector2i(24, 12)},
	"killua": {"godspeed": Vector2i(24, 12)},
	"deku": {"detroit_smash": Vector2i(24, 12)},
	"all_might": {"plus_ultra_smash": Vector2i(24, 12)},
	"asta": {"black_divider": Vector2i(24, 12)},
	"bane": {"venom_slam": Vector2i(24, 12)},
	"harley_quinn": {"big_mallet_swing": Vector2i(24, 12)},
	"vergil": {"judgment_cut_end": Vector2i(24, 12)},
	"heihachi": {"thunder_god_fist": Vector2i(24, 12)},
	"scorpion": {"hellfire_spear": Vector2i(24, 12)},
	"green_lantern": {"ring_construct": Vector2i(24, 12)},
	"black_adam": {"shazam_strike": Vector2i(24, 12)},
	"lex_luthor": {"kryptonite_cannon": Vector2i(24, 12)},
	"sub_zero": {"ice_klone_blast": Vector2i(24, 12)},
	"jotaro": {"ora_rush": Vector2i(24, 12)},
	"raiden": {"lightning_storm": Vector2i(24, 12)},
	"chun_li": {"kikoken": Vector2i(24, 12)},
	"lara_croft": {"explosive_arrow": Vector2i(24, 12)},
	"shao_kahn": {"wrath_hammer": Vector2i(24, 12)},
	"akuma": {"raging_demon": Vector2i(24, 12)},
}


static func find(character_id: String, move_id: String, transformed: bool) -> Dictionary:
	if not MOVES.has(character_id):
		return {}
	var moves: Dictionary = MOVES[character_id]
	if not moves.has(move_id):
		return {}
	var square := BASE_ONLY_SQUARE_ACTORS.has(character_id)
	if square and transformed:
		return {} # No transformed clips were provided for these fighters.
	var frame_size := NATIVE_SQUARE_FRAME if square else FRAME
	var columns := NATIVE_SQUARE_COLUMNS if square else COLUMNS
	var frames: Vector2i = moves[move_id]
	var form := "transformed" if transformed else "classic"
	# The final Arkham HTML embeds both move kits. Its vehicle files keep
	# the previous asset prefix; there is no longer a separate fighter.
	var asset_actor := "batman_batmobile" if character_id == "batman_arkham" and move_id.begins_with("batmobile_") else character_id
	var path := DIR + "%s_%s_%s.png" % [asset_actor, form, move_id]
	if not ResourceLoader.exists(path, "Texture2D"):
		return {}
	var tex := ResourceLoader.load(path, "Texture2D") as Texture2D
	var rows := ceili(float(frames.x) / float(columns))
	if tex == null or Vector2i(tex.get_size()) != Vector2i(frame_size.x * columns, frame_size.y * rows):
		return {}
	return {"texture": tex, "count": frames.x, "contact": frames.y, "frame_size": frame_size, "columns": columns}
