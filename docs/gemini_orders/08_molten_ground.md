# Order 8: molten ground

Attach two pictures: `docs/img/sprite_style.png` and
`docs/img/old_molten_ground.png`. Then paste this:

```text
ORDER 8: molten ground. File name: ground_molten.png

Attached: the game's finished sprites (they set the style) and your last molten ground. It is a patch of floor that hurts the player. Draw it again as ONE sprite sheet, with the changes below. Frames are counted from 0.

THE SHEET
- 8 frames: 4 across and 2 rows down, read like a text: the top row is frames 0 to 3, the second row frames 4 to 7. Picture format 4:3, with a third row that stays empty.
- Every frame is a square of 48 x 48 pixels, so the whole sheet is 192 x 144 pixels, shown enlarged with hard, square pixels.
- Flat #FF00FF behind everything. No lines between the frames, no text, no shadow on the floor.

THE PATCH
- Seen from STRAIGHT above: a full circle, 36 pixels wide and 36 high, in the exact middle of its frame. Last time it was an oval, but it hurts in a circle, so part of the danger could not be seen.
- Exactly the same circle, the same crust and the same cracks in all 8 frames. Only the light in the cracks changes.
- Dark red crust #5A1026 with crimson #B01E48, cracks in bright crimson #F0416A with a few cream pixels #FFF1BD where they meet.
- NO orange and NO yellow: orange fire on the floor belongs to the player.
- 2 or 3 flat shades per colour, no gradients, no glow, nothing see-through: everything is mixed with the #FF00FF otherwise. Outline 1 pixel, #211D2B, all round.

THE MOVEMENT
- The cracks pulse like embers: frame 0 is the darkest, they get brighter up to frame 4, and darker again up to frame 7. A loop: frame 7 leads back to frame 0.

If older notes say something else, this order counts.
Answer with this ONE picture only.
```

What to check when it comes back: is it a full circle of the same size in
all 8 frames, no orange, do the cracks stay in place.
