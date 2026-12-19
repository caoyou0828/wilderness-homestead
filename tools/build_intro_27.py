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
        "text": "厌倦了永不熄灯的城市，你在雨夜里买下一张去往远海的单程船票。",
    },
    {
        "id": 2, "chapter_idx": 0, "chapter": "第一章 · 离港与海难", "title": "驶离海港",
        "src": "farewell_to_neon_card1_1797674075760.jpg" if (BRAIN / "farewell_to_neon_card1_1797674075760.jpg").exists() else "farewell_to_neon_card1_1797607435760.jpg",
        "bg": "#141b29", "accent": "#90caf9", "fx": "harbor", "sfx": "soft", "dur": 3.8,
        "pan": [[1.5, 0.0], [-1.8, -0.6]],
        "text": "黄昏的客船缓缓驶离海港，喧嚣的霓虹终于缩成天际一点微光。",
    },
    {
        "id": 3, "chapter_idx": 0, "chapter": "第一章 · 离港与海难", "title": "无风死海",
        "src": "shot03_windless_night_compass_v2_1797674108913.jpg",
        "bg": "#161029", "accent": "#ce93d8", "fx": "violet_mist", "sfx": "ominous", "dur": 4.2,
        "pan": [[-1.0, 0.6], [1.4, -0.8]],
        "text": "第三夜，风忽然停了。暗紫色的海雾漫上甲板，手中罗盘疯狂打转。",
    },
    {
        "id": 4, "chapter_idx": 0, "chapter": "第一章 · 离港与海难", "title": "紫汐漩涡",
        "src": "night_of_the_violet_tide_1797607435495.jpg",
        "bg": "#170c26", "accent": "#e0a3ff", "fx": "vortex", "sfx": "storm", "dur": 4.0,
        "pan": [[1.2, 0.8], [-1.5, -1.0]],
        "text": "海面骤然裂开不属于任何海图的紫雾漩涡——船体折断，你紧抱浮木坠入惊涛。",
    },
    {
        "id": 5, "chapter_idx": 0, "chapter": "第一章 · 离港与海难", "title": "坠入深眠",
        "src": "shot_05_sinking_into_the_dream_1797674072049.jpg",
        "bg": "#121029", "accent": "#ffd580", "fx": "dream_sink", "sfx": "dream", "dur": 4.4,
        "pan": [[0.0, -1.5], [0.0, 1.5]],
        "text": "冰冷的海水淹没了意识，可深海之下却涌起暖金色的微光——你坠入了一场漫长的梦。",
    },
    # 第二章 · 梦中荒岛安家
    {
        "id": 6, "chapter_idx": 1, "chapter": "第二章 · 梦中荒岛安家", "title": "梦中绿洲",
        "src": "shot06_dream_oasis_violet_stall_1797675109264.jpg",
        "bg": "#211926", "accent": "#d8b4fe", "fx": "dawn", "sfx": "chime", "dur": 4.2,
        "pan": [[-1.6, 0.4], [1.6, -0.6]],
        "text": "梦里，潮水把你送上了一座翠绿海岸——岸坡边竟立着一座紫雾萦绕、挂着风铃与幽灯的奇异无人商亭。",
    },
    {
        "id": 7, "chapter_idx": 1, "chapter": "第二章 · 梦中荒岛安家", "title": "耕作与炊烟",
        "src": "shot_07_harvest_and_hearth_1797674080373.jpg",
        "bg": "#242214", "accent": "#ffe082", "fx": "dawn", "sfx": "soft", "dur": 3.6,
        "pan": [[1.4, 0.5], [-1.4, -0.5]],
        "text": "你学会了开垦播种、灌溉丰收，在石灶铁锅的热气里，用一饭一蔬安顿身心。",
    },
    {
        "id": 8, "chapter_idx": 1, "chapter": "第二章 · 梦中荒岛安家", "title": "牧场与炉火",
        "src": "shot08_cozy_farmhouse_firelight_1797674079174.jpg",
        "bg": "#1c1521", "accent": "#ffbe6b", "fx": "embers", "sfx": "warm", "dur": 3.8,
        "pan": [[-1.2, 0.4], [1.2, -0.4]],
        "text": "木屋亮起暖灯，牧场牛羊成群；庭院的篝火温柔守夜，将紫雾暗影挡在林外。",
    },
    {
        "id": 9, "chapter_idx": 1, "chapter": "第二章 · 梦中荒岛安家", "title": "修船出海",
        "src": "shot_09_setting_sail_home_1797674085171.jpg",
        "bg": "#152530", "accent": "#80deea", "fx": "horizon", "sfx": "sail", "dur": 3.8,
        "pan": [[-1.4, 0.2], [1.6, -0.5]],
        "text": "直到你亲手修好了海边码头与帆船，升起白帆冲向迷雾——你想回家。",
    },
    # 第三章 · 梦中群岛激战与远域奇观
    {
        "id": 10, "chapter_idx": 2, "chapter": "第三章 · 梦中群岛激战", "title": "冲破雾墙",
        "src": "shot10_mist_wall_pixelart_1797674109073.jpg",
        "bg": "#122633", "accent": "#a5d6a7", "fx": "horizon", "sfx": "wonder", "dur": 4.4,
        "pan": [[0.0, 1.0], [0.0, -1.2]],
        "text": "劈开雾墙的瞬间，一整片奇幻群岛铺展眼前——极远处，甚至浮着火山与云端天岛的剪影！",
    },
    {
        "id": 11, "chapter_idx": 2, "chapter": "第三章 · 梦中群岛激战", "title": "炽沙遗屿",
        "src": "shot_11_scorching_sands_isle_1797674101762.jpg",
        "bg": "#2b1e12", "accent": "#ffcc80", "fx": "sand", "sfx": "soft", "dur": 3.4,
        "pan": [[-1.5, 0.5], [1.5, -0.5]],
        "text": "向南踏入炽热沙海与古老神庙，远海那座冒烟的熔岩火山在热浪中若隐若现。",
    },
    {
        "id": 12, "chapter_idx": 2, "chapter": "第三章 · 梦中群岛激战", "title": "沙海交锋",
        "src": "battle_on_the_burning_sands_pixel_1797674130391.jpg",
        "bg": "#2e1c0e", "accent": "#ffd54f", "fx": "battle_gold", "sfx": "clash", "dur": 3.2,
        "pan": [[-1.8, 0.0], [1.8, -0.4]],
        "text": "面对苏醒的沙岩魔像与巨蝎，你孤身挥剑，劈开漫天黄沙！",
    },
    {
        "id": 13, "chapter_idx": 2, "chapter": "第三章 · 梦中群岛激战", "title": "霜冠雪岭",
        "src": "frostcrown_snow_peaks_1797674102099.jpg",
        "bg": "#111b2b", "accent": "#80d8ff", "fx": "snow", "sfx": "chime", "dur": 3.6,
        "pan": [[1.4, 0.6], [-1.4, -0.8]],
        "text": "向北破冰登峰，极光与温泉之间，高空云端静静悬着一座神秘的天空浮岛。",
    },
    {
        "id": 14, "chapter_idx": 2, "chapter": "第三章 · 梦中群岛激战", "title": "冰崖死斗",
        "src": "shot14_duel_frozen_cliff_pixel_1797674124499.jpg",
        "bg": "#0e1a29", "accent": "#84ffff", "fx": "snow", "sfx": "clash", "dur": 3.2,
        "pan": [[1.6, 0.0], [-1.6, -0.5]],
        "text": "绝壁暴雪之中，你闪身避开霜甲巨兽的冰拳重击，孤身迎战严寒。",
    },
    {
        "id": 15, "chapter_idx": 2, "chapter": "第三章 · 梦中群岛激战", "title": "沉船泽国",
        "src": "shot_15_shipwreck_marsh_v3_1797674155636.jpg",
        "bg": "#0e211c", "accent": "#64ffda", "fx": "spores", "sfx": "ominous", "dur": 3.4,
        "pan": [[-1.2, 0.6], [1.2, -0.6]],
        "text": "向东潜入无数失事巨船堆积而成的荧光泽国，一盏暖灯照开毒瘴。",
    },
    {
        "id": 16, "chapter_idx": 2, "chapter": "第三章 · 梦中群岛激战", "title": "泽国突围",
        "src": "shot16_shipwreck_marsh_kraken_1797674139291.jpg",
        "bg": "#0f241a", "accent": "#ffb74d", "fx": "battle_gold", "sfx": "clash", "dur": 3.2,
        "pan": [[-1.6, 0.2], [1.6, -0.4]],
        "text": "沉船甲板之上，你以烈焰剑芒斩断沼泽海怪的触须，拼齐通往终点的海图！",
    },
    # 第四章 · 梦中亡灵之园与终局决战
    {
        "id": 17, "chapter_idx": 3, "chapter": "第四章 · 亡灵之园与终局决战", "title": "亡灵之园·海岸全景",
        "src": "shot17_shores_of_vast_undead_island_sailboat_1797674142259.jpg",
        "bg": "#180f26", "accent": "#ce93d8", "fx": "violet_mist", "sfx": "ominous", "dur": 4.2,
        "pan": [[-1.4, 0.6], [1.4, -0.8]],
        "text": "航路的尽头，是疆域庞大的亡灵之园——幽灵飘荡、骷髅与僵兵列阵，远海映着火山与天岛微光。",
    },
    {
        "id": 18, "chapter_idx": 3, "chapter": "第四章 · 亡灵之园与终局决战", "title": "驰骋亡灵荒原",
        "src": "shot18_undead_warhorse_vs_legions_1797674133159.jpg",
        "bg": "#1a0e29", "accent": "#80d8ff", "fx": "battle_violet", "sfx": "clash", "dur": 3.8,
        "pan": [[-2.0, 0.2], [2.0, -0.2]],
        "text": "你驯服并跨上燃着幽蓝魂火的亡灵战马，孤身纵剑冲破亡灵战象、骷髅骑士与僵兵大军！",
    },
    {
        "id": 19, "chapter_idx": 3, "chapter": "第四章 · 亡灵之园与终局决战", "title": "幽灵古堡与巨魔",
        "src": "shot19_ghost_citadel_undead_troll_1797674130509.jpg",
        "bg": "#171126", "accent": "#ffb74d", "fx": "battle_gold", "sfx": "clash", "dur": 3.4,
        "pan": [[1.6, 0.4], [-1.6, -0.4]],
        "text": "杀入幽灵盘旋的苍白古堡，在亡灵巨魔崩碎石柱的重击下灵巧反击！",
    },
    {
        "id": 20, "chapter_idx": 3, "chapter": "第四章 · 亡灵之园与终局决战", "title": "驾驭紫云骨龙",
        "src": "shot20_riding_bone_dragon_1797674131353.jpg",
        "bg": "#160d2b", "accent": "#b388ff", "fx": "vortex", "sfx": "storm", "dur": 4.0,
        "pan": [[-1.8, 0.8], [1.8, -0.8]],
        "text": "高空雷云之间，你驾驭翼展遮天的远古骨龙乘风破浪，直扑归乡大灯塔之巅！",
    },
    {
        "id": 21, "chapter_idx": 3, "chapter": "第四章 · 亡灵之园与终局决战", "title": "亡灵君主·恶魔形态",
        "src": "shot_21_final_clash_demon_lord_1797674131576.jpg",
        "bg": "#1a0a24", "accent": "#ffab40", "fx": "boss_clash", "sfx": "boss", "dur": 4.6,
        "pan": [[-1.0, 0.4], [1.2, -0.4]],
        "text": "王座广场上，化作恶魔之姿的亡灵君主展开蔽天黑翼——你燃起人间烟火的剑芒，与之一战定乾坤！",
    },
    {
        "id": 22, "chapter_idx": 3, "chapter": "第四章 · 亡灵之园与终局决战", "title": "重燃归乡灯塔",
        "src": "shot22_homecoming_lighthouse_pixel_1797674173760.jpg",
        "bg": "#1b1626", "accent": "#ffe082", "fx": "dawn", "sfx": "triumph", "dur": 4.2,
        "pan": [[0.8, 0.8], [-1.0, -0.8]],
        "text": "恶魔君主碎作漫天温柔紫星，百年大灯塔重燃金光，一举劈开紫雾风暴！",
    },
    {
        "id": 23, "chapter_idx": 3, "chapter": "第四章 · 亡灵之园与终局决战", "title": "乘风归乡",
        "src": "shot_23_sailing_home_golden_winds_1797674157665.jpg",
        "bg": "#261d17", "accent": "#ffcc80", "fx": "dawn", "sfx": "warm", "dur": 4.2,
        "pan": [[-1.2, 0.2], [1.4, -0.4]],
        "text": "历经千帆，帆船沐浴夕阳驶向熟悉的灯火港湾——“终于……回家了。”",
    },
    # 第五章 · 梦醒反转
    {
        "id": 24, "chapter_idx": 4, "chapter": "第五章 · 梦醒时刻", "title": "晨光碎梦",
        "src": "shot_24_shattering_of_the_dream_1797674151043.jpg",
        "bg": "#2b271e", "accent": "#fff59d", "fx": "shatter", "sfx": "shatter", "dur": 4.2,
        "pan": [[0.0, 0.0], [0.0, -0.8]],
        "text": "然而，港湾的温暖灯火却在刺眼的晨光中缓缓碎裂，化作耳畔轻柔的拍岸潮声……",
    },
    {
        "id": 25, "chapter_idx": 4, "chapter": "第五章 · 梦醒时刻", "title": "海边沙滩初醒",
        "src": "shot25_awakening_seaside_shore_1797675117778.jpg",
        "bg": "#1a2422", "accent": "#ffe082", "fx": "horizon", "sfx": "soft", "dur": 4.4,
        "pan": [[-1.2, 0.4], [1.2, -0.4]],
        "text": "只有海浪轻拍脚踝。你在陌生海滩上浑身湿透地撑起身子——原来，那全是一场梦。",
    },
    # 第六章 · 真正的探险开始
    {
        "id": 26, "chapter_idx": 5, "chapter": "第六章 · 真正的探险开始", "title": "似曾相识的孤岛",
        "src": "shot_26_seaside_oasis_stall_1797675117473.jpg",
        "bg": "#1e1a26", "accent": "#d8b4fe", "fx": "dawn", "sfx": "chime", "dur": 4.6,
        "pan": [[-1.4, 0.4], [1.4, -0.4]],
        "text": "可当你顺着海岸抬起头，溪流草坡旁那座萦绕着暗紫雾气的风铃商亭……竟与梦里一模一样！",
    },
    {
        "id": 27, "chapter_idx": 5, "chapter": "第六章 · 真正的探险开始", "title": "真正的启程",
        "src": "shot27_real_adventure_begins_1797674159043.jpg",
        "bg": "#14242e", "accent": "#ffe082", "fx": "horizon", "sfx": "triumph", "dur": 5.0,
        "pan": [[0.0, 0.8], [0.0, -1.0]],
        "text": "望着岸边破败的旧码头与深不见底的雾海，你握紧行囊——如果梦是真的，那就亲手开启真正的探险吧！",
    },
]

