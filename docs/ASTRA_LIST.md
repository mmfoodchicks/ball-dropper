# Everything for Astra

This is the complete list of art the game still needs: 27 files. It replaces
the earlier lists. Where another file says something else, this one counts.

**Status:** all 27 are done and in the game. What needs another round is in
[ASTRA_NOTES.md](ASTRA_NOTES.md).

Gemini drew a first version of most pieces while Astra was away. To keep one
style in the whole game, **Astra draws all of them again.** Gemini's pictures
are the idea, not the sprite. Each piece below says what to keep and what was
wrong. They can't be used as they are, because they are not on the game's
pixel grid and have soft edges.

## 1. How to deliver

- PNG files, real size (not enlarged, except where it says so), with a
  transparent background. Every pixel fully solid or fully empty.
- **`sprites/`** means `assets/sprites/`. The game uses the file by itself as
  soon as it is there; until then it shows a plain placeholder.
- **`art_in/`** means the folder of that name. Claude has to change code for
  these and moves them into the game.
- One piece per commit, in any order, pushed to
  `claude/orbfall-arena-design-ijvqf5`. If a push is refused, pull and merge.
  Never force-push.
- Please leave `src/`, `tests/`, `tools/` and `docs/` alone. Looks only: no
  change to damage, timing, speed or size.
- After each push Claude checks every frame in the running game and sends
  pictures back.

| # | File | Frames | Sheet size | Goes to |
|---|---|---|---|---|
| 1 | `ball.png` | 1 of 14 × 14, enlarged 4 times | 56 × 56 | `sprites/` (replace) |
| 2 | `enemy_thief.png` | 8 × 6 of 40 | 320 × 240 | `sprites/` |
| 3 | `thief_sack.png` | 8 × 5 of 64 | 512 × 320 | `sprites/` |
| 4 | `thief_exit.png` | 8 × 1 of 48 | 384 × 48 | `sprites/` |
| 5 | `enemy_mimic.png` | 8 × 5 of 40 | 320 × 200 | `sprites/` |
| 6 | `mimic_eyes.png` | 3 × 1 of 16 | 48 × 16 | `sprites/` |
| 7 | `mod_icons.png` | 6 × 1 of 12 | 72 × 12 | `sprites/` |
| 8 | `mod_fx.png` | 8 × 7 of 48 | 384 × 336 | `sprites/` |
| 9 | `ground_hostile.png` | 8 × 2 of 48 | 384 × 96 | `sprites/` |
| 10 | `enemy_splitter.png` | 8 × 5 of 40 | 320 × 200 | `sprites/` |
| 11 | `enemy_splitter_half.png` | 8 × 5 of 40 | 320 × 200 | `sprites/` |
| 12 | `enemy_splitter_bit.png` | 8 × 5 of 40 | 320 × 200 | `sprites/` |
| 13 | `enemy_magnet.png` | 8 × 5 of 40 | 320 × 200 | `sprites/` |
| 14 | `treasure_ball.png` | 8 × 2 of 24 | 192 × 48 | `sprites/` |
| 15 | `gate_cursed.png` | 8 × 2 of 96 × 32 | 768 × 64 | `sprites/` |
| 16 | `boss.png` | 5 more rows, then 8 × 20 of 64 | 512 × 1280 | `sprites/` (replace) |
| 17 | `gate_frame.png` | 1 of 88 × 30, enlarged 4 times | 352 × 120 | `sprites/` (replace) |
| 18 | `dark_eyes.png` | 4 × 1 of 16 | 64 × 16 | `sprites/` |
| 19 | `bullet_player.png` | 1 of 12 × 12, enlarged 4 times | 48 × 48 | `art_in/` |
| 20 | `bullet_enemy.png` | 1 of 12 × 12, enlarged 4 times | 48 × 48 | `art_in/` |
| 21 | `statue_bulwark.png` | 2 × 2 of 80 | 160 × 160 | `art_in/` |
| 22 | `statue_mage.png` | 2 × 2 of 80 | 160 × 160 | `art_in/` |
| 23 | `statue_huntress.png` | 2 × 2 of 80 | 160 × 160 | `art_in/` |
| 24 | `statue_sun.png` | 2 × 2 of 80 | 160 × 160 | `art_in/` |
| 25 | `menu_icons.png` | 12 × 3 of 32 | 384 × 96 | `art_in/` |
| 26 | `app_icon_front.png` | 1 of 108 × 108, enlarged 4 times | 432 × 432 | `art_in/` |
| 27 | `app_icon_back.png` | 1 of 108 × 108, enlarged 4 times | 432 × 432 | `art_in/` |

