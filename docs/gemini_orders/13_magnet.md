# Order 13: the Magnet

Attach two pictures: `docs/img/sprite_style.png` and
`docs/img/old_magnet.png`. Then paste this:

```text
ORDER 13: the Magnet. File name: enemy_magnet.png

Attached: the game's finished sprites (they set the style) and your last Magnet. It is a monster that bends the player's shots towards itself. Keep this horseshoe magnet with its copper coils and draw it again as ONE sprite sheet, with the changes below. Rows and frames are counted from 0.

THE SHEET
- 8 frames across and 6 rows down. Picture format 4:3. Only rows 0 to 4 are used: leave the whole bottom row empty.
- Every frame is a square of 40 x 40 pixels, so the whole sheet is 320 x 240 pixels, shown enlarged with hard, square pixels.
- Flat #FF00FF behind everything. No lines between the frames, no text, no shadow on the floor.
- The body is about 24 pixels wide, in the middle of its frame. It floats at the same height in every row, except where it is said otherwise. Nothing touches the edge of its frame.

THE CHARACTER
- It is a MONSTER, not a tool. Last time it had no face and looked like something to pick up. Give it two angry, bright eyes #FFFCF3 in the thick round bend, instead of the blue light. They are there in EVERY frame of rows 0 to 3.
- The bend is on the LEFT and the two tips point to the RIGHT, in every row and every frame. No turning. Last time it turned by 90 degrees between standing and moving.
- Steel #778599 with light #A9BCCB and dark #4F5269, copper coils #E59A4E, tips cream #FFF1BD.
- About half as much detail as last time: a bold, simple shape.
- 2 or 3 flat shades per colour, no gradients, no glow, nothing see-through: everything is mixed with the #FF00FF otherwise. Outline 1 pixel, #211D2B, all round.

THE ROWS
Row 0, standing: it hovers, up and down by 2 pixels, and blinks once. A loop: frame 7 leads back to frame 0.
Row 1, moving: it leans forward and drags itself along. A loop. No jet flame.
Row 2, pulling: frames 0 to 2 are the player's WARNING: the tips light up, brighter each time, in solid pale blue #A9C7FF and white. Frames 3 to 7 are ONE loop: eyes shut tight, straining, a few solid sparks only between the two tips. Frame 7 leads back to frame 3. No rings around it: the game draws them.
Row 3, hurt: frame 0 is the hit. Frames 1 to 7, it shakes, with a few cream sparks.
Row 4, falling: it breaks into pieces, as last time. Frames 6 and 7 are only parts lying on the floor.

If older notes say something else, this order counts.
Answer with this ONE picture only.
```

What to check when it comes back: a face in every frame, the tips always to
the right, no rings, row 2 frames 3 to 7 one loop, the bottom row empty.
