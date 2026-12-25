# New threats: handoff for the art pass

> The list to draw from is [ASTRA_LIST.md](ASTRA_LIST.md), with every missing
> piece and the notes on the first drawings. This file is the background.

Phase F4 adds new enemies, elite powers, two new things in the Sieve and a
fourth phase for the boss. The owner wants Astra to draw all of it: the
sprites, the animations and the effects. How each thing works is in
docs/THREATS_PLAN.md; this file says what to draw and in what format.

**You only need to add PNG files.** Each one has a fixed name and size. Put
it in `assets/sprites/` and the game uses it by itself; until then it draws
a plain placeholder. So the files can come one at a time, in any order, and
no code has to change.

The look every sprite has to share is in docs/GEMINI_SPRITE_LIST.md.

This is how the placeholders look in the game, at phone size:

![The placeholders](img/threats_placeholders.png)

## 1. The files, most wanted first

Sizes are in pixels. "8 × 5 of 40" means 8 frames across and 5 rows, each
frame 40 × 40.

| File | Frames | Sheet size |
|---|---|---|
| `enemy_thief.png` | 8 × 6 of 40 | 320 × 240 |
| `thief_sack.png` | 8 × 5 of 64 | 512 × 320 |
| `thief_exit.png` | 8 × 1 of 48 | 384 × 48 |
| `enemy_mimic.png` | 8 × 5 of 40 | 320 × 200 |
| `mimic_eyes.png` | 3 × 1 of 16 | 48 × 16 |
| `mod_fx.png` | 8 × 7 of 48 | 384 × 336 |
| `mod_icons.png` | 6 × 1 of 12 | 72 × 12 |
| `ground_hostile.png` | 8 × 2 of 48 | 384 × 96 |
| `enemy_splitter.png` | 8 × 5 of 40 | 320 × 200 |
| `enemy_splitter_half.png` | 8 × 5 of 40 | 320 × 200 |
| `enemy_splitter_bit.png` | 8 × 5 of 40 | 320 × 200 |
| `enemy_magnet.png` | 8 × 5 of 40 | 320 × 200 |
| `treasure_ball.png` | 8 × 2 of 24 | 192 × 48 |
| `gate_cursed.png` | 8 × 2 of 96 × 32 | 768 × 64 |
| `boss.png` | 5 more rows, 8 × 20 of 64 | 512 × 1280 |
| `dark_eyes.png` | 4 × 1 of 16 | 64 × 16 |

## 2. The enemy sheets

The same layout as `enemy_crusher.png` and the others: facing right (the
game mirrors them), with these rows.

| Row | What | How the game plays it |
|---|---|---|
| 0 | Standing | loop, 10 frames a second |
| 1 | Moving | loop, 10 frames a second |
| 2 | Attack | frames 0–2 are the warning, 3–7 the strike |
| 3 | Hurt | frames 0–3, very quick |
| 4 | Falling | once, 0.64 s; the last frames are what is left on the floor |

How wide the body should be inside its 40 px frame, so it fits its real
size in the game: Splitter, its halves, Magnet and Thief 24 px, Mimic
22 px, Splitter bits 16 px. (The game draws the big Splitter larger, so the
halves can look like the same creature.)

### Ball Thief

The owner's words: "I'd have it steal balls, visibly grow a sack as it
collects them, and drop everything plus a small bonus when killed. Players
should be excited and terrified when one appears."

- A small, quick, cheeky runner. It never fights. Nothing else in the game
  should share its outline, so it is spotted at once among 20 enemies.
- **Row 1, running:** it is always on the move, so this row matters most.
- **Row 2, frames 3–7:** it scoops up a pile of balls (0.4 s).
- **Row 5, an extra row:** at its way out it turns and waves goodbye, once
  through in 0.6 s. That is the player's last chance to shoot it, and it
  should be infuriating.
- **`thief_sack.png`:** the sack, painted where it sits on the Thief's
  back. Each 64 px frame has the same centre and pixel size as the 40 px
  body frame and is drawn behind the body. Five rows, by how much it has
  stolen: empty, small, medium, big, huge. The huge one should be bigger
  than the Thief. The 8 frames are a bounce in step with the run. The code
  writes the number of stolen balls above its head.
- **`thief_exit.png`:** the hole or portal it leaves by, a loop, drawn on
  the floor under it.

### Mimic

The owner's words: "Give it subtle identifying characteristics.
Occasionally blinks. Wiggles slightly. Has a tiny shadow underneath. Opens
its mouth briefly before attacking. Observant players should be rewarded."

- **In disguise** the game draws the real `ball.png` at 16 × 16, so it
  always matches the balls around it. The wiggle and the tiny shadow are
  done in code.
- **`mimic_eyes.png`** is painted on top of that ball, frame for frame:
  0 half open, 1 open, 2 staring at the player. It shows 0 and 1 for a
  moment every 2.6 s, and 2 for good once the player has spotted it. Keep
  0 and 1 small; 2 can be funny.
- **`enemy_mimic.png`** is the Mimic out of disguise: a ball with teeth.
  - Row 2, frames 0–2: the ball splits open and shows its mouth, over
    0.6 s. This is the warning, so make it big. Frames 3–7: the leap and
    the snap.
  - Row 1: it hops.
  - Row 3, frames 4–7: a loop of it lying there dazed. Shooting it before
    it wakes stuns it for 1.4 s, the reward for good eyes.

### Splitter

A slow slime of an elite that breaks in two, and each half in two again:
one, two, four.
- All three sizes should look like one creature. It should be plain before
  it dies that it will come apart: a seam, two cores, something inside.
- Row 4 of the big one and of the half: the skin tears open. The pieces are
  separate enemies that fly out at that moment, so the last frames are
  just the empty skin.
