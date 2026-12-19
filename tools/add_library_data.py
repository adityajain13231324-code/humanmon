"""Story data for the Clockspire Grand Library (Chapter 3). Rerunnable: it replaces its own entries.

Adds to data/story/chapter3_dialogue.json the library's people and signs, and to data/encounters/encounters.json the
apprentices' double battle in the Observatory. The rooms come from tools/make_grand_library.py and the puzzles from
scripts/game/grand_library.gd.

    python tools/add_library_data.py
"""
import json
import os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

PAGES = ["pickup_library_page_1", "pickup_library_page_2", "pickup_library_page_3"]

NPCS = {
    "library_odile": {"name": "Archivist Odile", "talk": [
        {"if": ["library_apprentices_won"], "lines": [
            "Wren and Folio told me everything. Two at once, and you still won. They're furious. It's wonderful.",
            "The Chronicle is whole again, {name}. When the tower's clock runs, I'll read it to the whole town."]},
        {"if": ["library_pages_returned"], "lines": [
            "The Observatory is open. My apprentices are up there, pretending to study the stars.",
            "They'll want to test you. They always do. Two against two, the way Clockspire likes it."]},
        {"if": PAGES, "set": ["library_pages_returned"], "event": "give", "items": {"big_potion": 2, "ether": 1},
         "lines": [
            "Are those...? All three pages! The sixth hour, the star at 4:17, and the Keeper's seal!",
            "Then it's true. The town didn't just stop. It stopped to hold something. Something green, in the tower's heart.",
            "Take these, with the library's thanks. And go up to the Observatory. I've told the stairs to let you pass."]},
        {"if": ["library_quest_started"], "lines": [
            "The pages are somewhere in the Stacks, upstairs. The shelves there keep the tower's time.",
            "Turn the great clock's crank and they roll on their rails. Six, nine, twelve... each hour moves a different shelf.",
            "And if you find a book that won't come off its shelf, pull it anyway. The old builders loved a secret."]},
        {"set": ["library_quest_started"], "lines": [
            "Shh! Oh... sorry. Habit. Welcome to the Grand Library of Clockspire. I'm Odile, the Archivist.",
            "The night the clocks stopped, the Chronicle of the Stopped Hour fell from my desk. Three of its pages blew up the stairs into the Stacks.",
            "Since then the shelves up there have done the strangest thing. They move with the hour on the great clock.",
            "I'm too old to go chasing shelves. Would you find my three pages? Turn the clock, follow the shelves, and mind the red book."]}]},
    "library_reader": {"name": "Old Reader", "talk": [
        {"if": ["clock_warden_defeated"], "lines": [
            "The clocks are ticking again. I've read this same page for thirty years and today I turned it!"]},
        {"lines": [
            "I've been reading the same sentence since 4:17. 'And then, at last, the hour came.'",
            "I'd very much like to know what happens next."]}]},
    "library_wren": {"name": "Apprentice Wren", "talk": [
        {"if": ["library_apprentices_won"], "lines": [
            "Folio says we lost because I named the stars wrong. I named them right. We just lost.",
            "Look through the telescope sometime. There's a green star that wasn't there before."]},
        {"lines": [
            "So you're the one who found the pages. Odile won't stop talking about you.",
            "Folio and I study battle tactics up here, between stars. Two against two. Let's see what you've got."]}],
        "after_battle": ["Two heroes at once and you still read us like a book.",
                         "Fine. You've earned the view."]},
    "library_folio": {"name": "Apprentice Folio", "talk": [
        {"if": ["library_apprentices_won"], "lines": [
            "I'm writing down how you beat us. Chapter one: 'We should have guarded.'"]},
        {"lines": [
            "Wren does the talking. I do the winning. Usually.",
            "Talk to Wren if you want a match. We fight together."]}]},
}

SIGNS = {
    "library_founding": ["A brass plaque on the lectern: 'THE GRAND LIBRARY OF CLOCKSPIRE. Built in the year the tower first struck the hour.'",
                         "Underneath, smaller: 'Every book here is on loan from the future. Please return them on time.'"],
    "library_globe": ["A globe on a brass stand. Someone has drawn a tiny star over Clockspire in green ink."],
    "library_catalog": ["The card catalog. Most drawers are labelled by letter. One is labelled 'HOURS'.",
                        "Inside: 'Six for the setting sun's side. Nine for the dawn's. Twelve for the red.'"],
    "library_atrium_clock": ["A grandfather clock, stopped at 4:17 like every clock in town. Its pendulum hangs still."],
    "library_atrium_shelves": ["Tall shelves of history, maps and clockmaking. A whole row is just called 'Why Clocks Stop'."],
    "library_dial": ["The great clock of the Stacks, with a brass crank on its side."],
    "library_red_book": ["A red book with a tiny clock face on its spine."],
    "library_stacks_note": ["A note pinned to the lectern, in Odile's tidy hand:",
                            "'The shelves keep the tower's hours. West at six. East at nine. And at twelve, the red one waits.'"],
    "library_stacks_shelves": ["Shelf after shelf of books, every one of them bookmarked at the same page."],
    "library_forbidden_chronicle": [
        "THE FORBIDDEN CHRONICLE. Its pages are warm, as if someone was just reading it.",
        "'When the green light fell, the Keeper of the Hour had a choice: let it break the world, or stop the world to hold it.'",
        "'She chose the second. Clockspire would wait, frozen at the moment it fell, until a bearer of the Stones came to take it.'",
        "'Whoever reads this: you are the one we were waiting for.'"],
    "library_hidden_trunk": ["An old trunk full of pressed flowers and train tickets. All of them dated the day before the star fell."],
    "library_hidden_desk": ["A writing desk. A half-finished letter reads: 'Dear Tamsin, the clocks are all wrong today, and I think the stars are too...'"],
    "library_telescope": ["You look through the telescope. Among the familiar stars, one burns green and steady right above the Stopped Tower."],
    "library_star_globe": ["A star globe. Six bright points are marked in gold, like a ring of pedestals."],
    "library_observatory_notes": ["Wren's notes: 'GUARD on the turn after a big charge. ALWAYS.' Underlined three times."],
}

ENCOUNTER = {"id": "library_apprentices", "trainer": "Wren and Folio", "name": "Apprentices Wren and Folio",
             "double": True, "enemies": ["edward_elric", "geralt", "itachi", "sung_jinwoo"],
             "description": "The Archivist's two apprentices, who study battle tactics between the stars. They fight two at a time.",
             "story_only": True}


def load(*parts):
    return json.load(open(os.path.join(ROOT, *parts), encoding='utf-8'))


def save(data, *parts):
    with open(os.path.join(ROOT, *parts), 'w', encoding='utf-8') as f:
        json.dump(data, f, indent=1, ensure_ascii=False)
        f.write('\n')


def main():
    d = load('data', 'story', 'chapter3_dialogue.json')
    d['npcs'].update(NPCS)
    d['signs'].update(SIGNS)
    d['doors'].pop('cs_house_b', None)     # Clock Lane House is now the Grand Library
    d['doors']['cs_library'] = ["The Grand Library of Clockspire. A brass plate by the door: 'Open every hour, even the stopped ones.'"]
    save(d, 'data', 'story', 'chapter3_dialogue.json')
    enc = load('data', 'encounters', 'encounters.json')
    enc['encounters'] = [e for e in enc['encounters'] if e.get('id') != ENCOUNTER['id']] + [ENCOUNTER]
    save(enc, 'data', 'encounters', 'encounters.json')
    print('library data written')


if __name__ == '__main__':
    main()