CHAPTERS = [
    {"idx": 0, "name": "一·海难", "start": 0},
    {"idx": 1, "name": "二·安家", "start": 5},
    {"idx": 2, "name": "三·群岛战", "start": 9},
    {"idx": 3, "name": "四·亡灵岛", "start": 16},
    {"idx": 4, "name": "五·梦醒", "start": 23},
    {"idx": 5, "name": "六·启程", "start": 25},
]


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
  <p class="cover-sub">27 幕完整序章微电影 · 独立预览版<br>启航遇难 → 梦中安家 → 群岛激战 → 亡灵战马与骨龙决战恶魔君主 → 绿洲梦醒启程</p>
  <button id="startBtn" class="btn finish" style="font-size:16px;padding:10px 28px;margin-top:8px;">▶ 开始放映（含合成音效）</button>
  <p style="font-size:12px;opacity:0.55;margin:0;">空格/点击：下一幕 · P：暂停/连播 · ←/→：翻页 · R：重播 · F：全屏</p>
</div>

<div class="frame">
  <div class="header">
    <div class="title-wrap">
      <span id="chapterEl" class="chapter"></span>
      <span id="counterEl" class="counter"></span>
    </div>
    <div class="tools">
      <button id="autoBtn" class="btn active">自动连播：开 [P]</button>
      <button id="muteBtn" class="btn">音效：开</button>
      <button id="replayBtn" class="btn">重播 [R]</button>
      <button id="fsBtn" class="btn">全屏 [F]</button>
    </div>
  </div>

  <div class="chapters-bar" id="chaptersBar"></div>

  <div class="viewport" id="viewport">
    <img id="imgA" class="slide-img" alt="" />
    <img id="imgB" class="slide-img" alt="" />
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
const fxCanvas = document.getElementById('fxCanvas');
const ctx = fxCanvas.getContext('2d');
const chapterEl = document.getElementById('chapterEl');
const counterEl = document.getElementById('counterEl');
const textboxEl = document.getElementById('textbox');
const autoBar = document.getElementById('autoBar');
const pauseBadge = document.getElementById('pauseBadge');
const prevBtn = document.getElementById('prevBtn');
const nextBtn = document.getElementById('nextBtn');
const autoBtn = document.getElementById('autoBtn');
const muteBtn = document.getElementById('muteBtn');
const timelineEl = document.getElementById('timeline');
const chaptersBar = document.getElementById('chaptersBar');
const startCover = document.getElementById('startCover');
const endCover = document.getElementById('endCover');

