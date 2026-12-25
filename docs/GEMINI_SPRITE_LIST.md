# Sprite list for Gemini

> **On hold.** Astra draws all of these now. The list that counts is
> [ASTRA_LIST.md](ASTRA_LIST.md). Send nothing from here to Gemini, so no piece
> is drawn twice.

Who Broke the Sun? is a pixel-art game for phones. Two lists:

- **List 1: 14 orders for sprites that do not exist yet.**
- **List 2: 5 orders for art that exists but needs a redraw**, because
  Claude made it as a stand-in or it does not match the rest.

**Do not redraw these. They are finished, and they set the style:** the 7
heroes, the 15 enemies, the boss's first three phases, the 8 companions
and the 138 shop item icons.

![The style](img/sprite_style.png)

## How to order a sprite

1. Attach `sprite_style.png`.
2. Paste the **style text**.
3. Under it, paste **one** order from List 1 or List 2. One per message.
4. Send the result to Claude, at any size. It is checked against the rules
   and beside the sprites in the game before it goes in.
5. When the look is approved, ask for the movement: "Same character, same
   style. 8 frames in one row of: running" (then attack, hurt, falling).

**One artist per sprite.** If Astra already has one of these, skip it.

### The style text

> Draw a game sprite in exactly the style of the attached sheet, as if the
> same artist made it. Low resolution pixel art on a 40 × 40 pixel grid
> (unless the order below gives another size), shown enlarged so every pixel is a clear square block. A 1 pixel outline
> in #211D2B all round. Hard pixels only: no blur, no glow, no gradients,
> no soft edges. At most 16 colours, starting from the shared colours on
> the sheet. Chunky shape, readable at a very small size on a phone. Plain
> flat magenta (#FF00FF) background. No shadow, text, border or scenery.

## List 1: sprites that do not exist yet

The game shows plain placeholders for these. Most wanted first.

### 1. Ball Thief (`enemy_thief`)
> A small, quick, cheeky goblin-like thief who steals the player's balls. It
> never fights. Its outline must be unlike every enemy on the sheet, so it
> is spotted at once in a crowd. Facing right, about 24 pixels wide. Five
> poses in one row, same size: running, scooping up a pile of golden balls,
> hurt, falling over, and turning round to wave goodbye with a smug grin.

### 2. The Thief's sack (`thief_sack`)
> A thief's cloth sack without the thief, seen from the side, tied at the
> top, with small golden balls showing in the opening. Five sizes in one
> row: empty and limp, small, medium, big, and huge (bigger than its
> carrier, seams about to burst).

### 3. The Thief's way out (`thief_exit`)
> A hole in the ground that a thief escapes through, seen from above, about
> 40 pixels wide: a dark, swirling tunnel with a ragged edge. Four frames in
> one row, the swirl turning.

### 4. Mimic (`enemy_mimic`)
> A monster that was pretending to be a golden ball: round, about 22 pixels
> wide, gold, with a huge mouth full of teeth. Facing right. Five poses in
> one row: hopping, splitting open to show its mouth (the warning, so make
> it big and clear), leaping and snapping, lying dazed, and broken in two.

### 5. Mimic's eyes (`mimic_eyes`)
> Only a pair of tiny cartoon eyes for a round golden ball, no ball and no
> body, on a 16 × 16 grid. Three frames in one row: half open and sleepy,
> open, and wide open staring at the viewer.

### 6. Elite power marks (`mod_icons`)
> Six tiny icons on a 12 × 12 grid each, in one row, very simple shapes that
> can be told apart without colour: a bomb about to blow (#FF5A4A), a
> burning puddle (#E8356D), a shield of metal plates (#A9BCCB), a fang with
> a drop of blood (#C22B45), a heart with a plus (#6FE08A), a wing with
> speed lines (#7FE3FF).

### 7. Elite power effects (`mod_fx`)
> Six effects that go around a monster's body, each on a 48 × 48 grid with
> the middle left EMPTY because the monster stands there: five floating
> steel plates in a ring, soft green sparks rising, dark red blood drops
> flying inward, a red pulsing bomb-like ring, crimson flames dripping down,
> pale blue wind streaks behind. In one row.

### 8. Danger on the floor (`ground_hostile`)
> Two floor hazards seen from above, each on a 48 × 48 grid: a round patch
> of burning ground about 36 pixels wide in crimson and dark red, NEVER
> orange or yellow; and a small red bomb-like charge about to explode. Four
> frames of each, two rows.

### 9. Splitter (`enemy_splitter`, `_half`, `_bit`)
> A slow slime monster that breaks into two, and each half into two again.
> It must be plain that it will come apart: a glowing seam down the middle
> and two cores inside. Violet, never pink, gold, crimson or teal. Facing
> right. Three sizes in one row, clearly the same creature: big (24 pixels
> wide), half, and small (16 pixels wide). Second row: the big one moving,
> attacking, hurt, and its empty skin torn open.

### 10. Magnet (`enemy_magnet`)
> A heavy monster built around a big horseshoe magnet, which bends the
> player's shots toward itself. Steel blue body, about 24 pixels wide,
> facing right. Five poses in one row: standing, walking, the magnet's tips
> lighting up (a warning), pulling at full power, and falling apart.

### 11. Treasure ball (`treasure_ball`)
> A treasure ball on a 24 × 24 grid that stands out at a glance among plain
> golden balls: bigger, ornate, engraved gold with a bright gleam. Two
> versions side by side: gold only, and gold with a violet crystal set in
> it. Four frames of each, slowly rolling, two rows.

### 12. Cursed gate (`gate_cursed`)
> A wide, flat gate on a 96 × 32 pixel grid that eats balls: a living bar
> with teeth along its top edge and an eye at each end. Two versions, one
> above the other: hungry (dark, crimson, mouth open) and fed (golden, open,
> generous). Keep the middle plain, because numbers are written over it.

### 13. The boss's fourth phase (`boss`, 5 new rows)
Attach `docs/img/boss_reference.png` too, so it stays the same boss.
> The boss from the second attached sheet in a new form, on a 64 × 64 grid:
> an eclipse. The whole body has gone black and dark blue, and light burns
> only along its edge (#A9C7FF). Same body, fists and size, facing the
> viewer, with one more pair of horns than phase 3. Five poses in one row:
> standing, moving, attacking, hurt, falling.

### 14. Eyes in the dark (`dark_eyes`)
> Only a pair of monster eyes in white and light grey, no face and no body,
> on a 16 × 16 grid. Four frames in one row: looking at the viewer, looking
> left, looking right, blinking.

## List 2: art that needs a redraw

`art_to_redo.png` shows every piece as it looks now. Attach it along with
the style sheet, and say which piece you want. Most wanted first.

![What is there now](img/art_to_redo.png)

### R1. The ball (`ball`)
The most seen sprite in the game, with a brown outline nothing else has.
> A small golden ball on a 14 × 14 pixel grid: round, warm gold in three
> steps, one bright spot at the top left, outline in #211D2B. It has to
> stay readable when 40 of them lie in a pile.

### R2. The two shots (`bullet_player`, `bullet_enemy`)
> Two energy shots on a 12 × 12 pixel grid each, side by side, outline in
> #211D2B: the hero's in warm pale yellow, and the enemy's in pink-red with
> a DIFFERENT, sharper shape, so they can be told apart without colour.

### R3. The Sieve's gate (`gate_frame`)
A plain grey bracket today.
> A frame for a gate that golden balls fall through, on an 88 × 30 pixel
> grid: brass and dark steel posts left and right, thin bars along the top
> and bottom, small rivets. In light greys only, because the game colours
> it. The inside must be completely empty (magenta), because numbers are
> written there.

### R4. The four statues (D in the picture)
The weakest pieces of the Town: blocky and hard to recognise.
> Four stone-and-gold statues, each on the same square grey plinth, seen
> from above at an angle like the buildings in the attached picture (a
> 2:1 isometric view), about 58 pixels wide: a guardian with a big shield, a
> mage with a staff and a violet crystal, a huntress drawing a bow, and a
> radiant sun on a pillar. In one row, all facing the lower left.

### R5. The menu icons (C in the picture)
Smooth drawings recoloured from game-icons.net, in a game that is pixel art
everywhere else.
> Menu icons in pixel art on a 24 × 24 pixel grid each, outline in #211D2B,
> warm amber and gold in three steps. The same subjects as section C of the
> attached picture, in the same order, 12 to a row: person, anvil, village,
> campfire, open book, two coins, vibrating phone, question mark, letter i,
> lantern, map, music notes.

Then a second and third message with the other two rows: padlock, open
padlock, bin, loudspeaker, violet crystals, crossed swords, heart, gear
with a hammer, swirl, running figure, scroll, sunrise; and flag, sword and
shield, gear, shop, scroll with a quill, trophy.

### Later, only if you want one hand on everything
These already fit the game well, so they can wait:
- **Equipment icons** (B, 35 pieces, 32 × 32 grid). The teal parts are
  recoloured for each set, so keep them teal.
- **Town buildings, Lantern and decorations** (D). Each building needs 3
  sizes seen from 4 sides, so 12 pictures that must match.
- **Menu frames and buttons** (E). They are stretched to fit, so they need
  plain edges.

## The rules, measured from the finished sprites

- **Outline:** 1 pixel, `#211D2B`, all the way round. It is 99% of all edge
  pixels today.
- **Hard pixels:** every pixel is fully solid or fully empty.
- **Colours:** 10 to 17 in a whole enemy sheet (25 for the boss). Start from
  the shared ones in the picture, then add the enemy's own.
- **Shading:** flat areas in 2 or 3 steps.
- **Pose:** facing right (the boss faces the viewer), chunky body, big
  readable face, one or two small bright spots.
- **Taken colours:** gold is balls, crimson on the floor is danger, teal is
  the hero, pink-red shots are the enemy's.
