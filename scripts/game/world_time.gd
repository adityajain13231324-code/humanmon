class_name WorldTime
extends RefCounted
## Story Mode clock and weather. Pure helpers: no nodes.
## The clock lives in the save: story["clock"] (minutes since midnight, 0-1439) and story["day"] (1, 2, 3...).
## Settings decide how it runs:  "clock": "game" (a full day takes 24 real minutes), "pc" (your computer's clock)
## or "day" (always noon).  "weather": false keeps every day clear.

const START_MINUTE := 8 * 60
const GAME_MINUTES_PER_SECOND := 1.0
const NIGHT_TINT := Color(0.30, 0.34, 0.52)
const DUSK_TINT := Color(1.0, 0.80, 0.66)
const DAWN_TINT := Color(1.0, 0.86, 0.84)
const WEATHERS := ["clear", "cloudy", "rain", "storm"]

## Playing online: everyone in the room follows one clock, the room host's (OnlineLayer keeps this up to date and
## clears it when you leave). {"day", "clock" (minutes), "rate" (game minutes per real second), "wx" (weather on),
## "ms" (when it was set)} or {} offline. Your own story clock keeps its own time underneath and is back when you leave.
static var shared: Dictionary = {}


static func share(day: int, clock: float, rate: float, wx: bool) -> void:
	shared = {"day": maxi(1, day), "clock": clampf(clock, 0.0, 1439.99), "rate": clampf(rate, 0.0, 10.0), "wx": wx, "ms": Time.get_ticks_msec()}


static func unshare() -> void:
	shared = {}


## The shared clock right now: [day, minute].
static func _shared_now() -> Array:
	var m := float(shared["clock"]) + (Time.get_ticks_msec() - int(shared["ms"])) / 1000.0 * float(shared["rate"])
	var d := int(shared["day"])
	while m >= 1440.0:
		m -= 1440.0
		d += 1
	return [d, m]


## The day number to show (the shared one while online).
static func day(story: Dictionary) -> int:
	if not shared.is_empty():
		return int(_shared_now()[0])
	return int(story.get("day", 1))


## How fast the clock runs in a mode (game minutes per real second): what the host sends friends.
static func rate(settings: Dictionary) -> float:
	match mode(settings):
		"pc":
			return 1.0 / 60.0
		"day":
			return 0.0
	return GAME_MINUTES_PER_SECOND


static func mode(settings: Dictionary) -> String:
	var m := str(settings.get("clock", "game"))
	return m if m in ["game", "pc", "day"] else "game"


## Minutes since midnight right now.
static func now(story: Dictionary, settings: Dictionary) -> float:
	if not shared.is_empty():
		return float(_shared_now()[1])
	return own_now(story, settings)


## Your own clock, whatever the room shares (what you send friends when you're the host).
static func own_now(story: Dictionary, settings: Dictionary) -> float:
	match mode(settings):
		"pc":
			var t := Time.get_time_dict_from_system()
			return t["hour"] * 60.0 + t["minute"] + t["second"] / 60.0
		"day":
			return 12.0 * 60.0
	return clampf(float(story.get("clock", START_MINUTE)), 0.0, 1439.99)


## Moves the game clock on (only in "game" mode). A new day starts at midnight.
static func advance(story: Dictionary, settings: Dictionary, seconds: float) -> void:
	if mode(settings) != "game":
		return
	var m := float(story.get("clock", START_MINUTE)) + seconds * GAME_MINUTES_PER_SECOND
	while m >= 1440.0:
		m -= 1440.0
		story["day"] = int(story.get("day", 1)) + 1
	story["clock"] = m


## 0 = full daylight, 1 = deep night. Dusk fades in 17:30-19:30, dawn fades out 5:00-7:00.
static func night_amount(minute: float) -> float:
	var h := minute / 60.0
	if h >= 19.5 or h < 5.0:
		return 1.0
	if h >= 17.5:
		return (h - 17.5) / 2.0
	if h < 7.0:
		return 1.0 - (h - 5.0) / 2.0
	return 0.0


## How the world is coloured at this time (multiplied over the town).
static func sky_tint(minute: float) -> Color:
	var n := night_amount(minute)
	var c := Color.WHITE.lerp(NIGHT_TINT, n)
	if n > 0.0 and n < 1.0:
		var warm := 1.0 - absf(n - 0.5) * 2.0       # strongest halfway through dusk or dawn
		c = c.lerp(c * (DUSK_TINT if minute > 720.0 else DAWN_TINT), warm * 0.85)
	return c


static func weather_tint(w: String) -> Color:
	match w:
		"cloudy":
			return Color(0.92, 0.92, 0.96)
		"rain":
			return Color(0.78, 0.80, 0.88)
		"storm":
			return Color(0.62, 0.64, 0.76)
	return Color.WHITE


## The weather for this part of the day. It changes every 6 hours and is the same every time you look.
## The very first morning of a story is always clear.
static func weather(story: Dictionary, settings: Dictionary) -> String:
	if not shared.is_empty() and not bool(shared["wx"]):
		return "clear"   # the host plays with weather off
	if shared.is_empty() and not bool(settings.get("weather", true)):
		return "clear"
	if str(story.get("weather_force", "")) in WEATHERS:   # set by the preview tool to show a chosen weather
		return str(story["weather_force"])
	var day_n := day(story)
	var block := int(now(story, settings) / 360.0)
	if day_n == 1 and block <= 2:
		return "clear"
	var rng := RandomNumberGenerator.new()
	rng.seed = day_n * 1009 + block * 37 + 11
	var r := rng.randf()
	if r < 0.55:
		return "clear"
	if r < 0.75:
		return "cloudy"
	if r < 0.93:
		return "rain"
	return "storm"


## Night turns "Sunny" into "Clear" (and the corner icon shows the moon).
static func weather_name(w: String, night := false) -> String:
	if night and w == "clear":
		return "Clear"
	return {"clear": "Sunny", "cloudy": "Cloudy", "rain": "Rain", "storm": "Storm"}.get(w, "Sunny")


## "8:05 AM"
static func clock_text(minute: float) -> String:
	var total := int(minute)
	var h := total / 60
	var mm := total % 60
	var h12 := h % 12
	if h12 == 0:
		h12 = 12
	return "%d:%02d %s" % [h12, mm, "AM" if h < 12 else "PM"]


static func phase(minute: float) -> String:
	var h := minute / 60.0
	if h < 5.0 or h >= 20.0:
		return "night"
	if h < 11.0:
		return "morning"
	if h < 17.0:
		return "day"
	return "evening"


## Resting at the Kogane Inn: by day you sleep until night, at night until morning.
const REST_NIGHT := 20 * 60      # full dark (dusk is over at 19:30)
const REST_MORNING := 7 * 60     # full daylight (dawn is over at 7:00)


## What a rest right now would sleep until: "night" or "morning".
static func rest_target(minute: float) -> String:
	return "morning" if night_amount(minute) > 0.5 else "night"


## Sleeps until night or morning (only the game clock can be moved; on the PC clock or always-noon a rest just
## heals). Returns "night", "morning" or "" when the clock didn't move. Past midnight is a new day.
static func rest(story: Dictionary, settings: Dictionary) -> String:
	if mode(settings) != "game":
		return ""
	var now_m := float(story.get("clock", START_MINUTE))
	var want := rest_target(now_m)
	var to := float(REST_MORNING if want == "morning" else REST_NIGHT)
	if to <= now_m:
		story["day"] = int(story.get("day", 1)) + 1
	story["clock"] = to
	return want
