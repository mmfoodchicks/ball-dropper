# Combat playtest, December 27

Base revision `8e47d59`. The Android build keeps the existing playtest package. No save changes.

## Regular waves

Of newly arriving chase, weave and hop peons, 30% get a weapon in wave 1. The share rises by two percentage points a wave to 55%. Fractional carry spreads the shooters out. The weapons rotate through fan, beam, fan and mortar. Spawn totals, existing gunners, elite powers and summons keep their own rules.

* Fans gain a second bullet in wave 6 and a third in wave 11. Sidearms hold fire within 92 px.
* A cyan line marks a beam. A crate blocks it. Kill the gunner before it fires to cancel it.
* An amber circle marks a shell. Step outside before impact. Killing the shooter after launch leaves the shell in the air.
* Marks hold still for at least 0.94 s before impact. Damage lands once. Wave clear cancels remaining attacks.

## Boss roll

Each encounter rolls one of eight kits. The existing charge, summons and spiral sequence stays in rotation. The other seven use their own specials in its place before Nightfall. The independent bullet draw includes alternating gates, a pinwheel, petals with two speeds and a sweeping burst. Watch the short spokes for the next shot. A second roll selects the aimed fan where used. Fixed autoplay seeds reproduce these draws.

| Kit | What to watch |
| --- | --- |
| Guard | Twice, at 78% and 38% HP, the shield links to living enemies. Clear them to expose the boss. |
| Burrow | Three blasts follow your path. The last mark shows where it surfaces. There is a 0.75 s opening to hit it. |
| Trio | One beam, one mortar, one bullet pattern. Each Warden carries a third of normal HP. One shared bar and a single payout. Only the last survivor can trigger Nightfall. |
| Battery | A delayed line of two or three shell impacts. |
| Laser | A centre beam followed by two angled beams. |
| Gravity | Pull toward a violet mark, then twelve bullets fly out. |
| Crossfire | Two offset portals shoot five bullets each. The axis rotates between volleys. |

Nightfall now breaks ties between equally safe exits by checking another 60 px beyond the ring. On the original game, terrain seeds 706, 1360, 1975, 2226 and 2506 reproduced a hit while correcting a wrong turn at (2220, 1800) with ring seed 145. All five cases now have a regression check.

## Pickups and sound

Loose balls keep their position and age through normal wave changes. They land after 0.42 s, blink seven seconds later and expire two seconds after blinking starts. Clean-clear awards are separate. Fetch keeps its existing carried-ball rule. The Ripe Balls tooltip lost the obsolete sweep sentence. All 18 section 9 search counts were zero before and after. The growth numbers stay because they still apply. No names changed.

The double heartbeat uses the Music bus. Only hero HP during an active fight drives the pulse. It rises from 78 toward 162 BPM and from −13 toward −2 dB as HP falls below 25%. Healing to the threshold, pausing and leaving the fight stop it.

## Reproduction

Use Godot 4.4.1 in a disposable user profile. Gameplay tests wipe their own save.

```sh
gdlint src tests
godot --headless --import
godot --headless tests/load_all.tscn
godot --headless --fixed-fps 60 tests/playtest.tscn
godot --headless --script res://tests/smoke.gd
godot --headless -- --autoplay --god --turbo --quit-on-end --seed=17
godot --headless -- --autoplay --god --turbo --quit-on-end --seed=29 --mega
godot --headless -- --autoplay --god --turbo --quit-on-end --seed=19 --threats=6
```

Local results on Godot 4.4.1 were 114 scripts loaded, 2,650 gameplay checks and 224,768 smoke checks with zero failures. Lint passed. Seeds 17, 29 and 19 each finished with a win on the final code. One development run with a shorter timeout ended without a Mega result. The completed 20-wave run used a longer timeout.

Autoplay with invulnerability checks completion. Human difficulty, phone speaker volume and visibility on small screens still need a device playtest. In particular, check stacked marks near the edges and whether fewer banked balls leave enough upgrades for late waves.
