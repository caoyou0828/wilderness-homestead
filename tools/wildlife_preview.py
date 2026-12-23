"""从像素画绘制函数直接生成手册动图。用于慢放对照关键帧，不依赖或启动游戏。"""
from pathlib import Path
from random import Random
from math import sin, pi
from PIL import Image, ImageDraw, ImageFont
import pixel_art as P
import wildlife_art as side
import wildlife_turns_art as other
from animal_sprites import auto_outline

OUT = Path(__file__).resolve().parents[1] / "docs" / "animal-preview" / "wildlife.gif"
PANELS = [
    ("wolf", "荒原狼", "扑咬", 0, other.mammal),
    ("bear", "棕熊", "横扫", 1, other.mammal),
    ("crab", "矿岩蟹", "合钳", 2, other.legs),
    ("web", "毒蛛", "抛网", 1, other.legs),
    ("rock_boar", "矿区野猪", "冲锋", 2, other.mammal),
    ("bat", "幽影蝠", "俯冲", 2, None),
    ("scorpion", "赤晶蝎", "尾刺", 3, other.legs),
    ("snapper", "潮痕鳄龟", "探颈", 4, other.turtle),
]
PALETTES = [
    ("203246","364451","213c42","587451","90a961"),
    ("173b3d","30604f","203f3a","47744e","7da34a"),
    ("272337","524264","392e4c","6c6174","a09086"),
    ("402334","673345","452a39","83514c","d5814f"),
    ("2a4e67","5794a4","346a85","ae875e","e9bb77"),
]
CARD_W, CARD_H = 88, 72
S = 3


def font(size):
    for path in ("msyhbd.ttc", "NotoSansCJK-Bold.ttc", "/System/Library/Fonts/PingFang.ttc"):
        try:
            return ImageFont.truetype(path,size)
        except OSError:
            pass
    raise FileNotFoundError("请安装微软雅黑或 Noto Sans CJK")


def landscape(zone):
    scene = Image.new("RGB",(CARD_W,CARD_H),"#151f2a")
    d = ImageDraw.Draw(scene)
    sky, ridge, shade, ground, rim = ["#"+c for c in PALETTES[zone]]
    rng = Random(zone+173)
    d.rectangle((1,1,86,70),fill=sky)
    for _ in range(15):
        d.point((rng.randrange(3,85),rng.randrange(3,33)),fill=ridge)
    if zone==4:
        d.rectangle((1,25,86,39),fill=ridge)
        d.rectangle((1,30,86,38),fill=shade)
        for x in range(3,84,9):
            d.line((x,36,x+3,36),fill="#95d4c7")
    else:
        for i in range(11):
            x = 5+i*8
            y = rng.randrange(6,28)
            if zone<=1:
                d.rectangle((x-1,y+6,x+1,40),fill=ridge)
                for off in (0,6,12):
                    d.polygon([(x,y+off),(x-6,y+12+off),(x+6,y+12+off)],fill=ridge)
            else:
                d.polygon([(x-10,40),(x-1,y),(x+4,y-1),(x+12,40)],fill=ridge)
                d.polygon([(x+2,y+1),(x+4,y),(x+12,40),(x,40)],fill=shade)
        for i in range(13):
            x = 5+i*7
            d.ellipse((x-7,rng.randrange(23,34),x+7,42),fill=shade)
    d.rectangle((1,38,86,70),fill=ground)
    d.line((1,38,86,38),fill=rim)
    for _ in range(53):
        x,y = rng.randrange(3,84),rng.randrange(40,69)
        d.line((x,y,x+rng.randrange(1,4),y),fill=rng.choice([shade,rim]))
    d.rectangle((0,0,87,71),outline="#16222b")
    d.rectangle((1,1,86,12),fill=shade)
    return scene


def panel(entry,f,front):
    kind, name, move, zone, facing = entry
    scene = landscape(zone)
    use_front = front and facing
    pic = P.new("preview",84,82)
    if use_front:
        facing(kind,f,True)
    else:
        side.STRIKES[kind](kind,f,36,54)
    auto_outline(pic)
    x,y = 44,49
    if kind=="bear":
        y=58
    if kind=="scorpion":
        y=45 if use_front else 55
    if kind=="bat":
        y=56
    d = ImageDraw.Draw(scene)
    d.ellipse((x-15,y-3,x+15,y+3),fill="#242233")
    if not use_front:
        x += -4 + round(8*side.THRUST[f])
        if kind=="scorpion":
            x -= 5
    if kind=="bat":
        y -= (5,7,8,7,2,0,1,3,4)[f]
    if kind=="wolf":
        y -= (0,0,0,5,9,4,0,0,0)[f]
    scene.paste(pic,(x-36,y-54),pic)
    scene = scene.resize((CARD_W*S,CARD_H*S),Image.Resampling.NEAREST)
    d = ImageDraw.Draw(scene)
    d.text((15,17),name,font=font(19),anchor="lm",fill="#fff2d6")
    d.text((CARD_W*S-15,17),move,font=font(17),anchor="rm",fill="#ffd385")
    return scene


def render(f, front):
    out = Image.new("RGB",(4*CARD_W*S+30,2*CARD_H*S+80),"#16222b")
    d = ImageDraw.Draw(out)
    d.text((18,30),"荒野动物   /   攻击动作慢放",font=font(25),fill="#ffe7bb",anchor="lm")
    d.text((380,31),"正面" if front else "侧面",font=font(18),fill="#9ac9bf",anchor="lm")
    for i,text in enumerate(("蓄力","出招","收招")):
        x = 724+i*117
        active = i==(0 if f<3 else 1 if f<7 else 2)
        d.text((x+50,26),text,font=font(18),fill="#ffc25a" if active else "#91a4aa",anchor="mm")
        d.rectangle((x,44,x+100,48),fill="#ffc25a" if active else "#385054")
    for i,entry in enumerate(PANELS):
        out.paste(panel(entry,f,front),(12+i%4*(CARD_W*S+2),64+i//4*(CARD_H*S+2)))
    return out.quantize(colors=256,method=Image.Quantize.MEDIANCUT,dither=Image.Dither.NONE)


if __name__ == "__main__":
    frames = [render(f,front) for front in [False,True] for f in range(9)]
    frames[0].save(OUT,save_all=True,append_images=frames[1:],loop=0,
                   duration=[210,260,380,145,155,165,150,270,410]*2,disposal=2)
