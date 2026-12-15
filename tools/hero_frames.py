"""Author the animated hero atlas from pixel maps and joint keyframes.

Each row has eight 40px cells: stand, run, attacking stand, attacking run,
hurt stand, hurt run. No interpolation: silhouettes snap to the pixel grid.
"""
import os
from PIL import Image

EMBER_PAL = dict(zip("RoO!wdDEtc*g", [
    (163,54,48),(230,77,39),(255,144,53),(255,220,118),
    (255,239,201),(131,56,47),(68,35,47),(32,23,41),
    (44,58,79),(72,95,115),(255,252,204),(255,183,47)]))
# Red panda courier. Cream brows, copper mantle and striped tail.
EMBER_MAP = [
    "",
    ".......ww..........ww",
    "......wOow........woOw",
    "......wDooOOOOOOOOooDw",
    "......wooo!!OOOOOoooow",
    ".......RooOOOOOOOOooR",
    ".......RooowwwOOowwwo",
    "......RoooowwOOOooowoo",
    "......RoddDDdoooodDDdo",
    ".....wwoooDDEEOOoDEEoww",
    "......wwodDDEEOOoDEEww",
    ".....wwwoowwwwEEwwwowww",
    ".......woowwwwDDwwwoow",
    ".........RRwwwwwwRRR",
    "........Ro!OOggggOOoR",
    ".......RoOoRRo!OOoRRo",
    ".......RooctcRooRctttt",
    ".......RottcccgccctDDDD",
    "........oDDttcccttDDD",
    "........oDDDtttttt",
    ".........RddDDggDDd",
    "..........ttccttcc",
]
FERN_PAL = dict(zip("LmGlCYy*DdEoORt", [
    (187,247,100),(90,193,82),(42,134,90),(21,75,74),(78,238,190),
    (255,221,118),(196,121,59),(244,255,210),(38,28,53),(68,55,81),
    (139,255,215),(155,74,48),(229,135,57),(245,99,77),(55,103,105)]))
# Forest spirit. Forked antlers, leaf mantle, a hanging sun lantern.
FERN_MAP = [
    ".........Y..........Y",
    "......Y..Y..........Y.Y",
    "......Y..y...LL.....y.Y",
    ".......YYy..LmGL...yYY",
    ".........ymLGGGGmm.y",
    "........LmGGLmmGGGmG",
    ".......LmGGLmLGGmmGGG",
    "......LmGGGmlGGGGGGmG",
    "......mGGGlDDDDDDDGlG",
    "......mGGlDDDEEDDEEDG",
    ".....GGlGlDDDEEDDEEDG",
    ".....GllGlDDDDDDDDDDG",
    "....GllGGGltDDDDDDtlG",
    ".......lGGGllltttllG",
    ".......mmGGmGLYLGmmG",
    "......mLGGmGmY*YGmlGG",
    ".....mGlGmGGGlYlGllDDyyY",
    ".....GlGllGDdYttlGDd",
    "......llDDGYyDttll",
    ".......DDDlDDdttllG",
    ".........GllttYyttG",
    "........GllGGGllGlGG",
]

# Each pose describes a complete stride for the near leg. The far leg is
# half a cycle ahead. Offsets are relative to the hip, y increases down.
# knee_x, knee_y, ankle_x, ankle_y, toe_lift
STRIDE = [(3,3,5,6,1),(2,3,3,7,0),(1,3,0,7,0),(0,3,-3,6,0),
          (-1,3,-5,5,-1),(0,3,-4,4,-1),(2,3,-1,5,0),(3,2,3,5,1)]
BOUNCE = [-1,0,0,-1,-1,0,0,-1]
WAVE = [0,1,2,1,0,-1,-2,-1]
INK = (17,16,37)
ACCENTS = dict(ranger="50e5ee", blitz="ffbf45", bastion="c5d4f5", jinx="ff80c3",
               volt="73eeff", ember="ff8743", fern="86ee9b")


def leg(px, cid, index, far, moving, dy, accent):
    hip = 16 if far else 20
    if moving:
        knee, ky, boot, by, tilt = STRIDE[(index+4*far)%8]
    else:
        knee, ky, boot, by, tilt = (-1 if far else 1),3,(-2 if far else 1),7-dy,0
    y = 25+dy
    pants = (53,43,78) if far else (82,75,113)
    shoe = (64,42,62) if far else (121,75,66)
    if cid in ('volt','bastion'):
        shoe = (75,78,105) if far else (130,150,179)
    if cid == 'jinx':
        shoe = (73,39,88) if far else (122,64,144)
    for row in range(0,by):
        t = min(1,row/ky)
        x = hip+round(knee*t+(boot-knee)*max(0,row-ky)/max(1,by-ky))
        px.hline(x-2,x+1,y+row,INK)
        px.hline(x-1,x+1,y+row,shoe if row>=by-2 else pants)
        if row==by-2 and not far:
            px.hline(x-1,x,y+row,accent)
    x = hip+boot
    px.rect(x-1,y+by-1,x+2,y+by,shoe)
    px.hline(x+1,x+3,y+by-tilt,shoe)
    px.hline(x-1,x+2,y+by+1,INK)
    if not far:
        px.set(x+2,y+by-tilt,accent)