The numbers are also the best sequence: the ball first, because the Mimic has
to match it, then what a player sees most.

## 2. The look

The heroes, the 15 enemies, the boss, the companions and the item icons are
Astra's own and set the style:

![The style](img/sprite_style.png)

- Outline 1 pixel, `#211D2B`, all round. No glow, no gradients: light is drawn
  as solid bright pixels.
- Flat areas in 2 or 3 shades, 10 to 17 colours in an enemy sheet (25 for the
  boss).
- No shadow on the floor and no rings around things: the game draws both.
- **Taken colours.** Gold is balls. Crimson on the floor is danger. Orange
  fire on the floor is the player's own. Teal is the hero. Pink-red shots are
  the enemy's, so no pink sparks or stars: use cream.
- **Dark floor, dark waves.** Bodies need a bright spot or two.

**Enemy sheets** (2, 5, 10 to 13) are laid out like `enemy_crusher.png`:
facing right, feet on the same line in every frame with 7 empty pixels below.

| Row | What | How the game plays it |
|---|---|---|
| 0 | Standing | loop, 10 frames a second |
| 1 | Moving | loop, 10 frames a second |
| 2 | Attack | frames 0 to 2 are the player's warning, 3 to 7 the strike |
| 3 | Hurt | only frames 0 to 3, very quick |
| 4 | Falling | once, 0.64 s; the last frames are what is left on the floor |

**Warnings come first.** The owner wants every threat to have "a readable
animation and enough warning to react", so a warning frame is the clearest of
the whole sheet.

## 3. The pieces

### 1. Ball