let idx = 0, useA = true, elapsed = 0, reveal = 0;
let autoPlay = true, started = false, ended = false, muted = false;
let particles = [], lastTs = 0, audioCtx = null;

// Preload images in background
SHOTS.forEach(s => {{ const im = new Image(); im.src = s.file; }});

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
    el.textContent = ch.name;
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

  document.body.style.backgroundColor = s.bg;
  chapterEl.textContent = `${{s.chapter}}  ·  ${{s.title}}`;
  chapterEl.style.color = s.accent;
  counterEl.textContent = `镜头 ${{String(s.id).padStart(2, '0')}} / ${{SHOTS.length}}`;
  textboxEl.textContent = '';
  autoBar.style.width = '0%';
  prevBtn.disabled = idx === 0;
  if (idx === SHOTS.length - 1) {{
    nextBtn.textContent = '踏上翠汐初岛 [空格]';
    nextBtn.className = 'btn finish';
  }} else {{
    nextBtn.textContent = '下一幕 [空格] →';
    nextBtn.className = 'btn primary';
  }}

  // Crossfade between imgA & imgB with smooth Ken Burns GPU transform
  const nextImg = useA ? imgA : imgB;
  const oldImg = useA ? imgB : imgA;
  useA = !useA;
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
  if (sound && started) playCue(s.sfx);
}}

