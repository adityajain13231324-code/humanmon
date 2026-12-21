"""Spreads the 34 newer heroes and villains (data/characters/new_heroes.json) through every grass area (rerunnable).

Owner, 2026-12-21: "the new characters should roam around everywhere ... as we go up the map the new character
spawn chance increases, but even in route 1 there's a chance to spawn them".

Every hero keeps its home area from tools/add_new_heroes.py (its old weight and mood stay there). Everywhere else it
shows up as a visitor, with a weight from its tier and the area's place in the story:
  - common heroes reach Route 1 (small chance) and grow more common the further north you go,
  - uncommon ones start at the Three-Way Fork,
  - rare ones (Saitama, Sukuna, Akuma ...) only start at the Bamboo Grove and stay at weight 1 away from home.
Hopewell's North Meadow keeps the original cast only (owner note in ideas.txt).
A hero keeps the same mood (shy / proud) in every area. Visitor entries carry "visitor": true.

It also sets how many heroes are out at once, how fast new ones come and how many are already out when you arrive.

    python tools/spread_wild_heroes.py          (prints the share of new heroes per area)
"""
from add_chapter3_data import load, save
from add_new_heroes import WILD as HOME

COMMON = ["luffy", "ryu", "master_chief", "dante", "wonder_woman", "levi_ackerman", "gon", "cloud_strife", "geralt",
          "asta", "lara_croft", "kazuya", "sung_jinwoo", "deku"]
UNCOMMON = ["tanjiro", "killua", "heihachi", "bane", "green_lantern", "scorpion", "sub_zero", "chun_li", "jotaro",
            "raiden", "wesker", "harley_quinn"]
RARE = ["saitama", "black_adam", "lex_luthor", "vergil", "all_might", "shao_kahn", "akuma", "sukuna"]

# area (south to north, in story order) -> visitor weight for (common, uncommon, rare), and the spawner numbers:
# max_out = heroes out at once, start_out = already out when you arrive, respawn = seconds between new ones.
AREAS = {
    "north_meadow":        {"tiers": None,      "max_out": 4, "start_out": 2, "respawn": [5, 10]},
    "windbreak_trail":     {"tiers": (1, 0, 0), "max_out": 5, "start_out": 2, "respawn": [5, 10]},
    "route1_fork":         {"tiers": (2, 1, 0), "max_out": 4, "start_out": 2, "respawn": [5, 10]},
    "sable_ink_cave":      {"tiers": (3, 2, 0), "max_out": 3, "start_out": 1, "respawn": [6, 11]},
    "kogane_bamboo_grove": {"tiers": (3, 2, 1), "max_out": 6, "start_out": 3, "respawn": [5, 10]},
    "windline_ridge":      {"tiers": (4, 2, 1), "max_out": 3, "start_out": 1, "respawn": [6, 11]},
    "skysteps":            {"tiers": (5, 3, 1), "max_out": 4, "start_out": 2, "respawn": [5, 10]},
    "north_rail":          {"tiers": (6, 4, 1), "max_out": 5, "start_out": 2, "respawn": [5, 10]},
    "clockspire":          {"tiers": (7, 4, 1), "max_out": 3, "start_out": 1, "respawn": [6, 11]},
}
SPAWNER = {"first_delay": 1.5, "stay": [90, 150], "min_distance": 4}

NEW = COMMON + UNCOMMON + RARE


def home_of(hid):
    for area, adds in HOME.items():
        for (h, weight, mood) in adds:
            if h == hid:
                return area, weight, mood
    return None, 0, None


def main():
    w = load(('data', 'story', 'wild_humanmons.json'))
    assert set(NEW) == {h for adds in HOME.values() for (h, _, _) in adds}, "tiers must list every new hero exactly once"
    for aid, cfg in AREAS.items():
        area = w['areas'][aid]
        for k in ("max_out", "start_out", "respawn"):
            area[k] = cfg[k]
        area.update(SPAWNER)
        old = [p for p in area['pool'] if p['id'] not in NEW]
        if cfg["tiers"] is None:
            area['pool'] = old
            continue
        adds = []
        for tier, ids in zip(cfg["tiers"], (COMMON, UNCOMMON, RARE)):
            for hid in ids:
                home, home_weight, mood = home_of(hid)
                weight = max(home_weight, tier) if home == aid else tier
                if weight <= 0:
                    continue
                entry = {"id": hid, "weight": weight}
                if mood:
                    entry["mood"] = mood
                if home != aid:
                    entry["visitor"] = True   # not its home: the Humandex lists home first and keeps its order
                adds.append(entry)
        # home heroes first, in add_new_heroes.py order (the Humandex order), then the visitors
        order = [h for (h, _, _) in HOME.get(aid, [])]
        homes = sorted([e for e in adds if "visitor" not in e], key=lambda e: order.index(e["id"]))
        area['pool'] = old + homes + [e for e in adds if "visitor" in e]
    save(('data', 'story', 'wild_humanmons.json'), w)
    print("%-20s %5s %5s %6s  %s" % ("area", "old", "new", "share", "levels"))
    for aid in AREAS:
        area = w['areas'][aid]
        old = sum(p['weight'] for p in area['pool'] if p['id'] not in NEW)
        new = sum(p['weight'] for p in area['pool'] if p['id'] in NEW)
        print("%-20s %5d %5d %5.0f%%  %s" % (aid, old, new, 100.0 * new / (old + new), area['level']))


if __name__ == '__main__':
    main()
