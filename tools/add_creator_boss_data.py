"""The hidden Creator boss: moves, the two enemy forms, the encounter, the Journal's secret quest and the map's
place in the game. Rerunnable: it replaces its own entries and leaves everything else alone.

    python tools/add_creator_boss_data.py

See docs/CREATOR_BOSS.md for what the fight is and how it unlocks.
"""
import json
import os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

MOVES = [
    {"id": "creator_erase", "name": "Erase", "stone": "reality", "power": 55, "pp": 30,
     "effect": {"stat": "atk", "stages": -1, "target": "foe", "chance": 40},
     "description": "The Creator rubs out a piece of you with a gold eraser the size of a door. Can lower Attack."},
    {"id": "creator_scribble", "name": "Scribble", "stone": "mind", "power": 50, "pp": 30,
     "effect": {"status": "stun", "chance": 10},
     "description": "A storm of angry pencil lines. They tangle round your legs. Can stun."},
    {"id": "creator_plot_hole", "name": "Plot Hole", "stone": "space", "power": 60, "pp": 30, "accuracy": 90,
     "description": "The floor under you was never drawn. Down you go."},
    {"id": "creator_final_draft", "name": "Final Draft", "stone": "reality", "power": 100, "pp": 30,
     "description": "The Creator's huge attack: the whole page is inked over at once. He gathers power the turn before."},
    {"id": "creator_red_pen", "name": "Red Pen", "stone": "soul", "power": 60, "pp": 30,
     "effect": {"stat": "def", "stages": -1, "target": "foe", "chance": 30},
     "description": "Big red corrections slashed across you. Can lower Defense."},
    {"id": "creator_delete", "name": "Delete", "stone": "power", "power": 75, "pp": 30, "accuracy": 85,
     "description": "One key. Whatever it hits flickers like it was never saved."},
    {"id": "creator_plot_twist", "name": "Plot Twist", "stone": "time", "power": 50, "pp": 30,
     "effect": {"stat": "spd", "stages": 1, "target": "self", "chance": 50},
     "description": "The story jumps somewhere you didn't see coming. Can raise his Speed."},
    {"id": "creator_the_end", "name": "The End", "stone": "mind", "power": 110, "pp": 30,
     "description": "The unmasked Creator's huge attack: two words, written across the sky. He winds up the turn before."},
]

ENEMIES = [
    {"id": "the_creator", "sheet": "res://assets/battle/sheets/the_creator.png", "name": "Creator",
     "kind": "boss", "stone": "reality", "hp": 250, "atk": 14, "def": 13, "spd": 12,
     "moves": ["creator_erase", "creator_scribble", "creator_plot_hole"],
     "charge_move": "creator_final_draft", "charge_every": 3,
     "arrival": "The %s puts down his pen and stands up.",
     "description": "Secret boss. The one who drew the world, in a hood of crumpled pages. Every 3rd turn he gathers "
                    "power for the Final Draft: GUARD that turn."},
    {"id": "creator_unmasked", "sheet": "res://assets/battle/sheets/creator_unmasked.png", "name": "Adi",
     "kind": "boss", "stone": "mind", "hp": 280, "atk": 15, "def": 14, "spd": 13,
     "moves": ["creator_red_pen", "creator_delete", "creator_plot_twist"],
     "charge_move": "creator_the_end", "charge_every": 4, "rewind_every": 5,
     "arrival": "The hood burns away. The pages say his name: %s.",
     "rewind_text": "%s presses UNDO! His wounds un-happen.",
     "rewind_warn": "%s reaches for UNDO! Next turn's damage will be undone. GUARD or heal!",
     "description": "Secret boss, second form: the Creator without his hood. Every 4th turn he writes The End (GUARD), "
                    "and every 5th turn he presses UNDO on the damage you just did."},
]

ENCOUNTER = {
    "id": "creator_boss",
    "name": "SECRET BOSS: The Creator",
    "enemies": ["the_creator", "creator_unmasked"],
    "phases": [
        {"enemy": "the_creator", "at_hp": 50, "text": "The hood smokes. Gold light leaks out from under it.",
         "effect": {"stat": "atk", "stages": 1, "target": "self"}},
        {"enemy": "creator_unmasked", "at_hp": 50, "text": "The pages around him spin faster and faster.",
         "effect": {"stat": "spd", "stages": 1, "target": "self"}},
        {"enemy": "creator_unmasked", "at_hp": 25, "text": "He stops drawing. For the first time, he just looks at you.",
         "effect": {"stat": "atk", "stages": 1, "target": "self"}},
    ],
    "description": "The hidden boss in the Margin, after every boss in the story so far. Two forms: GUARD the Final "
                   "Draft and The End, and don't waste big hits the turn before he presses UNDO.",
    "story_only": True,
}

QUEST = {
    "id": "the_last_page",
    "title": "The Last Page",
    "show": ["clock_warden_defeated", "warden_echoes_won", "pagoda_cleared", "cs_viktor_won"],
    "steps": [
        {"goal": "Your game console at home is on by itself. Go and look.", "where": "hopewell_town",
         "done": ["visited:the_margin|creator_defeated"]},
        {"goal": "Someone is sitting at the desk in the Margin. Face them.", "where": "hopewell_town",
         "done": ["creator_defeated"]},
    ],
    "reward": "The last page of the story, and whoever is drawing it.",
}


def _load(rel):
    with open(os.path.join(ROOT, rel), encoding="utf-8") as f:
        return json.load(f)


def _save(rel, data):
    with open(os.path.join(ROOT, rel), "w", encoding="utf-8") as f:
        json.dump(data, f, indent=1, ensure_ascii=False)
        f.write("\n")


def _upsert(items, new):
    for n in new:
        for i, old in enumerate(items):
            if old.get("id") == n["id"]:
                items[i] = n
                break
        else:
            items.append(n)


def main():
    moves = _load("data/moves/moves.json")
    _upsert(moves["moves"], MOVES)
    _save("data/moves/moves.json", moves)
    enemies = _load("data/characters/enemies.json")
    _upsert(enemies["characters"], ENEMIES)
    _save("data/characters/enemies.json", enemies)
    enc = _load("data/encounters/encounters.json")
    _upsert(enc["encounters"], [ENCOUNTER])
    _save("data/encounters/encounters.json", enc)
    journal = _load("data/story/journal.json")
    _upsert(journal["side_quests"], [QUEST])
    _save("data/story/journal.json", journal)
    print("creator boss data: %d moves, %d enemies, 1 encounter, 1 secret quest" % (len(MOVES), len(ENEMIES)))


if __name__ == "__main__":
    main()
