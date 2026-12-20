"""Generate 5 cinematic chapter BGM loops and 54 bilingual (ZH/EN) neural TTS voiceovers for the 27-shot prologue.

Usage:
  python tools/build_intro_audio.py --bgm-only    # offline numpy synthesis -> game/assets/bgm/intro_*.wav
  python tools/build_intro_audio.py --voice-only  # Microsoft Neural TTS -> game/assets/intro/voice/{zh,en}/shot_01..27.mp3
  python tools/build_intro_audio.py               # run both
"""
from __future__ import annotations

import argparse
import asyncio
import json
import math
import wave
from pathlib import Path
import numpy as np

ROOT = Path(__file__).resolve().parents[1]
BGM_DIR = ROOT / "game" / "assets" / "bgm"
VOICE_DIR = ROOT / "game" / "assets" / "intro" / "voice"
DOC_DIR = ROOT / "docs" / "intro-27"

SR = 22050
ZH_VOICE = "zh-CN-YunjianNeural"
EN_VOICE = "en-GB-RyanNeural"
EN_FALLBACK = "en-US-AndrewMultilingualNeural"

SCRIPTS = [
    (1,
     "城市从不肯熄灯。雨夜里，我买下了一张没有归期的船票。",
     "The city never slept. On a rain-drenched night, I bought a ticket with no return."),
    (2,
     "客船缓缓离岸。身后喧嚣的霓虹，终于缩成天际一点微光。",
     "The liner slipped from the harbor, until the neon clamor shrank to a single ember on the horizon."),
    (3,
     "第三夜，风停了。暗紫海雾悄然漫上甲板，罗盘在我掌心失控打转。",
     "On the third night, the wind died. Violet mist crept over the deck, and the compass spun wild in my palm."),
    (4,
     "海面骤然裂开无名漩涡——船体折断，我紧抱浮木坠入惊涛。",
     "The sea tore open into an uncharted vortex—the hull snapped, and I clung to driftwood in the storm."),
    (5,
     "寒潮没过呼吸，深海之下却浮起暖金微光。我坠入了一场漫长的梦。",
     "Cold tides claimed my breath, yet a warm golden light rose from the deep—and drew me into a dream."),
    (6,
     "潮水将我托上翠绿海岸。岸坡尽头，紫雾轻绕，一座挂着风铃的无人商亭静候来客。",
     "The tide bore me to an emerald shore, where a mist-wreathed violet stall chimed softly in the dawn."),
    (7,
     "翻土、播种、候雨收成。一锅热腾腾的灶火炊烟，安顿了我漂泊的身心。",
     "I tilled the soil and reaped the seasons—finding quiet peace in the steam of a warm hearth pot."),
    (8,
     "暖灯亮起，牛羊入栏。庭院的篝火彻夜未熄，将林外紫雾挡在梦境之外。",
     "Lanterns warmed the cabin, herds filled the yard, and my campfire kept the purple night-mist at bay."),
    (9,
     "可思念终究漫过海岸。我修好旧船，升起白帆——我想回家。",
     "Yet longing still called from beyond the shore. I mended an old boat and raised its sail—I wanted home."),
    (10,
     "劈开雾墙的刹那，群岛铺展天际——极远处，火山与云端浮岛若隐若现。",
     "Beyond the mist wall lay a boundless archipelago—with a distant volcano and a sky isle adrift in the clouds."),
    (11,
     "南方的风卷着滚烫黄沙。残破神庙之外，熔岩火山正吐出赤红烟柱。",
     "Southward, hot winds swept sunken temples, while a crimson volcano smoldered across the sea."),
    (12,
     "沙岩魔像苏醒，巨蝎伏沙而起。我孤身挥剑，斩开漫天黄沙！",
     "Sandstone golem and giant scorpion stirred from the dunes—I drew my blade and cleft the desert storm."),
    (13,
     "北境极光垂落冰峰。漫天飞雪之上，一座天空浮岛静悬云端。",
     "Northward, auroras draped the frost-crowned peaks, and a silent sky island hovered above the snow."),
    (14,
     "暴雪绝壁间，冰拳砸裂寒岩。我迎风闪身，与严寒正面相锋。",
     "On blizzard cliffs, frost fists shattered stone—yet I stood my ground against the howling cold."),
    (15,
     "东方雾泽堆满失事巨船。我提着一盏孤灯，照开幽绿毒瘴。",
     "Eastward lay a glowing marsh of sunken hulls, where my lone warm lantern parted the emerald miasma."),
    (16,
     "腐朽甲板上，烈焰剑芒斩断海怪触须——最后一片归乡海图，终于入手！",
     "On a rotting deck, my flame-lit blade severed the kraken's grasp—and claimed the final piece of the chart."),
    (17,
     "航路尽头，是辽阔的亡灵之园。幽灵游荡，骷髅与僵兵列阵，黑塔在远海火山与天岛间矗立。",
     "At journey's end rose the vast Undead Isle—ghosts drifting over skeletal ranks beneath a dark lighthouse."),
    (18,
     "幽蓝魂火在蹄下燃起。我跨上亡灵战马，纵剑冲破战象与骸骨大军！",
     "Blue soul-fire blazed beneath the hooves—astride an undead warhorse, I charged straight through war elephants and bone legions."),
    (19,
     "苍白古堡幽影盘旋，亡灵巨魔挥柱砸落——我在碎石火光中灵巧反斩！",
     "Through the ghost-haunted citadel, stone pillars crashed—and I answered the undead troll with a flash of fire."),
    (20,
     "雷云翻涌，星翼蔽空。我驾驭远古骨龙破云直上，扑向大灯塔之巅！",
     "Through violet thunderclouds I rode an ancient bone dragon, soaring straight toward the Great Lighthouse peak."),
    (21,
     "王座之上，黑翼遮天，紫雷贯地。而我举起的，是一缕不肯熄灭的人间烟火！",
     "On the throne plaza, demon wings blotted the sky—and I met his dark lightning with a blade of living hearth-fire."),
    (22,
     "魔影化作漫天温柔紫星。百年灯塔重燃金光，一举劈开无尽风暴！",
     "The demon lord dissolved into gentle violet stars, and the ancient beacon blazed anew, splitting the century-old storm."),
    (23,
     "夕阳铺满海面，帆船驶向熟悉的灯火港湾。“终于……回家了。”",
     "Golden sunset warmed the sea as my sail glided toward a familiar harbor. \"At long last... home.\""),
    (24,
     "然而，港湾的温暖灯火却在晨光中悄然碎裂，化作耳畔轻柔的潮声……",
     "Yet the harbor's warm lights rippled and shattered in the morning sun, fading into the hush of real waves..."),
    (25,
     "潮水漫过脚踝，冰冷而真实。我湿透着撑起身子——原来千帆历尽，不过南柯一梦。",
     "Cold tide lapped at my boots. Soaked on a quiet beach, I rose—every voyage, every battle, had been a dream."),
    (26,
     "可当我顺着海岸抬起头——溪坡旁那座紫雾萦绕的风铃商亭，竟与梦里一模一样。",
     "Yet when I looked along the sunlit shore—that same mist-wreathed violet wind-chime stall stood before my eyes."),
    (27,
     "旧码头仍在，雾海未散。我握紧行囊——既然梦已指路，那就亲自走一遭吧！",
     "The broken pier waited; the mist sea shimmered beyond. I gripped my pack—if the dream was real, my true journey begins now."),
]


