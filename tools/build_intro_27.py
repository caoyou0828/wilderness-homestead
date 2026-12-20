"""Package all 27 storybook pixel-art prologue illustrations and build the standalone mini-movie player.

Outputs (completely outside game/ so existing game files stay untouched):
  docs/intro-27/shot_01.png .. shot_27.png   (960x540 crisp 16:9 PNGs)
  docs/intro-27/storyboard.json              (27-shot metadata & timing manifest)
  docs/intro-27/watch_prologue_27.html       (60fps auto-play cinema player with Web Audio cues)
"""
from __future__ import annotations

import json
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
OUT_DIR = ROOT / "docs" / "intro-27"
BRAIN = Path(r"C:\Users\35361\.gemini\antigravity\brain\22b1d9bb-acbe-4438-b7db-03bad801ba8f")

SHOTS = [
    # 第一章 · 离港与海难（现实的起点）
    {
        "id": 1, "chapter_idx": 0, "chapter": "第一章 · 离港与海难", "title": "霓虹倦夜",
        "src": "shot_01_weary_night_under_neon_1797674078288.jpg",
        "bg": "#111826", "accent": "#90caf9", "fx": "rain", "sfx": "soft", "dur": 4.2,
        "pan": [[-1.5, 0.0], [1.5, -1.0]],
        "text": "城市从不肯熄灯。雨夜里，我买下了一张没有归期的船票。",
    },
    {
        "id": 2, "chapter_idx": 0, "chapter": "第一章 · 离港与海难", "title": "驶离海港",
        "src": "farewell_to_neon_card1_1797674075760.jpg" if (BRAIN / "farewell_to_neon_card1_1797674075760.jpg").exists() else "farewell_to_neon_card1_1797607435760.jpg",
        "bg": "#141b29", "accent": "#90caf9", "fx": "harbor", "sfx": "soft", "dur": 3.8,
        "pan": [[1.5, 0.0], [-1.8, -0.6]],
        "text": "客船缓缓离岸。身后喧嚣的霓虹，终于缩成天际一点微光。",
    },
    {
        "id": 3, "chapter_idx": 0, "chapter": "第一章 · 离港与海难", "title": "无风死海",
        "src": "shot03_windless_night_compass_v2_1797674108913.jpg",
        "bg": "#161029", "accent": "#ce93d8", "fx": "violet_mist", "sfx": "ominous", "dur": 4.2,
        "pan": [[-1.0, 0.6], [1.4, -0.8]],
        "text": "第三夜，风停了。暗紫海雾悄然漫上甲板，罗盘在我掌心失控打转。",
    },
    {
        "id": 4, "chapter_idx": 0, "chapter": "第一章 · 离港与海难", "title": "紫汐漩涡",
        "src": "night_of_the_violet_tide_1797607435495.jpg",
        "bg": "#170c26", "accent": "#e0a3ff", "fx": "vortex", "sfx": "storm", "dur": 4.0,
        "pan": [[1.2, 0.8], [-1.5, -1.0]],
        "text": "海面骤然裂开无名漩涡——船体折断，我紧抱浮木坠入惊涛。",
    },
    {
        "id": 5, "chapter_idx": 0, "chapter": "第一章 · 离港与海难", "title": "坠入深眠",
        "src": "shot_05_sinking_into_the_dream_1797674072049.jpg",
        "bg": "#121029", "accent": "#ffd580", "fx": "dream_sink", "sfx": "dream", "dur": 4.4,
        "pan": [[0.0, -1.5], [0.0, 1.5]],
        "text": "寒潮没过呼吸，深海之下却浮起暖金微光。我坠入了一场漫长的梦。",
    },
    # 第二章 · 梦中荒岛安家
    {
        "id": 6, "chapter_idx": 1, "chapter": "第二章 · 梦中荒岛安家", "title": "梦中绿洲",
        "src": "shot06_dream_oasis_violet_stall_1797675109264.jpg",
        "bg": "#211926", "accent": "#d8b4fe", "fx": "dawn", "sfx": "chime", "dur": 4.2,
        "pan": [[-1.6, 0.4], [1.6, -0.6]],
        "text": "潮水将我托上翠绿海岸。岸坡尽头，紫雾轻绕，一座挂着风铃的无人商亭静候来客。",
    },
    {
        "id": 7, "chapter_idx": 1, "chapter": "第二章 · 梦中荒岛安家", "title": "耕作与炊烟",
        "src": "shot_07_harvest_and_hearth_1797674080373.jpg",
        "bg": "#242214", "accent": "#ffe082", "fx": "dawn", "sfx": "soft", "dur": 3.6,
        "pan": [[1.4, 0.5], [-1.4, -0.5]],
        "text": "翻土、播种、候雨收成。一锅热腾腾的灶火炊烟，安顿了我漂泊的身心。",
    },
    {
        "id": 8, "chapter_idx": 1, "chapter": "第二章 · 梦中荒岛安家", "title": "牧场与炉火",
        "src": "shot08_cozy_farmhouse_firelight_1797674079174.jpg",
        "bg": "#1c1521", "accent": "#ffbe6b", "fx": "embers", "sfx": "warm", "dur": 3.8,
        "pan": [[-1.2, 0.4], [1.2, -0.4]],
        "text": "暖灯亮起，牛羊入栏。庭院的篝火彻夜未熄，将林外紫雾挡在梦境之外。",
    },
    {
        "id": 9, "chapter_idx": 1, "chapter": "第二章 · 梦中荒岛安家", "title": "修船出海",
        "src": "shot_09_setting_sail_home_1797674085171.jpg",
        "bg": "#152530", "accent": "#80deea", "fx": "horizon", "sfx": "sail", "dur": 3.8,
        "pan": [[-1.4, 0.2], [1.6, -0.5]],
        "text": "可思念终究漫过海岸。我修好旧船，升起白帆——我想回家。",
    },
    # 第三章 · 梦中群岛激战与远域奇观
    {
        "id": 10, "chapter_idx": 2, "chapter": "第三章 · 梦中群岛激战", "title": "冲破雾墙",
        "src": "shot10_mist_wall_pixelart_1797674109073.jpg",
        "bg": "#122633", "accent": "#a5d6a7", "fx": "horizon", "sfx": "wonder", "dur": 4.4,
        "pan": [[0.0, 1.0], [0.0, -1.2]],
        "text": "劈开雾墙的刹那，群岛铺展天际——极远处，火山与云端浮岛若隐若现。",
    },
    {
        "id": 11, "chapter_idx": 2, "chapter": "第三章 · 梦中群岛激战", "title": "炽沙遗屿",
        "src": "shot_11_scorching_sands_isle_1797674101762.jpg",
        "bg": "#2b1e12", "accent": "#ffcc80", "fx": "sand", "sfx": "soft", "dur": 3.4,
        "pan": [[-1.5, 0.5], [1.5, -0.5]],
        "text": "南方的风卷着滚烫黄沙。残破神庙之外，熔岩火山正吐出赤红烟柱。",
    },
    {
        "id": 12, "chapter_idx": 2, "chapter": "第三章 · 梦中群岛激战", "title": "沙海交锋",
        "src": "battle_on_the_burning_sands_pixel_1797674130391.jpg",
        "bg": "#2e1c0e", "accent": "#ffd54f", "fx": "battle_gold", "sfx": "clash", "dur": 3.2,
        "pan": [[-1.8, 0.0], [1.8, -0.4]],
        "text": "沙岩魔像苏醒，巨蝎伏沙而起。我孤身挥剑，斩开漫天黄沙！",
    },
    {
        "id": 13, "chapter_idx": 2, "chapter": "第三章 · 梦中群岛激战", "title": "霜冠雪岭",
        "src": "frostcrown_snow_peaks_1797674102099.jpg",
        "bg": "#111b2b", "accent": "#80d8ff", "fx": "snow", "sfx": "chime", "dur": 3.6,
        "pan": [[1.4, 0.6], [-1.4, -0.8]],
        "text": "北境极光垂落冰峰。漫天飞雪之上，一座天空浮岛静悬云端。",
    },
    {
        "id": 14, "chapter_idx": 2, "chapter": "第三章 · 梦中群岛激战", "title": "冰崖死斗",
        "src": "shot14_duel_frozen_cliff_pixel_1797674124499.jpg",
        "bg": "#0e1a29", "accent": "#84ffff", "fx": "snow", "sfx": "clash", "dur": 3.2,
        "pan": [[1.6, 0.0], [-1.6, -0.5]],
        "text": "暴雪绝壁间，冰拳砸裂寒岩。我迎风闪身，与严寒正面相锋。",
    },
    {
        "id": 15, "chapter_idx": 2, "chapter": "第三章 · 梦中群岛激战", "title": "沉船泽国",
        "src": "shot_15_shipwreck_marsh_v3_1797674155636.jpg",
        "bg": "#0e211c", "accent": "#64ffda", "fx": "spores", "sfx": "ominous", "dur": 3.4,
        "pan": [[-1.2, 0.6], [1.2, -0.6]],
        "text": "东方雾泽堆满失事巨船。我提着一盏孤灯，照开幽绿毒瘴。",
    },
    {
        "id": 16, "chapter_idx": 2, "chapter": "第三章 · 梦中群岛激战", "title": "泽国突围",
        "src": "shot16_shipwreck_marsh_kraken_1797674139291.jpg",
        "bg": "#0f241a", "accent": "#ffb74d", "fx": "battle_gold", "sfx": "clash", "dur": 3.2,
        "pan": [[-1.6, 0.2], [1.6, -0.4]],
        "text": "腐朽甲板上，烈焰剑芒斩断海怪触须——最后一片归乡海图，终于入手！",
    },
    # 第四章 · 梦中亡灵之园与终局决战
    {
        "id": 17, "chapter_idx": 3, "chapter": "第四章 · 亡灵之园与终局决战", "title": "亡灵之园·海岸全景",
        "src": "shot17_shores_of_vast_undead_island_sailboat_1797674142259.jpg",
        "bg": "#180f26", "accent": "#ce93d8", "fx": "violet_mist", "sfx": "ominous", "dur": 4.2,
        "pan": [[-1.4, 0.6], [1.4, -0.8]],
        "text": "航路尽头，是辽阔的亡灵之园。幽灵游荡，骷髅与僵兵列阵，黑塔在远海火山与天岛间矗立。",
    },
    {
        "id": 18, "chapter_idx": 3, "chapter": "第四章 · 亡灵之园与终局决战", "title": "驰骋亡灵荒原",
        "src": "shot18_undead_warhorse_vs_legions_1797674133159.jpg",
        "bg": "#1a0e29", "accent": "#80d8ff", "fx": "battle_violet", "sfx": "clash", "dur": 3.8,
        "pan": [[-2.0, 0.2], [2.0, -0.2]],
        "text": "幽蓝魂火在蹄下燃起。我跨上亡灵战马，纵剑冲破战象与骸骨大军！",
    },
    {
        "id": 19, "chapter_idx": 3, "chapter": "第四章 · 亡灵之园与终局决战", "title": "幽灵古堡与巨魔",
        "src": "shot19_ghost_citadel_undead_troll_1797674130509.jpg",
        "bg": "#171126", "accent": "#ffb74d", "fx": "battle_gold", "sfx": "clash", "dur": 3.4,
        "pan": [[1.6, 0.4], [-1.6, -0.4]],
        "text": "苍白古堡幽影盘旋，亡灵巨魔挥柱砸落——我在碎石火光中灵巧反斩！",
    },
    {
        "id": 20, "chapter_idx": 3, "chapter": "第四章 · 亡灵之园与终局决战", "title": "驾驭紫云骨龙",
        "src": "shot20_riding_bone_dragon_1797674131353.jpg",
        "bg": "#160d2b", "accent": "#b388ff", "fx": "vortex", "sfx": "storm", "dur": 4.0,
        "pan": [[-1.8, 0.8], [1.8, -0.8]],
        "text": "雷云翻涌，星翼蔽空。我驾驭远古骨龙破云直上，扑向大灯塔之巅！",
    },
    {
        "id": 21, "chapter_idx": 3, "chapter": "第四章 · 亡灵之园与终局决战", "title": "亡灵君主·恶魔形态",
        "src": "shot_21_final_clash_demon_lord_1797674131576.jpg",
        "bg": "#1a0a24", "accent": "#ffab40", "fx": "boss_clash", "sfx": "boss", "dur": 4.6,
        "pan": [[-1.0, 0.4], [1.2, -0.4]],
        "text": "王座之上，黑翼遮天，紫雷贯地。而我举起的，是一缕不肯熄灭的人间烟火！",
    },
    {
        "id": 22, "chapter_idx": 3, "chapter": "第四章 · 亡灵之园与终局决战", "title": "重燃归乡灯塔",
        "src": "shot22_homecoming_lighthouse_pixel_1797674173760.jpg",
        "bg": "#1b1626", "accent": "#ffe082", "fx": "dawn", "sfx": "triumph", "dur": 4.2,
        "pan": [[0.8, 0.8], [-1.0, -0.8]],
        "text": "魔影化作漫天温柔紫星。百年灯塔重燃金光，一举劈开无尽风暴！",
    },
    {
        "id": 23, "chapter_idx": 3, "chapter": "第四章 · 亡灵之园与终局决战", "title": "乘风归乡",
        "src": "shot_23_sailing_home_golden_winds_1797674157665.jpg",
        "bg": "#261d17", "accent": "#ffcc80", "fx": "dawn", "sfx": "warm", "dur": 4.2,
        "pan": [[-1.2, 0.2], [1.4, -0.4]],
        "text": "夕阳铺满海面，帆船驶向熟悉的灯火港湾。“终于……回家了。”",
    },
    # 第五章 · 梦醒反转
    {
        "id": 24, "chapter_idx": 4, "chapter": "第五章 · 梦醒时刻", "title": "晨光碎梦",
        "src": "shot_24_shattering_of_the_dream_1797674151043.jpg",
        "bg": "#2b271e", "accent": "#fff59d", "fx": "shatter", "sfx": "shatter", "dur": 4.2,
        "pan": [[0.0, 0.0], [0.0, -0.8]],
        "text": "然而，港湾的温暖灯火却在晨光中悄然碎裂，化作耳畔轻柔的潮声……",
    },
    {
        "id": 25, "chapter_idx": 4, "chapter": "第五章 · 梦醒时刻", "title": "海边沙滩初醒",
        "src": "shot25_awakening_seaside_shore_1797675117778.jpg",
        "bg": "#1a2422", "accent": "#ffe082", "fx": "horizon", "sfx": "soft", "dur": 4.4,
        "pan": [[-1.2, 0.4], [1.2, -0.4]],
        "text": "潮水漫过脚踝，冰冷而真实。我湿透着撑起身子——原来千帆历尽，不过南柯一梦。",
    },
    # 第六章 · 真正的探险开始
    {
        "id": 26, "chapter_idx": 5, "chapter": "第六章 · 真正的探险开始", "title": "似曾相识的孤岛",
        "src": "shot_26_seaside_oasis_stall_1797675117473.jpg",
        "bg": "#1e1a26", "accent": "#d8b4fe", "fx": "dawn", "sfx": "chime", "dur": 4.6,
        "pan": [[-1.4, 0.4], [1.4, -0.4]],
        "text": "可当我顺着海岸抬起头——溪坡旁那座紫雾萦绕的风铃商亭，竟与梦里一模一样。",
    },
    {
        "id": 27, "chapter_idx": 5, "chapter": "第六章 · 真正的探险开始", "title": "真正的启程",
        "src": "shot27_real_adventure_begins_1797674159043.jpg",
        "bg": "#14242e", "accent": "#ffe082", "fx": "horizon", "sfx": "triumph", "dur": 5.0,
        "pan": [[0.0, 0.8], [0.0, -1.0]],
        "text": "旧码头仍在，雾海未散。我握紧行囊——既然梦已指路，那就亲自走一遭吧！",
    },
]