def pose(api,cid,i,row):
    px = api.Px(40)
    ink = INK
    pal = getattr(api, cid.upper()+'_PAL')
    rows = getattr(api, cid.upper()+'_MAP')
    tint = tuple(bytes.fromhex(ACCENTS[cid]))
    moving, attack, hurt = bool(row%2), row//2==1, row//2==2
    wave = WAVE[i]
    dy = (BOUNCE[i] if moving else int(i in [3,4,5])) + int(hurt)
    lean = int(moving) - int(attack) - 2*int(hurt)
    # Behind the hip: a fully jointed ring tail or a free cloth ribbon.
    if cid == 'ember':
        for j,letter in enumerate('RoooddoooDDooowww'):
            x = 15-j if j<10 else 5+(j-10)//3
            y = 24+dy-round(0.6*max(0,j-6)**1.25)+round(wave*j/17)
            px.rect(x-2,y-2,x+2,y+1,pal[letter])
            px.hline(x-1,x+1,y-2,pal['!' if letter=='w' else letter])
    if cid in ('blitz','ranger','fern'):
        dark,light = {'blitz':('ac283f','ff6244'),'ranger':('13769c','2ed1cc'),
                      'fern':('177565','6ed477')}[cid]
        for j in range(13):
            y = 18+dy+round(j*(0.1 if moving else 0.38))+round(WAVE[(i+j//3)%8]*j/14)
            px.vline(15-j, y,y+2,tuple(bytes.fromhex(dark)))
            px.set(15-j,y,tuple(bytes.fromhex(light)))
    for far in (True,False):
        leg(px,cid,i,far,moving,dy,tint)
    # Independent secondary motion on hair, hands, staff, coin and shield.
    for y,line in enumerate(rows):
        for x,ch in enumerate(line):
            if ch=='.' or (y>=22 and x<20):
                continue
            xx,yy = x+4+round(lean*min(1,(22-y)/9)),y+4+dy
            color = pal[ch]
            if ch=='E' and cid!='ember' and (hurt or (not moving and i==7)) and y==9:
                color = pal.get('S',pal.get('D'))
            if cid=='ember' and ch=='E' and y==9 and (hurt or (not moving and i==7)):
                color = pal['D']
            if cid=='ranger' and x<=8 and y>=9:
                xx -= round((y-8)*(0.39*int(moving)+wave*0.12))
            if cid=='jinx' and x>=22 and y<=10:
                yy += 2*wave-2*int(attack)
                if (i%4==2 and x==22 and ch=='O'):
                    continue
            if cid=='blitz' and x<9 and ch in 'Rr':
                continue
            if cid=='bastion' and x>=20 and y>=13:
                xx += 2*int(attack)
                yy += wave//2
                if x==21 and 15<=y<=20:
                    color = pal['+']
            if cid=='blitz' and x>=20 and y>=15:
                yy -= int(attack)*min(6,x-20)
            if cid=='ranger' and x>=14 and y in (15,16):
                xx -= 2*int(attack)
            if cid=='volt' and x>=22:
                xx += round((15-y)*(0.22*int(attack)+wave*0.045))
            if cid=='jinx' and x<9 and y>=12:
                xx += wave//2
            px.set(xx,yy,color)
    # Small silhouette-specific highlights.
    if cid=='fern':
        x,y=27+wave//2+int(attack),21+dy
        px.vline(x,y-1,y+1,pal['Y'])
        px.rect(x-2,y+2,x+2,y+5,pal['y'])
        px.rect(x-1,y+2,x+1,y+4,pal['Y'])
        px.set(x,y+3,pal['*'])
        px.hline(x-2,x+2,y+1,pal['l'])
    if cid=='ember':
        x,y=27+int(attack)*3,17+dy+wave//2
        px.rect(x-2,y-1,x+2,y+2,pal['o'])
        px.vline(x-1,y-3-(i%3),y,pal['O'])
        px.vline(x+1,y-2,y,pal['O'])
        px.rect(x-1,y,x+1,y+2,pal['!'])
        px.set(x,y+1,pal['*'])
    if cid=='bastion':
        px.hline(15,19,20+dy,(201,214,227))
        px.hline(15,18,22+dy,(98,113,148))
    if attack:
        sx,sy={'ranger':(33,19),'blitz':(32,21),'bastion':(33,21),'jinx':(31,13),
               'volt':(31,7),'ember':(33,16),'fern':(31,23)}[cid]
        sy+=dy
        for dx,dy2 in [(0,0),(0,1),(0,-1),(1,0),(-1,0),(2,0),(3,0)]:
            px.set(sx+dx,sy+dy2,tint)
        px.set(sx,sy,(255,255,238))
    px.outline(ink)
    return px.img


def bake(api):
    for cid in ACCENTS:
        atlas = Image.new('RGBA',(320,240))
        for row in range(6):
            for frame in range(8):
                atlas.paste(pose(api,cid,frame,row),(frame*40,row*40))
        atlas.save(os.path.join(api.OUTDIR,'anim_'+cid+'.png'))
