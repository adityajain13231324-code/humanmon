class_name LanternReflection
extends RefCounted
## The Lantern Warden's Reflections (Chapter 4 boss, docs/CHAPTER4.md): an encounter enemy "lantern_reflection" is
## not a character but a glass copy of one of your heroes: the first is your lead. Same hero and moves, two levels
## lower, and glass is brittle: less HP and a little less attack. When the first falls, the second steps in, drawn
## again from whoever leads your team at that moment (redraw). Drawn pale blue in battle (Fighter.glass).
## Lantern Draw, the Warden's charged move, takes light instead of HP (draw).

const ID := "lantern_reflection"
const DRAW := "lantern_draw"
const DRAW_HEAL_PCT := 10
const LEVELS_BELOW := 2
const HP_PCT := 70
const ATK_PCT := 85
const TINT := Color(0.66, 0.84, 1.35)


static func copy(s: BattleState, k: int, index: int, content: ContentDB) -> Fighter:
	var team: Array = s.teams[0]
	var src: Fighter = team[mini(k, team.size() - 1)] if not team.is_empty() else null
	if src == null:
		return Fighter.create(content.get_character("smudge_blot"), content, 1, index, 1, false)
	return _from(src, index, content)


## A second Reflection steps in: before it does, the Warden draws it again from the hero leading your team now.
static func redraw(s: BattleState, old: Fighter, ev: Array) -> Fighter:
	var lead: Fighter = null
	for slot in DoubleBattle.live_slots(s, 0):
		lead = DoubleBattle.in_slot(s, 0, slot)
		break
	if lead == null:
		return old
	var f := _from(lead, old.index, s.content)
	s.teams[1][old.index] = f
	ev.append(BattleEngine._ev("phase", "The Lantern Warden holds its lantern up to %s... and draws a new Reflection out of the glass!" % lead.def.name,
		{"side": 1, "uid": f.uid}))
	return f


## Lantern Draw (its charged move): it pulls the light out of one of your heroes. Their ULTIMATE charge is gone and
## the Warden heals a little, unless they GUARD.
static func draw(s: BattleState, warden: Fighter, target: Fighter, ev: Array) -> void:
	warden.charging = false
	ev.append(BattleEngine._ev("move", "%s opens its lantern and pulls at %s's light!" % [warden.def.name, target.def.name],
		{"side": warden.side, "uid": warden.uid, "move": DRAW}))
	if target.guarding:
		ev.append(BattleEngine._ev("guard", "%s GUARDs and holds on to their light!" % target.def.name, {"side": target.side, "uid": target.uid}))
		return
	if target.ultimate_meter > 0:
		target.ultimate_meter = 0
		ev.append(BattleEngine._ev("effect", "%s's ULTIMATE charge drains into the lantern!" % target.def.name, {"side": target.side, "uid": target.uid}))
		ev.append(BattleEngine._ev("ultimate_meter", "", {"side": target.side, "uid": target.uid, "value": 0}))
	if warden.hp < warden.max_hp:
		warden.hp = mini(warden.max_hp, warden.hp + maxi(1, warden.max_hp * DRAW_HEAL_PCT / 100))
		ev.append(BattleEngine._ev("heal", "The stolen light feeds %s!" % warden.def.name, {"side": warden.side, "uid": warden.uid, "hp_after": warden.hp}))


static func _from(src: Fighter, index: int, content: ContentDB) -> Fighter:
	var f := Fighter.create(src.def.renamed("Glass " + src.def.name), content, 1, index, maxi(1, src.level - LEVELS_BELOW), false, true)
	f.moves = src.moves.duplicate()
	f.special_moves = src.special_moves.duplicate()
	f.arts = src.arts.duplicate()
	while f.moves.size() + f.arts.size() > Progression.MOVE_SLOTS:   # a hero that knows everything (free mode)
		if not f.arts.is_empty():
			f.arts.pop_back()
		else:
			f.moves.pop_back()
	f.pp.clear()
	for mid in f.moves + f.special_moves + f.arts:
		f.pp[mid] = content.get_move(mid).pp
	f.max_hp = maxi(1, f.max_hp * HP_PCT / 100)
	f.hp = f.max_hp
	f.atk = maxi(1, f.atk * ATK_PCT / 100)
	f.glass = true
	return f
