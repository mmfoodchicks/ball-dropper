# Order 7: the effects of elite powers

Attach one picture: `docs/img/sprite_style.png`. Then paste this:

```text
ORDER 7: the effects of elite powers. File name: mod_fx.png

Attached: the game's finished sprites (they set the style). Some monsters have a special power. The game lays these effects over or under ANY monster. Last time a monster was painted into every frame, so it cannot be used. Draw ONLY the effects, WITHOUT a monster, as ONE sprite sheet. Rows and frames are counted from 0.

THE SHEET
- 8 frames across and 8 rows down. Picture format 1:1. Only rows 0 to 6 are used: leave the whole bottom row empty.
- Every frame is a square of 48 x 48 pixels, so the whole sheet is 384 x 384 pixels, shown enlarged with hard, square pixels.
- Flat #FF00FF behind everything. No lines between the frames, no text, no shadow on the floor.
- A monster will stand in the middle of the frame. So a square of 26 x 26 pixels in the middle stays EMPTY, plain #FF00FF, in rows 0 to 5: the effect is only AROUND it.
- Nothing touches the edge of its frame.

THE LOOK
- Light and simple: up to four of these can be on one monster at the same time. Few, bold pixels.
- 2 or 3 flat shades per colour, no gradients, no glow, nothing see-through: everything is mixed with the #FF00FF otherwise. Outline 1 pixel, #211D2B, all round.

THE ROWS
Row 0, armour: steel plates #A9BCCB, dark #778599, each about 7 pixels, in a ring around the empty middle: one above, two at the sides, two below. Frame 0 has five plates, frame 1 four, frame 2 three, frame 3 two, frame 4 one. The others stay EXACTLY where they were. Frames 5 to 7: the last plate shatters.
Row 1, healing: small green sparks #6FE08A rising left and right of the middle. A loop: frame 7 leads back to frame 0.
Row 2, drinking blood: dark red drops #C22B45 fly from the edge towards the middle, once. Frame 7 is almost empty.
Row 3, about to explode: a ring #FF5A4A around the middle that beats like a heart, a little wider and brighter, then back. A loop.
Row 4, burning: crimson fire #E8356D drips down left and right. Never orange: orange fire belongs to the player. A loop.
Row 5, speed: frames 0 to 3 are the player's WARNING, a jagged pale blue burst #7FE3FF right around the middle, the brightest thing on the whole sheet. Frames 4 to 7 are a loop of their own: three wind streaks, only on the LEFT side.
Row 6, the most dangerous ones: a thin ring lying flat around the monster's feet, an ellipse 38 pixels wide and 12 high, its middle 37 pixels from the top. Violet #B98CFF with small gold points #FFD575 that wander round it. A quiet loop. Only this row may cross the empty middle.

If older notes say something else, this order counts.
Answer with this ONE picture only.
```

What to check when it comes back: no monster anywhere, the middle empty in
rows 0 to 5, the plates don't move while the others disappear, nothing
orange.
