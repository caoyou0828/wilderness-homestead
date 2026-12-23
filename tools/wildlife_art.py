"""原生像素动物。共享 48×40 日常动作和 84×60 战斗关键帧，坐标原点为两足间地面。"""
from math import sin, cos, pi
import pixel_art as P
from animal_sprites import (OUT, INK, auto_outline, crease, grass_tuft, mix,
                            pgon, px, rect, rich_eye, sculpt, shade)

BONE, GLINT = "ffe9bf", "fffdeb"
# 负数依次为站立、行走、觅食、睡眠、交叉步、收脚；0..8 为蓄力三帧、攻击四帧、收势两帧。
LOAD = (.22, .62, 1, .24, 0, 0, .15, .49, .18)
THRUST = (0, 0, 0, .62, 1, .94, .55, .17, 0)


def val(f, seq, other=0):
    return seq[f] if f >= 0 else other


def gait(f):
    return {-2: 4, -5: -4, -6: 1}.get(f, 0)


def stroke(col, *pts, w=1):
    crease(pts, col, w)


def limb(ax, ay, bx, by, x, y, col, thick=3, paw=None):
    stroke(shade(col, .63), ax, ay, bx, by, x, y, w=thick+1)
    stroke(col, ax, ay-1, bx, by-1, x, y-1, w=thick)
    rect(x-1, y-1, thick+1, 2, paw or shade(col, .72))
    px(x+thick-1, y-1, mix(col, BONE, .36))