# ==================== Musical Synthesizer (5 Cinematic Chapter BGMs) ====================

def midi_hz(note: float) -> float:
    return 440.0 * (2.0 ** ((note - 69.0) / 12.0))


def add_note(buf: np.ndarray, start_s: float, dur_s: float, midi: float, amp: float, inst: str) -> None:
    n = len(buf)
    i0 = int(start_s * SR)
    length = int(dur_s * SR)
    if length <= 8:
        return
    t = np.arange(length, dtype=np.float64) / SR
    f = midi_hz(midi)
    w = 2.0 * math.pi * f * t

    if inst == "piano":
        # Warm felted upright piano with gentle decay and subtle 2nd/3rd harmonics
        sig = 0.68 * np.sin(w) + 0.22 * np.sin(2 * w) * np.exp(-t * 2.2) + 0.08 * np.sin(3 * w) * np.exp(-t * 4.0)
        env = np.minimum(1.0, t / 0.014) * np.exp(-t * (2.0 / max(0.35, dur_s)))
    elif inst == "pad":
        # Lush warm detuned string pad
        sig = (
            0.42 * np.sin(w)
            + 0.26 * np.sin(w * 1.003 + 0.4)
            + 0.22 * np.sin(w * 0.997 + 1.1)
            + 0.10 * np.sin(2 * w)
        )
        atk = np.minimum(1.0, t / min(0.55, dur_s * 0.35))
        rel = np.minimum(1.0, np.maximum(0.0, (dur_s - t) / min(0.65, dur_s * 0.35)))
        env = atk * rel
    elif inst == "harp":
        # Sparkling plucked harp / wind-chime
        sig = 0.72 * np.sin(w) + 0.20 * np.sin(2 * w) * np.exp(-t * 3.5) + 0.08 * np.sin(4 * w) * np.exp(-t * 7.0)
        env = np.minimum(1.0, t / 0.008) * np.exp(-t * 2.8)
    elif inst == "flute":
        # Warm pastoral wooden flute with gentle vibrato
        vib = 1.0 + 0.004 * np.sin(2.0 * math.pi * 5.2 * t)
        phase = np.cumsum(2.0 * math.pi * f * vib / SR)
        sig = 0.78 * np.sin(phase) + 0.16 * np.sin(2 * phase) + 0.04 * np.sin(3 * phase)
        atk = np.minimum(1.0, t / 0.07)
        rel = np.minimum(1.0, np.maximum(0.0, (dur_s - t) / 0.12))
        env = atk * rel
    elif inst == "guitar":
        # Acoustic fingerpicked guitar
        sig = (
            0.60 * np.sin(w)
            + 0.25 * np.sin(2 * w) * np.exp(-t * 2.4)
            + 0.10 * np.sin(3 * w) * np.exp(-t * 4.5)
            + 0.05 * np.sin(4 * w) * np.exp(-t * 6.5)
        )
        env = np.minimum(1.0, t / 0.007) * np.exp(-t * 2.6)
    elif inst == "brass":
        # Heroic adventure French horn / warm brass
        sig = (
            0.52 * np.sin(w)
            + 0.28 * np.sin(2 * w)
            + 0.14 * np.sin(3 * w)
            + 0.06 * np.sin(4 * w)
        )
        atk = np.minimum(1.0, t / 0.06)
        rel = np.minimum(1.0, np.maximum(0.0, (dur_s - t) / 0.10))
        env = atk * rel
    elif inst == "spiccato":
        # Tight epic string ostinato
        sig = 0.55 * np.sin(w) + 0.28 * np.sin(2 * w) + 0.12 * np.sin(3 * w) + 0.05 * np.sin(4 * w)
        env = np.minimum(1.0, t / 0.012) * np.exp(-t * 7.5)
    elif inst == "drum":
        # Deep cinematic taiko drum hit (pitch drops from f to 0.52*f)
        rng = np.random.default_rng(int(start_s * 1000) + 17)
        freq_curve = f * (0.52 + 0.48 * np.exp(-t * 16.0))
        phase = np.cumsum(2.0 * math.pi * freq_curve / SR)
        thump = np.sin(phase) * np.exp(-t * 7.5)
        skin = rng.uniform(-1.0, 1.0, length) * np.exp(-t * 32.0) * 0.22
        sig = thump + skin
        env = np.minimum(1.0, t / 0.004)
    else:
        sig = np.sin(w)
        env = np.exp(-t * 2.5)

    out = sig * env * amp
    # Wrap-around seamlessly for perfect loop tails!
    idx = (i0 + np.arange(length)) % n
    np.add.at(buf, idx, out)


