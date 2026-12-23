"""出招的前视和后视帧。背面交换躯干和头部的遮挡次序，俯冲、咬合和尾钩随朝向改变。"""
from math import pi, sin
import pixel_art as P
from animal_sprites import auto_outline, px, rect, rich_eye, sculpt, shade, pgon, INK
from wildlife_art import BONE, GLINT, LOAD, THRUST, stroke, limb

X, Y = 36, 54
FUR = {
    "wolf": ("75819a", "ccd8ed", "42475b", "e8eafa"),
    "dog": ("b96134", "f8a94f", "773a34", "ffe4b9"),
    "lynx": ("c27b45", "f7ba61", "743d35", "ffe0a7"),
    "bear": ("995232", "d88946", "573032", "f7c982"),
    "bison": ("704137", "a86a44", "392531", "c28255"),
    "wild_goat": ("93715c", "c7ac81", "503937", "edd5a7"),
    "oak_boar": ("874b39", "b97650", "4d2c2b", "b06643"),
    "rock_boar": ("615574", "bcb3cb", "39304c", "d39472"),
}
PREDATORS = ("wolf","dog","lynx","bear")


def face(kind, f, x, y, front):
    c, hi, sh, bib = FUR[kind]
    hound = kind in PREDATORS
    boar = kind.endswith("boar")
    size = 8 if kind in ("bison", "bear") else 7
    for side in (-1,1):
        ex = x+side*(size-2)
        if kind in ("bear","dog"):
            sculpt(ex, y-5, 3, 3 if kind=="bear" else 5, sh, hi=c)
            if front:
                px(ex, y-5, "e68770")
        else:
            flat = round(4*LOAD[f]) if hound else 3
            pgon([(ex-side*3,y-3), (ex+side*3,y-11+flat), (ex+side*2,y)], sh, None)
            if front:
                stroke("db8580",ex,y-5,ex+side,y-7+flat)
            if kind=="lynx":
                stroke(INK,ex+side*3,y-10+flat,ex+side*4,y-14+flat)
        if not hound and not boar:
            low = round((LOAD[f]+THRUST[f]) * 7)
            base = x+side*5
            sign = 1 if front else -1
            tx,ty = x+side*12, y-14+sign*low
            stroke("c7915b",base,y-4,x+side*11,y-7,tx,ty,w=4)
            stroke(BONE,base,y-5,x+side*11,y-8,tx,ty,w=2)
            px(tx,ty,GLINT)
    sculpt(x,y,size,size-1,c if kind!="bison" else sh,hi=hi if kind!="bison" else c,sh=sh)
    if not front:
        for side in (-1,1):
            stroke(sh,x+side*4,y-4,x+side*5,y)
        return
    if hound:
        for side in (-1,1):
            pgon([(x+side*3,y+1),(x+side*9,y+1),(x+side*4,y+5)],bib,None)
        gap = (1,2,3,6,8,5,1,1,0)[f]
        if gap:
            sculpt(x,y+3+gap//2,4,2+gap//2,"602638",hi="813040",sh="372036")
            stroke("f77577",x-2,y+3+gap,x+2,y+3+gap,w=2)
            for side in (-1,1):
                stroke(GLINT,x+side*3,y+3,x+side*3,y+3+min(gap,3))
        else:
            stroke(bib,x-3,y+5,x+3,y+5,w=2)
        sculpt(x,y+2,4,2,bib,hi=GLINT)
        rect(x-1,y+1,3,2,INK)
    else:
        sculpt(x, y+3, 5, 3, "be6960" if boar else bib, hi="fac49a" if boar else BONE,sh=sh)
        for side in (-1,1):
            px(x+2*side,y+3,INK)
            if boar:
                low = round(THRUST[f]*4)
                stroke("d4a06f",x+side*3,y+5,x+side*7,y+5,x+side*8,y+low,w=3)
                stroke(GLINT,x+side*4,y+5,x+side*7,y+4,x+side*8,y+low)
    for side in (-1,1):
        rich_eye(x+side*3-(side>0), y-2, "ff9930")
        stroke(sh,x+side,y-3,x+side*5,y-5)
    if kind=="lynx":
        for side in (-1,1):
            px(x+side*2,y-5,INK)


def mammal(kind,f,front):
    x = X
    c, hi, sh, bib = FUR[kind]
    predator = kind in PREDATORS
    bear = kind=="bear"
    reach, load = THRUST[f],LOAD[f]
    lift = (3,9,16,15,10,5,2,1,0)[f] if bear else 0
    cy = Y-13+round(4*load)-lift//2
    rx = 11 if kind in ("bear","bison") else (9 if kind.endswith("boar") else 7)
    sign = 1 if front else -1
    hy = cy - (4 if front else 10) + sign*round((7 if predator else 5)*reach+load*4) - lift//2
    if not front:
        face(kind,f,x,hy,False)
    stride = (0,1,-1,3,-3,3,-2,1,0)[f]
    for side in (-1,1):
        fx = x+side*(rx-2)
        sy = Y-2+stride*side
        limb(fx,cy,fx+side*2,cy+5,fx,sy,c,4 if rx>8 else 3,sh)
        if not front and not bear:
            limb(x+side*4,cy-4,x+side*7,cy-5,x+side*10,cy-4-round(reach*12),sh,3)
    sculpt(x,cy,rx,9+lift//2,c,hi=hi,sh=sh)
    if kind.endswith("boar"):
        for i in range(4):
            ty = cy-13+i*3
            pgon([(x-4,ty+4),(x,ty-3),(x+4,ty+4)],sh,None)
            stroke(hi,x,ty-2,x+2,ty+1)
    elif kind=="lynx":
        for side in (-1,1):
            for i in range(3):
                px(x+side*4, cy-6+i*3, sh)
    elif not front:
        stroke(sh,x-1,cy-5,x,cy+2,w=3)
    if front:
        if predator:
            sculpt(x,cy+1,rx-2,6+lift//2,bib,hi=GLINT if not bear else hi,sh=c)
        if kind=="dog":
            stroke("bb2736",x-6,cy+3,x+6,cy+3,w=2)
            rect(x-1,cy+4,3,2,"ffd449")
        for side in (-1,1):
            if bear and side==1:
                continue
            fx = x + side*(rx+round(reach*4))
            fy = Y - (2 if stride*side>0 else 0) + round(reach*5) - lift
            limb(x+side*5,cy+2,fx,cy+6,fx,fy,c,4 if rx>8 else 3,bib if predator else INK)
            if kind=="lynx" and reach>.4:
                for j in (-2,0,2):
                    stroke(GLINT,fx+j,fy,fx+j,fy+3)
        face(kind,f,x,hy,True)
    else:
        tail = 8 if kind in ("wolf","dog") else 3
        tx = x+round(stride*1.6)
        stroke(sh,x,cy+2,tx,cy+tail,w=4)
        stroke(bib if tail>5 else c,tx,cy+tail,tx,cy+tail+3,w=3)
    if bear:
        ax = x + sign*(7,11,13,16,11,-4,-13,3,7)[f]
        ay = cy + (8,-3,-16,-10,3,11,9,10,9)[f]
        limb(x+sign*6,cy-1,x+sign*11,cy,ax,ay,c,6,sh)
        sculpt(ax,ay,5,4,c,hi=hi,sh=sh)
        for j in (-2,0,2):
            stroke(BONE,ax+j,ay+1,ax+j-sign,ay+4)


def turtle(kind,f,front):
    x, y = X,Y-10
    sign = 1 if front else -1
    reach = (6,4,1,9,17,19,13,8,6)[f]
    ny = y+sign*reach
    def head():
        stroke("344c42",x,y,x,ny,w=9)
        stroke("81a263",x,y,x,ny,w=6)
        sculpt(x,ny,6,5,"8caa63",hi="b2cf7c",sh="335a51")
        for side in (-1,1):
            rich_eye(x+side*4-(side>0),ny+sign,"ff7b44")
        gap = (0,0,0,4,7,4,1,0,0)[f]
        if front and gap:
            rect(x-3,ny+2,7,gap,"752438")
            stroke("f9946b",x-3,ny+2+gap,x+3,ny+2+gap)
            for side in (-1,1):
                stroke(GLINT,x+side*2,ny+2,x+side*2,ny+4)
        stroke(BONE,x-3,ny+sign*3,x+3,ny+sign*3,w=2)
    for side in (-1,1):
        for i in (-1,1):
            sculpt(x+10*side,y+7*i,4,3,"72985c",hi="a5c574")
    if not front:
        head()
    sculpt(x,y,12,10,"4c9175",hi="a3c479",sh="244355")
    for i,j in ((0,0),(-1,-1),(1,-1),(-1,1),(1,1)):
        sx,sy = x+6*i,y+4*j
        pgon([(sx-4,sy),(sx-1,sy-4),(sx+3,sy-3),(sx+4,sy+1),(sx-1,sy+3)],"529173","326462")
        stroke("afcc77",sx-2,sy-1,sx,sy-3,sx+2,sy-2)
    if front:
        head()


def legs(kind,f,front):
    x, y = X, Y-9
    sign = 1 if front else -1
    scorp = kind=="scorpion"
    crab = kind=="crab"
    hi, col, sh = ("ffa449","b13f36","40223c") if scorp else (("a9afc1","58647a","34344f") if crab else ("b3579e","733e75","321e40"))
    reach, load = THRUST[f],LOAD[f]
    for side in (-1,1):
        for i in range(4):
            ox = x + side*6
            by = y-6+i*4
            elbow = x + side*(11+abs(2-i))
            toe = x+side*(18-abs(2-i))
            limb(ox,by,elbow,by-4,toe,by+2,sh,2,col)
            px(elbow,by-5,hi)
    sculpt(x,y-3*sign,10,8,col,hi=hi,sh=sh)
    if not crab:
        for side in (-1,1):
            stroke("f8478a",x,y-3*sign,x+side*4,y-7*sign,w=2)
    ny = y+sign*round(5+reach*4)
    sculpt(x,ny,7,5,sh,hi=col)
    for side in (-1,1):
        if front:
            rect(x+side*3-1,ny-1,3,2,"ffbd71" if crab else "fe538f")
            px(x+side*3,ny-1,GLINT)
        if scorp or crab:
            lift = round(load*9) if crab else 3
            dx = x+side*round(15-8*reach)
            dy = ny+sign*round(2+reach*4)-lift
            stroke(sh,x+side*8,y,dx,dy,w=5)
            sculpt(dx,dy,5 if crab else 4,4,"cb483c",hi="fc8640",sh="822739")
            gap = (2,4,6,7,4,1,0,1,2)[f]
            for j in (-1,1):
                stroke("ec6641",dx+j*2,dy,dx+j*gap,dy+sign*6,w=3)
                stroke("ffe795",dx+j*2,dy+sign*4,dx+j*gap,dy+sign*7)
        elif kind=="web":
            sculpt(x,ny+sign*4,4+round(load*3),4+round(load*3),"cae9fd",hi=GLINT,sh="76bcd9")
        else:
            gap = (2,4,6,7,5,2,1,2,3)[f]
            stroke("b36394",x+side*3,ny+sign*2,x+side*gap,ny+sign*7,w=3)
            stroke("beec66",x+side*gap,ny+sign*6,x+side*gap//2,ny+sign*9,w=2)
    if scorp:
        height = (15,22,28,23,12,8,13,16,15)[f]
        end = y+sign*(1,4,7,14,24,27,16,4,1)[f]
        start_y = y-sign*6
        last = (x,start_y)
        for i in range(1,8):
            u = i/7
            dx = x - round((8 if front else 11)*(1-reach*.5)*sin(pi*u))
            dy = round(start_y*(1-u) + end*u - sin(pi*u)*height)
            stroke(sh,*last,dx,dy,w=4)
            sculpt(dx,dy,3,3,col,hi=hi,sh=sh)
            last = (dx,dy)
        pgon([(dx-3,dy),(dx+2,dy-sign*2),(dx+4,dy+sign*6)],"e84d87",None)
        stroke(BONE,dx,dy,dx+4,dy+sign*6)


def airborne(kind,f,front):
    x, y = X,Y-11
    sign = 1 if front else -1
    if kind=="bat":
        span = (16,20,24,18,11,9,15,20,17)[f]
        lift = (8,14,19,6,-1,-4,3,13,7)[f]
        for k in (-1,1):
            wing = [(x+k*3,y),(x+k*(span-5),y-lift-3),(x+k*span,y-lift),
                    (x+k*(span+2),y-lift+6),(x+k*(span-3),y-lift+4),
                    (x+k*(span-6),y-lift+9),(x+k*(span-8),y+3),(x+k*4,y+6)]
            pgon(wing,"542f6b",None)
            stroke("a15d9d",*wing[0],*wing[1],*wing[2],w=2)
            stroke("784882",*wing[1],*wing[5])
            px(*wing[1],BONE)
        sculpt(x,y,6,8,"402346",hi="763c86")
        for side in (-1,1):
            pgon([(x+side*2,y-4),(x+side*7,y-13),(x+side*6,y-1)],"794785",None)
        return
    for side in (-1,1):
        h = (8,11,3,7,1,6,2,8,10)[f]
        sculpt(x+side*7,y-h,5,3,"bbe3ed",hi="f2ffff",sh="73b2db")
    sculpt(x,y-sign*3,6,6,"30283f",hi="715473")
    sculpt(x,y,6,7,"fab32a",hi="ffdf61",sh="be5624")
    for i in (-3,1):
        stroke("39203c",x-5,y+i,x+5,y+i,w=2)
    tip = y+sign*(10+round(THRUST[f]*7))
    pgon([(x-2,y+sign*5),(x+2,y+sign*5),(x,tip)],"ffc73d",None)
    stroke(GLINT,x,y+sign*5,x,tip)


def main():
    renderers = {k:mammal for k in FUR}
    renderers.update({"snapper":turtle,"bee":airborne,"bat":airborne,
                      "scorpion":legs,"spider":legs,"web":legs,"crab":legs})
    for kind,render in renderers.items():
        for facing in ("down","up"):
            if kind=="bat" and facing=="down":
                continue  # base bat already faces the viewer
            for frame in range(9):
                img = P.new(f"strike/{kind}/{facing}/{frame}",72,82)
                render(kind,frame,facing=="down")
                auto_outline(img)
    P.write_atlas("wildlife_turns",width=658)


if __name__ == "__main__":
    main()