def muzzle(x, y, reach, opened, upper, chin, fang=True):
    """The lower jaw rotates open; upper teeth stay on the skull."""
    top = y - opened//3
    end = x + reach
    if opened:
        pgon([(x-2, y-1), (end-1, top), (end-2, top+opened), (x, y+3)], "602638", None)
        stroke("ec7266", x, y+2, end-2, top+opened-1, w=2)
        stroke(chin, x-1, y+2, end-2, top+opened, w=2)
        if fang:
            pgon([(end-4, top), (end-2, top), (end-3, top+min(4,opened))], GLINT, None)
            px(x+1, y+1, GLINT)
    sculpt(x+reach//2, top, reach//2+1, 2.3, upper, hi=GLINT, sh=chin)
    rect(end-1, top-1, 2, 2, INK)


def canine(kind, f, x, y):
    cat = kind == "lynx"
    c, hi, sh, bib = {
        "wolf": ("79849e","bfccdf","41465c","dde6ef"),
        "dog": ("b96033","ffa653","703c30","ffe3b4"),
        "lynx": ("c47d44","f7bb61","784238","ffdfac"),
    }[kind]
    load, reach, step = val(f, LOAD), val(f, THRUST), gait(f)
    sleep, fed = f == -4, f == -3
    base = y-14 + round(5*load) + (8 if sleep else (1 if step else 0))
    hx, sx = x-9-round(3*reach), x+4+round(4*reach)
    tx = hx - (6 if cat else 12)
    ty = base - round(6*load + 4*reach) - (4 if cat else 0)
    if not sleep:
        stroke(sh, hx, base-1, tx+2, ty, tx, ty+3, w=5)
        stroke(c, hx, base-2, tx+3, ty-1, w=3)
        stroke(INK if cat else bib, tx+1, ty, tx, ty+3, w=2)
        for ax, side in ((hx,-1), (sx,1)):
            limb(ax, base+1, ax+side*2, base+4, ax+round(8*reach*side)-step*side, y-2-round(5*reach), sh)
    sculpt(x-2, base, 11+round(4*reach), 6, c, hi=hi, sh=sh)
    sculpt(x-1, base-3, 8, 3, sh, hi=c)
    stroke(bib, hx+2, base+3, sx, base+4, w=2)
    sculpt(sx, base, 5, 6, bib, hi=GLINT, sh=c)
    if cat:
        for dx, dy in ((-7,0), (-2,-4), (1,-2), (4,1), (-3,2), (-9,-3)):
            rect(x+dx, base+dy, 2, 1, sh)
    elif kind == "dog":
        stroke("e52d30", sx-1, base-5, sx+3, base+3, w=2)
        rect(sx+3,base+3,2,2,"ffd251")
    if not sleep:
        limb(hx, base, hx+3, base+5, hx-round(8*reach)+step, y-round(4*reach), c, 3, sh)
        paw_x = sx+round(11*reach)-step
        paw_y = y-round(reach * (12 if cat else 8))
        limb(sx, base, sx+round(5*reach), base+5, paw_x, paw_y, c, 3, bib)
        if cat and reach > .4:
            for i in range(3):
                stroke(GLINT, paw_x+2, paw_y-2+i, paw_x+5, paw_y-1+i)
    else:
        sculpt(x-3, y-3, 10, 3, sh, hi=c)
    nx = sx+5 + round(2*reach)
    ny = base - 6 + round(4*load+4*reach) + (10 if fed else (6 if sleep else 0))
    sculpt(nx, ny, 6, 5, c, hi=hi, sh=sh)
    for dx in (-4, 2):
        ex = nx+dx
        ear = ny-9+round(4*load)
        if kind == "dog":
            sculpt(ex-1, ny-3, 3, 4, sh, hi=c)
        else:
            pgon([(ex-2,ny-2),(ex-2-round(3*load),ear),(ex+3,ny-4)], sh, None)
            px(ex-1,ear+3, "eea28c")
            if cat:
                stroke(INK,ex-2,ear+1,ex-3,ear-3)
    pgon([(nx-6,ny-1),(nx-9,ny+2),(nx-6,ny+2),(nx-6,ny+5),(nx+1,ny+3)], bib, None)
    muzzle(nx+2, ny+2, 5 if cat else 7, val(f,(1,2,4,7,8,5,1,1,0)), bib, "bcac9d")
    rich_eye(nx+1, ny-1, "ffc646", closed=sleep)
    if f >= 0:
        stroke(sh, nx-1,ny-3,nx+3,ny-2)
    if fed:
        grass_tuft(nx+3, y-3)


def horned(kind, f, x, y):
    colors = {
        "wild_goat": ("94735c","c6a986","503937","e9d2a6"),
        "bison": ("633b37","9b5d40","392531","c28255"),
        "oak_boar": ("874b39","b97650","4d2c2b","b06643"),
        "rock_boar": ("605572","a9a6be","37304a","d39372"),
        "yak": ("51403e","857066","332536","ede3cd"),
        "ox": ("96502f","e29b58","603129","f0c493"),
    }
    c, hi, sh, bib = colors[kind]
    boar = kind.endswith("boar")
    goat = kind == "wild_goat"
    heavy = not (goat or boar)
    reach, load = val(f,THRUST), val(f,LOAD)
    stride = val(f, (0,3,-3,7,-6,6,-4,2,0), gait(f))
    rest, fed = f == -4, f == -3
    x -= 3 if f < 0 else 1
    cy = y - (15 if heavy else 13) + round(2*load) + (7 if rest else (f in (3,5,-2)))
    rx, ry = (13, 9) if heavy else ((11,7) if boar else (10,6))
    if not rest:
        stroke(sh,x-rx+2,cy-2,x-rx-3,cy-5,x-rx-4,cy+2, w=2)
        for k in (-1,1):
            ax = x+k*7-2
            limb(ax,cy+2,ax+k*2,cy+6,ax-k*stride,y-2-(3 if k*stride>0 else 0),sh,3,INK)
    sculpt(x,cy,rx,ry,c,hi=hi,sh=sh)
    if boar:
        for i in range(7):
            dx = x-8+i*3
            h = (4+i%3) if kind=="rock_boar" else 3
            pgon([(dx-1,cy-5),(dx-2,cy-7-h),(dx+4,cy-5)], sh,None)
            stroke(hi,dx,cy-6,dx-1,cy-6-h)
        if kind=="rock_boar":
            for i in range(4):
                sculpt(x-8+4*i, cy-4+i%2, 3, 3, c, hi=hi, sh=sh)
    elif heavy:
        sculpt(x+5,cy-3,9,9,sh,hi=c)
        for i in range(7):
            xx = x-10+i*3
            yy = cy-6+abs(4-i)//2
            if kind == "yak":
                sculpt(xx, yy, 3,4, bib,hi=GLINT,sh="bc967d")
            pgon([(xx-2,cy+3),(xx+1,cy+10+i%3),(xx+3,cy+3)],sh,None)
    else:
        stroke(bib,x-5,cy+4,x+5,cy+4,w=2)
    if not rest:
        for k in (-1,1):
            ax = x+k*7
            lift = 3 if k*stride<0 else 0
            if goat and k>0:
                lift += round(5*(load+reach))
            limb(ax,cy+2,ax+k*2,cy+6,ax+k*stride,y-lift,c,4 if heavy else 3,INK)
    nx = x+11+round(4*reach)
    lower = val(f,(1,4,7,6,5,3,-1,3,1), (7 if fed else (3 if rest else 0)))
    ny = cy-(6 if not boar else 2)+lower
    if goat:
        stroke(bib, x+7,cy-2,nx,ny,w=7)
    nr = 7 if heavy else 6
    sculpt(nx, ny, nr, nr, c if not heavy else sh, hi=hi if boar else c, sh=sh)
    if heavy:
        for i in (-4,0,4):
            sculpt(nx+i,ny-5,3,3,bib if kind=="yak" else c,hi=GLINT if kind=="yak" else hi)
    pgon([(nx-5,ny-2),(nx-8,ny-7),(nx-1,ny-4)],sh,None)
    px(nx-5,ny-4,"d77c77")
    sculpt(nx+5,ny+2,4,3,"bc6c63" if boar else bib,hi="fac39b" if boar else BONE,sh=sh)
    rect(nx+7,ny+1,1,2,INK)
    if boar:
        end = nx+9+round(3*reach)
        pgon([(nx+1,ny+4),(end-1,ny+2),(end,ny-3),(end-3,ny),(nx+1,ny+1)],BONE,None)
        stroke(GLINT,nx+2,ny+1,end-2,ny)
    else:
        for dx in (-4,2):
            bx = nx+dx
            forward = lower >= 4
            tip = bx + ((10 if f>=0 else 7) if forward else (-6 if goat else dx*2))
            top = ny-(4 if forward else (13 if goat else 10))
            stroke("bd8d60",bx,ny-4,bx+dx,ny-7,tip,top,w=3)
            stroke(BONE,bx,ny-5,bx+dx,ny-8,tip,top,w=2)
            px(tip,top,GLINT)
    rich_eye(nx+1,ny-2,"ffb038",closed=rest)
    if fed:
        grass_tuft(nx+6,y-3)


def bear(kind, f, x, y):
    c, hi, sh, bib = "985431","cd8045","573032","f7c982"
    sleep, fed = f == -4, f == -3
    step = gait(f)
    rise = val(f, (.18,.64,1,.94,.71,.34,.12,.03,0))
    # Stand on hind paws, roll the shoulder forward, bring the wrist down ahead of the chest.
    x -= 3
    by = y-14+(7 if sleep else 0)
    sx, sy = x+5-round(rise*8), by-3-round(rise*14)+(4 if fed else 0)
    if not sleep:
        for k in (-1,1):
            ax = x-7 if k<0 else sx
            limb(ax-3,by,ax-5,by+7,ax-k*step,y-3,sh,5)
    sculpt(x-7,by-1,5,6,sh,hi=c)
    sculpt(x-1,by,13,9,c,hi=hi,sh=sh)
    stroke(c,x,by-1,sx,sy,w=15)
    sculpt(sx,sy,10,10,c,hi=hi,sh=sh)
    pgon([(sx-5,sy-2),(sx+1,sy+6),(sx+9,sy-3),(sx+1,sy)],bib,None)
    if not sleep:
        limb(x-6,by,x-3,by+7,x-7+step,y,c,5,sh)
        if rise:
            limb(sx+4,sy,sx+11,sy+3,sx+12,sy-4,sh,4)
    nx = sx+(6 if not sleep else 3)+round(4*val(f,THRUST))
    ny = sy-7+(12 if fed else (10 if sleep else 0))
    for dx in (-5,4):
        sculpt(nx+dx,ny-5,3,3,sh,hi=c)
        px(nx+dx,ny-5,"d38363")
    sculpt(nx,ny,7,6,c,hi=hi,sh=sh)
    muzzle(nx+2,ny+3,6,val(f,(0,2,5,5,4,3,2,0,0)),bib,"b87249")
    rich_eye(nx+2,ny-1,closed=sleep)
    stroke(sh,nx-1,ny-3,nx+3,ny-2)
    if not sleep:
        ax = val(f,(5,3,-3,5,21,31,24,12,6),5-step)
        ay = val(f,(14,2,-11,-15,-7,3,9,13,14),y-sy)
        wx, wy = sx+ax, sy+ay
        limb(sx-3,sy,sx+ax//2-2,sy+ay//2+3,wx,wy,c,6,sh)
        sculpt(wx,wy-2,5,4,c,hi=hi,sh=sh)
        for i in (-2,0,2):
            stroke(BONE,wx+2,wy+i-2,wx+5,wy+i-(4 if f in (2,3) else 1))
    else:
        sculpt(x+4,y-3,6,3,sh,hi=c)
    if fed:
        sculpt(nx+3,y-3,3,2,"f7a439",hi="ffe669")


def shell(kind, f, x, y):
    turtle = kind == "snapper"
    c, hi, sh = ("4c9175","9ccc87","244355") if turtle else ("58647a","ac9db7","34344f")
    load, reach = val(f,LOAD), val(f,THRUST)
    sleep, fed = f == -4, f == -3
    cy = y-9+round(load*2)+(3 if sleep else 0)
    x -= 3 if turtle else 0
    for side in (-1,1):
        for i in range(2 if turtle else 4):
            dx = x+side*(5+i)
            toe = x+side*(13+i*2)+gait(f)//2
            limb(dx,cy,dx+side*4,cy+3-i*2,toe,y-1-i,sh,3 if turtle else 2)
    sculpt(x,cy-2,13,8,c,hi=hi,sh=sh)
    stroke("edb664" if turtle else "c48458",x-12,cy,x-7,cy+3,x+9,cy+3,x+12,cy,w=2)
    for i in range(4):
        xx, yy = x-8+i*5, cy-5+abs(i-1)
        pgon([(xx-3,yy),(xx-1,yy-4),(xx+2,yy-3),(xx+3,yy+1),(xx-1,yy+2)], c,sh)
        stroke(hi,xx-1,yy-3,xx+1,yy-2)
    if turtle:
        neck = val(f,(9,6,4,14,27,29,21,14,11), 5 if sleep else 12)
        nx = x+neck
        ny = cy+(4 if fed else (2 if sleep else 0))-round(2*reach)
        stroke(sh,x+4,cy+1,nx,ny,w=8)
        stroke("88ab68",x+5,cy,nx,ny-1,w=5)
        stroke(BONE,x+5,cy+3,nx,ny+3)
        sculpt(nx,ny,6,5,"78a766",hi="accf73",sh=sh)
        muzzle(nx+1,ny+2,6,val(f,(0,0,0,5,8,3,0,0,0)),BONE,"aaba6a")
        rich_eye(nx+2,ny-2,"f79353",closed=sleep)
        return
    for side in (-1,1):
        dx = x+4*side
        sculpt(dx,cy-4,3,3,sh,hi=c)
        rect(dx-1,cy-5,2,2,"ffba54")
        px(dx-1,cy-5,GLINT)
        # Lift both pincers, swing in, and shut the two opposing fingers.
        arm = val(f,(16,19,21,18,13,7,5,11,15))
        lift = val(f,(1,7,12,8,3,-1,0,2,2))
        gap = val(f,(2,4,6,7,4,1,0,1,2))
        hx = x+side*arm + round(12*reach)
        hy = cy-3-lift
        stroke(sh,x+side*8,cy,hx,hy,w=5)
        sculpt(hx,hy,5,5,"c14135",hi="f67843",sh="842739")
        for sign in (-1,1):
            tx = hx+7+round(reach*3)
            ty = hy+sign*gap-2
            pgon([(hx,hy+sign*4),(hx+5,hy+sign*(gap+1)),(tx,ty),(hx+4,hy)],"f58449",None)
            stroke("ffd782",hx+3,hy+sign*(gap+1),tx,ty)
    stroke("f6d379",x-1,cy-1,x+1,cy-1)


def crawler(kind,f,x,y):
    sting = kind == "scorpion"
    silk = kind == "web"
    c, hi, sh = ("a13d45","f06d46","472039") if sting else ("623763","a45189","291d38")
    gem, shine = ("ffc162","fff2a9") if sting else ("f7539e","ffccfa")
    load, reach = val(f,LOAD), val(f,THRUST)
    sleep, fed = f == -4, f == -3
    by = y-9+round(2*load)+(3 if sleep else 0)
    if sting:
        # Four jointed plates uncoil in succession, followed by a separate crystal tip.
        tx = val(f,(-10,0,8,17,31,33,18,5,-7),-10+gait(f)//2)
        ty = val(f,(-18,-25,-30,-21,-7,-3,-9,-17,-17),-15 if not sleep else -8)
        px0, py0 = x-7,by
        for i in range(1,7):
            u = i/6
            dx = x+round(-7+(tx+7)*u - (7+4*load)*sin(u*pi))
            dy = by+round(ty*u-(8+reach*11)*sin(u*pi))
            stroke(sh,px0,py0,dx,dy,w=4)
            sculpt(dx,dy,3,3,c,hi=hi,sh=sh)
            px0,py0 = dx,dy
        pgon([(dx,dy-2),(dx+6,dy-1),(dx+8,dy+5),(dx+3,dy+2),(dx,dy+2)],"d24c78",None)
        stroke(gem,dx+1,dy-2,dx+5,dy,dx+7,dy+3)
        px(dx+3,dy-1,GLINT)
    for side in (-1,1):
        for i in range(4):
            ox = x+side*5
            elbow = x+side*(8+3*i)
            lift = round(8*load) if i == 3 else 0
            toe = elbow+side*3+gait(f)//2
            limb(ox,by,elbow,by-i-1-lift,toe,y-1-i-lift,sh,2,c)
            stroke(c,ox,by-1,elbow,by-i-2-lift)
            rect(elbow-1,by-i-2-lift,2,1,hi)
    sculpt(x-5,by-2,8,7,c,hi=hi,sh=sh)
    for i in (-1,1):
        stroke(gem,x-5,by-2,x-5+3*i,by-6,w=2)
    px(x-5,by-3,shine)
    nx = x+5+round(reach*(3 if sting else 7))
    ny = by+(2 if fed else 0)-round(5*load)
    sculpt(nx,ny,7,6,sh,hi=c)
    for dx in (-3,2):
        rect(nx+dx,ny-2,3,2,gem)
        px(nx+dx,ny-2,shine)
        px(nx+dx,ny-4,gem)
    for side in (-1,1):
        if sting:
            sculpt(nx+5,ny+side*4,4,3,c,hi=hi,sh=sh)
            stroke(hi,nx+6,ny+side*4,nx+10,ny+side*2)
        elif silk:
            sculpt(nx+5,ny+2,3+round(load*2),3+round(load*2),"bfdcec",hi="ffffff",sh="809dcd")
        else:
            gap = val(f,(3,5,7,8,5,3,1,2,3))
            bx = nx+side*gap
            stroke(hi,bx,ny+2,bx+3,ny+5,w=3)
            stroke("c8f073",bx+3,ny+5,bx+5,ny+7)
            px(bx+4,ny+6,GLINT)


def slime(kind,f,x,y):
    step, sleep = gait(f), f == -4
    h = val(f,(16,12,9,23,27,23,17,9,14), 10 if sleep else (14 if f==-3 else 18+step))
    w = val(f,(13,16,18,10,9,11,14,20,15), 16 if sleep else 13-step//2)
    cy = y-h//2-1
    sculpt(x,cy,w,h//2,"52c690",hi="b1f7af",sh="299c76",deep="225464")
    stroke("c5ffb0",x-w//2,y-3,x+w//2,y-3)
    sculpt(x-w//2,cy-h//4,3,2,"edffce",hi="ffffff",sh="a4f7ad")
    for i in (-1,1):
        dx = x+2+i*4
        if sleep or f in (2,7):
            stroke("24545a",dx-1,cy,dx+1,cy)
        else:
            rect(dx,cy-1,2,4,"243757")
            px(dx,cy-1,GLINT)
        rect(dx+i*2,cy+2,2,1,"ffac7e")
    stroke("28565a",x+1,cy+2,x+3,cy+2)
    if f in (3,4,5,6,7):
        for i in (-1,1):
            sculpt(x+i*(w+5),cy+f-5,2,2,"6cdc92",hi="d2ffb0")


def flier(kind,f,x,y):
    load, reach = val(f,LOAD),val(f,THRUST)
    cy = y-11
    if kind == "bee":
        for k in (-1,1):
            wing = val(f,(8,13,5,9,3,7,2,12,7))
            tx,ty = x-4+k*6,cy-wing
            pgon([(x,cy),(tx-6,ty-3),(tx-1,ty-5),(tx+3,ty-2),(x+2,cy)],"bfe5ec","6698b3")
            stroke(GLINT, tx-4,ty-3,tx,ty-3)
        # Curl under and pivot to present the stinger.
        flip = 1 if f in (0,8) else -1
        dx = x-3*flip
        dy = cy+round(4*load)
        sculpt(dx,dy,7,5,"f89c27",hi="ffdf44",sh="af5529")
        for i in (-2,2):
            stroke("39253e",dx+i,dy-4,dx+i+1,dy+3,w=2)
        tip = dx-flip*(9+round(reach*6))
        pgon([(dx-flip*5,dy-2),(tip,dy+1),(dx-flip*5,dy+2)],"ffdd5b",None)
        stroke(GLINT,dx-flip*6,dy,tip,dy+1)
        bx = x+5*flip
        sculpt(bx,cy-1,4,4,"443042",hi="80515d")
        rect(bx+flip,cy-2,2,2,"fffac9")
        stroke(INK,bx,cy-4,bx+flip*3,cy-7)
        px(bx+flip*3,cy-7,"ffd756")
        return
    span = val(f,(16,20,24,18,11,9,15,20,17))
    lift = val(f,(8,14,19,6,-1,-4,3,13,7))
    for k in (-1,1):
        wing = [(x+k*3,cy),(x+k*(span-5),cy-lift-3),(x+k*span,cy-lift),
                (x+k*(span+2),cy-lift+6),(x+k*(span-3),cy-lift+4),
                (x+k*(span-6),cy-lift+9),(x+k*(span-8),cy+3),(x+k*4,cy+6)]
        pgon(wing,"582e74",None)
        crease(wing[:3],"a462ac",2)
        crease([wing[1],wing[5]],"86549f")
        crease([wing[1],wing[6]],"86549f")
        px(*wing[1],BONE)
    sculpt(x,cy+1,6,8,"402346",hi="753f8a")
    for k in (-1,1):
        pgon([(x+k*2,cy-4),(x+k*7,cy-12),(x+k*6,cy-1)],"a4619e",None)
        rect(x+k*3-1,cy-3,3,2,"ff527e")
        px(x+k*3,cy-3,"ffda99")
    gap = val(f,(1,2,4,5,7,6,1,1,0))
    rect(x-3,cy,7,gap,"281638")
    rect(x-2,cy+gap-1,5,1,"ff6982")
    for k in (-1,1):
        pgon([(x+k,cy),(x+k*3,cy),(x+k*2,cy+min(4,gap))],GLINT,None)


def wader(kind,f,x,y):
    egret = kind == "egret"
    sleep,fed = f == -4,f == -3
    step = gait(f)
    flying = f in (-7,-8,-9,-10)
    c, hi, sh = ("d8e9ee","fffef8","789abc") if egret else ("ac7243","f5cc84","623934")
    cy = y-(16 if egret else 10)+(6 if sleep else 0)+(step!=0)
    x -= 3
    if not sleep:
        for k in (-1,1):
            ax = x+k*3
            if flying:
                stroke("343753",ax,cy,ax-11,y-9+k*2,ax-14,y-9+k*2)
            else:
                fx = ax+k*step
                fy = y-1-(3 if step*k>0 else 0)
                stroke("394054" if egret else "e48f42",ax,cy,ax-2,cy+8,fx,fy,fx+3,fy,w=1)
                px(fx-1,fy,"e8b147")
    pgon([(x-5,cy-3),(x-14,cy-3),(x-6,cy+3)],sh,None)
    sculpt(x,cy,10 if egret else 9,6 if egret else 7,c,hi=hi,sh=sh)
    sculpt(x-2,cy+2,6,3,"f7ebcf" if not egret else c,hi=hi,sh=sh)
    if egret:
        if flying:
            nx,ny = x+14,cy-3
        else:
            nx = x+(13 if fed else (3 if sleep else 9))
            ny = cy+(9 if fed else (-2 if sleep else -12+(step!=0)))
        stroke(sh,x+6,cy,x+6,ny+4,nx,ny,w=5)
        stroke(c,x+7,cy,x+7,ny+4,nx,ny,w=4)
        stroke(hi,x+8,cy,x+8,ny+4,nx,ny,w=1)
        sculpt(nx,ny,5,4,c,hi=hi,sh=sh)
        stroke(hi,nx,ny-2,nx-9,ny-2)
        end_y = ny+(5 if fed else 1)
        pgon([(nx+3,ny),(nx+11,end_y),(nx+3,ny+2)],"ffaf33",None)
        px(nx+10,end_y,"ae621f")
        rich_eye(nx+1,ny-1,"ffaf29",closed=sleep)
        if flying:
            lift = {-7:15,-8:5,-9:-9,-10:2}[f]
            wx,wy = x-12,cy-lift
            pgon([(x+4,cy-2),(wx+6,wy-1),(wx-4,wy),(wx-3,wy+6),(x-6,cy+2)],hi,None)
            for i in range(4):
                stroke(sh,wx+1+i*2,wy+3,wx-5+i*2,wy+3+i)
                stroke(c,wx+2+i*2,wy+2,wx-4+i*2,wy+2+i,w=2)
        else:
            sculpt(x-2,cy-2,8,4,c,hi=hi,sh=sh)
            for i in range(3):
                stroke(hi,x-1+i*3,cy-3,x-6+i*3,cy+1)
    else:
        sculpt(x-3,cy-1,6,5,sh,hi=c)
        for dx in (-7,-3,1):
            stroke(hi,x+dx,cy-3,x+dx-2,cy+1)
            px(x+dx,cy+2,"fff2b8")
        nx,ny = x+7,cy+(4 if fed else (0 if sleep else -6))
        sculpt(nx,ny,6,5,c,hi=hi,sh=sh)
        stroke(sh,nx-4,ny-4,nx+2,ny-2,w=2)
        stroke(BONE,nx-4,ny-2,nx+3,ny-1)
        stroke("f8a542",nx+5,ny+1,nx+8,ny+2,w=2)
        rich_eye(nx+2,ny,closed=sleep)
        if fed:
            rect(nx+8,y-2,2,2,"f3d365")


def small_mammal(kind,f,x,y):
    step = gait(f)
    sleep, fed = f == -4,f == -3
    otter = kind == "otter"
    spiny = kind == "hedgehog"
    if otter and f <= -7:
        swing = 1 if f == -7 else -1
        stroke("563037",x-7,y-2,x-16,y-2,x-21,y-3+swing*2,w=3)
        sculpt(x-1,y-4,12,4,"7b4936",hi="b57847",sh="462738")
        sculpt(x+8,y-8,3,3,"482635",hi="bb784e")
        sculpt(x+11,y-6,6,5,"845137",hi="be8550",sh="492838")
        sculpt(x+15,y-4,4,3,"eed29b",hi="fff2cb")
        rich_eye(x+12,y-7)
        rect(x+17,y-6,2,2,INK)
        for side in (-1,1):
            stroke(GLINT,x+14,y-4,x+21,y-4+side*2)
        stroke("b9e6db",x-13,y-1,x+15,y-1)
        return
    c, hi, sh, bib = {
        "squirrel": ("c75c2d","fead55","793238","ffe0a0"),
        "otter": ("845137","be8550","492838","eed29b"),
        "hedgehog": ("8a4e3b","dc9450","462638","ffcf96"),
    }[kind]
    by = y-(9 if otter else 11)+(5 if sleep else (1 if step else 0))
    if spiny and f == -7:
        sculpt(x,y-10,10,10,sh,hi=c)
        for i in range(24):
            a = i*pi/12
            dx,dy = round(cos(a)*10),round(sin(a)*10)
            stroke(hi if i%2 else c,x+dx,y-10+dy,x+dx*.6,y-10+dy*.6,w=2)
        sculpt(x+3,y-9,5,4,bib,hi=GLINT,sh=c)
        rich_eye(x+4,y-10,closed=True)
        return
    if otter:
        stroke(sh,x-6,by,x-16,by+2,x-21,by-step,w=4)
        stroke(c,x-5,by-2,x-14,by+1,x-21,by-step,w=2)
    elif not spiny:
        sculpt(x-9,by-3,6,9,c,hi=hi,sh=sh)
        sculpt(x-11,by-11,7,7,c,hi=hi,sh=sh)
        sculpt(x-7,by-10,4,5,bib,hi=GLINT,sh=sh)
        stroke(hi,x-15,by-15,x-19,by-10,x-16,by-4,w=2)
    if not sleep:
        for side in (-1,1):
            limb(x+side*4,by,x+side*4,by+3,x+side*(4-step//2),y-1,sh,2)
    sculpt(x,by,11 if otter else 9,6 if otter else 7,c,hi=hi,sh=sh)
    sculpt(x+3,by+1,6,5,bib,hi="f9dca5",sh=c)
    if spiny:
        for i in range(4):
            for j in range(5):
                dx = x-9+j*3+i%2
                dy = by-5+i*2+abs(2-j)
                stroke(sh,dx-2,dy-4,dx+1,dy+1,w=3)
                stroke(hi if i%2 else c,dx-2,dy-4,dx,dy)
                px(dx-2,dy-4,BONE)
    if not sleep:
        limb(x-5,by,x-3,by+3,x-5+step//2,y,c,2)
    nx = x+(9 if otter else 7)
    ny = by + (4 if fed and not otter else (0 if sleep or fed else (-2 if otter or spiny else -7)))
    sculpt(nx-3,ny-4,3,3,sh,hi=c)
    px(nx-3,ny-4,"ed8b65")
    sculpt(nx,ny,6,5,bib if spiny else c,hi=hi,sh=sh)
    sculpt(nx+4,ny+2,4,3,bib,hi="fff0cb",sh=c)
    rich_eye(nx+1,ny-1,closed=sleep)
    rect(nx+6,ny,2,2,INK)
    if otter:
        for dy in (-1,1):
            stroke(GLINT,nx+3,ny+2,nx+9,ny+2+dy*2)
    if fed:
        if otter:
            sculpt(nx+1,y-4,5,2,"5ebac2",hi="b5edda")
            px(nx+4,y-4,INK)
        elif spiny:
            stroke("ea7870",nx+5,y-1,nx+8,y-2,nx+11,y-1)
        else:
            sculpt(nx+5,y-4,3,3,"ac6035",hi="efb55b")
            stroke("744438",nx+2,y-6,nx+8,y-6,w=2)
    if not sleep:
        limb(nx-5,by+1,nx-4,by+5,nx+1-(step//2),y-(3 if fed else 0),c,2,sh)


ROUTINES = {
    "squirrel":small_mammal, "hedgehog":small_mammal, "otter":small_mammal,
    "egret":wader, "quail":wader, "yak":horned, "lynx":canine, "bear":bear,
    "scorpion":crawler, "snapper":shell, "rock_boar":horned, "forest_slime":slime,
}
STRIKES = {
    "wolf":canine, "dog":canine, "lynx":canine, "bison":horned, "oak_boar":horned,
    "rock_boar":horned, "wild_goat":horned, "bee":flier, "bat":flier,
    "spider":crawler, "web":crawler, "crab":shell, "bear":bear, "scorpion":crawler,
    "snapper":shell, "forest_slime":slime, "ox":horned,
}


def products():
    pic = P.new("item/quail_egg",24,24)
    for cx,cy in ((9,12),(15,14)):
        sculpt(cx,cy,5,7,"e3c68d",hi="fff6cb",sh="b07a58")
        for i,j in ((-2,-3),(2,-2),(0,2),(-3,1),(1,-5),(2,3)):
            rect(cx+i,cy+j,1+(i%2),1+(j%2),"734335")
        px(cx-2,cy-4,GLINT)
    auto_outline(pic)
    pic = P.new("item/honey_eggs",24,24)
    sculpt(12,15,10,6,"498f87",hi="abe4be",sh="2e4e64")
    sculpt(12,12,10,5,"f7e0a7",hi=GLINT)
    sculpt(12,12,8,4,"a85320",hi="ed9355")
    for cx,cy in ((8,10),(15,9),(12,13)):
        sculpt(cx,cy,4,3,"ffa941",hi="ffe18c",sh="b64b23")
        px(cx-1,cy-2,GLINT)
    stroke("69a343",13,7,17,5,w=2)
    auto_outline(pic)
    pic = P.new("item/soft_pelt",24,24)
    pgon([(4,3),(8,6),(15,6),(19,3),(21,6),(17,11),(21,18),(17,21),(12,19),(6,21),(3,18),(7,12),(2,7)],"8a5036",None)
    sculpt(12,12,5,7,"ac673f",hi="e0a661",sh="603836")
    for dx in (6,10,14,17):
        stroke("edbd7e",dx,14,dx-1,17,dx+1,16)
    auto_outline(pic)
    pic = P.new("item/trail_cloak",24,24)
    pgon([(6,5),(17,5),(21,19),(13,21),(10,16),(8,21),(2,18)],"794432",None)
    pgon([(6,9),(17,9),(19,17),(13,16),(11,11),(7,17),(4,17)],"b76536",None)
    for i in range(5):
        sculpt(5+i*3,6+min(i,4-i),3,3,"ebb878",hi="fce0a3",sh="996344")
    sculpt(11,10,2,2,"49b3a0",hi="a6ffd4",sh="384b53")
    stroke(BONE,4,18,8,19)
    stroke(BONE,14,19,19,18)
    auto_outline(pic)


def main():
    for key, render in STRIKES.items():
        for f in range(9):
            frame = P.new(f"strike/{key}/{f}", 84, 60)
            render(key, f, 36, 54)
            auto_outline(frame)
    for key, render in ROUTINES.items():
        total = {"egret":10, "hedgehog":7, "otter":8}.get(key,6)
        for i in range(total):
            frame = P.new(f"{key}{i}", 48, 40)
            render(key, -1-i, 24, 36)
            auto_outline(frame)
    products()
    P.write_atlas("wildlife", width=768)


if __name__ == "__main__":
    main()