CHAPTERS = [
    {"idx": 0, "name_zh": "一·海难", "name_en": "I. Shipwreck", "start": 0},
    {"idx": 1, "name_zh": "二·安家", "name_en": "II. Homestead", "start": 5},
    {"idx": 2, "name_zh": "三·群岛战", "name_en": "III. Isles", "start": 9},
    {"idx": 3, "name_zh": "四·亡灵岛", "name_en": "IV. Undead", "start": 16},
    {"idx": 4, "name_zh": "五·梦醒", "name_en": "V. Awakening", "start": 23},
    {"idx": 5, "name_zh": "六·启程", "name_en": "VI. Journey", "start": 25},
]

EN_META = {
    1:  ("Chapter I · Departure & Shipwreck", "Weary Night Under Neon", "intro_voyage"),
    2:  ("Chapter I · Departure & Shipwreck", "Leaving the Harbor", "intro_voyage"),
    3:  ("Chapter I · Departure & Shipwreck", "Windless Night", "intro_voyage"),
    4:  ("Chapter I · Departure & Shipwreck", "The Violet Vortex", "intro_storm"),
    5:  ("Chapter I · Departure & Shipwreck", "Sinking into the Dream", "intro_storm"),
    6:  ("Chapter II · Homestead in the Dream", "Emerald Shore & Violet Stall", "intro_oasis"),
    7:  ("Chapter II · Homestead in the Dream", "Harvest & Hearth", "intro_oasis"),
    8:  ("Chapter II · Homestead in the Dream", "Cabin, Pasture & Campfire", "intro_oasis"),
    9:  ("Chapter II · Homestead in the Dream", "Setting Sail for Home", "intro_oasis"),
    10: ("Chapter III · Trials of the Archipelago", "Beyond the Mist Wall", "intro_oasis"),
    11: ("Chapter III · Trials of the Archipelago", "Scorching Sands Isle", "intro_battle"),
    12: ("Chapter III · Trials of the Archipelago", "Battle on Burning Sands", "intro_battle"),
    13: ("Chapter III · Trials of the Archipelago", "Frostcrown Snow Peaks", "intro_battle"),
    14: ("Chapter III · Trials of the Archipelago", "Duel on Frozen Cliffs", "intro_battle"),
    15: ("Chapter III · Trials of the Archipelago", "Shipwreck Marsh", "intro_battle"),
    16: ("Chapter III · Trials of the Archipelago", "Kraken of the Marsh", "intro_battle"),
    17: ("Chapter IV · The Undead Realm", "Shores of the Undead Isle", "intro_battle"),
    18: ("Chapter IV · The Undead Realm", "Charge of the Soul Warhorse", "intro_battle"),
    19: ("Chapter IV · The Undead Realm", "Ghost Citadel & Undead Troll", "intro_battle"),
    20: ("Chapter IV · The Undead Realm", "Riding the Ancient Bone Dragon", "intro_battle"),
    21: ("Chapter IV · The Undead Realm", "The Undead Lord (Demon Form)", "intro_battle"),
    22: ("Chapter IV · The Undead Realm", "Rekindling the Great Lighthouse", "intro_awaken"),
    23: ("Chapter IV · The Undead Realm", "Sailing Home on Golden Winds", "intro_awaken"),
    24: ("Chapter V · The Awakening", "Shattering of the Dream", "intro_awaken"),
    25: ("Chapter V · The Awakening", "Waking on the Shore", "intro_awaken"),
    26: ("Chapter VI · The Real Journey Begins", "The Familiar Violet Stall", "intro_awaken"),
    27: ("Chapter VI · The Real Journey Begins", "Setting Out for Real", "intro_awaken"),
}

