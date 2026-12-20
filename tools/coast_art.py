"""Original native-resolution sprites for the island, using the valley atlas helpers."""
from pixel_art import new, box, oval, line, poly, shadow, pick, rand, write_atlas, sin, cos

ink, dark, plum, purple, iris = "201930", "2d2149", "472d68", "694594", "9663bc"
brass, gold, light = "a56841", "ecaf58", "ffe499"
aqua, white = "53dddf", "d5ffff"


def diamond(x, y, w, h, col):
    poly(col, x,y-h, x+w,y, x,y+h, x-w,y)


def star(x,y,r,c=light):
    diamond(x,y,max(1,r//3),r,c)
    diamond(x,y,r,max(1,r//3),c)


def moon(x,y,r,bg):
    oval(x,y,r,r,gold)
    oval(x,y,r-1,r-1,light)
    oval(x+2,y-2,r-1,r-1,bg)
    star(x+3,y-3,2)


def lantern(x,y):
    box(x-4,y-5,9,11,ink)
    diamond(x,y,5,8,ink)
    box(x-3,y-4,7,8,"25789b")
    box(x-2,y-4,5,7,aqua)
    box(x-1,y-3,3,5,white)
    box(x-3,y-6,7,2,gold)
    box(x-3,y+4,7,1,gold)
    box(x-1,y+6,3,2,brass)


def shop():
    new("shop_stall",88,96)
    shadow(44,91,36)
    box(15,42,58,50,ink)
    for x in range(18,71,5):
        box(x,51,4,38,pick([dark,"432741","543044"]))
    for x in (14,68):
        box(x-2,41,10,51,ink)
        box(x,45,6,43,"75415a")
        box(x,46,2,39,"ac604b")
        for y in (64,80,86):
            box(x-1,y,8,3,brass)
            box(x-1,y,7,1,gold)
    # A little apothecary with a shelf of books and glass vials.
    for x in range(23,39,3):
        h=rand(6,11)
        box(x,68-h,2,h,pick([iris,"ce555e",gold,"4db6a6"]))
        box(x,66,2,1,light)
    for x,c in [(41,aqua),(49,"fb81b7"),(58,iris),(64,aqua)]:
        box(x-1,59,3,6,c)
        box(x-2,58,5,2,brass)
        oval(x,65,3,3,c)
        box(x-2,64,2,2,white)
    for y in [69,75,81,87]:
        box(19,y,50,5,"703951")
        box(20,y,48,1,"ad5f54")
    box(13,68,62,5,ink)
    box(14,69,60,2,gold)
    box(15,69,58,1,light)
    for x in (24,64):
        diamond(x,80,4,6,brass)
        diamond(x,80,2,4,ink)
        diamond(x,80,1,2,aqua)
    poly(ink,32,71,56,71,56,87,44,95,32,87)
    poly(purple,34,71,54,71,54,86,44,92,34,86)
    diamond(44,80,7,9,gold)
    diamond(44,80,6,8,dark)
    star(44,80,5,aqua)
    # Stepped, upturned roof and embroidered scallops.
    for x in (9,79):
        box(x-1,32,3,26,ink)
        diamond(x,31,3,6,brass)
        diamond(x,30,2,4,light)
    poly(ink,3,35,15,38,28,30,44,10,60,30,73,38,85,35,79,50,44,55,9,50)
    for x in range(6,83):
        d=abs(x-44)
        y=int(13+1.42*d-0.021*d*d)
        end=int(49-0.2*d)
        if y>=end:
            continue
        box(x,y,1,end-y, [plum,purple,dark,plum,purple,dark][int(d/7)])
        box(x,y,1,2,iris)
        box(x,y+2,1,1,brass)
        box(x,end-2,1,2,gold)
        box(x,end,1,2,brass)
    for x in range(14,80,10):
        y=49-abs(x-44)//5
        diamond(x,y,6,9,ink)
        diamond(x,y,5,7,gold)
        diamond(x,y-1,5,6,purple if x%20==4 else plum)
        box(x,y+6,1,4,gold)
    for x in (9,79):
        lantern(x,58)
    for x in (26,62):
        star(x,36,3)
    diamond(44,32,13,16,ink)
    diamond(44,32,11,14,gold)
    diamond(44,32,10,13,dark)
    moon(43,33,7,dark)
    diamond(44,11,5,10,ink)
    diamond(44,11,4,8,gold)
    diamond(44,10,3,6,aqua)
    diamond(43,9,1,4,white)


def ship():
    new("ship",140,110)
    for x,y in ((44,28),(85,8)):
        box(x-2,y,5,90-y,ink)
        box(x-1,y+1,2,85-y,brass)
        line(ink, x,y+5, x-28,89)
        line(ink, x,y+5, x+36,89)
        poly(ink,x,y+1,x-16,y,x-27,y+4,x-21,y+6,x-27,y+10,x-12,y+8,x,y+9)
        poly("ac396e",x,y+2,x-16,y+1,x-25,y+4,x-18,y+6,x-23,y+8,x-12,y+7,x,y+8)
        diamond(x,y,3,5,gold)
        diamond(x,y,1,3,white)
    # Two curved squaresails with concentric gold trim.
    for x,y,w,h in ((40,41,18,32),(84,21,28,50)):
        for i in range(h):
            t=i/h
            bulge=int(7*sin(t*3.14))
            for j in range(-w,w):
                v=abs(j)/w
                edge=int(4*v*v)
                c=[purple,purple,plum,dark,plum,purple,iris][int((j+w)*7/(2*w))]
                if t>0.85:
                    c=plum
                if i in (0,h-1) or j in (-w,w-1):
                    c=ink
                elif i in (2,h-4) or j in (-w+2,w-3):
                    c=gold
                box(x+j+bulge,y+i-edge,1,1,c)
        box(x-w-3,y-5,2*w+6,3,ink)
        box(x-w-2,y-5,2*w+4,1,gold)
        cx,cy=x+6,y+h//2
        r=w//2
        diamond(cx,cy,r,r+4,gold)
        diamond(cx,cy,r-1,r+2,dark)
        if w>20:
            moon(cx-1,cy,9,dark)
            for k in (-16,16):
                star(cx+k,cy,4,aqua)
        else:
            star(cx,cy,6,aqua)
    box(9,65,25,22,ink)
    for x in (12,19,26):
        box(x,69,5,9,brass)
        box(x+1,70,3,6,light)
        box(x+1,73,3,1,brass)
    box(6,64,30,3,brass)
    box(7,64,28,1,light)
    for x in [38,52,94]:
        box(x,75,13,12,ink)
        box(x+1,76,11,10,brass)
        line(gold,x+1,76,x+11,85)
        line(gold,x+1,85,x+11,76)
    poly(ink,2,76,43,81,97,81,138,67,117,98,100,106,27,106,12,95)
    for i in range(22):
        left=6+int(i*0.8)
        right=132-int(i*0.95)
        for x in range(left,right):
            curve=int(max(0,35-x)*0.18+max(0,x-96)*0.33)
            y=83+i-curve
            c=["673047","844248","572b41","40203a"][i//6] if i%6 else ink
            if i in (0,1,14):
                c=gold if i!=1 else brass
            box(x,y,1,1,c)
    for x in range(30,111,14):
        y=90-max(0,x-96)//3
        oval(x,y,4,4,ink)
        oval(x,y,3,3,gold)
        oval(x,y,2,2,aqua)
    for x,y in [(13,55),(125,64)]:
        box(x-1,y,3,19,ink)
        lantern(x,y)
    diamond(72,91,10,13,ink)
    diamond(72,91,8,11,brass)
    diamond(72,91,7,10,dark)
    star(72,91,6,aqua)
    new("cargo",20,20)
    box(1,1,18,18,ink)
    box(2,2,16,16,brass)
    box(4,4,12,12,plum)
    diamond(10,10,6,7,gold)
    diamond(10,10,5,6,dark)
    star(10,10,4,aqua)


def beach():
    for n in range(12):
        new("sand_%d"%n)
        box(0,0,32,32,"edc78a")
        for _ in range(16):
            x,y=rand(0,31),rand(0,31)
            box(x,y,rand(1,5),1,pick(["e6bc80","f7d79e","eac182"]))
        for _ in range(8):
            x,y=rand(0,31),rand(0,31)
            box(x,y,rand(1,2),1,pick(["dcac71","fbe3b3","dba972"]))
        if n<2:
            x,y=rand(6,26),rand(6,26)
            if n:
                for i in range(5):
                    line("ce8363",x,y,x+int(5*cos(i*1.257)),y+int(5*sin(i*1.257)),width=2)
                    line("fa9969",x,y-1,x+int(4*cos(i*1.257)),y-1+int(4*sin(i*1.257)))
                box(x,y-1,1,1,light)
            else:
                oval(x,y,3,2,"c88963")
                oval(x,y-1,3,2,"ffedcb")
                box(x,y-3,1,4,"eeb8a0")
        new("surf_%d"%n)
        for x in range(32):
            y=5+int(2*sin(x*0.2)+sin(n+x*0.32))
            box(x,0,1,y+10,"38cec17b")
            box(x,0,1,y+6,"8ee4ccab")
            box(x,0,1,y+1,"d2b283")
            box(x,0,1,max(1,y-3),"eac388")
            box(x,y,1,rand(1,3),"dffff1")
            if rand(0,4)==0:
                box(x,y+rand(3,7),2,1,"ffffffb7")
    for side in range(2):
        new("pier_%d"%side)
        box(0,0,32,32,"522d37")
        for y in range(0,32,8):
            box(1,y,31,7,"a45f45")
            box(1,y,31,1,"eaaa69")
            box(rand(3,9),y+3,rand(7,20),1,"85443d")
            box(28 if side==0 else 3,y+2,2,2,ink)
        x=5 if side==0 else 26
        box(x-4,9,9,18,ink)
        box(x-3,9,7,16,"744139")
        box(x-3,15,7,2,gold)
        oval(x,9,5,4,ink)
        oval(x,9,4,3,"e4a266")
        oval(x,9,2,1,brass)


def crag(x,base,w,h,snow):
    # Faceted ridges with wind-scoured ledges, snow ribbons and a scree apron.
    lean=rand(-w//3,w//3)
    ridges=[rand(1,5) for _ in range(26)]
    for i in range(h):
        t=i/h
        r=1+int(w*(0.84*t**0.78+0.16*t**3))
        mid=x+int(lean*(1-t)+3*sin(t*10)+2*sin(t*25))
        y=base-h+i
        jitter=rand(0,2)
        for j in range(-r-jitter,r+jitter+1):
            u=j/r
            side=u>0.13*sin(i/22)-0.09
            facet=int((u+1.2)*10+0.55*sin(i/13+u*8)+sin(i/5)*0.12)
            k=ridges[facet % len(ridges)]
            if i>0.73*h:
                k-=1
            if (i+int(u*8+3*sin(u*8)))%19 in (0,1):
                k-=1
            palette=["383345","463f57","574c65","6d6277","857688","958590","ab9895","c5b3a6"]
            c=palette[max(0,k+(2 if not side else -1))]
            if snow and t < 0.26+0.10*cos(10*u)+0.05*sin(23*u)-0.1*abs(u):
                c=("acb9d6" if k>2 else "8b93b6") if side else ("fbf2de" if k>2 else "d9d9dc")
            if abs(j)>=r+jitter-1:
                c="41374b"
            box(mid+j,y,1,1,c)
    for _ in range(w):
        boulder(x+rand(-w,w),base+rand(-8,2),rand(3,9))


def boulder(x,y,w):
    oval(x,y,w,w//2+1,"473f54")
    oval(x-1,y-1,w-1,w//2,"6b5b70")
    box(x-w+2,y-w//2,w,2,"a79494")


def peaks():
    for n in range(6):
        new("scree_%d"%n)
        box(0,0,32,32,"51485b")
        for _ in range(22):
            boulder(rand(0,31),rand(0,31),rand(2,8))
        new("peak_%d"%n,240,200)
        crag(65,174,58,rand(89,157),n%2==1)
        crag(168,174,66,rand(113,161),n%3==1)
        crag(rand(99,139),182,87,rand(137,176),n%3!=2)
        for x in range(34,228,42):
            crag(x,rand(184,192),30,rand(28,72),False)
        for _ in range(10):
            x=rand(10,230)
            y=rand(181,194)
            h=rand(8,21)
            box(x-1,y-h,3,h,"3e3545")
            for k in range(3):
                yy=y-h+k*h//4
                poly("253943",x,yy-5,x-h//3,yy+h//3,x+h//3,yy+h//3)
                poly("48746b",x,yy-5,x-h//3,yy+h//3,x,yy+h//4)


if __name__=="__main__":
    shop()
    ship()
    beach()
    peaks()
    write_atlas("coast",512)
