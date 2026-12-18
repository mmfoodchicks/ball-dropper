"""Small item cues on the cast palette, arranged in ItemFX row order."""

from pathlib import Path
from PIL import Image
from pixel_art import Cell

glyphs = {
    "mark": "..rr.rr.. .R.....R. r...G...r ..GwwwG.. ...wGw... ..GwwwG.. r...G...r .R.....R. ..rr.rr..",
    "cork": ".GGGGGGG. oiiioooot tooooooot .tGttooB. .tooootB. ..ttooB.. ..BBBBB..",
    "startle": "G...w...G .G..G..G. .o..o..o. ....o.... ......... ....i....",
    "shield": "....w.... ..wwLHH.. wLLLHhhha wLHLHhhha wLHLHhhha .LHhHhha. .HHhHhha. ..Hhhha.. ...Hha... ....a....",
    "heal": "...LLL... ...wHH... ...wHH... LLwHHHHHH LHHHHHHHh LHHHHHHhh ...HHh... ...HHh... ...hhh...",
    "wing": "wwww..... .LLLww... ..HHLLw.. wwwwHHHw. .LLLwHHHw ..HHLwHh. ...hhHh..",
    "mine": "......G.. .....o... ..vvvvv.. .vMMmmmv. vmmRRRmmv vvmrirvmv .vvrrrvv. ..vvvvv..",
    "echo": "...LLL... .LL...LL. .L..H..L. L..H....L L..HHHH.L L.......L .H.....H. .HH...HH. ...hhh...",
    "shard": "......w. ....wwH. ...wLHh. ..wLHh.. .wLHh... .HLh.... .hh.....",
    "thorn": "....i.... ...iGG... ...GGG... ..GGooG.. ..Gooto.. .Goottto. .oottttt.",
    "hourglass": "GGGGGGG .MiiiM. .M.G.M. ..MGM.. ...G... ..M.M.. .M.G.M. .MGGGM. ooooooo",
    "gem": "...w... ..wLG.. .wLGGo. wLGGGoo .GGoot. ..oot.. ...t...",
}
atlas = Image.new("RGBA", (16 * len(glyphs), 16))
for i, (key, pattern) in enumerate(glyphs.items()):
    p = Cell(
        (
            "182e57 285489 329bac 56dbff c8ffff ff9955"
            if key != "heal"
            else "183342 1b6066 21955b 48db89 acffcd ff9556"
        ),
        16,
    )
    p.stamp(-(len(pattern.split()[0]) // 2), -(len(pattern.split()) // 2), pattern)
    atlas.paste(p.finish(), (16 * i, 0))
atlas.save(Path(__file__).resolve().parents[1] / "assets/sprites/item_cues.png")
