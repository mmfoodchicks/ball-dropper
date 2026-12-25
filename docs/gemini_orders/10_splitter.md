# Order 10: the Splitter

Attach two pictures: `docs/img/sprite_style.png` and
`docs/img/old_splitter.png`. Then paste this:

```text
ORDER 10: the Splitter. File name: enemy_splitter.png

Attached: the game's finished sprites (they set the style) and your last Splitter. It is a slow slime that breaks into two when it is beaten. Draw the SAME slime again as ONE sprite sheet, with the changes below. Rows and frames are counted from 0.

THE SHEET
- 8 frames across and 6 rows down. Picture format 4:3. Only rows 0 to 4 are used: leave the whole bottom row empty.
- Every frame is a square of 40 x 40 pixels, so the whole sheet is 320 x 240 pixels, shown enlarged with hard, square pixels.
- Flat #FF00FF behind everything. No lines between the frames, no text, no shadow on the floor.
- The body is about 24 pixels wide, in the middle of its frame, facing RIGHT. Last time it was 32: too big. It sits on the same line in every frame, with 7 empty pixels below it. Nothing touches the edge of its frame.

THE CHARACTER
- Strong violet: #8E4FA8, light #C08AD6, dark #3E2150. NO teal, blue or green (that is the hero's colour) and no pink (that means an enemy's shot).
- It must be plain that it will come apart: a cream seam #FFF1BD straight down the middle, from top to bottom, and one round cream core on each side of it. The two cores look like its eyes. Hard edges, no glow around them.
- Seam and cores are there in every frame of rows 0 to 3.
- A bold, simple, round shape with few details.
- 2 or 3 flat shades per colour, no gradients, no glow, nothing see-through: everything is mixed with the #FF00FF otherwise. Outline 1 pixel, #211D2B, all round.

THE ROWS
Row 0, standing: it wobbles slowly. A loop: frame 7 leads back to frame 0.
Row 1, crawling to the right: it stretches once and pulls itself together once. Frame 0 round, longest in frame 4, round again in frame 7. A loop.
Row 2, attacking: frames 0 to 2, it pulls up tall (the player's warning, so make it clear). Frames 3 to 7, it slams down to the right and goes back.
Row 3, hurt: frame 0 is the hit, squeezed flat. Frames 1 to 7, it wobbles back into shape.
Row 4, falling: the seam tears open from top to bottom. Frames 5 to 7 are only two EMPTY, dark skins that sink down, without cores and without eyes. The two living halves are other monsters that jump out at that moment.

If older notes say something else, this order counts.
Answer with this ONE picture only.
```

What to check when it comes back: no blue or teal, the seam in every frame
of rows 0 to 3, about 24 pixels wide, row 1 a clean loop, empty skins at the
end, the bottom row empty.
