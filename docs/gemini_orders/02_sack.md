# Order 2: the Ball Thief's sack

Send this only when the Ball Thief (order 1) is approved. Attach three
pictures: `docs/img/sprite_style.png`, the approved Ball Thief, and
`docs/img/old_sack.png`. Then paste this:

```text
ORDER 2: the Ball Thief's sack. File name: thief_sack.png

Attached: the game's finished sprites (they set the style), your approved Ball Thief (he carries this sack, so match his outline and pixel size) and your last sack. Draw the SAME cloth sack again as ONE sprite sheet, with the changes below. Rows and frames are counted from 0.

THE SHEET
- 8 frames across and 6 rows down. Picture format 4:3. Only rows 0 to 4 are used: leave the whole bottom row empty.
- Every frame is a square of 64 x 64 pixels, so the whole sheet is 512 x 384 pixels, shown enlarged with hard, square pixels.
- Flat #FF00FF behind everything. No lines between the frames, no text, no shadow on the floor.

WHERE THE SACK HANGS (this was wrong last time)
- The sack is CARRIED on the back of someone who runs to the RIGHT. Do NOT draw the carrier. The game draws the carrier on top, over the middle of the frame (pixels 20 to 44 across), and hides whatever is there.
- So the sack does not stand on the floor in the middle. It hangs on the carrier's back, in the LEFT part of the frame: its tied neck is at the same spot in every frame, 20 pixels from the left and 26 from the top. In rows 0 to 2 the whole sack is LEFT of pixel 22. From the neck it hangs down and to the left. It gets bigger downwards, to the left and above the shoulder.
- Nothing touches the edge of its frame.

THE SACK
- Tan cloth #B08A5A with light #D6B27C and folds #6D4F35, a dark brown rope #4B3522, golden balls #FFD575 with #E59A4E. 2 or 3 flat shades per colour, no gradients, no glow. Outline 1 pixel, #211D2B, all round.
- ONE opening only, the tied neck, with a few balls peeping out. Last time the two biggest sacks had a second, open top: leave that out.
- No sparkles and no loose balls.

THE ROWS, by how much is stolen
Row 0, empty: a limp, flat cloth hanging down, 9 pixels wide (12 to 21 across).
Row 1, small: 13 pixels wide (8 to 21), one or two balls press through the cloth.
Row 2, medium: 18 pixels wide (3 to 21) and just as high.
Row 3, big: 26 pixels wide (2 to 28), 32 high, many balls press through. It rises above the shoulder.
Row 4, huge: 34 pixels wide (2 to 36), 48 high, from 6 pixels from the top down to 54. Bigger than its carrier, the seams about to burst.

THE 8 FRAMES OF A ROW
- Always the SAME sack, the same size, with the same balls in the same places. Last time balls appeared from frame to frame, and that would flicker.
- It only bounces with the carrier's steps: frames 0 to 3 it sinks by 2 pixels and gets a little wider, frames 4 to 7 it swings back up. The neck stays where it is. A loop: frame 7 leads back to frame 0.

Answer with this ONE picture only.
```

What to check when it comes back: is the neck at the same spot in all 40
frames, is the sack left of the carrier (pixels 20 to 44) in rows 0 to 2, do the balls stay in their
places, only one opening, no sparkles, the bottom row empty.