EN_TEXTS = {
    1:  "The city never slept. On a rain-drenched night, I bought a ticket with no return.",
    2:  "The liner slipped from the harbor, until the neon clamor shrank to a single ember on the horizon.",
    3:  "On the third night, the wind died. Violet mist crept over the deck, and the compass spun wild in my palm.",
    4:  "The sea tore open into an uncharted vortex—the hull snapped, and I clung to driftwood in the storm.",
    5:  "Cold tides claimed my breath, yet a warm golden light rose from the deep—and drew me into a dream.",
    6:  "The tide bore me to an emerald shore, where a mist-wreathed violet stall chimed softly in the dawn.",
    7:  "I tilled the soil and reaped the seasons—finding quiet peace in the steam of a warm hearth pot.",
    8:  "Lanterns warmed the cabin, herds filled the yard, and my campfire kept the purple night-mist at bay.",
    9:  "Yet longing still called from beyond the shore. I mended an old boat and raised its sail—I wanted home.",
    10: "Beyond the mist wall lay a boundless archipelago—with a distant volcano and a sky isle adrift in the clouds.",
    11: "Southward, hot winds swept sunken temples, while a crimson volcano smoldered across the sea.",
    12: "Sandstone golem and giant scorpion stirred from the dunes—I drew my blade and cleft the desert storm.",
    13: "Northward, auroras draped the frost-crowned peaks, and a silent sky island hovered above the snow.",
    14: "On blizzard cliffs, frost fists shattered stone—yet I stood my ground against the howling cold.",
    15: "Eastward lay a glowing marsh of sunken hulls, where my lone warm lantern parted the emerald miasma.",
    16: "On a rotting deck, my flame-lit blade severed the kraken's grasp—and claimed the final piece of the chart.",
    17: "At journey's end rose the vast Undead Isle—ghosts drifting over skeletal ranks beneath a dark lighthouse.",
    18: "Blue soul-fire blazed beneath the hooves—astride an undead warhorse, I charged straight through war elephants and bone legions.",
    19: "Through the ghost-haunted citadel, stone pillars crashed—and I answered the undead troll with a flash of fire.",
    20: "Through violet thunderclouds I rode an ancient bone dragon, soaring straight toward the Great Lighthouse peak.",
    21: "On the throne plaza, demon wings blotted the sky—and I met his dark lightning with a blade of living hearth-fire.",
    22: "The demon lord dissolved into gentle violet stars, and the ancient beacon blazed anew, splitting the century-old storm.",
    23: "Golden sunset warmed the sea as my sail glided toward a familiar harbor. \"At long last... home.\"",
    24: "Yet the harbor's warm lights rippled and shattered in the morning sun, fading into the hush of real waves...",
    25: "Cold tide lapped at my boots. Soaked on a quiet beach, I rose—every voyage, every battle, had been a dream.",
    26: "Yet when I looked along the sunlit shore—that same mist-wreathed violet wind-chime stall stood before my eyes.",
    27: "The broken pier waited; the mist sea shimmered beyond. I gripped my pack—if the dream was real, my true journey begins now.",
}


