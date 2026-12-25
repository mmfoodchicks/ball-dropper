# Order 11: the half Splitter

Send this only when the Splitter (order 10) is approved.

Attach two pictures: `docs/img/sprite_style.png` and the approved Splitter.
Then paste this:

```text
ORDER 11: the half Splitter. File name: enemy_splitter_half.png

Attached: the game's finished sprites (they set the style) and your approved Splitter. When the Splitter is beaten, two of these jump out of it. Draw it as ONE sprite sheet: clearly the same creature, but younger. Rows and frames are counted from 0.

THE SHEET
- 8 frames across and 6 rows down. Picture format 4:3. Only rows 0 to 4 are used: leave the whole bottom row empty.
- Every frame is a square of 40 x 40 pixels, so the whole sheet is 320 x 240 pixels, shown enlarged with hard, square pixels.
- Flat #FF00FF behind everything. No lines between the frames, no text, no shadow on the floor.
- The body is about 24 pixels wide, in the middle of its frame, facing RIGHT. The game shows this one smaller than the big Splitter by itself, so draw it just as wide in its frame. It sits on the same line in every frame, with 7 empty pixels below it. Nothing touches the edge of its frame.

THE CHARACTER
- Strong violet: #8E4FA8, light #C08AD6, dark #3E2150. NO teal, blue or green (that is the hero's colour) and no pink (that means an enemy's shot).
- A WHOLE, round little slime. NOT a half with a flat side, as last time.
- Rounder and simpler than the big one: like a drop, with a small tip on top. It will split once more, so it has one thin cream seam #FFF1BD down the middle and one small cream core on each side of it.
- 2 or 3 flat shades per colour, no gradients, no glow, nothing see-through: everything is mixed with the #FF00FF otherwise. Outline 1 pixel, #211D2B, all round.

THE ROWS
Row 0, standing: it wobbles. A loop: frame 7 leads back to frame 0.
Row 1, moving to the right: small, quick hops. A loop.
Row 2, attacking: frames 0 to 2, it ducks (the player's warning). Frames 3 to 7, it jumps forward and lands.
Row 3, hurt: frame 0 is the hit, squeezed flat. Frames 1 to 7, it finds its shape again.
Row 4, falling: the seam tears open. Frames 5 to 7 are only two small, empty, dark skins that sink down.

If older notes say something else, this order counts.
Answer with this ONE picture only.
```

What to check when it comes back: a whole round slime, the same violet as
the big one, about 24 pixels wide in its frame, the bottom row empty.