![Gemini's ball and shots](img/old_ball_and_shots.png)

The most seen sprite in the game. **Keep** Gemini's: round, warm gold in three
steps (`#FFD575`, `#FFF1BD`, `#E59A4E`), one bright spot at the top left. It
reads well in a pile of 40. **Change:** the outline is one pixel of the same
grid, `#211D2B`.

### 2. Ball Thief

![Gemini's Ball Thief](img/old_ball_thief.png)

It steals the player's balls, its sack grows, and it runs for its hole. It
never fights. The owner: "Players should be excited and terrified when one
appears." **Keep** the cat burglar: mask, tail, ladle, sneaky run, giggle.
**Change:**
- Far too dark. It must be the easiest enemy to spot and was the hardest. Hood
  and cape pale lavender (`#A79AD0`, folds `#6F62A0`), muzzle, belly and tail
  tip cream (`#FFF1BD`), dark mask, big bright eyes, brass ladle.
- Stockier: head a third of its height, short thick arms and legs. Body about
  24 wide.
- The ladle is in its hand in every frame of rows 0 to 2. It is empty in rows
  0 and 1 and in row 2 up to frame 4: a running Thief with gold in its hand
  looks like something to pick up.
- No sack in this sheet and no loose balls beside it. Balls in the ladle are
  fine.

Rows: 1, the run, matters most, because it is nearly always running. Row 2,
frames 0 to 2: it crouches with the ladle ready. Frames 3 to 7: bends down,
scoops, ladle full, lifts it, tips it over its shoulder (0.4 s). Row 4: it
stays down, at the end only cape and mask. **Row 5, an extra row:** at its
hole it turns to the player, waves with a smug grin (frames 1 to 6), holds its
nose and jumps in (0.6 s in all). It should be infuriating.

### 3. The Thief's sack

![Gemini's sack](img/old_sack.png)

**Keep** the cloth, the rope and the balls pressing through. **Change:** it
stood on the floor, right behind the Thief, where nobody sees it.
- The frame has the same centre and pixel size as the Thief's 40 px frame and
  is drawn behind the body, which hides pixels 20 to 44 across. So the sack
  hangs on the back, to the left. Its tied neck is always at 20 from the left,
  26 from the top. Don't draw the Thief.
- Rows, by how much is stolen: 0 empty, a limp cloth 9 wide; 1 small, 13; 2
  medium, 18; 3 big, 26 wide and 32 high; 4 huge, 34 wide and 48 high, bigger
  than the Thief, seams about to burst. Rows 0 to 2 stay left of pixel 22.
- In a row it is the same sack with the same balls in the same places. The 8
  frames only bounce with the steps. One opening. No sparkles.

### 4. The Thief's hole

![Gemini's hole](img/old_thief_hole.png)

**Keep** the ragged edge and the look into the depth. **Change:** it closed
and was an oval. It is a circle seen from straight above, 40 wide, the same
size in all 8 frames, with a bright violet line (`#B98CFF`) along the edge,
because the floor is nearly black. Inside it dark violet (`#4A2F73`) and a
nearly black middle (`#160C24`). Only the swirl turns: two equal arms
(`#7A55B8`) opposite each other, a sixteenth of a turn per frame. After 8
frames each arm is where the other one was, so the loop closes.

### 5. Mimic

![Gemini's Mimic](img/old_mimic.png)

A golden ball that turns out to be a monster. Gemini's best piece: **keep**
the mouth, the teeth, the dazed row and how it breaks apart. **Change:**
- This sheet is the Mimic after it has been found out, so eyes, teeth and
  little feet are in every frame of rows 0 to 3. Rows 0 and 1 looked like an
  ordinary ball.
- The shell has exactly the gold of piece 1. Body 22 wide.
- Row 1 is a hop. Row 2: 0 the ball cracks open, 1 half open, 2 wide open and
  the biggest of all, about 30 (0.6 s of warning), 3 to 7 the leap and the
  snap. **Row 3, frames 4 to 7, are used here:** a loop of it lying dazed with
  cream stars.

### 6. The Mimic's eyes

New. In disguise the game shows the real `ball.png` and paints these eyes on
it. Only the eyes, at most 12 pixels wide together: 0 half open, 1 open, 2
wide open, staring at the player. Each eye is 4 × 3 in frame 0, 4 × 5 in frame
1 and 5 × 7 in frame 2, the two of them 2 pixels apart. 0 and 1 are small on
purpose, because good players should be rewarded for noticing. 2 may be funny.

### 7. Six marks for elite powers

New. They sit over the elite's health bar, 12 pixels high on a phone, so each
is one bold shape that works without its colour. In this order:

| Mark | Colour | Shape |
|---|---|---|
| Volatile | `#FF5A4A` | round bomb with a short fuse |
| Molten | `#E8356D` | puddle with one flame |
| Armored | `#A9BCCB` | shield of two metal plates |
| Vampiric | `#C22B45` | two fangs under a red lip |
| Regenerating | `#6FE08A` | heart with a plus |
| Hasted | `#7FE3FF` | wing with speed lines |

### 8. Effects of elite powers

![Gemini's effects](img/old_power_effects.png)

**Keep** the ideas: the swirl of healing, the blue flash. **Change:** a
Crusher was painted into every frame, so a Spitter grew its horns. Draw only
the effect. It has the same centre and pixel size as the elite's 40 px frame
and goes over any elite, so the middle 26 × 26 stays empty in rows 0 to 5. Up
to four show at once: keep each one light. Colours as in piece 7.

| Row | Power | Drawn | Frames |
|---|---|---|---|
| 0 | Armored | over the body | 0 to 4: five, four, three, two, one steel plate left (one sits above, two at the sides, two below; the others don't move). 5 to 7: the last one shatters |
| 1 | Regenerating | over | loop: green sparks rising |
| 2 | Vampiric | over | once, 0.6 s: dark red drops flying inward |
| 3 | Volatile | under | loop: a red ring that beats like a heart |
| 4 | Molten | under | loop: crimson fire dripping at the sides, never orange |
| 5 | Hasted | 0 to 3 over, 4 to 7 under | 0 to 3: a jagged pale blue flash, the brightest of all, because it is the warning (0.35 s). 4 to 7: loop, wind streaks behind it on the left |
| 6 | Three powers at once | under | loop: a thin violet ring (`#B98CFF`) with gold points (`#FFD575`) round the feet, 38 × 12, its middle 37 from the top |

### 9. Danger on the floor

![Gemini's molten ground](img/old_molten_ground.png)
![Gemini's bomb](img/old_bomb.png)

- **Row 0, molten ground.** Keep the cracked crust. It was an oval but hurts
  in a circle: a full circle, 36 wide and 36 high, the same in all 8 frames.
  Crust `#5A1026` and `#B01E48`, cracks `#F0416A` with a little cream. No
  orange, no yellow. Only the cracks pulse, a loop.
- **Row 1, the bomb.** Keep the round red bomb (`#FF5A4A`, dark `#A32638`). 8
  frames that count down once, over exactly 1 s: 0 to 2 calm, 18 wide; 3 to 5
  swelling and lighter; 6 white cracks; 7 the biggest, 24 wide, almost white.
  Always in the exact middle of its frame, cream spark.

### 10, 11, 12. Splitter in three sizes

![Gemini's Splitter](img/old_splitter.png)

A slow slime that breaks in two, and each half in two again. **Keep** the two
glowing cores that look like eyes, the crawl and the skin tearing open.
**Change:**
- Strong violet (`#8E4FA8`, light `#C08AD6`, dark `#3E2150`). It was
  blue-green, too close to the hero.
- A cream seam straight down the middle with one core on each side, so it is
  plain that it will come apart.
- **Big and half: about 24 wide in the frame** (the game shows the half
  smaller by itself). The half is a whole, round little slime with a small
  tip, a seam and two small cores. **Bit: about 16 wide**, one core, no seam,
  two big eyes, few details, because there are many of them.
- Row 1, big: one stretch and one gather, so the loop closes. Half and bit
  hop.
- Row 2, the warning (frames 0 to 2): the big one pulls up tall, the half
  ducks, the bit squeezes itself flat. Then the big one slams down, the half
  jumps, the bit shoots forward like a rubber ball.
- Row 4: the skin tears; frames 5 to 7 are only empty dark skins, because the
  halves jump out as separate enemies. The bit bursts like a bubble.

### 13. Magnet

![Gemini's Magnet](img/old_magnet.png)

It bends the player's shots towards itself for 2 s and takes extra damage
while it pulls. **Keep** the horseshoe with copper coils, the tips lighting up
and how it falls to pieces. **Change:**
- It had no face and looked like something to pick up. Two angry, bright eyes
  in the bend, in every frame of rows 0 to 3.
- The tips point to the right in every frame. It turned by 90 degrees between
  standing and moving.
- Body 24 wide. Row 0 hovers and blinks. Row 1 drags itself along, no jet. Row
  2: 0 to 2 the tips light up, brighter each time (0.5 s of warning); 3 to 7
  one loop, eyes shut tight, sparks only between the tips.

### 14. Treasure ball

![Gemini's treasure balls](img/old_treasure_ball.png)

One big ball that drops last, among 40 plain ones. **Keep** the violet
crystal. **Change:** the engraving turned to brown noise and made it darker
than plain balls. Light gold (`#FFE58A`, `#FFD257`, `#D9952F` only at the
edge), 22 wide, one thick raised band, no other engraving. Row 0: a bold cream
star on the band. Row 1: a big violet crystal in its place. The ball stays
still, and a white gleam sweeps over it once. The game draws the rays.

### 15. Cursed gate

![Gemini's cursed gate](img/old_cursed_gate.png)

It eats the first balls, then multiplies the rest. **Keep** the horns, the
teeth, and that the fed one turns to gold. **Change:** it was a tall arch. The
gate in the game is a flat bar, three times as wide as high: a long mouth on
its side, 92 × 28, an eye and a horn at each end, teeth 4 pixels long along
the top and the bottom. The middle, 56 × 12, stays dark and plain, because
numbers are written there: the teeth never enter it, not even when they chew.
In narrow places it is squeezed to two thirds of its width. Row 0, hungry:
dark crimson, the teeth chew. Row 1, fed: gold, eyes happily shut, teeth
folded away. Both loop.

### 16. The boss's fourth phase

![Gemini's fourth phase](img/old_boss_phase4.png)
![Phase 3 as it is](img/boss_phase3.png)

In ring 6 the boss goes dark at 20% health, like an eclipse. **Keep** the
black and dark blue body, the light along its edge and the star in its chest.
Gemini only drew five poses. **Needed:** five more rows (standing, moving,
attack, hurt, falling) under the 15 that are there. Those 15 stay exactly as
they are.
- It changes in the middle of a fight: body, fists and feet are in the same
  place and size as in phase 3, frame for frame.
- Black and dark blue only (`#14132A`, `#232748`, `#38406E`). Nothing red,
  orange or gold is left.
- One hard line of light, 1 pixel, `#A9C7FF`, along the whole edge in every
  frame, also on the legs and when it falls.
- Four pairs of horns. Phase 3 has three.
- The moving row matters most: from phase 3 on the boss never stands still. Of
  the hurt row only frames 0 and 1 are shown.

### 17. Gate frame

![Gemini's grey frame](img/old_gate_frame.png)

The frame of every normal gate in the Sieve. **Keep** Gemini's posts, corner
plates and rivets. **Change:** neutral light greys only, no blue, because the
game colours it. The inside is completely empty, because numbers are written
there. Thin bars and bold corners: on a phone the frame is only 68 pixels
wide.

### 18. Eyes in the dark

New. In some waves of ring 6 the player sees only an enemy's eyes. A slanted,
hungry pair, each eye 5 × 4, 2 pixels apart, in white and light grey (the game
colours them). It is the only sprite without an outline. The eyes stay in
place and only the pupils move: 0 straight ahead, 1 left, 2 right, 3 shut.

### 19, 20. The two shots

The picture is under piece 1. **Keep** the two shapes, the hero's drop and the
enemy's barbed arrow: they can't be mixed up. **Change:** clean them up on a
12 × 12 grid, pointing right (Claude makes them turn in flight). The hero's is
pale yellow, the enemy's pink-red with a brighter middle.

### 21 to 24. The four statues

![Bulwark](img/old_statue_bulwark.png)
![Mage](img/old_statue_mage.png)
![Huntress](img/old_statue_huntress.png)
![Sun Shrine](img/old_statue_sun.png)

They stand in the player's town and replace the weakest pieces there. **Keep**
Gemini's four figures: a knight with a big shield, a hooded mage with staff
and book, a huntress drawing a bow, a sun on a pillar. **Change:** they were
about 100 high and would hide the houses.

![A house from four sides](img/town_house.png)

- The house shows the view and the pixel size. One sheet per statue, the same
  statue from four sides, placed like the house: bottom left it looks to the
  lower left, bottom right to the lower right, top left and top right from
  behind.
- Plinth 58 wide with a side 6 high, its front corner in the middle, 3 pixels
  above the bottom of the square. All together at most 70 high. The middle of
  the plinth's top is already 20 above its front corner, so the figure itself
  has about 44: a big head and short legs.
- Sun Shrine: the pillar about 18 high, the sun about 26 wide.
- Plain grey stone (`#8B8D98`, `#B4B6C0`, `#5A5B68`), no gold trim: the game
  turns it to bronze and gold as it grows. The only colours are the violet
  crystal, the wooden bow and the golden sun.

### 25. Menu icons

![Gemini's icons](img/old_menu_icons.png)

Today's are smooth drawings in a pixel art game. **Keep** Gemini's, they are
all right. **Change:** draw them cleanly on a 32 × 32 grid, solid outlines
also round loose lines (phone, loudspeaker, runner). Amber and gold, the
crystals violet, the bin red. 12 to a row, in this order; the last 6 places
stay empty:

1. person, anvil, village, campfire, open book, two coins, vibrating phone,
   question mark, letter i, lantern, map, music notes
2. padlock, open padlock, bin, loudspeaker, crystals, crossed swords, heart,
   gear with a hammer, swirl, runner, scroll, sunrise
3. flag, sword and shield, gear, shop, scroll with a quill, trophy

### 26, 27. The app icon

New. The game is now called **Who Broke the Sun?**, and its icon is still a
stand-in from the first week. The idea: the cracked sun from the main menu,
one piece of it breaking off, and two or three golden balls falling from it.
Not more, or it turns to noise at the size of a thumbnail.
- Pixel art like the sprites, on a 108 × 108 grid. (The sun on the menu is a
  smooth disc today: take its idea, not its look.)
- Two layers, because Android cuts icons into circles or squares.
  `app_icon_front.png` is the sun on transparent; everything that matters is
  inside a circle 66 pixels wide in the middle. `app_icon_back.png` is a plain
  night sky in dark violet that fills the whole square.
- No letters.

## 4. Not needed now

- **Finished, don't touch:** the heroes, the 15 enemies, the boss's first
  three phases, the companions, the 138 item icons and the item effects.
- **Later, if the owner wants one hand on it all:** the 35 equipment icons,
  the town's buildings and the menu's frames. They fit well enough today.

More about how each threat works is in [THREATS_PLAN.md](THREATS_PLAN.md).
