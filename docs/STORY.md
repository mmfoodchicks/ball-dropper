# Who Broke the Sun? Story

All text lives in `src/story.gd`; this is the design behind it. Every line
players read follows `docs/NO_AI_TELLS.md`.

## The title

The title is the question the memories answer, each time a little deeper: the
Lamplighter pulled the lever (memory 6), two people did (memory 21), and
nobody ever let the sun set (memory 23). No line repeats the title as its
punchline. "The Orbfall" stays the name of the event.

## Premise

The sun did not set. It broke, and fell as a rain of light: **the Orbfall**.
In the dark it left, **Wardens** grew, and they hoard every orb they can
catch. **The Lamplighter** keeps the last **Lantern** lit, and relights
anyone brave enough to go down and bring the light home. Those are the
**Wicks**: the seven playable heroes. When a Wick dies, the Lantern relights
them. It has happened before, and nobody asks how many times.

## How the fiction explains the game

| Mechanic | In the story |
|---|---|
| Dying and starting a new run | The Lantern relights fallen Wicks |
| Balls / orbs | Fragments of the broken sun |
| Elites carrying orbs | Wardens' minions hoarding light |
| The dropper board | **The Sieve**: the old machine built to multiply the sun's light. It still works. |
| Permanent upgrades | The Lamplighter turns the light you bring home into tools |
| Area (ring) boss | A **Warden** guarding a shard of the sun |
| Mega boss | **The Eclipse**: a hole shaped like the sun's missing heart, always falling deeper |
| Area wipe | Descending to the next ring costs the Lantern everything it holds |
| Permanent gold bonus per area | The Lantern grows with each ring |

## Rings (campaign areas)

| Ring | Name | Warden |
|---|---|---|
| 1 | The Rim | The Foreman |
| 2 | The Ashfall | The Cinder Warden |
| 3 | The Hollow | The Nameless |
| 4 | The Heartward | The Last Engineer |
| 5 | The Emberheart | The Twice-Lit |
| 6 | The Long Night | The Unlit |
| 7+ | The Long Night 2, 3, … | The Unlit |

What each ring adds to the fights is not story: it is one line from
`ThreatsS.twist(ring)` (`src/threats.gd`), shown next to the ring's intro.

## The mystery (drip-fed memories)

Each Warden shard and each Eclipse kill pays out one memory, in order
(3 Wardens + 1 Eclipse per ring, 24 in all, then rotating endless lines):

1. **Ring 1:** a voice says the sun "was never meant to break, only open";
   a city cheered a machine built under the sun; that machine was the
   Sieve, which multiplied the sun's light until it took too much; the
   Eclipse is the hole where the heart was.
2. **Ring 2:** the Wardens were the Sieve's engineers, who swallowed shards
   to survive; every shard names the Lamplighter as the one who pulled the
   lever; the Lamplighter stayed and built the Lantern; the Eclipse drops
   another ring, and the gate will not open without a toll.
3. **Ring 3:** the sun was dying, and the Sieve was a rescue attempt; it
   nearly worked, but the light came out as orbs, not a sun; every orb you
   bring home is old sunlight the Lamplighter is rebuilding; the Eclipse
   warns that a rebuilt sun will die again.
4. **Ring 4:** the Lamplighter answers, "then we build a better Sieve";
   before the Orbfall every Wick worked the Sieve, and the Lantern only
   relights its crew; the Lamplighter was the first one the Lantern relit;
   below the last ring, the sun's heart still beats.
5. **Ring 5:** the Twice-Lit was a Wick who was relit and then swallowed a
   shard, so any Wick could end up a Warden; it has counted how often you
   were relit, and you don't let it finish (the premise's "nobody asks how
   many times"); the heart still keeps the Sieve's time, because nobody told it
   the shift was over; the Eclipse reached the heart first and only shaded
   it.
6. **Ring 6:** the lever took two, and the Unlit is the one the Lantern
   never relit; the Lantern was built for the Unlit, and the Wicks were the
   practice; the sun was dying because nobody ever let it set, and the Unlit
   had said so; the Eclipse closes over the heart like an eyelid, and the job
   now is to bring light for when it wakes.