def add_ocean_wash(buf: np.ndarray, amp: float, seed: int) -> None:
    rng = np.random.default_rng(seed)
    n = len(buf)
    white = rng.uniform(-1.0, 1.0, n)
    # Simple warm low-pass smoothing (moving average kernel)
    kernel = np.hanning(45)
    kernel /= kernel.sum()
    smooth = np.convolve(np.concatenate([white[-22:], white, white[:22]]), kernel, mode="valid")[:n]
    t = np.arange(n) / SR
    swell = 0.45 + 0.55 * (0.5 - 0.5 * np.cos(2.0 * math.pi * t / (n / SR) * 2.0))
    buf += smooth * swell * amp


def apply_reverb_and_normalize(buf: np.ndarray, wet: float = 0.26, peak: float = 0.84) -> np.ndarray:
    # Multi-tap circular feedback delay gives warm studio hall tail that loops seamlessly!
    n = len(buf)
    rev = np.zeros(n, dtype=np.float64)
    for delay_ms, gain in [(43, 0.42), (79, 0.34), (127, 0.26), (191, 0.18), (277, 0.12)]:
        shift = int(SR * delay_ms / 1000.0) % n
        rev += np.roll(buf, shift) * gain
    # Gentle low-pass on reverb tail for warmth
    k = np.array([0.2, 0.3, 0.3, 0.2])
    rev = np.convolve(np.concatenate([rev[-2:], rev, rev[:1]]), k, mode="valid")[:n]
    mixed = buf * (1.0 - wet * 0.35) + rev * wet
    mixed = np.tanh(mixed * 1.15)
    m = np.max(np.abs(mixed))
    if m > 1e-6:
        mixed = mixed * (peak / m)
    return mixed


