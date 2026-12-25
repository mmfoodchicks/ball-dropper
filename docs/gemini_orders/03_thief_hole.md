# Order 3: the Ball Thief's hole

Attach two pictures: `docs/img/sprite_style.png` and
`docs/img/old_thief_hole.png`. Then paste this:

```text
ORDER 3: the Ball Thief's hole. File name: thief_exit.png

Attached: the game's finished sprites (they set the style) and your last hole. It is the hole in the ground the Ball Thief escapes through. Draw it again as ONE sprite sheet, with the changes below. Frames are counted from 0.

THE SHEET
- 8 frames: 4 across and 2 rows down, read like a text: the top row is frames 0 to 3, the second row frames 4 to 7. Picture format 4:3, with a third row that stays empty.
- Every frame is a square of 48 x 48 pixels, so the whole sheet is 192 x 144 pixels, shown enlarged with hard, square pixels.
- Flat #FF00FF behind everything. No lines between the frames, no text, no shadow on the floor.

THE HOLE
- Seen from STRAIGHT above, so it is a circle: 40 pixels wide and 40 high, in the exact middle of its frame. Last time it was an oval.
- It stays open, always the same size, with the same ragged edge in all 8 frames. Last time it closed.
- From the outside to the inside: the dark outline, a bright violet line #B98CFF along the whole ragged edge, 2 pixels wide, then dark violet #4A2F73, and a nearly black middle #160C24. It lies on a nearly black green floor, so the bright line is what the player sees.
- Inside, a swirl with TWO equal arms, opposite each other, #7A55B8, winding down into the black middle.
- 2 or 3 flat shades per colour, no gradients, no glow, nothing see-through: everything is mixed with the #FF00FF otherwise. Outline 1 pixel, #211D2B, all round.
- Nothing touches the edge of its frame.

THE MOVEMENT
- Only the swirl moves. It turns clockwise, the same small step from frame to frame (a sixteenth of a full turn). After 8 frames each arm is where the other one was, so frame 7 leads back to frame 0.

If older notes say something else, this order counts.
Answer with this ONE picture only.
```

What to check when it comes back: is it round, is it the same size in all 8
frames, does the edge stay still while the swirl turns, is the violet line
bright.