function toggleAuto() {{
  autoPlay = !autoPlay;
  autoBtn.textContent = autoPlay ? '自动连播：开 [P]' : '自动连播：暂停 [P]';
  autoBtn.classList.toggle('active', autoPlay);
  pauseBadge.classList.toggle('show', !autoPlay);
}}

function advance(manual = true) {{
  if (!started) {{ startMovie(); return; }}
  if (ended) {{ showShot(0, true); return; }}
  const full = SHOTS[idx].text;
  if (manual && reveal < full.length) {{
    reveal = full.length;
    textboxEl.textContent = full;
    return;
  }}
  if (idx < SHOTS.length - 1) showShot(idx + 1, true);
  else {{ ended = true; endCover.classList.remove('hide'); }}
}}

function startMovie() {{
  started = true;
  startCover.classList.add('hide');
  showShot(0, true);
}}

function tick(ts) {{
  const dt = Math.min(0.05, (ts - (lastTs || ts)) / 1000);
  lastTs = ts;
  const s = SHOTS[idx];

  if (started && !ended) {{
    if (autoPlay) elapsed += dt;
    else elapsed += dt * 0.25; // keep subtle ambient shimmer when paused

    const full = s.text;
    if (reveal < full.length) {{
      reveal = Math.min(full.length, reveal + dt * 32);
      textboxEl.textContent = full.slice(0, Math.floor(reveal));
    }}

    // Smooth Ken Burns transform on current active slide
    const curImg = useA ? imgB : imgA;
    const kProg = Math.min(1, elapsed / Math.max(3.5, s.dur * 1.4));
    const scale = 1.03 + 0.065 * kProg;
    const tx = s.pan[0][0] + (s.pan[1][0] - s.pan[0][0]) * kProg;
    const ty = s.pan[0][1] + (s.pan[1][1] - s.pan[0][1]) * kProg;
    curImg.style.transform = `scale(${{scale.toFixed(4)}}) translate(${{tx.toFixed(2)}}%, ${{ty.toFixed(2)}}%)`;

    if (autoPlay) {{
      const pct = Math.min(100, (elapsed / s.dur) * 100);
      autoBar.style.width = pct.toFixed(1) + '%';
      if (elapsed >= s.dur) advance(false);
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

document.getElementById('startBtn').onclick = startMovie;
document.getElementById('viewport').onclick = () => advance(true);
textboxEl.onclick = () => advance(true);
nextBtn.onclick = () => advance(true);
prevBtn.onclick = () => {{ if (idx > 0) showShot(idx - 1, true); }};
autoBtn.onclick = toggleAuto;
muteBtn.onclick = () => {{ muted = !muted; muteBtn.textContent = muted ? '音效：关' : '音效：开'; }};
document.getElementById('replayBtn').onclick = () => {{ started = true; startCover.classList.add('hide'); showShot(0, true); }};
document.getElementById('againBtn').onclick = () => showShot(0, true);
document.getElementById('backLastBtn').onclick = () => {{ ended = false; endCover.classList.add('hide'); if (autoPlay) toggleAuto(); showShot(SHOTS.length - 1, false); }};
document.getElementById('fsBtn').onclick = () => {{
  if (!document.fullscreenElement) document.documentElement.requestFullscreen().catch(() => {{}});
  else document.exitFullscreen().catch(() => {{}});
}};
window.addEventListener('keydown', e => {{
  if (['Space', 'Enter', 'ArrowRight', 'KeyD'].includes(e.code)) {{ e.preventDefault(); advance(true); }}
  else if (['ArrowLeft', 'KeyA'].includes(e.code) && idx > 0) showShot(idx - 1, true);
  else if (e.code === 'KeyP') toggleAuto();
  else if (e.code === 'KeyR') {{ started = true; startCover.classList.add('hide'); showShot(0, true); }}
  else if (e.code === 'KeyF') document.getElementById('fsBtn').click();
}});

buildNav();
showShot(0, false);
requestAnimationFrame(tick);
</script>
</body>
</html>
"""


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    manifest = []
    total_bytes = 0
    for s in SHOTS:
        src_path = BRAIN / s["src"]
        if not src_path.exists():
            raise FileNotFoundError(f"Missing generated shot {s['id']}: {src_path}")
        out_name = f"shot_{s['id']:02d}.png"
        out_path = OUT_DIR / out_name
        im = Image.open(src_path).convert("RGB").resize((960, 540), Image.Resampling.LANCZOS)
        im.save(out_path, optimize=True)
        sz = out_path.stat().st_size
        total_bytes += sz
        entry = {k: v for k, v in s.items() if k != "src"}
        entry["file"] = out_name
        manifest.append(entry)
    (OUT_DIR / "storyboard.json").write_text(json.dumps(manifest, ensure_ascii=False, indent=2), encoding="utf-8")
    html_path = OUT_DIR / "watch_prologue_27.html"
    html_path.write_text(build_html(manifest), encoding="utf-8")
    print(f"Packaged {len(manifest)} shots into {OUT_DIR.relative_to(ROOT)} (total {total_bytes / 1024 / 1024:.2f} MB)")
    print(f"Built standalone player: {html_path.relative_to(ROOT)}")


if __name__ == "__main__":
    main()