def build_html(manifest: list[dict]) -> str:
    return f"""<!DOCTYPE html>
<html lang="zh-CN">
<head>
<meta charset="utf-8" />
<meta name="viewport" content="width=device-width, initial-scale=1" />
<title>《裂雾群岛漂流录》27 幕完整序章微电影 · 独立影院预览</title>
<style>
  * {{ box-sizing: border-box; user-select: none; }}
  html, body {{
    margin: 0; padding: 0; width: 100%; height: 100%;
    background: #111826; color: #fff4db;
    font-family: "Microsoft YaHei", "PingFang SC", "Noto Sans CJK SC", sans-serif;
    overflow: hidden;
    transition: background-color 1.0s ease;
    display: flex; align-items: center; justify-content: center;
  }}
  .frame {{
    width: min(95vw, 980px);
    background: rgba(46, 29, 25, 0.96);
    border: 3px solid #e8b25d;
    border-radius: 12px;
    padding: 14px 18px 14px;
    box-shadow: 0 26px 70px rgba(0,0,0,0.72);
    display: flex; flex-direction: column; gap: 10px;
  }}
  .header {{
    display: flex; align-items: center; justify-content: space-between; gap: 10px; flex-wrap: wrap;
  }}
  .title-wrap {{ display: flex; align-items: baseline; gap: 10px; }}
  .chapter {{ font-size: 17px; font-weight: 700; letter-spacing: 0.8px; color: #ffe082; }}
  .counter {{
    font-size: 12px; color: #d9c3a3; background: rgba(255,255,255,0.08);
    padding: 2px 9px; border-radius: 999px;
  }}
  .tools {{ display: flex; align-items: center; gap: 7px; }}
  .btn {{
    background: #3a2b25; color: #fff0d1; border: 2px solid #9e6b3f;
    border-radius: 6px; padding: 5px 12px; font-size: 12.5px; cursor: pointer;
    transition: transform 0.08s, background-color 0.15s;
  }}
  .btn:hover {{ background: #543d33; }}
  .btn:active {{ transform: translateY(1px); }}
  .btn:disabled {{ opacity: 0.38; cursor: default; }}
  .btn.active {{ background: #2f6848; border-color: #81c784; }}
  .btn.primary {{ background: #5c3a25; border-color: #e8b25d; font-weight: 600; }}
  .btn.primary:hover {{ background: #7d4f32; }}
  .btn.finish {{ background: #2f6848; border-color: #81c784; font-weight: 600; }}
  .btn.finish:hover {{ background: #438961; }}

  .chapters-bar {{
    display: flex; gap: 6px; flex-wrap: wrap;
  }}
  .ch-pill {{
    flex: 1; min-width: 72px; text-align: center;
    background: rgba(255,255,255,0.05); color: #ccb69b;
    border: 1px solid rgba(232,178,93,0.28); border-radius: 5px;
    padding: 4px 6px; font-size: 12px; cursor: pointer;
    transition: all 0.2s;
  }}
  .ch-pill:hover {{ background: rgba(232,178,93,0.16); color: #fff4db; }}
  .ch-pill.active {{
    background: rgba(232,178,93,0.28); color: #ffe082;
    border-color: #ffe082; font-weight: 700;
  }}

  .viewport {{
    position: relative; width: 100%; aspect-ratio: 16 / 9;
    overflow: hidden; border: 2px solid rgba(242, 199, 115, 0.72);
    border-radius: 5px; background: #090c14; cursor: pointer;
  }}
  .slide-img {{
    position: absolute; inset: 0; width: 100%; height: 100%;
    object-fit: cover; opacity: 0;
    transition: opacity 0.65s ease;
    will-change: transform, opacity;
  }}
  .slide-img.visible {{ opacity: 1; }}
  .slide-img.anim-blend {{ transition: none; }}
  .fx-canvas {{
    position: absolute; inset: 0; width: 100%; height: 100%;
    pointer-events: none;
  }}
  .auto-bar-wrap {{
    position: absolute; left: 0; right: 0; bottom: 0; height: 4px;
    background: rgba(0,0,0,0.45); pointer-events: none;
  }}
  .auto-bar {{
    height: 100%; width: 0%; background: linear-gradient(90deg, #e8b25d, #ffe082);
  }}
  .pause-badge {{
    position: absolute; top: 12px; left: 12px;
    background: rgba(15, 10, 12, 0.76); border: 1px solid #e8b25d;
    color: #ffe082; padding: 4px 10px; border-radius: 999px;
    font-size: 12px; opacity: 0; transition: opacity 0.2s; pointer-events: none;
  }}
  .pause-badge.show {{ opacity: 1; }}

  .textbox {{
    min-height: 68px;
    background: rgba(28, 19, 16, 0.92);
    border: 2px solid #a87442;
    border-radius: 6px;
    padding: 10px 18px;
    display: flex; align-items: center; justify-content: center;
    text-align: center; font-size: 16px; line-height: 1.55;
    cursor: pointer;
  }}

  .footer {{
    display: flex; align-items: center; justify-content: space-between; gap: 10px;
  }}
  .timeline {{
    flex: 1; display: flex; align-items: center; gap: 3px; height: 22px; padding: 0 4px;
  }}
  .seg {{
    flex: 1; height: 6px; border-radius: 3px; background: #594137;
    cursor: pointer; transition: all 0.2s;
  }}
  .seg:hover {{ background: #9e7350; transform: scaleY(1.4); }}
  .seg.done {{ background: #b8894a; }}
  .seg.active {{ background: #ffe082; height: 10px; }}

  .start-cover, .end-cover {{
    position: fixed; inset: 0; z-index: 20;
    display: flex; align-items: center; justify-content: center;
    flex-direction: column; gap: 16px; text-align: center;
    transition: opacity 0.65s ease;
  }}
  .start-cover {{
    background: radial-gradient(circle at 50% 42%, #241933 0%, #0e1320 75%);
  }}
  .start-cover.hide, .end-cover.hide {{ opacity: 0; pointer-events: none; }}
  .end-cover {{
    background: radial-gradient(circle at 50% 45%, #fff8e1 0%, #f5e2b8 80%);
    color: #3d2520;
  }}
  .cover-title {{ font-size: 34px; font-weight: 800; letter-spacing: 5px; color: #ffe082; margin: 0; }}
  .end-cover .cover-title {{ color: #3d2520; }}
  .cover-sub {{ font-size: 15px; opacity: 0.85; max-width: 560px; line-height: 1.7; margin: 0; }}
</style>
</head>
<body>

<div class="start-cover" id="startCover">
  <h1 class="cover-title">裂 雾 群 岛 漂 流 录</h1>
  <p class="cover-sub">27 幕完整有声动态序章微电影 · 独立影院预览<br>5 首专属章节配乐 · 中/英双语旁白配音 · 2.5D 动态视效</p>
  <div style="display:flex;gap:12px;margin-top:8px;flex-wrap:wrap;justify-content:center;">
    <button id="startZhBtn" class="btn finish" style="font-size:15px;padding:10px 24px;">▶ 中文旁白放映</button>
    <button id="startEnBtn" class="btn primary" style="font-size:15px;padding:10px 24px;">▶ Play with English Voice</button>
    <button id="startOffBtn" class="btn" style="font-size:15px;padding:10px 20px;">▶ 纯配乐无旁白</button>
  </div>
  <p style="font-size:12px;opacity:0.55;margin:0;">L：切换中/英/关旁白 · 空格/点击：下一幕 · P：暂停/连播 · ←/→：翻页 · R：重播 · F：全屏</p>
</div>

<div class="frame">
  <div class="header">
    <div class="title-wrap">
      <span id="chapterEl" class="chapter"></span>
      <span id="counterEl" class="counter"></span>
    </div>
    <div class="tools">
      <button id="langBtn" class="btn" style="background:#3a4e68;border-color:#7fb0e0;">旁白：中文 [L]</button>
      <button id="autoBtn" class="btn active">连播：开 [P]</button>
      <button id="muteBtn" class="btn">音乐：开</button>
      <button id="replayBtn" class="btn">重播 [R]</button>
      <button id="fsBtn" class="btn">全屏 [F]</button>
    </div>
  </div>

  <div class="chapters-bar" id="chaptersBar"></div>

  <div class="viewport" id="viewport">
    <img id="imgA" class="slide-img" alt="" />
    <img id="imgB" class="slide-img" alt="" />
    <img id="imgAnim" class="slide-img anim-blend" alt="" />
    <canvas id="fxCanvas" class="fx-canvas" width="960" height="540"></canvas>
    <div class="pause-badge" id="pauseBadge">⏸ 已暂停（按 P 继续连播，或点击切页）</div>
    <div class="auto-bar-wrap"><div class="auto-bar" id="autoBar"></div></div>
  </div>

  <div class="textbox" id="textbox"></div>

  <div class="footer">
    <button id="prevBtn" class="btn">← 上一幕</button>
    <div class="timeline" id="timeline"></div>
    <button id="nextBtn" class="btn primary">下一幕 [空格] →</button>
  </div>
</div>

<div class="end-cover hide" id="endCover">
  <h2 class="cover-title">翠 汐 初 岛 · 第 1 天 清 晨</h2>
  <p class="cover-sub">“如果那不是一场寻常的梦……那就从此刻起，亲手去找到答案吧！”<br>（27 幕序章微电影放映完毕 · 尚未修改游戏内部文件）</p>
  <div style="display:flex;gap:12px;margin-top:8px;">
    <button id="againBtn" class="btn finish" style="font-size:15px;padding:9px 22px;">↻ 从第 1 幕重看</button>
    <button id="backLastBtn" class="btn" style="font-size:15px;padding:9px 22px;">返回浏览单幕</button>
  </div>
</div>

<script>
const SHOTS = {json.dumps(manifest, ensure_ascii=False)};
const CHAPTERS = {json.dumps(CHAPTERS, ensure_ascii=False)};

const imgA = document.getElementById('imgA');
const imgB = document.getElementById('imgB');
const imgAnim = document.getElementById('imgAnim');
const fxCanvas = document.getElementById('fxCanvas');
const ctx = fxCanvas.getContext('2d');
const chapterEl = document.getElementById('chapterEl');
const counterEl = document.getElementById('counterEl');
const textboxEl = document.getElementById('textbox');
const autoBar = document.getElementById('autoBar');
const pauseBadge = document.getElementById('pauseBadge');
const prevBtn = document.getElementById('prevBtn');
const nextBtn = document.getElementById('nextBtn');
const langBtn = document.getElementById('langBtn');
const autoBtn = document.getElementById('autoBtn');
const muteBtn = document.getElementById('muteBtn');
const replayBtn = document.getElementById('replayBtn');
const fsBtn = document.getElementById('fsBtn');
const timelineEl = document.getElementById('timeline');
const chaptersBar = document.getElementById('chaptersBar');
const startCover = document.getElementById('startCover');
const endCover = document.getElementById('endCover');

let idx = 0, useA = true, elapsed = 0, reveal = 0, voDoneAt = -1, curAnimF0 = 0, curAnimF1 = 0;
let autoPlay = true, started = false, ended = false, muted = false;
let voiceLang = 'zh'; // 'zh' | 'en' | 'off'
let particles = [], lastTs = 0, audioCtx = null;

// Chapter BGM dual-player crossfade & bilingual VO player
const bgmPlayers = [new Audio(), new Audio()];
bgmPlayers.forEach(a => {{ a.loop = true; a.volume = 0; }});
const bgmWeights = [0, 0];
let bgmActive = 0, bgmCurrentKey = '';
const voicePlayer = new Audio();
voicePlayer.addEventListener('ended', () => {{
  if (voDoneAt < 0) voDoneAt = elapsed;
}});

function switchBgm(key) {{
  if (!started || muted || !key) return;
  if (key === bgmCurrentKey && !bgmPlayers[bgmActive].paused) return;
  const next = 1 - bgmActive;
  bgmActive = next;
  bgmCurrentKey = key;
  const p = bgmPlayers[next];
  p.src = `../../game/assets/bgm/${{key}}.wav`;
  p.currentTime = 0;
  bgmWeights[next] = 0.02;
  p.play().catch(() => {{}});
}}

function playVoice(shotId) {{
  voicePlayer.pause();
  voicePlayer.removeAttribute('src');
  voDoneAt = -1;
  if (!started || muted || voiceLang === 'off') return;
  const num = String(shotId).padStart(2, '0');
  voicePlayer.src = `../../game/assets/intro/voice/${{voiceLang}}/shot_${{num}}.mp3`;
  voicePlayer.volume = 0.96;
  if (autoPlay) voicePlayer.play().catch(() => {{}});
}}

function tickBgm(dt) {{
  const speaking = !voicePlayer.paused && !voicePlayer.ended && voiceLang !== 'off';
  const duck = speaking ? 0.36 : 0.68;
  const step = dt / 1.4;
  for (let i = 0; i < 2; i++) {{
    if (i === bgmActive && started && !ended && !muted) bgmWeights[i] = Math.min(1, bgmWeights[i] + step);
    else {{
      bgmWeights[i] = Math.max(0, bgmWeights[i] - step);
      if (bgmWeights[i] <= 0.005 && !bgmPlayers[i].paused) bgmPlayers[i].pause();
    }}
    bgmPlayers[i].volume = muted ? 0 : Math.max(0, Math.min(1, 0.55 * duck * bgmWeights[i]));
  }}
}}

function isEn() {{ return voiceLang === 'en'; }}
function shotTargetDur(s) {{
  if (voiceLang === 'zh') return (s.dur_zh || 7.2) + 0.68;
  if (voiceLang === 'en') return (s.dur_en || 7.0) + 0.68;
  return s.dur || 4.2;
}}

function refreshLangUi() {{
  const en = isEn();
  if (voiceLang === 'zh') {{
    langBtn.textContent = '旁白：中文 [L]';
    langBtn.style.background = '#3a4e68'; langBtn.style.borderColor = '#7fb0e0';
  }} else if (voiceLang === 'en') {{
    langBtn.textContent = 'Voice: EN [L]';
    langBtn.style.background = '#4c3c6e'; langBtn.style.borderColor = '#b39ddb';
  }} else {{
    langBtn.textContent = '旁白：关 [L]';
    langBtn.style.background = '#3a2b25'; langBtn.style.borderColor = '#9e6b3f';
  }}
  autoBtn.textContent = autoPlay ? (en ? 'Auto: ON [P]' : '连播：开 [P]') : (en ? 'Paused [P]' : '已暂停 [P]');
  muteBtn.textContent = muted ? (en ? 'Audio: OFF' : '音乐：关') : (en ? 'Audio: ON' : '音乐：开');
  replayBtn.textContent = en ? 'Replay [R]' : '重播 [R]';
  fsBtn.textContent = en ? 'Full [F]' : '全屏 [F]';
  prevBtn.textContent = en ? '← Prev' : '← 上一幕';
  pauseBadge.textContent = en ? '⏸ Paused (Press P to resume, or click)' : '⏸ 已暂停（按 P 继续连播，或点击切页）';
  [...chaptersBar.children].forEach((el, i) => {{
    if (CHAPTERS[i]) el.textContent = en ? CHAPTERS[i].name_en : CHAPTERS[i].name_zh;
  }});
}}

function setVoiceLang(lang) {{
  voiceLang = lang;
  refreshLangUi();
  if (started && !ended) {{
    const s = SHOTS[idx];
    const en = isEn();
    chapterEl.textContent = `${{en ? s.chapter_en : s.chapter}}  ·  ${{en ? s.title_en : s.title}}`;
    counterEl.textContent = en ? `${{String(s.id).padStart(2, '0')}} / ${{SHOTS.length}}` : `镜头 ${{String(s.id).padStart(2, '0')}} / ${{SHOTS.length}}`;
    reveal = 0; textboxEl.textContent = '';
    playVoice(s.id);
  }}
}}

function cycleVoiceLang() {{
  setVoiceLang(voiceLang === 'zh' ? 'en' : (voiceLang === 'en' ? 'off' : 'zh'));
}}

// Preload images + progressive hero animation keyframes in background
SHOTS.forEach(s => {{
  const im = new Image(); im.src = s.file;
  if (s.anim_files) s.anim_files.forEach(f => {{ const a = new Image(); a.src = f; }});
}});

function ensureAudio() {{
  if (muted) return null;
  if (!audioCtx) audioCtx = new (window.AudioContext || window.webkitAudioContext)();
  if (audioCtx.state === 'suspended') audioCtx.resume();
  return audioCtx;
}}

function playCue(kind) {{
  const ac = ensureAudio();
  if (!ac) return;
  const now = ac.currentTime;
  const map = {{
    soft:    {{ type: 'sine',     notes: [330, 392, 494],       step: 0.08, dur: 0.34, vol: 0.045 }},
    warm:    {{ type: 'sine',     notes: [293.7, 370, 440, 587], step: 0.09, dur: 0.42, vol: 0.05 }},
    dream:   {{ type: 'sine',     notes: [392, 494, 659, 784],  step: 0.11, dur: 0.55, vol: 0.05 }},
    chime:   {{ type: 'sine',     notes: [784, 988, 1175, 1568],step: 0.08, dur: 0.40, vol: 0.045 }},
    sail:    {{ type: 'triangle', notes: [261.6, 330, 392, 523],step: 0.08, dur: 0.38, vol: 0.05 }},
    wonder:  {{ type: 'sine',     notes: [392, 523, 659, 784, 1046], step: 0.08, dur: 0.46, vol: 0.055 }},
    ominous: {{ type: 'triangle', notes: [165, 155, 131],       step: 0.12, dur: 0.45, vol: 0.06 }},
    storm:   {{ type: 'sawtooth', notes: [146, 110, 82],        step: 0.10, dur: 0.48, vol: 0.045 }},
    clash:   {{ type: 'sawtooth', notes: [220, 330, 196],       step: 0.05, dur: 0.24, vol: 0.045 }},
    boss:    {{ type: 'sawtooth', notes: [130.8, 196, 155.6, 110], step: 0.09, dur: 0.55, vol: 0.055 }},
    triumph: {{ type: 'sine',     notes: [392, 494, 587, 784, 988], step: 0.09, dur: 0.55, vol: 0.06 }},
    shatter: {{ type: 'sine',     notes: [1318, 1046, 880, 659], step: 0.07, dur: 0.50, vol: 0.05 }},
  }};
  const cfg = map[kind] || map.soft;
  cfg.notes.forEach((f, i) => {{
    const osc = ac.createOscillator();
    const g = ac.createGain();
    osc.type = cfg.type;
    osc.frequency.setValueAtTime(f, now + i * cfg.step);
    g.gain.setValueAtTime(0.0001, now + i * cfg.step);
    g.gain.exponentialRampToValueAtTime(cfg.vol, now + i * cfg.step + 0.02);
    g.gain.exponentialRampToValueAtTime(0.0001, now + i * cfg.step + cfg.dur);
    osc.connect(g); g.connect(ac.destination);
    osc.start(now + i * cfg.step); osc.stop(now + i * cfg.step + cfg.dur + 0.05);
  }});
}}

function buildNav() {{
  chaptersBar.innerHTML = '';
  CHAPTERS.forEach(ch => {{
    const el = document.createElement('div');
    el.className = 'ch-pill';
    el.textContent = isEn() ? ch.name_en : ch.name_zh;
    el.onclick = () => {{ started = true; startCover.classList.add('hide'); showShot(ch.start, true); }};
    chaptersBar.appendChild(el);
  }});
  timelineEl.innerHTML = '';
  SHOTS.forEach((s, i) => {{
    const seg = document.createElement('div');
    seg.className = 'seg';
    seg.title = `${{s.id}}. ${{s.title}}`;
    seg.onclick = () => {{ started = true; startCover.classList.add('hide'); showShot(i, true); }};
    timelineEl.appendChild(seg);
  }});
}}

function seedParticles(fx) {{
  particles = [];
  const count = ['rain', 'snow', 'sand', 'boss_clash', 'vortex'].includes(fx) ? 34 : 18;
  for (let i = 0; i < count; i++) {{
    particles.push({{
      x: Math.random() * 960, y: Math.random() * 540,
      vx: fx === 'sand' ? 95 + Math.random() * 70
        : fx === 'rain' ? -32
        : fx === 'snow' ? -24 + Math.random() * 14
        : (Math.random() - 0.5) * 34,
      vy: fx === 'rain' ? 280 + Math.random() * 120
        : fx === 'snow' ? 42 + Math.random() * 38
        : fx === 'embers' || fx === 'dream_sink' ? -24 - Math.random() * 22
        : (Math.random() - 0.5) * 24,
      s: 2 + Math.random() * 3.5,
      p: Math.random() * Math.PI * 2,
    }});
  }}
}}

function showShot(i, sound = true) {{
  ended = false;
  endCover.classList.add('hide');
  idx = Math.max(0, Math.min(SHOTS.length - 1, i));
  elapsed = 0; reveal = 0;
  const s = SHOTS[idx];
  const en = isEn();

  document.body.style.backgroundColor = s.bg;
  chapterEl.textContent = `${{en ? s.chapter_en : s.chapter}}  ·  ${{en ? s.title_en : s.title}}`;
  chapterEl.style.color = s.accent;
  counterEl.textContent = en ? `${{String(s.id).padStart(2, '0')}} / ${{SHOTS.length}}` : `镜头 ${{String(s.id).padStart(2, '0')}} / ${{SHOTS.length}}`;
  textboxEl.textContent = '';
  autoBar.style.width = '0%';
  prevBtn.disabled = idx === 0;
  if (idx === SHOTS.length - 1) {{
    nextBtn.textContent = en ? 'Step onto Emerald Isle [Space]' : '踏上翠汐初岛 [空格]';
    nextBtn.className = 'btn finish';
  }} else {{
    nextBtn.textContent = en ? 'Next [Space] →' : '下一幕 [空格] →';
    nextBtn.className = 'btn primary';
  }}

  // Crossfade between imgA & imgB with smooth Ken Burns GPU transform
  const nextImg = useA ? imgA : imgB;
  const oldImg = useA ? imgB : imgA;
  useA = !useA;
  curAnimF0 = 0; curAnimF1 = 0;
  imgAnim.style.opacity = '0';
  imgAnim.removeAttribute('src');
  nextImg.src = s.file;
  nextImg.style.transform = `scale(1.04) translate(${{s.pan[0][0]}}%, ${{s.pan[0][1]}}%)`;
  nextImg.classList.add('visible');
  oldImg.classList.remove('visible');

  // Update chapter pills & timeline segments
  [...chaptersBar.children].forEach((el, ci) => el.classList.toggle('active', ci === s.chapter_idx));
  [...timelineEl.children].forEach((seg, si) => {{
    seg.className = 'seg' + (si === idx ? ' active' : (si < idx ? ' done' : ''));
  }});

  seedParticles(s.fx);
  if (started) {{
    switchBgm(s.bgm);
    playVoice(s.id);
    if (sound && voiceLang === 'off') playCue(s.sfx);
  }}
}}

function toggleAuto() {{
  autoPlay = !autoPlay;
  if (voicePlayer.src) {{
    if (autoPlay) voicePlayer.play().catch(() => {{}});
    else voicePlayer.pause();
  }}
  refreshLangUi();
  autoBtn.classList.toggle('active', autoPlay);
  pauseBadge.classList.toggle('show', !autoPlay);
}}

function advance(manual = true) {{
  if (!started) {{ startMovie('zh'); return; }}
  if (ended) {{ showShot(0, true); return; }}
  const full = isEn() ? SHOTS[idx].text_en : SHOTS[idx].text;
  if (manual && reveal < full.length) {{
    reveal = full.length;
    textboxEl.textContent = full;
    return;
  }}
  if (idx < SHOTS.length - 1) showShot(idx + 1, true);
  else {{ ended = true; voicePlayer.pause(); endCover.classList.remove('hide'); }}
}}

function startMovie(lang = 'zh') {{
  voiceLang = lang;
  started = true;
  startCover.classList.add('hide');
  refreshLangUi();
  showShot(0, true);
}}

function tick(ts) {{
  const dt = Math.min(0.05, (ts - (lastTs || ts)) / 1000);
  lastTs = ts;
  const s = SHOTS[idx];

  tickBgm(dt);
  if (started && !ended) {{
    if (autoPlay) elapsed += dt;
    else elapsed += dt * 0.25; // keep subtle ambient shimmer when paused

    const full = isEn() ? s.text_en : s.text;
    const targetDur = shotTargetDur(s);
    if (reveal < full.length) {{
      const cps = voiceLang === 'off' ? 28 : Math.max(14, full.length / Math.max(2.2, targetDur - 0.9));
      reveal = Math.min(full.length, reveal + dt * cps);
      textboxEl.textContent = full.slice(0, Math.floor(reveal));
    }}

    // Smooth Ken Burns + subtle ship roll / battle shake transform
    const curImg = useA ? imgB : imgA;
    const kProg = Math.min(1, elapsed / Math.max(3.5, targetDur * 1.18));
    const scale = 1.035 + 0.065 * kProg;
    let tx = s.pan[0][0] + (s.pan[1][0] - s.pan[0][0]) * kProg;
    let ty = s.pan[0][1] + (s.pan[1][1] - s.pan[0][1]) * kProg;
    let rot = 0;
    if (['vortex', 'harbor', 'violet_mist'].includes(s.fx)) rot = Math.sin(elapsed * 1.1) * 0.45;
    if (['boss_clash', 'battle_gold', 'battle_violet', 'vortex'].includes(s.fx) && elapsed > 0.26 && elapsed < 0.72) {{
      const amp = Math.sin((elapsed - 0.26) / 0.46 * Math.PI) * 0.55;
      tx += Math.sin(elapsed * 52) * amp;
      ty += Math.cos(elapsed * 47) * amp;
    }}
    const xform = `scale(${{scale.toFixed(4)}}) translate(${{tx.toFixed(2)}}%, ${{ty.toFixed(2)}}%) rotate(${{rot.toFixed(2)}}deg)`;
    curImg.style.transform = xform;

    // 8 幕主角 6 帧单向递进动画：按旁白时长平滑推进，绝不在旁白结束前循环重复
    if (s.anim_files && s.anim_files.length > 1) {{
      const span = Math.max(2.4, (targetDur - (voiceLang === 'off' ? 0 : 0.68)) * 0.96);
      const prog = Math.max(0, Math.min(1, elapsed / span)) * (s.anim_files.length - 1);
      const f0 = Math.min(Math.floor(prog), s.anim_files.length - 1);
      const f1 = Math.min(f0 + 1, s.anim_files.length - 1);
      const frac = prog - Math.floor(prog);
      const mix = f1 > f0 ? Math.max(0, Math.min(1, (frac - 0.85) / 0.15)) : 0;
      const smoothMix = mix * mix * (3 - 2 * mix);
      if (curAnimF0 !== f0) {{
        curAnimF0 = f0;
        curImg.src = s.anim_files[f0];
      }}
      if (f1 > f0 && smoothMix > 0.004) {{
        if (curAnimF1 !== f1 || !imgAnim.getAttribute('src')) {{
          curAnimF1 = f1;
          imgAnim.src = s.anim_files[f1];
        }}
        imgAnim.style.transform = xform;
        imgAnim.style.opacity = smoothMix.toFixed(3);
      }} else {{
        imgAnim.style.opacity = '0';
      }}
    }} else {{
      imgAnim.style.opacity = '0';
    }}

    if (autoPlay) {{
      const pct = Math.min(100, (elapsed / targetDur) * 100);
      autoBar.style.width = pct.toFixed(1) + '%';
      let ready = false;
      if (voiceLang === 'off' || muted) ready = elapsed >= targetDur;
      else if (voDoneAt >= 0) ready = (elapsed - voDoneAt) >= 0.68;
      else if (elapsed >= targetDur + 1.4) ready = true;
      if (ready) advance(false);
    }}
  }}

  // Ambient foreground FX canvas
  ctx.clearRect(0, 0, 960, 540);
  const fx = s.fx;
  particles.forEach(p => {{
    if (fx === 'vortex') {{
      const dx = p.x - 460, dy = p.y - 300;
      const ang = Math.atan2(dy, dx) + dt * 0.45;
      const dist = Math.max(24, Math.hypot(dx, dy) - dt * 14);
      p.x = 460 + Math.cos(ang) * dist; p.y = 300 + Math.sin(ang) * dist;
      if (dist <= 28) {{ p.x = Math.random() * 960; p.y = Math.random() * 540; }}
    }} else {{
      p.x = (p.x + p.vx * dt + 960) % 960;
      p.y = (p.y + p.vy * dt + 540) % 540;
    }}
    const a = 0.25 + 0.5 * (0.5 + 0.5 * Math.sin(elapsed * 3.0 + p.p));
    if (fx === 'rain') {{
      ctx.strokeStyle = `rgba(170,210,245,${{a * 0.45}})`;
      ctx.lineWidth = 1.4;
      ctx.beginPath(); ctx.moveTo(p.x, p.y); ctx.lineTo(p.x - 4, p.y + 14); ctx.stroke();
    }} else {{
      ctx.fillStyle = fx === 'vortex' || fx === 'violet_mist' || fx === 'battle_violet' ? `rgba(216,146,255,${{a}})`
                    : fx === 'boss_clash' ? (p.p > 3.14 ? `rgba(255,190,90,${{a}})` : `rgba(206,120,255,${{a}})`)
                    : fx === 'battle_gold' || fx === 'embers' ? `rgba(255,196,88,${{a}})`
                    : fx === 'spores' ? `rgba(110,255,220,${{a}})`
                    : fx === 'sand' ? `rgba(255,224,150,${{a * 0.65}})`
                    : fx === 'snow' ? `rgba(235,248,255,${{a * 0.85}})`
                    : fx === 'shatter' || fx === 'dream_sink' ? `rgba(255,244,196,${{a}})`
                    : `rgba(255,240,185,${{a * 0.72}})`;
      ctx.beginPath(); ctx.arc(p.x, p.y, p.s * 0.6, 0, Math.PI * 2); ctx.fill();
    }}
  }});

  if ((fx === 'vortex' || fx === 'boss_clash') && elapsed > 0.28 && elapsed < 0.62) {{
    const f = Math.sin((elapsed - 0.28) / 0.34 * Math.PI) * 0.24;
    ctx.fillStyle = fx === 'boss_clash' ? `rgba(255,220,160,${{f}})` : `rgba(210,140,255,${{f}})`;
    ctx.fillRect(0, 0, 960, 540);
  }}
  if (fx === 'shatter' && elapsed < 0.9) {{
    const f = (1 - elapsed / 0.9) * 0.55;
    ctx.fillStyle = `rgba(255,250,232,${{f}})`;
    ctx.fillRect(0, 0, 960, 540);
  }}
  if (fx === 'horizon') {{
    ctx.strokeStyle = 'rgba(255,253,242,0.8)'; ctx.lineWidth = 1.8;
    for (let b = 0; b < 3; b++) {{
      const bx = ((120 + b * 240 + elapsed * (22 + b * 4)) % 1000) - 20;
      const by = 78 + b * 20 + Math.sin(elapsed * 2 + b) * 5;
      const w = 3 + Math.sin(elapsed * 5.2 + b * 1.6) * 2.5;
      ctx.beginPath(); ctx.moveTo(bx - 6, by - w); ctx.lineTo(bx, by); ctx.lineTo(bx + 6, by - w); ctx.stroke();
    }}
  }}
  requestAnimationFrame(tick);
}}

document.getElementById('startZhBtn').onclick = () => startMovie('zh');
document.getElementById('startEnBtn').onclick = () => startMovie('en');
document.getElementById('startOffBtn').onclick = () => startMovie('off');
document.getElementById('viewport').onclick = () => advance(true);
textboxEl.onclick = () => advance(true);
nextBtn.onclick = () => advance(true);
prevBtn.onclick = () => {{ if (idx > 0) showShot(idx - 1, true); }};
langBtn.onclick = cycleVoiceLang;
autoBtn.onclick = toggleAuto;
muteBtn.onclick = () => {{
  muted = !muted;
  if (muted) voicePlayer.pause();
  else if (started && !ended) {{ switchBgm(SHOTS[idx].bgm); playVoice(SHOTS[idx].id); }}
  refreshLangUi();
}};
replayBtn.onclick = () => {{ started = true; startCover.classList.add('hide'); showShot(0, true); }};
document.getElementById('againBtn').onclick = () => showShot(0, true);
document.getElementById('backLastBtn').onclick = () => {{ ended = false; endCover.classList.add('hide'); if (autoPlay) toggleAuto(); showShot(SHOTS.length - 1, false); }};
fsBtn.onclick = () => {{
  if (!document.fullscreenElement) document.documentElement.requestFullscreen().catch(() => {{}});
  else document.exitFullscreen().catch(() => {{}});
}};
window.addEventListener('keydown', e => {{
  if (['Space', 'Enter', 'ArrowRight', 'KeyD'].includes(e.code)) {{ e.preventDefault(); advance(true); }}
  else if (['ArrowLeft', 'KeyA'].includes(e.code) && idx > 0) showShot(idx - 1, true);
  else if (e.code === 'KeyL') cycleVoiceLang();
  else if (e.code === 'KeyP') toggleAuto();
  else if (e.code === 'KeyR') {{ started = true; startCover.classList.add('hide'); showShot(0, true); }}
  else if (e.code === 'KeyF') fsBtn.click();
}});

buildNav();
refreshLangUi();
showShot(0, false);
requestAnimationFrame(tick);
</script>
</body>
</html>
"""


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    dur_path = OUT_DIR / "audio_durations.json"
    durs = json.loads(dur_path.read_text(encoding="utf-8")) if dur_path.exists() else {"zh": {}, "en": {}}
    manifest = []
    total_bytes = 0
    for s in SHOTS:
        sid = s["id"]
        out_name = f"shot_{sid:02d}.png"
        out_path = OUT_DIR / out_name
        src_path = BRAIN / s["src"]
        if src_path.exists():
            im = Image.open(src_path).convert("RGB").resize((960, 540), Image.Resampling.LANCZOS)
            im.save(out_path, optimize=True)
        elif not out_path.exists():
            raise FileNotFoundError(f"Missing generated shot {sid}: {src_path} and {out_path}")
        sz = out_path.stat().st_size
        total_bytes += sz
        ch_en, ti_en, bgm_key = EN_META[sid]
        entry = {k: v for k, v in s.items() if k != "src"}
        entry["file"] = out_name
        entry["chapter_en"] = ch_en
        entry["title_en"] = ti_en
        entry["text_en"] = EN_TEXTS[sid]
        entry["bgm"] = bgm_key
        entry["dur_zh"] = float(durs.get("zh", {}).get(f"{sid:02d}", 7.5))
        entry["dur_en"] = float(durs.get("en", {}).get(f"{sid:02d}", 7.5))
        anim_dir = ROOT / "game" / "assets" / "intro" / "anim"
        extra = [f"../../game/assets/intro/anim/shot_{sid:02d}_f{k}.jpg" for k in range(2, 7) if (anim_dir / f"shot_{sid:02d}_f{k}.jpg").exists()]
        if extra:
            entry["anim_files"] = [out_name] + extra
        manifest.append(entry)
    (OUT_DIR / "storyboard.json").write_text(json.dumps(manifest, ensure_ascii=False, indent=2), encoding="utf-8")
    html_path = OUT_DIR / "watch_prologue_27.html"
    html_path.write_text(build_html(manifest), encoding="utf-8")
    print(f"Packaged {len(manifest)} shots into {OUT_DIR.relative_to(ROOT)} (total {total_bytes / 1024 / 1024:.2f} MB)")
    print(f"Built standalone player: {html_path.relative_to(ROOT)}")


if __name__ == "__main__":
    main()
