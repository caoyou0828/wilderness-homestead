"""Native pixel sprites for the intertidal zone, mountain trails and mines."""
from pixel_art import new, box, oval, line, poly, shadow, pick, rand, write_atlas

ink, violet, slate, mist = "31233a", "523a53", "686383", "aea6bc"
earth, oak, amber, gold, cream = "663b3d", "a95f3d", "d68a4b", "f9be60", "ffe6a1"
spruce, pine, leaf, lime = "17484d", "28715d", "63a346", "bad957"
sea, foam, ice, pearl = "248ba0", "53e6d9", "acfff2", "fffbeb"


def star(x, y, r=2):
    line(ice, x-r,y, x+r,y)
    line(pearl, x,y-r, x,y+r)


def frond(x, y, span, rise, tip, colors):
    """Bent spine with split, hanging leaflets on each side."""
    sign = 1 if span > 0 else -1
    points = []
    for i in range(abs(span)+1):
        t = i / abs(span)
        points.append((x+sign*i, y+round(tip*t - rise*4*t*(1-t))))
    for n, col in enumerate((spruce, *colors)):
        for i, (a,b) in enumerate(points[1:-1], 1):
            t = i / abs(span)
            length = round(3+6*4*t*(1-t) - t*2)
            length -= [0,1,0,4,2,0,0][i%7]
            length = max(1, length)
            if n == 0:
                line(col, a,b, a-sign,b+length+1, width=3)
            elif n == 1:
                line(col, a,b, a-sign,b+length-1)
            elif n == 2 and i%7 != 3:
                line(col, a,b, a-sign,b+length//2)
            elif n == 3 and i%7 not in (3,4):
                box(a,b,1,2,col)
    for a,b in points[1::2]:
        box(a,b+1,1,1,colors[-1])
    box(*points[-1],1,3,spruce)


def palm(fruit):
    new("prop/coconut_palm" if fruit else "prop/palm_bare", 82, 88)
    shadow(41,82,19)
    # Draw the roots first and taper the jointed trunk toward the crown.
    for x,y in ((27,81),(50,82),(37,84),(57,80)):
        line(earth,x,y,40,72,width=4)
        line(amber,x,y-1,40,71,width=2)
    for i in range(10):
        x = 41 - round(i*(15-i)*0.23)
        y = 81-i*6
        w = 7-i//3
        poly(ink,x-w,y-2, x-w-1,y-8, x+w-1,y-10, x+w,y-1, x+1,y+1)
        poly(earth,x-w+1,y-2, x-w,y-7, x+w-2,y-9, x+w-1,y-2, x,y)
        poly(oak,x-w+2,y-2, x-w+1,y-6, x+2,y-8, x+3,y-3, x,y-1)
        line(amber,x-w+2,y-6, x-w+3,y-2, x,y-1)
        line("ffcc7c",x-w+1,y-4, x-w+2,y-2)
    for dx,dy in [(-15,2),(10,0),(-7,-1),(5,3)]:
        line(oak,41+dx,80+dy,44+dx,80+dy)
        box(41+dx,79+dy,2,1,cream)
    for span,rise,end in [(-26,8,17),(26,8,20),(38,12,8),(-31,11,7)]:
        frond(34,24,span,rise,end,("205c50","35935b","78bd54"))
    for span,rise,end in [(-20,14,-9),(21,14,-11),(34,16,-1),(-31,14,-1)]:
        frond(34,23,span,rise,end,(pine,"53a24c","acd555"))
    if fruit:
        for x,y in [(26,37),(35,41),(43,36)]:
            line(earth,x,y,34,25,width=2)
            oval(x,y,5,6,ink)
            oval(x,y,4,5,"886538")
            oval(x-1,y-1,3,4,"bbad35")
            oval(x-2,y-2,2,3,"f6d356")
            box(x-3,y-3,2,2,cream)
            box(x,y+3,2,1,earth)
    for span,rise,end in [(-32,8,11),(39,9,10),(-17,6,19),(20,7,20)]:
        frond(34,24,span,rise,end,("297853","72b54a","d7e665"))
    for dx,dy in [(-5,-6),(5,-7),(1,-10)]:
        line(leaf,34,26,34+dx,26+dy,width=3)
        line(lime,34,25,34+dx,26+dy)


def shell(x,y,r):
    for col, size in ((violet,r),("d46461",r-1),("ffac88",r-2)):
        oval(x,y,size,size-1,col)
        poly(col,x-size,y, x+size,y, x+size//3,y+r-1, x-size//3,y+r-1)
    for k in range(-2,3):
        dx = round(k*r*0.37)
        a, b = x+dx,y-r+2+abs(k)
        line("d1666d",a-1,b, x-1,y+r-2)
        line(cream,a,b, x,y+r-2)
        box(a-1,b,2,2,pearl)
    box(x-3,y+r-1,7,3,violet)
    box(x-2,y+r-1,5,2,"f88b7a")
    box(x-1,y+r-1,2,1,cream)


def clam(x,y,r):
    h = r*2//3
    for off,c in enumerate((ink,"925475","e2968a","ffe6ac")):
        oval(x,y-off//2, r-off,h-off//2,c)
    for dx in (-r//2,0,r//2):
        line("b67576",x+dx,y, x+dx//2,y-h+2)
    line(violet,x-r+1,y, x-1,y+h-1, x+r-1,y)
    box(x-2,y-h+1,4,1,pearl)


def kelp(x,y):
    for dx,dy in [(-9,-11),(6,-16),(9,-8),(-3,-17)]:
        for w,c in ((5,spruce),(3,"329471"),(1,"9bcc63")):
            line(c,x,y, x+dx//2,y-5, x+dx//2-1,y+dy//2, x+dx,y+dy,width=w)
    box(x-3,y-2,7,2,spruce)
    line(lime,x-1,y-2,x+3,y-3)


def shore():
    palm(False)
    palm(True)
    new("prop/shell_fan",32,22)
    shadow(14,18,12)
    shell(12,10,7)
    clam(23,14,4)
    star(20,4)
    new("prop/sea_wrack",32,23)
    shadow(15,19,13)
    kelp(15,20)
    for x,y in [(4,17),(19,11),(8,15)]:
        oval(x,y,2,2,earth)
        oval(x,y-1,1,1,gold)
    new("prop/drift_log",36,25)
    shadow(16,20,15)
    for col,w in [(earth,6),("be8560",4),("efc591",2)]:
        line(col,17,16,17,8,22,3,width=w)
        line(col,19,8,14,5,width=w)
    for col,w in [(ink,11),(oak,9),("c78a63",7)]:
        line(col,6,18,29,11,width=w)
    line("f7d8a3",5,14,15,11,21,10,30,7,width=2)
    line(earth,9,20,18,16,22,16,29,13)
    line("f5cc94",12,15,19,13)
    for r,col in [(5,earth),(4,"f2c883"),(2,oak),(1,cream)]:
        oval(29,11,r-1,r,col)
    for x in [10,13]:
        line(violet,x,12,x+3,21,width=3)
        line("ffd778",x,11,x+3,20)
    new("prop/sand_crab",32,22)
    for i in range(18):
        x,y=rand(3,28),rand(9,19)
        oval(x,y,1,1,"c58055")
        box(x-1,y-1,2,1,cream)
    for y,r,c in [(13,8,"f7cc83"),(12,7,"c3875b"),(11,6,earth),(10,5,violet)]:
        oval(15,y,r,r//2,c)
    for full in (False,True):
        new("prop/pool_full" if full else "prop/clam_pool",32,27)
        for x,y,w,h in [(15,15,14,9),(7,16,6,6),(21,9,8,5)]:
            oval(x,y,w,h,"c98460")
            oval(x,y,w-1,h-1,"508e93" if not full else "2f91b1")
        for x,y,w,h in [(15,15,12,7),(7,16,4,4),(21,9,6,4)]:
            oval(x,y,w,h,"89d1bb" if not full else "49bad0")
        line(ice,3,13,6,11,10,11)
        line(foam,16,20,23,19,27,17)
        if full:
            line(ice,9,16,14,16,18,14,25,14)
            box(7,18,3,1,pearl)
            box(18,9,6,1,ice)
        else:
            clam(12,14,6)
            clam(21,11,4)
            star(17,6)
        for x,y,c in [(24,20,"a86b67"),(5,20,"b57860"),(9,21,"897185"),(27,18,"726681")]:
            oval(x,y,2,1,c)
            box(x-1,y-1,2,1,cream)


def birds_and_crabs():
    for frame in range(2):
        new("jelly_" + str(frame), 16, 18)
        w = 7 - frame
        # Delicate bioluminescent oral arms & trailing tentacles
        for i in range(5):
            x = 4 + i * 2
            offset = (-1 if (i + frame) % 2 else 1)
            line("4cc9d8b0", x, 8, x + offset, 12, x - offset, 15, x, 17 - i % 3)
            if i in (1, 2, 3):
                line("b5fff8d8", x, 8, x + offset, 11, x, 14)
        oval(8, 7, w, 5 + frame, "2d7aa6b8")
        oval(8, 6, w, 4 + frame, "63e3f7d8")
        oval(8, 6, w - 1, 3 + frame, "8a64c9c8")
        oval(8, 5, w - 2, 2 + frame, "dfb8ffdc")
        # Scalloped bell rim & glowing gonads
        for x in [3, 6, 9, 12]:
            box(x, 8 + frame // 2, 2, 1, ice)
        box(6, 5, 2, 2, pearl)
        box(9, 5, 2, 2, "ffb8f0")
        line(pearl, 5, 3, 7, 2, 10, 3)
        box(11, 4, 1, 1, ice)

    for step in range(2):
        new("crab_" + str(step), 20, 14)
        for side in (-1, 1):
            for i in range(3):
                x = 10 + side * (7 - i)
                y = 9 + i + ((i + step) % 2)
                line(ink, 10, 7, x, y - 2, x + side * 2, y, width=2)
                line("f5633b", 10, 7, x, y - 2, x + side, y)
                box(x, y - 2, 1, 1, "ffb07a")
        # Sculpted carapace + asymmetric fiddler major claw (left) & minor claw (right)
        for x, y, w, h in ((10, 8, 6, 4), (3, 4 - step, 3, 3), (17, 6 + step, 2, 2)):
            oval(x, y, w, h, ink)
            oval(x, y, w - 1, h - 1, "9e2a2c")
            oval(x, y - 1, w - 1, h - 2, "f76434")
            box(x - 1, y - h + 1, 2, 1, cream)
        # Fiddler major pincer open dactyl & pollex tips
        poly(ink, 1, 0, 5, 0, 5, 4 - step, 1, 3 - step)
        line("ffd494", 2, 1, 4, 3 - step)
        line(cream, 1, 2 - step, 3, 3 - step)
        # Stalked eyes with glossy highlight
        for x in (8, 12):
            box(x - 1, 2, 3, 5, ink)
            box(x, 2, 1, 2, "201824")
            box(x, 2, 1, 1, pearl)
            box(x, 4, 1, 2, "f76434")
        line(gold, 7, 9, 10, 10, 13, 9)
        box(9, 7, 2, 1, "ff9d66")

    for frame in range(3):
        new("gull_" + str(frame), 28, 22)
        by = 12 if frame == 0 else 11
        if frame == 0:
            for x, c_leg in ((12, "d4833b"), (15, "f7aa45")):
                line(ink, x, 15, x, 19, x + 2, 19, width=3)
                line(c_leg, x, 15, x, 19, x + 2, 19)
        else:
            tip = 2 if frame == 1 else 18
            poly(ink, 10, 11, 14, tip, 19, tip - 1, 17, 12)
            poly("7a879e", 12, 10, 15, tip, 17, tip - 1, 16, 11)
        # Tail with black subterminal band
        poly(ink, 1, by - 5, 13, by - 1, 14, by + 4, 5, by + 2)
        poly(pearl, 3, by - 4, 12, by - 1, 13, by + 3, 6, by + 1)
        line("2d3347", 3, by - 4, 5, by)
        # Plump sculpted seabird body
        oval(14, by, 8, 5, ink)
        oval(14, by, 7, 4, "b0c4cf")
        oval(14, by, 6, 3, "dce8ed")
        oval(15, by - 1, 6, 3, pearl)
        y = 7 if not frame else 8
        oval(19, y, 5, 5, ink)
        oval(19, y, 4, 4, "dce8ed")
        oval(19, y - 1, 4, 3, pearl)
        box(16, y + 1, 6, 4, pearl)
        # Crisp gull eye with glint + hooked yellow bill with classic red gonys spot
        box(20, y - 1, 2, 2, ink)
        box(20, y - 1, 1, 1, "ffffff")
        poly(ink, 22, y - 1, 26, y, 27, y + 2, 22, y + 3)
        line(gold, 22, y, 25, y, 26, y + 1)
        box(23, y, 2, 1, cream)
        box(25, y + 1, 1, 1, "e03a34")
        if frame == 0:
            poly(ink, 3, 13, 10, 8, 16, 9, 18, 12, 13, 14)
            poly("7e8da3", 6, 12, 11, 9, 15, 10, 16, 12, 11, 13)
            poly("30374a", 4, 13, 7, 11, 8, 13)
            line("d9e7eb", 10, 10, 14, 10, 16, 11)
        elif frame == 1:
            poly(ink, 8, 11, 2, 0, 10, 1, 16, 9, 16, 11)
            poly(slate, 9, 10, 4, 1, 10, 2, 15, 9)
            poly("30374a", 3, 1, 6, 1, 5, 3)
            poly("c9dde0", 11, 10, 7, 2, 10, 2, 15, 9)
            line(pearl, 10, 2, 15, 9)
        else:
            poly(ink, 8, 11, 16, 11, 13, 18, 4, 21)
            poly(slate, 9, 11, 15, 11, 12, 17, 6, 19)
            poly("30374a", 5, 20, 8, 18, 8, 20)
            poly("c9dde0", 10, 11, 15, 11, 12, 16, 8, 17)
            line(pearl, 15, 11, 12, 16)


def spike(x,y,w,h,dx):
    poly(ink,x-w,y-1, x-w+dx,y-h+4, x+dx,y-h, x+w+dx,y-h+3, x+w,y-1, x,y+1)
    poly(sea,x-w+1,y-2, x-w+dx+1,y-h+4, x+dx,y-h+1, x+w+dx-1,y-h+4, x+w-1,y-2, x,y)
    poly(foam,x-w+1,y-2, x-w+dx+1,y-h+4, x+dx,y-h+2, x,y-2)
    poly(ice,x-w+dx+1,y-h+4, x+dx,y-h+1, x+w+dx-1,y-h+4, x+dx,y-h+6)
    line(pearl,x-w+dx+1,y-h+4, x-w+dx//2+2,y-h//2+1)


def fungus(x,y,r):
    h = r+4
    line("2c355f",x+1,y,x,y-h,width=5)
    line("8c8bd1",x+1,y-1,x,y-h,width=3)
    line(ice,x,y-1,x-1,y-h)
    for dy,rad,c in [(0,r,ink),(0,r-1,"2277a2"),(-1,r-1,foam),(-2,r-2,ice)]:
        oval(x,y-h+dy,rad,max(1,rad//2+1),c)
    line(sea,x-r+2,y-h+1,x,y-h+2,x+r-2,y-h+1)
    for dx,dy in [(-2,-3),(1,-1),(3,-3)]:
        box(x+dx-1,y-h+dy,2,2,pearl)


def sprig(x,y,dx,h):
    line(spruce,x,y,x+dx,y-h,width=3)
    line("7fba7f",x,y-1,x+dx,y-h)
    for k in range(3):
        sign = -1 if k%2 else 1
        a,b = x+round(dx*k/h),y-2-k*2
        poly(spruce,a,b+1,a+sign*6,b-3,a+sign*3,b+1)
        line("9ad069",a,b,a+sign*5,b-2)
    for i in range(3):
        a,b = x+dx+(1 if i%2 else -1),y-h-i*3
        oval(a,b,3,2,violet)
        oval(a,b,2,1,"ab69e3")
        box(a-1,b-1,2,1,"ffcaf9")
        box(a-1,b,1,1,pearl)


def lantern(lit):
    new("wind_lantern" if lit else "lamp_cold",32,44)
    shadow(15,40,13)
    for x,y,w,h in [(5,36,22,5),(9,32,14,5),(12,21,8,12),(6,20,20,5)]:
        box(x,y,w,h,ink)
        box(x+1,y+1,w-2,h-2,"585170")
        box(x+1,y+1,w-5,h-2,"827592")
        box(x+1,y+1,w-4,1,"beb6be")
        box(x+1,y+2,2,h-3,"a29eab")
    box(8,10,16,12,ink)
    for i,c in enumerate([oak,gold,cream,pearl] if lit else [slate,sea,"69bfd1","ade2e0"]):
        box(10+i,11+i,12-2*i,9-i*2,c)
    for x in (11,20):
        box(x,10,1,11,earth if lit else violet)
    for x in (4,27):
        line(earth,x,9,x,17)
        box(x-1,13,3,3,gold)
        box(x,16,1,4,"fc6553")
    poly(ink,2,7, 7,8, 16,1, 24,8, 30,7, 27,12, 5,12)
    poly(slate,4,9, 9,8, 16,3, 23,8, 28,9, 26,10, 5,10)
    poly("b0a3b9",6,9, 16,3, 14,8)
    line(cream,8,8,15,3,16,3)
    box(14,1,4,3,ink)
    box(15,1,2,2,amber)
    box(7,21,18,1,amber)
    line(earth,10,26,19,28,22,26,width=2)
    line(gold,10,25,19,27,22,25)
    line("ee6949",17,27,20,32,25,31,width=2)
    if lit:
        star(15,15,3)
        star(27,22)
        box(10,36,7,1,gold)


def discoveries():
    new("cloud_herb",30,25)
    shadow(15,21,12)
    for dx,h in [(-8,7),(8,9),(-1,12)]:
        sprig(15,21,dx,h)
    new("snow_lotus",30,24)
    shadow(14,20,12)
    for sign in (-1,1):
        poly(spruce,15,20,15+sign*13,13,15+sign*10,20)
        line("48b8a1",15,19,15+sign*12,14,width=2)
    for dx,dy in [(-8,6),(8,6),(0,1),(-5,4),(5,4),(0,7)]:
        x=15+dx
        poly("3d597b",15,19,x-5,dy+5,x,dy,x+5,dy+5,15,20)
        poly("79dadd",15,17,x-4,dy+6,x,dy+1,x+4,dy+6,15,18)
        poly(ice,15,17,x-4,dy+6,x,dy+1,x+1,dy+7)
        line(pearl,x,dy+1,x-3,dy+5,14,16,width=2)
    oval(15,15,3,2,amber)
    box(13,13,4,2,gold)
    star(5,5)
    new("glowcap",30,24)
    shadow(14,20,12)
    fungus(11,19,8)
    fungus(21,21,5)
    fungus(5,21,4)
    star(23,5)
    new("echo_cluster",32,26)
    spike(12,21,4,14,-6)
    spike(16,20,6,19,2)
    spike(22,22,4,13,5)
    spike(15,24,3,10,-1)
    star(20,5,3)
    star(4,14)
    lantern(False)
    lantern(True)


def fish(crystal=False, grilled=False):
    back,flank,belly,fin = (
        ("6a5689","8dd5ee",ice,"d194eb") if crystal else
        (oak,amber,"f6cb7f","ec8640") if grilled else
        ("225078","689cb4","c4e3d8","59949b")
    )
    poly(ink,14,12,22,5,21,12,22,19)
    poly(fin,15,12,21,8,20,12,21,16)
    poly(ink,6,8,14,3,15,10,14,20,8,17)
    poly(fin,8,8,13,5,14,10,13,18,10,17)
    oval(10,12,9,6,ink)
    oval(10,12,8,5,back)
    oval(9,13,7,4,flank)
    oval(8,14,6,3,belly)
    line(ink,2,13,4,13)
    line(back,8,10,9,13,8,15)
    line(fin,10,13,14,14,11,15)
    for x in (10,13,16):
        line(earth if grilled else back,x,8,x-1,11)
        box(x-2,9,1,1,cream if grilled else ice)
    if crystal:
        star(5,6)
        star(18,16)
        box(5,11,2,1,pearl)
    else:
        oval(5,11,2,2,pearl)
        oval(5,11,1,1,ink)


def soup(cave):
    for x in (8,14):
        line("ffe1c6c0",x,7,x-1,4,x+1,1,width=2)
    box(6,18,12,4,ink)
    box(7,19,10,2,amber)
    oval(11,12,10,8,ink)
    oval(11,12,9,7,"3c6387" if cave else "b54f4f")
    line("88cadc" if cave else "f08258",4,14,6,17,9,18,width=2)
    oval(11,11,10,5,ink)
    oval(11,11,9,4,pearl)
    oval(11,11,8,3,"a978b4" if cave else "f4af56")
    if cave:
        box(8,8,3,4,ice)
        oval(9,7,4,2,sea)
        oval(9,6,3,1,foam)
        star(15,6)
        line(cream,13,9,15,11,17,10,width=2)
    else:
        clam(13,9,5)
        box(5,10,3,2,pine)
        line(leaf,7,11,8,8,width=2)
    box(8,12,3,1,pearl)
    box(13,13,3,1,leaf)


def icons():
    new("item/fiddler_crab",24,24)
    for side in (-1,1):
        for i in range(3):
            x = 12 + side*(8-i)
            y = 15+i*2
            line(ink,12,12,x,y-1,x+side*2,y+2,width=3)
            line("ff7742",12,12,x,y-1,x+side*2,y+1)
    for x,y,r in [(12,13,7),(5,7,5),(20,10,3)]:
        oval(x,y,r,r-1,ink)
        oval(x,y,r-1,r-2,"b63542")
        oval(x,y-1,r-1,r-3,"ff6938")
        box(x-2,y-r+2,3,1,cream)
    poly(ink,3,3,6,3,6,8)
    for x in (10,15):
        box(x-1,7,3,5,ink)
        box(x,7,1,2,pearl)
    line(gold,9,14,12,15,15,14)
    new("item/coconut_crab",24,24)
    for r,c in [(10,ink),(9,"59713b"),(8,"a8b638")]:
        oval(11,13,r,r-2,c)
    line(lime,4,14,7,18,11,19,width=2)
    oval(11,10,10,5,earth)
    oval(11,10,9,4,cream)
    oval(11,10,7,3,amber)
    for x,y in [(7,7),(15,8)]:
        oval(x,y,4,4,ink)
        oval(x,y,3,3,"c53b34")
        oval(x,y-1,3,2,"ff7540")
        poly(ink,x-1,y-4,x+1,y-4,x,y)
        box(x-2,y-2,1,2,pearl)
    box(10,11,3,2,pine)
    box(6,11,2,1,pearl)
    new("item/fan_shell",24,24)
    shell(11,11,9)
    star(19,5)
    new("item/kelp",24,24)
    kelp(12,21)
    new("item/surf_clam",24,24)
    clam(11,12,10)
    new("item/coconut",24,24)
    for x,y,w,h,c in [(12,12,9,10,ink),(12,12,8,9,"64763c"),(11,11,7,8,"98b937"),
                      (9,11,4,7,"d8da52"),(11,6,6,3,oak),(11,5,5,2,cream)]:
        oval(x,y,w,h,c)
    line(pearl,7,10,6,12,7,15)
    line("556331",13,10,15,15,14,18)
    box(10,4,3,2,earth)
    for kind in ("sea_bass","crystal_fish","grilled_bass"):
        new("item/"+kind,24,24)
        if kind == "grilled_bass":
            line(ink,2,21,21,2,width=3)
            line(cream,2,21,21,2)
        fish(kind=="crystal_fish",kind=="grilled_bass")
    new("item/cloud_herb",24,24)
    sprig(10,21,-4,9)
    sprig(10,21,6,11)
    line(amber,6,17,13,19,width=2)
    new("item/glowcap",24,24)
    fungus(11,21,9)
    star(19,13)
    new("item/echo_shard",24,24)
    spike(9,20,6,19,6)
    star(19,7,3)
    star(4,12)
    new("item/shell_compost",24,24)
    oval(11,15,9,7,ink)
    oval(11,15,8,6,oak)
    oval(10,15,6,5,amber)
    poly(ink,7,10,4,3,18,3,15,11)
    poly("f4bc76",8,9,6,4,16,4,14,9)
    oval(11,4,7,2,earth)
    line(leaf,11,5,17,1,width=3)
    line(lime,11,5,17,1)
    box(6,8,11,2,spruce)
    shell(11,14,4)
    new("item/clam_broth",24,24)
    soup(False)
    new("item/cavern_bisque",24,24)
    soup(True)
    new("item/cloud_tea",24,24)
    oval(18,13,4,4,ink)
    oval(18,13,3,3,cream)
    oval(18,13,2,2,"00000000")
    oval(10,15,8,7,ink)
    oval(10,15,7,6,"8263a5")
    box(2,9,17,7,ink)
    box(3,10,15,6,"b094cf")
    line("eccef5",5,12,5,16,7,18,width=2)
    oval(10,9,8,4,ink)
    oval(10,9,7,3,pearl)
    oval(10,10,6,2,"8c5781")
    line("f8d3f2",6,6,8,4,7,1,width=2)
    line(pine,10,9,17,3,width=3)
    line(lime,11,8,17,3)
    star(10,16)
    new("item/tide_ring",24,24)
    for r,c in [(9,ink),(8,"ac664a"),(7,gold),(6,cream),(5,violet),(4,"00000000")]:
        oval(11,13,r,r,c)
    for x in (6,16):
        oval(x,7,3,3,ink)
        oval(x,7,2,2,"e4a8dd")
        box(x-1,6,2,2,pearl)
    spike(11,11,5,10,0)
    star(13,4)
    star(20,15)


def mountain_scenery():
    new("trail_cairn",32,32)
    shadow(15,28,13)
    for x,y,w in [(14,25,12),(16,20,9),(14,15,7),(16,10,4)]:
        poly(ink,x-w,y-1, x-w+3,y-4, x+w-2,y-4, x+w,y, x+w-1,y+3, x-w+1,y+3)
        poly(slate,x-w+1,y-1, x-w+3,y-3, x+w-2,y-3, x+w-1,y+1, x-w+2,y+2)
        poly(mist,x-w+2,y-1, x-w+4,y-3, x+w-3,y-3, x+1,y, x-w+2,y)
        line("e6cfa9",x-w+3,y-2,x,y-3)
    line(earth,17,7,18,1,width=2)
    poly("c85032",17,3,26,1,31,2,27,4,30,6,24,5,17,7)
    line(gold,18,4,25,2,27,2)
    line("eb6745",9,20,17,18,20,19,24,24,27,23,width=2)
    new("pine_floor",38,18)
    for i in range(14):
        x,y=rand(3,32),rand(7,15)
        line(pick(["537041","7a9141","aa8549"]),x,y,x+3,y-2)
    for x,y in [(9,12),(20,15),(28,13)]:
        line("386242",x-4,y-4,x,y,x+4,y-3,width=2)
        line("b8cb5d",x-4,y-5,x,y-1,x+4,y-4)
    for x,y in [(13,10),(19,6)]:
        oval(x,y,3,4,"563738")
        for i in range(3):
            box(x-2+i%2,y+2-i*2,4,1,oak)
            box(x-2+i%2,y+2-i*2,2,1,amber)
    new("heather",38,18)
    for i in range(23):
        x,y=rand(4,33),rand(8,15)
        line("2f6159",x-3,y-4,x,y,x+3,y-3,width=2)
        line("9ebd77",x-3,y-5,x,y-1,x+3,y-4)
        if i%2:
            box(x-2,y-7,4,4,"765282")
            box(x-2,y-7,3,2,"ea92bc")
            box(x-1,y-7,1,1,cream)
    new("snowbank",40,18)
    for x,y,w,h in [(12,12,10,3),(19,9,8,6),(29,11,8,4)]:
        oval(x,y,w,h,"6582a0")
        oval(x,y-1,w-1,h,"aec8dc")
        oval(x-1,y-2,w-2,h-1,"e3f2f1")
    line(pearl,14,5,17,3,20,3,24,5,width=2)
    for x,y in [(7,12),(26,15),(34,10)]:
        line("5a7882",x-3,y-4,x,y,x+2,y-5)
        box(x,y-4,2,2,"ff795b")


def mine_scenery():
    new("cave_fern",32,30)
    for x,h in [(4,12),(9,24),(15,16),(20,11),(24,26),(29,9)]:
        line(spruce,x,0,x-2,h//2,x,h,width=2)
        for y in range(4,h,5):
            line(pine,x-4,y,x-1,y+4,x+2,y+1,width=2)
            line("4f9582",x-4,y,x-2,y+2)
        box(x-1,h,2,2,"80dd9c")
    new("mine_support",44,46)
    for x in (5,31):
        box(x,6,8,39,ink)
        box(x+1,6,6,38,earth)
        box(x+1,7,3,35,oak)
        box(x+1,13,1,21,amber)
        for y in (12,36):
            box(x-1,y,10,5,ink)
            box(x,y,8,3,slate)
            box(x+2,y,2,2,mist)
        x2 = 20 if x==5 else 23
        line(ink,x+4,23,x2,8,width=6)
        line(oak,x+4,23,x2,8,width=3)
    box(1,3,42,9,ink)
    box(2,4,40,6,earth)
    box(2,4,40,3,oak)
    box(3,4,19,1,amber)
    for x in (8,15,28,34):
        box(x,6,2,2,"ab9486")
    line(ink,22,8,22,23,width=2)
    box(17,19,10,13,ink)
    box(16,20,12,2,slate)
    box(18,22,8,7,amber)
    box(19,22,6,6,gold)
    box(20,22,4,5,cream)
    box(21,23,2,3,pearl)
    box(17,29,10,1,oak)
    new("mine_cart",40,31)
    shadow(19,27,17)
    for x in (10,28):
        oval(x,24,5,5,ink)
        oval(x,24,4,4,slate)
        oval(x,24,2,2,ink)
        box(x-1,23,2,2,mist)
    for x,y in [(7,9),(12,5),(18,9),(22,6),(28,8),(33,10)]:
        oval(x,y,5,4,ink)
        oval(x,y-1,4,3,"51465b")
        line("937986",x-3,y-2,x,y-3,x+2,y-2)
    poly(ink,1,8,38,8,34,23,6,23)
    poly("80504b",4,10,35,10,32,21,8,21)
    for x in (10,19,28):
        box(x,11,3,9,ink)
        box(x,11,2,8,slate)
        box(x,14,2,1,mist)
    for y in (9,19):
        box(2 if y==9 else 6,y,35 if y==9 else 27,3,slate)
        box(3 if y==9 else 7,y,32 if y==9 else 25,1,"a0958d")
    new("basalt",32,30)
    for x,y,w in [(24,9,6),(13,3,7),(5,17,4),(19,15,5)]:
        poly("241d36",x-w,y+4, x,y-1, x+w,y+4, x+w,28, x-w,28)
        poly("403954",x-w+1,y+4, x,y, x+w-1,y+4, x+w-1,26, x-w+1,26)
        poly("685b74",x-w+1,y+4, x,y, x-2,24, x-w+1,26)
        line("ac8d92",x-w+1,y+4,x,y,x+3,y+2)
    new("ruin_pillar",32,46)
    box(6,4,20,40,ink)
    box(8,5,16,37,"524365")
    box(8,6,3,34,"786682")
    for y in (3,10,36):
        box(3,y,26,8,ink)
        box(4,y+1,24,5,slate)
        box(4,y+1,23,1,"c59e89")
    line("aa8568",10,22,16,30,22,22,width=2)
    line("edbb74",13,20,16,24,19,20)
    box(15,32,3,2,amber)


if __name__ == "__main__":
    shore()
    birds_and_crabs()
    discoveries()
    icons()
    mountain_scenery()
    mine_scenery()
    write_atlas("expedition",512)
