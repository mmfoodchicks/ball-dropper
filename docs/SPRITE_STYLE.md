# Sprite style: one look for every artist

More than one artist (Astra, Gemini) draws for the game now. This page keeps
them in one style. What each new sprite is and does is in
docs/THREATS_ART.md; this page is only about the look.

![The style](img/sprite_style.png)

## The rules, measured from the sprites in the game

- **Outline:** 1 pixel, `#211D2B`, all the way round. It is 99% of all edge
  pixels today.
- **Hard pixels:** every pixel is fully solid or fully empty. No blur, glow
  or soft edges.
- **Colours:** 10 to 17 in a whole enemy sheet (25 for the boss). Start from
  the shared ones in the picture, then add the enemy's own.
- **Shading:** flat areas in 2 or 3 steps. No smooth gradients.
- **Pose:** facing right, chunky body, big readable face, one or two small
  bright spots.
- **Taken colours:** gold is balls, crimson on the floor is danger, teal is
  the hero, pink-red shots are the enemy's.

## A prompt to paste

Send the picture above with it, and fill in the last line.

> Draw one game sprite in exactly the style of the attached sheet. Low
> resolution pixel art on a 40 × 40 pixel grid, shown enlarged so each pixel
> is a clear square block. A 1 pixel outline in #211D2B all round. Hard
> pixels only: no blur, no glow, no gradients, no soft edges. At most 16
> colours, starting from the shared colours on the sheet. The character
> faces right and fills about 24 of the 40 pixels across. Plain flat
> magenta (#FF00FF) background, no shadow, no text, no border. Show these
> five poses in one row, the same size and spacing: standing, moving,
> attacking, hurt, falling. The character: ...

## What we still need

All files in docs/THREATS_ART.md, section 1. **One artist per file**: say
who draws which before they start, so the same enemy isn't drawn twice.

Image generators seldom hit an exact pixel grid. That is fine for a
review: send the picture as it comes. It is checked against the rules above
and next to the sprites in the game before it goes in.
