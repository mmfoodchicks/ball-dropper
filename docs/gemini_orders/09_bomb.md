# Order 9: the bomb

Attach two pictures: `docs/img/sprite_style.png` and
`docs/img/old_bomb.png`. Then paste this:

```text
ORDER 9: the bomb. File name: ground_bomb.png

Attached: the game's finished sprites (they set the style) and your last bomb. It is what an explosive monster leaves on the floor: it counts down for one second, then it blows up. Draw the SAME round red bomb again as ONE sprite sheet, with the changes below. Frames are counted from 0.

THE SHEET
- 8 frames: 4 across and 2 rows down, read like a text: the top row is frames 0 to 3, the second row frames 4 to 7. Picture format 4:3, with a third row that stays empty.
- Every frame is a square of 48 x 48 pixels, so the whole sheet is 192 x 144 pixels, shown enlarged with hard, square pixels.
- Flat #FF00FF behind everything. No lines between the frames, no text, no shadow on the floor.

THE BOMB
- The middle of the round bomb is in the exact middle of its frame, in every frame.
- Red #FF5A4A, dark #A32638, one cream highlight #FFF1BD. A short fuse at the top right, its spark is cream, not orange and not pink.
- Do NOT draw rings or a halo around it: the game draws them.
- 2 or 3 flat shades per colour, no gradients, no glow, nothing see-through: everything is mixed with the #FF00FF otherwise. Outline 1 pixel, #211D2B, all round.
- Nothing touches the edge of its frame.

THE COUNTDOWN, once from frame 0 to 7, not a loop
Frames 0 to 2, calm: 18 pixels wide, the fuse gets shorter.
Frames 3 to 5: it swells a little from frame to frame, up to 21 pixels, and gets lighter.
Frame 6: 22 pixels, with white cracks #FFFCF3 all over it, the fuse is gone.
Frame 7: 24 pixels, the biggest, almost white. The next moment it explodes, and the game draws that.

If older notes say something else, this order counts.
Answer with this ONE picture only.
```

What to check when it comes back: one countdown and not two, always in the
middle, no rings, bigger and lighter towards the end.