So the arc turns on the premise's first line, "The sun did not set. It
broke": the Eclipse was never the enemy of the sun, it was the night the sun
was never given. What stays open: how many times you were relit, and whether
the heart wakes. The endless lines ("the new sun isn't bright enough
yet") pick up from there.

## The Wicks' motives

| Hero | Why they go down |
|---|---|
| Ranger | Knows how many lamps went out on the Rim and plans to light every one again |
| Ember | Used to feed the Sieve's furnaces; knows how much light it can take |
| Fern | Got plants to grow in the dark; thinks the sun needs looking after too |
| Blitz | Gets relit, runs straight back down and calls it a rematch |
| Bastion | Started guarding the Lantern before anyone asked; never asked why |
| Jinx | Bet the Lamplighter there'd be a sunrise and means to collect |
| Volt | Says the orbs hum, the same tune every time |

## Where it shows up

- **Title:** the ring name and the current objective ("Defeat THE FOREMAN
  1 / 3 to draw out THE ECLIPSE"). Tapping it opens the story screen.
- **Story screen:** premise, ring intro, what the ring adds, objective,
  latest memory, and your Wick's motive.
- **The map:** a ring's card has its intro, what the ring adds, the objective
  and its gold bonus. The rings ahead tell nothing.
- **Boss banner:** the Warden's or the Eclipse's name.
- **Victory:** the shard's memory. A ring clear adds the toll, the Lantern's
  new bonus, and the next ring's name with what it adds.
- **First meetings:** the first time ever a threat shows up, a small panel
  names it and says what to do (`ThreatsS.TIPS`). These are rules, not story:
  plain, and told once.
- **Defeat:** the Lamplighter reacts to how the run ended (early, a new best
  wave, late, to a Warden, or to the Eclipse).
- **The dropper** is labelled THE SIEVE in the HUD and the guide.
- **Mega run confirmation:** the toll, explained before you commit.

## Research behind the design

What successful roguelites do with story, and how it was applied here:

- **The fiction explains the loop.** Hades is set in the realm of the dead,
  so repeated death fits the world instead of breaking it
  ([AV Club](https://www.avclub.com/hades-and-failure),
  [GameSpot](https://gamespot.com/articles/hades-changes-what-it-means-to-be-a-roguelike/1100-6483420/)).
  Here: the Lantern relights Wicks.
- **Failure pays out story as well as upgrades**, so a lost run is never
  wasted ([GamesRadar](https://gamesradar.com/have-you-tried-dying-a-hundred-times-in-hades-and-never-wanting-to-stop)).
  Here: the Lamplighter's reactive defeat lines plus permanent upgrades.
- **Drip-feed the "why" across many runs.** Hades withholds its central
  motivation until several runs in
  ([GameSkinny](https://www.gameskinny.com/opinion/hades-brings-a-narrative-change-to-a-monotonous-genre/)).
  Here: one memory per boss shard.
- **React to what just happened**
  ([death as narrative](https://saschb2b.github.io/game-mechanics/games/hades/death-as-narrative)).
  Here: defeat lines keyed to wave, boss and mega run.
- **Sparse delivery between zones** with environmental storytelling, as in
  The Binding of Isaac
  ([GamesRadar list](https://gamesradar.com/best-roguelikes-roguelites)).
  Here: short lines at milestones, which suits mobile.
- **The closest genre neighbour leaves a gap.** Peglin, a pachinko
  roguelite, has a thin premise that reviewers and players note
  ([Rogueliker](https://rogueliker.com/peglin-review/),
  [NME](https://www.nme.com/features/gaming-features/peglin-is-a-delightful-synthesis-of-peggle-and-murder-3218301)).

Two in-depth design articles (Game Developer on Hades' narrative rewards,
an itch.io analysis of loops and arcs) were not reachable from the build
environment, so the points above rest on the reviews and analyses linked.