- Today's placeholder is pink. Any colour is fine that isn't gold (balls),
  crimson (danger on the floor) or the hero's teal.

### Magnet

An elite that bends the player's shots toward itself for 2 s, then rests
for 3 s. While it pulls, it takes extra damage, so a player should want to
shoot it then.
- Row 2, frames 0–2: its tips light up, the warning (0.5 s). Frames 3–7: a
  loop for as long as it pulls.
- The field around it is drawn in code, at its real reach.

## 3. Elite powers

Any elite can carry a power, from ring 5 on two, in ring 6 three. A player
has to see which ones at a glance, in a crowd, on a phone.

**`mod_icons.png`**: 12 × 12 marks above the elite's health bar, in this
order: Volatile, Molten, Armoured, Vampiric, Regenerating, Hasted. They
also show at twice the size in the tip that explains a power. Clear shapes
first, colour second. The colours the game uses for each:

| Power | Colour | Idea |
|---|---|---|
| Volatile | `ff5a4a` | explodes after it falls |
| Molten | `e8356d` | leaves burning ground |
| Armoured | `a9bccb` | plates that break one by one |
| Vampiric | `c22b45` | heals when it hits you |
| Regenerating | `6fe08a` | heals when left alone |
| Hasted | `7fe3ff` | flashes, then sprints |

**`mod_fx.png`**: how each power looks on the body. Each 48 px frame has the
same centre and pixel size as the elite's 40 px body frame, so you can
paint right over `enemy_crusher.png` to check it. It has to work on every
elite (Crusher, Forgemaster, Spitter, Broodmother, Detonant, Oracle,
Splitter, Magnet), so stay around the body and off the face.

| Row | Power | Drawn | Frames |
|---|---|---|---|
| 0 | Armoured | over the body | 0–4: five, four, three, two, one plate left. 5–7: the last one shatters (0.25 s) |
| 1 | Regenerating | over | loop while it heals |
| 2 | Vampiric | over | once, 0.6 s, just after it feeds |
| 3 | Volatile | under | loop: a bomb with a heartbeat |
| 4 | Molten | under | loop: it drips crimson fire |
| 5 | Hasted | 0–3 over, 4–7 under | 0–3: the flash (0.35 s), the brightest thing on it, because it is the warning. 4–7: loop, wind behind it while it sprints |
| 6 | Three powers | under | loop: an outline or aura that says "this is the dangerous one" |

An elite can show up to four of these at once (a shell, a ground power,
Hasted and row 6), so keep each one light.

**`ground_hostile.png`**: what they leave on the floor.
- Row 0, molten ground: a loop. It hurts inside a circle of 18 px radius
  round the middle of the frame, so fill that circle and little more. The
  code adds a thin ring at the exact reach, and fades the patch in while it
  heats up.
- Row 1, the charge a Volatile elite leaves: 8 frames over exactly 1 s,
  from "uh-oh" to "about to blow". The code draws the blast's reach around
  it.
- **Crimson, never orange.** Orange fire on the floor is the player's own.

## 4. The Sieve

- **`treasure_ball.png`**: one big ball that drops last. Row 0 is gold, row
  1 has a violet Shard set in it. It must stand out among 40 plain balls at
  a glance. Both rows loop (a slow roll or a gleam).
- **`gate_cursed.png`**: a gate that eats the first 70 balls and then
  multiplies the rest by 4. Row 0 is hungry (a mouth, teeth, something
  alive), row 1 is fed and open (gold, generous). It is stretched to the
  gate's width, and the code writes "−70" and "×4" over it and fills a bar
  as it eats, so keep the middle calm.

## 5. The boss's fourth phase

In ring 6 both bosses get a fourth phase at 20% health, **Nightfall**: the
light shrinks, and rings of shots close in on the player.

`boss.png` has 15 rows today, five for each of its three phases (standing,
moving, attack, hurt, falling). Add five more below them in the same
layout, frames of 64 × 64. The idea is an eclipse: the body has gone dark
and light burns only round its edge. The placeholder draws phase 3 in dark
blue with a pale blue rim (`a9c7ff`). Leave the first 15 rows where they
are. The rings and the arrows to the way out are drawn in code.

### Eyes in the dark

In ring 6 some waves are played in the dark, with light only near the hero.
Beyond it all the player sees of an enemy is a pair of eyes. The code draws
dots; `dark_eyes.png` would replace them, last on the list. One pair of eyes
fills each 16 × 16 frame: 0 looking straight at you, 1 looking left, 2
looking right, 3 blinking. Paint them in white and greys: the game colours
them, gold for elites (the ones whose fall brings the light back) and ember
red for the rest.

## 6. What has to stay true

- **Looks only.** Don't change what anything does: no damage, timing, speed
  or size changes in code.
- **Warnings come first.** The list the owner approved says it for every
  threat: "Each needs a readable animation and enough warning to react." If
  a frame is a warning (attack frames 0–2, the flash of Hasted, the charge),
  it must be the clearest frame of all.
- **Enemy shots stay pink-red, yours stay warm**, as in
  docs/EFFECTS_HANDOFF.md section 3.
- **It gets dark.** The code draws the dark (section 5). Bodies need a
  bright spot or two, so they still read at the edge of the light.
- Pixel art needs no import settings.

## 7. Working alongside

Claude is still building in these places, so please add files and leave
the code alone: `src/`, `tests/`, `tools/career*`, `docs/`.

- Commit in small pieces and push to `claude/orbfall-arena-design-ijvqf5`.
  If a push is refused, pull and merge; never force-push.
- After each push Claude runs the game with the new files, checks every
  frame in place and sends pictures back.
- To see them all yourself, if Godot runs: the bot plays a fight with every
  threat of ring 6 in it with
  `godot --path . -- --autoplay --god --threats=6`.