def save_wav(path: Path, samples: np.ndarray) -> None:
    pcm = np.clip(samples * 32767.0, -32767, 32767).astype("<i2")
    with wave.open(str(path), "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SR)
        wf.writeframes(pcm.tobytes())


def render_intro_voyage() -> np.ndarray:
    """Shots 01-03: Rainy dusk piano & gentle melancholic strings (Am -> F -> C -> E7)."""
    bpm = 84.0
    beat = 60.0 / bpm
    total_beats = 24
    buf = np.zeros(int(total_beats * beat * SR), dtype=np.float64)
    chords = [
        (0, [45, 52, 57, 60]),  # Am
        (6, [41, 48, 53, 57]),  # F
        (12, [48, 55, 60, 64]), # C
        (18, [40, 47, 52, 56]), # E
    ]
    for b0, notes in chords:
        for n in notes:
            add_note(buf, b0 * beat, 5.8 * beat, n, 0.11, "pad")
        arp = [notes[0], notes[1], notes[2], notes[3], notes[2], notes[1]]
        for i, n in enumerate(arp):
            add_note(buf, (b0 + i * 0.95) * beat, 1.8 * beat, n + 12, 0.16, "piano")
    melody = [
        (0.5, 2.0, 76), (2.5, 1.5, 72), (4.0, 2.0, 71),
        (6.5, 2.5, 69), (9.5, 2.0, 72),
        (12.5, 2.0, 76), (14.5, 1.5, 79), (16.0, 2.0, 76),
        (18.5, 2.5, 75), (21.5, 2.0, 71),
    ]
    for b, d, n in melody:
        add_note(buf, b * beat, d * beat, n, 0.21, "piano")
    add_ocean_wash(buf, 0.045, 101)
    return apply_reverb_and_normalize(buf, wet=0.32, peak=0.76)


def render_intro_storm() -> np.ndarray:
    """Shots 04-05: Deep mystic ocean vortex pulse & shimmering violet harp (Dm -> Bb -> Gm -> A)."""
    bpm = 96.0
    beat = 60.0 / bpm
    total_beats = 24
    buf = np.zeros(int(total_beats * beat * SR), dtype=np.float64)
    chords = [
        (0, [38, 45, 50, 53]),  # Dm
        (6, [34, 41, 46, 50]),  # Bb
        (12, [43, 50, 55, 58]), # Gm
        (18, [45, 52, 57, 61]), # A
    ]
    for b0, notes in chords:
        add_note(buf, b0 * beat, 5.8 * beat, notes[0], 0.22, "pad")
        add_note(buf, b0 * beat, 5.8 * beat, notes[2] + 12, 0.11, "pad")
        # Deep mystic pulse
        for k in range(6):
            add_note(buf, (b0 + k) * beat, 0.45 * beat, 36 + (notes[0] % 12), 0.22 if k in (0, 3) else 0.11, "drum")
        # Swirling harp 16th-like waves
        for k in range(12):
            hnote = notes[k % 4] + 24 + (12 if k >= 8 else 0)
            add_note(buf, (b0 + k * 0.5) * beat, 1.2 * beat, hnote, 0.12, "harp")
    add_ocean_wash(buf, 0.09, 202)
    return apply_reverb_and_normalize(buf, wet=0.36, peak=0.80)


def render_intro_oasis() -> np.ndarray:
    """Shots 06-10: Warm pastoral guitar, wooden flute & golden chimes (G -> D -> Em7 -> C)."""
    bpm = 104.0
    beat = 60.0 / bpm
    total_beats = 32
    buf = np.zeros(int(total_beats * beat * SR), dtype=np.float64)
    chords = [
        (0, [43, 50, 55, 59]),  # G
        (8, [50, 57, 62, 66]),  # D
        (16, [40, 47, 55, 59]), # Em7
        (24, [48, 55, 60, 64]), # C
    ]
    for b0, notes in chords:
        for n in notes:
            add_note(buf, b0 * beat, 7.6 * beat, n, 0.08, "pad")
        pat = [0, 2, 3, 2, 1, 2, 3, 1]
        for i, p in enumerate(pat):
            add_note(buf, (b0 + i) * beat, 1.3 * beat, notes[p] + 12, 0.15, "guitar")
        # Gentle wind chime sparkle on bar start
        add_note(buf, (b0 + 0.5) * beat, 1.6 * beat, notes[3] + 24, 0.08, "harp")
    flute_mel = [
        (0, 1.5, 74), (1.5, 0.5, 76), (2.0, 2.0, 79), (4.5, 1.5, 78), (6.0, 1.5, 76),
        (8, 2.0, 74), (10.5, 1.5, 71), (12.0, 3.0, 69),
        (16, 1.5, 71), (17.5, 0.5, 74), (18.0, 2.0, 76), (20.5, 1.5, 79), (22.0, 1.5, 76),
        (24, 2.0, 72), (26.0, 2.0, 74), (28.0, 3.5, 76),
    ]
    for b, d, n in flute_mel:
        add_note(buf, b * beat, d * beat, n, 0.22, "flute")
    return apply_reverb_and_normalize(buf, wet=0.28, peak=0.78)


def render_intro_battle() -> np.ndarray:
    """Shots 11-21: Heroic adventure strings, French horn & war drums (Em -> C -> D -> Bm / B7)."""
    bpm = 136.0
    beat = 60.0 / bpm
    total_beats = 32
    buf = np.zeros(int(total_beats * beat * SR), dtype=np.float64)
    chords = [
        (0, [40, 47, 52, 55]),  # Em
        (8, [36, 43, 48, 52]),  # C
        (16, [38, 45, 50, 54]), # D
        (24, [35, 42, 47, 51]), # B
    ]
    for b0, notes in chords:
        # Driving spiccato 8th-note ostinato
        for k in range(16):
            idx_n = [0, 1, 2, 1][k % 4]
            accent = 0.17 if k % 4 == 0 else 0.11
            add_note(buf, (b0 + k * 0.5) * beat, 0.42 * beat, notes[idx_n] + 12, accent, "spiccato")
        # Low dramatic pad
        add_note(buf, b0 * beat, 7.8 * beat, notes[0], 0.18, "pad")
        # War drum pattern
        for k, a in [(0, 0.34), (1.5, 0.22), (3, 0.26), (4, 0.32), (5.5, 0.22), (6.5, 0.20), (7.5, 0.24)]:
            add_note(buf, (b0 + k) * beat, 0.42 * beat, 44 if k in (0, 4) else 52, a, "drum")
    # Heroic brass/horn theme
    brass_mel = [
        (0, 1.5, 64), (1.5, 0.5, 67), (2.0, 2.0, 71), (4.0, 1.5, 74), (5.5, 0.5, 71), (6.0, 2.0, 69),
        (8, 1.5, 67), (9.5, 0.5, 69), (10.0, 2.0, 72), (12.0, 3.5, 71),
        (16, 1.5, 69), (17.5, 0.5, 71), (18.0, 2.0, 74), (20.0, 1.5, 76), (21.5, 0.5, 74), (22.0, 2.0, 71),
        (24, 2.0, 71), (26.0, 1.5, 69), (27.5, 0.5, 67), (28.0, 3.5, 66),
    ]
    for b, d, n in brass_mel:
        add_note(buf, b * beat, d * beat, n, 0.21, "brass")
    return apply_reverb_and_normalize(buf, wet=0.24, peak=0.84)


def render_intro_awaken() -> np.ndarray:
    """Shots 22-27: Triumphant dawn harp, hopeful piano & gentle ocean tide (C -> G/B -> Am -> F -> G)."""
    bpm = 88.0
    beat = 60.0 / bpm
    total_beats = 24
    buf = np.zeros(int(total_beats * beat * SR), dtype=np.float64)
    chords = [
        (0, [48, 55, 60, 64]),  # C
        (6, [47, 55, 59, 62]),  # G/B
        (12, [45, 52, 57, 60]), # Am
        (18, [41, 48, 53, 57]), # Fmaj7
    ]
    for b0, notes in chords:
        for n in notes:
            add_note(buf, b0 * beat, 5.8 * beat, n, 0.11, "pad")
        for i in range(6):
            add_note(buf, (b0 + i) * beat, 1.9 * beat, notes[i % 4] + 12, 0.14, "harp")
        add_note(buf, b0 * beat, 2.5 * beat, notes[0], 0.15, "piano")
    melody = [
        (0.0, 2.0, 76), (2.0, 1.0, 79), (3.0, 2.5, 84),
        (6.0, 2.0, 83), (8.0, 1.5, 79), (9.5, 2.0, 74),
        (12.0, 2.0, 76), (14.0, 1.5, 79), (15.5, 2.0, 81),
        (18.0, 2.5, 79), (20.5, 1.5, 76), (22.0, 2.0, 74),
    ]
    for b, d, n in melody:
        add_note(buf, b * beat, d * beat, n, 0.19, "piano")
        add_note(buf, b * beat, d * beat, n, 0.10, "flute")
    add_ocean_wash(buf, 0.055, 505)
    return apply_reverb_and_normalize(buf, wet=0.34, peak=0.78)


def generate_bgms() -> None:
    BGM_DIR.mkdir(parents=True, exist_ok=True)
    tracks = {
        "intro_voyage.wav": render_intro_voyage,
        "intro_storm.wav": render_intro_storm,
        "intro_oasis.wav": render_intro_oasis,
        "intro_battle.wav": render_intro_battle,
        "intro_awaken.wav": render_intro_awaken,
    }
    for fname, fn in tracks.items():
        out = BGM_DIR / fname
        samples = fn()
        save_wav(out, samples)
        dur = len(samples) / SR
        print(f"BGM {out.relative_to(ROOT)} ({dur:.1f}s, {out.stat().st_size // 1024} KB)")


# ==================== Pure-Python MP3 Duration Parser ====================

def mp3_duration_seconds(path: Path) -> float:
    """Parse MPEG audio frames to measure exact MP3 duration without external tools."""
    data = path.read_bytes()
    n = len(data)
    i = 0
    if n >= 10 and data[:3] == b"ID3":
        size = ((data[6] & 0x7F) << 21) | ((data[7] & 0x7F) << 14) | ((data[8] & 0x7F) << 7) | (data[9] & 0x7F)
        i = 10 + size

    br_v1_l3 = [0, 32, 40, 48, 56, 64, 80, 96, 112, 128, 160, 192, 224, 256, 320, 0]
    br_v2_l3 = [0, 8, 16, 24, 32, 40, 48, 56, 64, 80, 96, 112, 128, 144, 160, 0]
    sr_table = {
        3: [44100, 48000, 32000, 0],  # MPEG 1
        2: [22050, 24000, 16000, 0],  # MPEG 2
        0: [11025, 12000, 8000, 0],   # MPEG 2.5
    }

    total_sec = 0.0
    while i + 4 <= n:
        if data[i] == 0xFF and (data[i + 1] & 0xE0) == 0xE0:
            ver = (data[i + 1] >> 3) & 0x03
            layer = (data[i + 1] >> 1) & 0x03
            br_idx = (data[i + 2] >> 4) & 0x0F
            sr_idx = (data[i + 2] >> 2) & 0x03
            pad = (data[i + 2] >> 1) & 0x01
            if ver in sr_table and layer == 1 and 0 < br_idx < 15 and sr_idx < 3:
                sr = sr_table[ver][sr_idx]
                br = (br_v1_l3[br_idx] if ver == 3 else br_v2_l3[br_idx]) * 1000
                samples_per_frame = 1152 if ver == 3 else 576
                frame_len = int(samples_per_frame * br / (8 * sr)) + pad
                if frame_len >= 4:
                    total_sec += samples_per_frame / float(sr)
                    i += frame_len
                    continue
        i += 1
    return round(total_sec, 2) if total_sec > 0.2 else 4.0


# ==================== Bilingual Neural TTS (edge_tts) ====================

async def _synth_one(sem: asyncio.Semaphore, text: str, voice: str, rate: str, out_path: Path, fallback_voice: str = "") -> float:
    import edge_tts

    async with sem:
        last_err = None
        for v in ([voice, fallback_voice] if fallback_voice else [voice]):
            for attempt in range(3):
                try:
                    comm = edge_tts.Communicate(text, v, rate=rate)
                    await comm.save(str(out_path))
                    if out_path.exists() and out_path.stat().st_size > 1000:
                        return mp3_duration_seconds(out_path)
                except Exception as exc:  # noqa: BLE001
                    last_err = exc
                    await asyncio.sleep(0.8 * (attempt + 1))
        raise RuntimeError(f"Failed TTS for {out_path.name}: {last_err}")


async def generate_voices_async() -> dict:
    zh_dir = VOICE_DIR / "zh"
    en_dir = VOICE_DIR / "en"
    zh_dir.mkdir(parents=True, exist_ok=True)
    en_dir.mkdir(parents=True, exist_ok=True)
    DOC_DIR.mkdir(parents=True, exist_ok=True)

    sem = asyncio.Semaphore(4)
    tasks = []
    meta = []
    for shot_id, zh_txt, en_txt in SCRIPTS:
        zh_path = zh_dir / f"shot_{shot_id:02d}.mp3"
        en_path = en_dir / f"shot_{shot_id:02d}.mp3"
        tasks.append(_synth_one(sem, zh_txt, ZH_VOICE, "-4%", zh_path))
        tasks.append(_synth_one(sem, en_txt, EN_VOICE, "-5%", en_path, EN_FALLBACK))
        meta.append((shot_id, zh_path, en_path))

    results = await asyncio.gather(*tasks)
    durations = {"zh": {}, "en": {}}
    total_kb = 0
    for idx, (shot_id, zh_path, en_path) in enumerate(meta):
        dz = results[idx * 2]
        de = results[idx * 2 + 1]
        durations["zh"][f"{shot_id:02d}"] = dz
        durations["en"][f"{shot_id:02d}"] = de
        total_kb += (zh_path.stat().st_size + en_path.stat().st_size) // 1024
        print(f"VO shot_{shot_id:02d}: zh={dz:.2f}s  en={de:.2f}s")

    dur_file = DOC_DIR / "audio_durations.json"
    dur_file.write_text(json.dumps(durations, indent=2), encoding="utf-8")
    print(f"Generated 54 bilingual voiceover MP3s ({total_kb} KB total) -> {VOICE_DIR.relative_to(ROOT)}")
    return durations


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--bgm-only", action="store_true")
    parser.add_argument("--voice-only", action="store_true")
    args = parser.parse_args()

    if not args.voice_only:
        generate_bgms()
    if not args.bgm_only:
        asyncio.run(generate_voices_async())


if __name__ == "__main__":
    main()
