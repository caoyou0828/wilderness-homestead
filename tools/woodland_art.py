"""Native-pixel seasonal forest, fishing and campfire recipe sprites."""
from math import cos, sin, tau
from pixel_art import box, line, new, oval, poly, rng, shadow, write_atlas
from valley_art import LEAVES, SEASONS, INK, HONEY, bloom, bough, trunk

# Width, height, canopy tiers (back to front), places that fruit can hang.
GROWTH = {
    "birch": (58,101, [(23,50,11),(37,43,13),(16,36,10),(31,31,14),
                       (21,22,11),(34,15,10)], []),
    "cherry": (80,75, [(38,39,15),(59,40,13),(18,41,13),(29,32,14),
                       (60,29,12),(18,26,11),(46,23,15),(34,14,11)],
               [(14,39),(24,29),(34,44),(43,22),(54,35),(64,42)]),
    "peach": (74,68, [(35,37,11),(19,32,13),(54,34,12),(26,21,11),
                      (45,24,13),(14,16,9),(57,16,10),(35,14,9)],
              [(13,28),(31,21),(51,18),(24,36),(42,33),(60,32)]),
    "pear": (62,86, [(22,48,13),(43,48,12),(30,39,14),(17,34,10),
                     (42,31,11),(27,24,12),(34,14,9)],
             [(16,44),(22,31),(33,20),(32,50),(45,37),(45,49)]),
    "chestnut": (86,93, [(42,55,15),(64,50,13),(21,51,13),(32,42,14),
                         (65,35,14),(20,33,14),(48,34,16),(30,22,12),(52,18,13)],
                 [(14,39),(26,52),(33,34),(45,22),(52,49),(65,43),(69,31)]),
    "mandarin": (64,65, [(32,38,12),(17,36,11),(47,35,11),(32,29,12),
                         (18,23,10),(43,21,12),(30,14,9)],
                 [(12,32),(22,20),(24,40),(36,28),(38,15),(45,38),(52,27)]),
}
COLORS = {
    "green": "234a3d 276346 43843a 6da437 a4c642 c9e968 e8f685",
    "lemon": "3e5633 56752d 7b9c30 a9bc3b cad945 e4ec72 f7ffbb",
    "forest": "1b3940 1f513b 2c7340 4b9238 75b443 a6d33c d3ee82",
    "jade": "1e3a44 184c44 21694b 288557 53a957 8aca60 cee875",
    "rose": "682e52 863660 c24f75 d96889 fc8da3 ffb6b3 ffe1c6",
    "coral": "7c3445 9f4261 bc5970 da7780 fc9d8c ffc2a5 ffefd8",
    "milk": "3b6348 5c8152 82a861 aec585 d5e5a0 f5f6cd fffff9",
    "gold": "653930 885132 a97228 d7991c f8bc31 ffe358 fff895",
    "rust": "552c3c 823937 a5452b c86827 e88b2c ffac44 ffda77",
    "snow": "324060 4a5974 587d9b 87b6d4 b3d9ec e3f5ff ffffff",
    "frost": "203b46 24514d 26695f 427f6d 6ea693 addec5 e3f8ec",
}
FOLIAGE = {
    "birch": ("lemon","green","gold","snow"),
    "cherry": ("rose","forest","rust","snow"),
    "peach": ("coral","green","gold","snow"),
    "pear": ("milk","forest","gold","snow"),
    "chestnut": ("green","forest","rust","snow"),
    "mandarin": ("jade","jade","jade","frost"),
}


def white_bark(x, base, top):
    line(INK,x,base-3,x-1,top,width=10)
    line("97a7ba",x,base-3,x-1,top,width=7)
    line("fff8dd",x-1,base-3,x-2,top,width=5)
    for i, y in enumerate(range(base-7,top+1,-6)):
        box(x-4+i%2*4,y,4,2,INK)
        box(x-1+i%2*2,y-2,2,1,"66778b")


