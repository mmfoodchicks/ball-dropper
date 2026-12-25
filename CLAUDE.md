# Project instructions

Read `docs/NO_AI_TELLS.md` before you write or edit any text a player can
read: story, dialogue, item lines, tips, menus, names, store text. It
overrides any other style note it conflicts with. Before you show a draft,
run the revision pass in its section 9 and fix what it finds. Don't say a
draft is clean unless you ran the pass.

- It covers text in the game. Chat with the owner is not covered.
- New names and changed names need the owner's approval first (section 8).
- Item lines are written in `tools/make_item_data.py`, which generates
  `src/item_data.gd` (run it, then `gdformat src/item_data.gd`).
- Story lines are in `src/story.gd`: at most 44 characters a line, a memory
  is two lines (`tests/smoke.gd` and `tests/smoke_story.gd` check it).