def trees():
    for index, (species,(w,h,tiers,sites)) in enumerate(GROWTH.items()):
        cx,base = w//2,h-7
        for n,season in enumerate(SEASONS):
            rng.seed(1111+index)
            new("tree/"+species+"_"+season,w,h)
            trunk(cx,base,base-26)
            for x,y,r in tiers:
                joint = cx+(x-cx)//2
                branch = (cx,base-12,joint,min(base-18,y+13),x,y)
                line(INK,*branch,width=5)
                line("e7e4d2" if species=="birch" else "aa5737",*branch,width=2)
            if species=="birch":
                white_bark(cx,base,32)
            pal = COLORS[FOLIAGE[species][n]].split()
            if species=="cherry":
                for x,y in [(12,53),(17,55),(23,51),(58,52),(67,56),(71,51)]:
                    line(pal[0],x,36,x-1,y,width=3)
                    for v in range(36,y,3):
                        oval(x-1,v,2,2,pal[3+v%2])
            for j,(x,y,r) in enumerate(tiers):
                bough(x,y,r,pal,2+min(2,3*j//len(tiers)))
            if n==0 and species in ("peach","cherry","pear","mandarin"):
                tint = {"cherry":"fff6ec","peach":"ffe9b5","pear":"ffffff","mandarin":"fff8d5"}[species]
                for x,y in sites:
                    bloom(x-2,y-3,tint,"ffb24a")
                    bloom(x+3,y,tint,"ff8160")
            if n==3:
                for x,y,r in tiers:
                    oval(x-3,y-r//2-1,5,2,"e9f9fe")
                    box(x-7,y-r//2-2,6,2,"ffffff")
        new("yield/"+species,w,h)
        for x,y in sites:
            fruit(species,x,y)
        if species=="birch":
            for x,y in [(cx-3,65),(cx+3,75),(cx-3,82)]:
                line(INK,x,y,x+4,y+2,x+4,y+6,x-2,y+4,width=4)
                line("fff4be",x,y,x+4,y+2,x+4,y+6,x-2,y+4,width=2)
                box(x+2,y+3,3,2,"c28d58")
    new("yield/oak",72,90)
    for x,y in [(13,40),(21,30),(30,51),(35,18),(43,37),(57,43),(50,24)]:
        fruit("oak",x,y)
    for key,w,h,places in [("maple",78,86,[(37,63),(42,68)]),("pine",68,103,[(31,80),(36,85)])]:
        new("yield/"+key,w,h)
        for x,y in places:
            drop(x,y,3,"d05629" if key=="maple" else "e79021")
    for i, species in enumerate(list(GROWTH)+["apple","maple","pine","oak"]):
        new("young/"+species,34,44)
        shadow(17,39,9)
        line(INK,17,39,16,27,17,12,width=4)
        line("fff4d7" if species=="birch" else HONEY,16,38,16,24)
        colors = COLORS[FOLIAGE.get(species,("green",))[0]].split()
        if species in LEAVES:
            colors = LEAVES[species][0].split()
        if species=="maple":
            colors = LEAVES["maple"][2].split()
        for j,(x,y) in enumerate([(10,24),(23,18+i%4),(15+i%5,10)]):
            if species=="pine":
                y,r = 27-7*j,12-3*j
                poly(INK,17,y-11,17-r,y,17,y+3,17+r,y)
                poly(colors[3+j],17,y-9,19-r,y,17,y+1,15+r,y)
                continue
            y -= (i%3)*2 if j!=2 else 0
            line(INK,16,29-j*6,x,y,width=2)
            oval(x,y,6,5,colors[0])
            oval(x,y-1,5,3,colors[2+j])
            box(x-3,y-4,4,2,colors[5])
            box(x+1,y-2,2,2,colors[4])


def drop(x,y,r,color):
    for d,t in [(r,INK),(r-1,color)]:
        poly(t,x,y-d-2,x-d,y+1,x+d,y+1)
        oval(x,y+1,d,d,t)
    box(x-1,y,2,2,"fff9ac")
    box(x,y+3,1,1,HONEY)


def fruit(kind,x,y):
    line(INK,x,y-5,x,y-2,width=2)
    box(x,y-5,3,1,"c1df45")
    if kind=="cherry":
        for d in [-2,2]:
            line(INK,x,y-4,x+d,y)
            oval(x+d,y,2,2,INK)
            oval(x+d,y,1,1,"ee203a")
            box(x+d-1,y-1,1,1,"ffeaa7")
        return
    if kind=="oak":
        oval(x,y,2,3,INK)
        oval(x,y,1,2,"fbaf46")
        box(x-3,y-3,7,2,INK)
        box(x-2,y-3,5,1,"b96a2f")
        return
    if kind=="chestnut":
        for i in range(8):
            line("503731",x,y,x+round(5*cos(i*tau/8)),y+round(5*sin(i*tau/8)),width=2)
        oval(x,y,3,3,"dfaf41")
        oval(x,y+1,2,2,"8d3c29")
        box(x-1,y,2,1,"ffdc83")
        return
    low,light = {"peach":("e85461","ffab86"),"pear":("ea8a19","ffde47"),
                 "mandarin":("d14d14","ff8a0f")}[kind]
    if kind=="pear":
        oval(x,y-2,2,3,INK)
        oval(x,y-2,1,2,light)
        y += 1
    oval(x,y,4,4,INK)
    oval(x,y,3,3,low)
    oval(x-1,y-1,2,2,light)
    box(x-2,y-2,2,1,"fffab9")


def icon(key):
    new("item/"+key,24,24)
    shadow(11,20,8)


def eye(x,y):
    oval(x,y,1,1,INK)
    box(x-1,y-1,1,1,"ffffff")


def fish_icons():
    # Body height, back, scales, fins. Heads face into the current.
    fish = {
        "crucian": (6,"547083","b4d1ca","729398"),
        "reed_carp": (6,"ae5f35","ffc44c","e94427"),
        "brook_trout": (4,"366d5a","93ce87","ff8e4a"),
        "fall_salmon": (5,"8f3651","fc8060","cc3846"),
        "ice_smelt": (3,"6596d0","a9f7fb","cae9fe"),
        "rain_catfish": (5,"3b3b66","827aa7","525779"),
        "sardine": (3,"2a68ab","7fd5e6","33659d"),
        "flatfish": (7,"955737","dfa453","bb762d"),
        "mackerel": (4,"255887","50c3b7","2885b1"),
        "red_bream": (6,"bd3548","ff938f","ff584c"),
        "striped_tuna": (5,"274377","3a88bf","ffca34"),
        "firefin": (5,"a6183c","ff6834","ffdd41"),
    }
    for key,(r,dark,body,fin) in fish.items():
        icon(key)
        poly(INK,14,12,22,6,21,12,22,19)
        poly(fin,16,12,21,8,20,12,21,17)
        poly(INK,7,13-r,12,2 if key=="striped_tuna" else 8-r,15,13-r)
        poly(fin,9,13-r,12,10-r,14,13-r)
        if key in ("red_bream","firefin"):
            for j in range(5):
                line(INK,7+2*j,11,8+2*j,4+j%2,width=2)
                box(7+2*j,5+j%2,1,3,fin)
        oval(10,12,8,r+1,INK)
        oval(10,12,7,r,dark)
        oval(10,13,7,r-1,body)
        if key!="flatfish":
            line("ffeec3",5,10+r,8,11+r,13,11+r,16,10+r)
        box(6,13-r,5,1,"fbffdd")
        if key=="mackerel":
            for j in [9,12,15]:
                line(INK,j,9,j+1,10,j,11)
        elif key in ("brook_trout","flatfish","reed_carp","red_bream"):
            for x,y in [(10,10),(11,12),(13,11),(14,13),(15,10)]:
                box(x,y,2,1,"ff5f35" if key=="brook_trout" else dark)
        elif key in ("sardine","fall_salmon","striped_tuna","firefin","ice_smelt"):
            line(fin,6,13,11,12,17,12,width=2)
            box(12,11,4,1,"fff598")
        if key=="rain_catfish":
            line(INK,4,14,1,15,1,19)
            line(INK,5,15,4,17,7,20)
        else:
            line(dark,8,11,7,14,9,15)
        if key=="flatfish":
            eye(8,9)
        poly(INK,9,14,14,13,12,17)
        box(11,14,2,1,fin)
        eye(5,11)
    for key,dark,light in [("river_eel","396c67","9fd582"),("glass_eel","6972be","9dfbff"),
                           ("pond_loach","9f603a","fbc767")]:
        icon(key)
        curve = (5,8,10,6,16,7,18,10,17,13,9,14,7,17,10,19,17,19,21,16)
        for w,col in [(6,INK),(4,dark),(2,light)]:
            line(col,*curve,width=w)
        oval(6,8,4,3,INK)
        oval(6,8,3,2,light)
        eye(4,8)
        for x,y in [(11,5),(14,6),(17,8),(12,13),(10,14)]:
            box(x,y,1,2,"ffffff" if key=="glass_eel" else INK)
        if key=="pond_loach":
            line(INK,4,9,2,13)
            line(INK,5,10,5,13)


def shellfish():
    for key,back,lit in [("mitten_crab","86602e","d69f46"),("blue_crab","2a5da6","56c7ef"),
                         ("rock_lobster","b92b39","ff6342")]:
        icon(key)
        lobster = key=="rock_lobster"
        if lobster:
            line(INK,10,10,10,5,6,1)
            line(INK,13,9,14,4,17,1)
            for y in (20,17,15):
                r = 4 if y==20 else 3
                oval(12,y,r,2,INK)
                oval(12,y,r-1,1,back)
                box(10,y-1,3,1,lit)
        for s in (-1,1):
            for j in range(3):
                path = (12+s*4,12+j,12+s*(9-j),12+j*2,12+s*(10-j),14+j*3)
                line(INK,*path,width=3)
                line(lit,*path)
            x = 12+s*8
            line(INK,x,8,12+s*4,12,width=4)
            oval(x,6,3,4,INK)
            oval(x,6,2,3,back)
            line(lit,x-1,4,x-1,7,x+1,8)
            line(INK,x,2,x+s,5,x+2*s,5)
            if key=="mitten_crab":
                box(x-2,7,5,2,"58362a")
        w = 5 if lobster else 7
        oval(12,12,w,5,INK)
        oval(12,12,w-1,4,back)
        oval(12,11,w-2,3,lit)
        box(10,10,3,1,"ffecb2")
        for x in (9,15):
            eye(x,8)
            box(x,13,2,1,"ffdb76")
    for key,back,lit in [("river_prawn","45717a","86d0c5"),("tiger_prawn","bc4730","ff9465"),
                         ("cave_shrimp","8066b8","e7b7ee")]:
        icon(key)
        line(INK,7,8,4,5,1,6)
        line(INK,9,6,7,3,3,2)
        poly(INK,13,17,6,14,7,21,11,22)
        poly(lit,12,18,7,16,9,20)
        for i in range(4):
            line(INK,9+i*2,10,8+i*2,13,5+i*2,15)
        for x,y,r in [(14,17,2),(17,15,3),(18,11,3),(16,8,4),(12,7,4),(8,8,4)]:
            oval(x,y,r,r,INK)
            oval(x,y,r-1,r-1,back)
            oval(x,y-1,r-2,r-2,lit)
            box(x-1,y-r+1,2,1,"ffeed2")
        eye(6,8)
    for key,back,lit in [("moon_squid","b366b5","f1bafa"),("little_octopus","ac365b","ff7767")]:
        icon(key)
        for x in (5,9,14,18):
            path = (12,12,x,16,x-1,19,x+1,20,x+2,18)
            line(INK,*path,width=4)
            line(lit,*path,width=2)
        if key=="moon_squid":
            poly(INK,12,1,21,10,17,11,17,16,7,16,7,11,3,10)
            poly(back,12,3,19,9,16,10,16,15,8,15,8,10,5,9)
            poly(lit,12,4,15,9,15,14,9,14,9,9)
            box(11,7,2,3,"fffdb8")
        else:
            oval(12,9,7,7,INK)
            oval(12,9,6,6,back)
            oval(11,8,5,5,lit)
            box(8,5,4,2,"ffdda9")
            box(15,7,2,2,back)
        eye(9,12)
        eye(15,12)
    icon("pond_snail")
    oval(12,17,9,4,INK)
    oval(12,17,8,2,"f7c264")
    for j,(x,y,col) in enumerate([(12,10,INK),(12,10,"729451"),(12,10,"344b3c"),
                                  (11,10,"dae971"),(12,10,"4f663e"),(13,10,"9abd50")]):
        oval(x,y,8-j,8-j,col)
    box(7,6,4,1,"fffdc4")
    icon("oyster")
    for x,y,r in [(9,10,7),(15,14,7)]:
        oval(x,y,r,r+1,INK)
        oval(x,y,r-1,r,"7496ad")
        oval(x-1,y-1,r-2,r-1,"e0ede9")
        oval(x,y,r-3,r-2,"835c61")
        oval(x,y-1,r-4,r-3,"ffce7e")
        box(x-2,y-4,3,2,"ffffed")
    icon("sea_urchin")
    for i in range(21):
        a = i*tau/21
        line(INK,12,12,12+round(10*cos(a)),12+round(10*sin(a)),width=2)
    oval(12,12,7,7,INK)
    oval(12,12,6,6,"592c85")
    for i in range(12):
        a = i*tau/12
        line("ab62dd",11,11,11+round(6*cos(a)),11+round(6*sin(a)))
    oval(11,10,3,3,"7737b3")
    box(9,8,3,2,"efaffb")


def gear():
    for placed in (False,True):
        if placed:
            new("prop/crab_pot")
        else:
            icon("crab_pot")
        x,y,r = (15,20,13) if placed else (11,14,10)
        poly(INK,x-r,y,x-r+5,y-7,x+r-5,y-7,x+r,y,x+r,y+5,x-r,y+5)
        box(x-r+1,y,r*2-1,4,"457072")
        for u in range(x-r+2,x+r,4):
            line("deaa64",u,y+4,u-1,y,max(x-r+6,min(u+1,x+r-5)),y-6)
        for v in (y-6,y-3,y):
            w = r-1-(y-v)//2
            box(x-w,v,w*2+1,1,"f9cb74")
        box(x-r+1,y+4,r*2-1,1,"bc6742")
        oval(x,y-4,5,3,INK)
        oval(x,y-4,4,2,"5b9590")
        oval(x,y-4,3,1,"19313c")
        fx,fy = (24,5) if placed else (18,4)
        line(INK,fx,fy,x+5,y-6,width=3)
        line("fff3a0",fx,fy,x+5,y-6)
        oval(fx,fy,4,4,INK)
        oval(fx,fy,3,3,"ff4832")
        box(fx-3,fy,7,2,"fff0cc")
        box(fx-2,fy-2,2,1,"fff58b")
    icon("fish_bait")
    for x,y in [(14,9),(8,15),(16,16)]:
        oval(x,y,5,5,INK)
        oval(x,y,4,4,"b93e52")
        oval(x-1,y-1,3,3,"ef754e")
        box(x-2,y-2,2,2,"ffe990")
        box(x+2,y,1,2,"ffa664")
    poly("386437",11,9,4,7,2,2,9,3)
    line("adce44",4,3,10,7,width=2)
    icon("cast_net")
    poly(INK,10,4,14,4,22,18,12,21,1,18)
    poly("64838b",11,6,13,6,20,17,12,19,3,17)
    for x in range(3,22,4):
        line("ffe2a0",11,5,x,18)
        oval(x,18-abs(11-x)//6,2,2,INK)
        box(x-1,17-abs(11-x)//6,2,2,"a9c4c6")
    for y in (10,13,16):
        r = y-8
        line("fff3cf",12-r,y,12,y+1,12+r,y)
    oval(12,4,4,3,INK)
    oval(12,4,3,2,"fda542")
    box(11,3,3,2,INK)
    icon("hardwood_rod")
    line(INK,3,21,10,11,16,5,21,3,width=4)
    line("c77c46",3,21,10,11,16,5,21,3,width=2)
    line("ffd16a",4,18,10,10,17,4)
    line(INK,21,3,19,17,17,19,15,17)
    oval(18,13,3,4,INK)
    oval(18,13,2,3,"ef513a")
    box(16,13,5,2,"fff5d8")
    oval(10,16,4,4,INK)
    oval(10,16,3,3,"4e8796")
    oval(10,16,1,1,"ffeba0")


def leaf(x,y):
    poly("294b37",x,y,x+4,y-5,x+10,y-5,x+7,y-1)
    line("afd93c",x+2,y-1,x+6,y-4,x+8,y-4)


def orchard():
    for key,base,hi in [("peach","c3375b","ff957a"),("pear","ca6f15","ffdd55"),
                        ("mandarin","db4b20","ff9216"),("chestnut","733228","b95f35"),
                        ("acorn","a54c27","ffac4c")]:
        icon(key)
        w,h = (6,8) if key=="acorn" else (8,6) if key=="pear" else (8,7)
        y = 15 if key=="pear" else 14
        line(INK,12,9,10,3,width=3)
        leaf(11,7)
        if key=="pear":
            oval(12,10,5,6,INK)
            oval(12,10,4,5,hi)
        oval(12,y,w,h,INK)
        oval(12,y,w-1,h-1,base)
        oval(11,y-1,w-2,h-2,hi)
        box(7 if w==8 else 9,y-4,3,2,"fff4b4")
        if key=="peach":
            line("e75761",13,8,15,13,14,17,12,20)
            oval(9,8,2,1,"ffba8f")
        elif key=="acorn":
            oval(12,8,7,4,INK)
            oval(12,8,6,3,"804229")
            for x in [7,10,13,16]:
                box(x,7,2,2,HONEY)
        elif key=="chestnut":
            oval(12,18,6,2,"e89d50")
            poly(hi,10,8,12,4,14,8)
    icon("wild_cherry")
    line(INK,7,15,13,3,17,14,width=2)
    leaf(12,6)
    for x,y in [(7,14),(16,16)]:
        oval(x,y,5,5,INK)
        oval(x,y,4,4,"ac1941")
        oval(x-1,y-1,3,3,"fa2632")
        box(x-2,y-3,2,2,"ffefbc")
    icon("pine_cone")
    oval(12,12,7,10,INK)
    for j in range(5):
        for x in range(8+j%2*2,17,4):
            if j in (0,4) and x!=12:
                continue
            y = 4+3*j
            oval(x,y+1,3,3,INK)
            oval(x,y,2,2,"a95329")
            box(x-1,y-1,3,1,"ffb662")
    icon("maple_key")
    for s in (-1,1):
        poly(INK,12,5,12+s*8,11,12+s*10,19,12+s*6,21,12,9)
        poly("ec6d37",12,6,12+s*7,12,12+s*9,18,12+s*6,19,12,8)
        line("ffcb51",12,6,12+s*7,18)
        oval(12+s*2,6,3,3,INK)
        oval(12+s*2,6,2,2,"fda541")
    for i,(key,col) in enumerate([("birch_seed","ddbd89"),("apple_seed","b55231"),
                                  ("cherry_pit","df9273"),("peach_pit","cc7636"),
                                  ("pear_seed","b5a049"),("chestnut_seed","9f4a26"),
                                  ("mandarin_seed","ffce74")]):
        icon(key)
        leaf(10,8)
        for x,y in ([(12,14)] if i in (3,5) else [(6,15),(12,11),(17,17)]):
            r = 6 if i in (3,5) else 4 if i in (2,6) else 3
            oval(x,y,r,r+1,INK)
            oval(x,y,r-1,r,col)
            line("ffe7a8",x-1,y-r+1,x-r+2,y-1,x-r+2,y+1)
            if i==3:
                line("80442a",x+1,y-4,x-1,y,x+2,y+3)
        box(4,6,4,2,["ece3c8","ff3124","cf1d52","ffa481","ffe157","a46c38","ff991f"][i])
    icon("pine_resin")
    drop(11,11,8,"eca024")
    drop(18,16,4,"f57e19")
    box(7,8,3,3,"fff696")
    icon("maple_sap")
    oval(12,14,8,8,INK)
    oval(12,14,7,7,"b2e3e0")
    oval(12,15,6,5,"d05320")
    oval(12,13,6,2,"ffa62e")
    box(8,3,9,5,INK)
    box(9,4,7,3,"db8944")
    box(8,7,9,1,"f0fcff")
    box(7,11,2,5,"fffddd")
    for k,c1,c2,c3 in [("birch_bark","97817c","f2dfae","ffffe6"),
                       ("hardwood","672c2b","a64a24","e17831")]:
        icon(k)
        for x,y in [(4,12),(9,18)]:
            line(INK,x,y,x+10,y-8,width=10)
            line(c1,x,y,x+10,y-8,width=8)
            line(c2,x-2,y-2,x+8,y-10,width=4)
            line(c3,x-1,y-2,x+8,y-10)
            oval(x+1,y,4,4,INK)
            oval(x+1,y,3,3,c3)
            oval(x+1,y,1,1,INK if k=="birch_bark" else c1)
            if k=="birch_bark":
                line(INK,x+4,y-6,x+6,y-4)
                line(INK,x+7,y-8,x+8,y-7)


def meals():
    for key,soup,main in [
            ("toasted_acorn","f8c791","a05729"),("maple_chestnut","e29029","973a21"),
            ("honey_pear","e98d23","fff5a1"),("carp_broth","f6d9ac","80aaad"),
            ("prawn_rice","fffad5","fc7c3f"),("citrus_crab","f5aa36","db321f"),
            ("garlic_oyster","99bdaf","fff1b3"),("lobster_feast","fea53d","f74219"),
            ("ember_stew","ca2e22","ff9429")]:
        icon(key)
        oval(12,14,10,7,INK)
        oval(12,14,9,6,"4d7895")
        oval(12,12,10,5,INK)
        oval(12,12,9,4,"f2ffff")
        oval(12,12,8,3,soup)
        for x,y in [(8,10),(14,9),(12,12),(17,12)]:
            oval(x,y,3,3,INK)
            oval(x,y,2,2,main)
            box(x-1,y-1,2,1,"ffec91")
        if key in ("citrus_crab","lobster_feast"):
            for x in (5,19):
                oval(x,8,3,4,INK)
                oval(x,8,2,3,main)
                box(x-1,5,1,3,INK)
        else:
            for x in (8,14):
                line("f4f1da",x,5,x+1,3,x,1,width=2)
        for x,y in [(10,8),(7,13),(14,11)]:
            box(x,y,2,2,"78b62a" if key!="ember_stew" else "70e6ee")
        box(9,18,6,1,"e3e9be")
    for key in ("trout_smoke","sardine_skewer"):
        icon(key)
        line(INK,3,20,20,3,width=3)
        line(HONEY,3,20,20,3)
        for x,y in ([(12,12)] if key=="trout_smoke" else [(9,15),(15,8)]):
            w = 7 if key=="trout_smoke" else 5
            poly(INK,x+w-2,y,x+w+3,y-4,x+w+3,y+4)
            oval(x,y,w,4,INK)
            oval(x,y,w-1,3,"d65f21")
            line("ffb544",x-w+2,y-1,x+w-2,y-1,width=2)
            for k in (-2,1,4):
                line(INK,x+k,y-1,x+k-1,y+1)
    icon("cherry_peach")
    poly(INK,4,6,20,6,17,21,7,21)
    poly("ffffdc",6,7,18,7,16,20,8,20)
    poly("f35658",7,10,17,10,15,19,9,19)
    box(9,11,2,5,"ffb675")
    line(INK,13,12,16,3,21,2,width=2)
    oval(7,6,4,4,INK)
    oval(7,6,3,3,"ff754c")
    box(5,5,2,1,"ffe578")


if __name__ == "__main__":
    trees()
    fish_icons()
    shellfish()
    gear()
    orchard()
    meals()
    write_atlas("woodland",width=896)
