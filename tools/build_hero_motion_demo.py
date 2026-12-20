"""Build the side-by-side Plan A (Localized Character Shader) vs Plan B (3-Frame Pixel Animation) comparison demo.

Outputs:
  docs/intro-27/demo/shot_06_f1.png .. f3.png
  docs/intro-27/demo/shot_21_f1.png .. f3.png
  docs/intro-27/compare_hero_motion.html   (WebGL Plan A vs 3-Frame Plan B vs A+B Hybrid interactive viewer)
"""
from __future__ import annotations

import base64
import io
import json
from pathlib import Path
import numpy as np
from PIL import Image, ImageFilter

ROOT = Path(__file__).resolve().parents[1]
INTRO_DIR = ROOT / "docs" / "intro-27"
DEMO_DIR = INTRO_DIR / "demo"
BRAIN = Path(r"C:\Users\35361\.gemini\antigravity\brain\22b1d9bb-acbe-4438-b7db-03bad801ba8f")

SOURCES = {
    "06": [
        INTRO_DIR / "shot_06.png",
        BRAIN / "shot_06_frame2_v3_1797690777640.jpg",
        BRAIN / "shot_06_frame3_v3_1797690766385.jpg",
    ],
    "21": [
        INTRO_DIR / "shot_21.png",
        BRAIN / "shot_21_frame2_v2_1797690731367.jpg",
        BRAIN / "shot_21_frame3_1797690718506.jpg",
    ],
}


def stabilize_frame(base_img: Image.Image, next_img: Image.Image, low_thr: float = 9.0, high_thr: float = 24.0) -> Image.Image:
    """Lock static background pixels to Frame 1 to eliminate subtle JPEG/AI noise shimmer,
    while smoothly preserving every genuine character/scarf/flame/wing/chime motion pixel."""
    b = np.asarray(base_img, dtype=np.float32)
    n = np.asarray(next_img, dtype=np.float32)
    diff = np.max(np.abs(n - b), axis=2)
    # Soft threshold + slight dilation via blur so moving silhouettes have zero hard seams
    mask = np.clip((diff - low_thr) / (high_thr - low_thr), 0.0, 1.0)
    mask_img = Image.fromarray((mask * 255.0).astype(np.uint8), mode="L")
    mask_img = mask_img.filter(ImageFilter.MaxFilter(5)).filter(ImageFilter.GaussianBlur(radius=2.2))
    alpha = np.asarray(mask_img, dtype=np.float32)[..., None] / 255.0
    blended = np.clip(b * (1.0 - alpha) + n * alpha, 0, 255).astype(np.uint8)
    return Image.fromarray(blended, mode="RGB")


def to_data_url(img: Image.Image) -> str:
    buf = io.BytesIO()
    img.save(buf, format="JPEG", quality=92, optimize=True)
    b64 = base64.b64encode(buf.getvalue()).decode("ascii")
    return f"data:image/jpeg;base64,{b64}"


def prepare_frames() -> dict[str, list[str]]:
    DEMO_DIR.mkdir(parents=True, exist_ok=True)
    data_urls: dict[str, list[str]] = {}
    for sid, paths in SOURCES.items():
        base = Image.open(paths[0]).convert("RGB").resize((960, 540), Image.Resampling.LANCZOS)
        base.save(DEMO_DIR / f"shot_{sid}_f1.png", optimize=True)
        frames = [base]
        urls = [to_data_url(base)]
        for idx, p in enumerate(paths[1:], start=2):
            raw = Image.open(p).convert("RGB").resize((960, 540), Image.Resampling.LANCZOS)
            stab = stabilize_frame(base, raw)
            stab.save(DEMO_DIR / f"shot_{sid}_f{idx}.png", optimize=True)
            frames.append(stab)
            urls.append(to_data_url(stab))
        data_urls[sid] = urls
        # Also save a small animated preview GIF (ping-pong 1-2-3-2) for quick inspection
        gif_frames = [f.resize((480, 270), Image.Resampling.LANCZOS) for f in (frames[0], frames[1], frames[2], frames[1])]
        gif_frames[0].save(
            DEMO_DIR / f"shot_{sid}_planB.gif",
            save_all=True,
            append_images=gif_frames[1:],
            duration=240 if sid == "06" else 170,
            loop=0,
        )
        print(f"Prepared shot {sid}: 3 stabilized 960x540 PNGs + preview GIF in {DEMO_DIR.relative_to(ROOT)}")
    return data_urls


HTML_TEMPLATE = r"""<!DOCTYPE html>
<html lang="zh-CN">
<head>
<meta charset="utf-8" />
<meta name="viewport" content="width=device-width, initial-scale=1" />
<title>主角微动效果对比样片 · 方案 A（局部骨骼 Shader）vs 方案 B（3 帧像素动画）</title>
<style>
  * { box-sizing: border-box; }
  html, body {
    margin: 0; padding: 0; min-height: 100%;
    background: #12101a; color: #fff4db;
    font-family: "Microsoft YaHei", "PingFang SC", "Noto Sans CJK SC", sans-serif;
  }
  .wrap {
    max-width: 1380px; margin: 0 auto; padding: 18px 20px 28px;
    display: flex; flex-direction: column; gap: 14px;
  }
  .topbar {
    display: flex; align-items: center; justify-content: space-between;
    flex-wrap: wrap; gap: 12px;
    background: rgba(42, 28, 25, 0.94); border: 2px solid #e8b25d;
    border-radius: 10px; padding: 12px 16px;
  }
  h1 { margin: 0; font-size: 18px; color: #ffe082; letter-spacing: 0.5px; }
  .sub { font-size: 12.5px; color: #d6c3a8; margin-top: 3px; }
  .controls { display: flex; align-items: center; gap: 8px; flex-wrap: wrap; }
  .btn {
    background: #3a2b25; color: #fff0d1; border: 1.5px solid #9e6b3f;
    border-radius: 6px; padding: 6px 13px; font-size: 13px; cursor: pointer;
    transition: all 0.15s;
  }
  .btn:hover { background: #543d33; }
  .btn.active { background: #2f6848; border-color: #81c784; font-weight: 700; }
  .btn.shot-active { background: #5c3a25; border-color: #ffe082; color: #ffe082; font-weight: 700; }

  .grid {
    display: grid; grid-template-columns: repeat(2, minmax(0, 1fr)); gap: 16px;
  }
  @media (max-width: 960px) { .grid { grid-template-columns: 1fr; } }

  .card {
    background: rgba(34, 24, 22, 0.95);
    border: 2px solid #9e6b3f; border-radius: 10px;
    padding: 12px 14px; display: flex; flex-direction: column; gap: 10px;
  }
  .card.highlight { border-color: #ffe082; }
  .card-head {
    display: flex; align-items: center; justify-content: space-between; gap: 8px; flex-wrap: wrap;
  }
  .badge {
    display: inline-block; padding: 2px 9px; border-radius: 999px;
    font-size: 11.5px; font-weight: 700;
  }
  .badge.a { background: #2c4a6b; color: #bfe0ff; }
  .badge.b { background: #5a346e; color: #ecd2ff; }
  .card-title { font-size: 15px; font-weight: 700; color: #ffe082; }
  .stage {
    position: relative; width: 100%; aspect-ratio: 16 / 9;
    border-radius: 6px; overflow: hidden; border: 2px solid rgba(232,178,93,0.6);
    background: #0a0c12;
  }
  canvas { width: 100%; height: 100%; display: block; }
  .pill-tag {
    position: absolute; top: 8px; left: 8px;
    background: rgba(12, 10, 18, 0.78); border: 1px solid rgba(255,224,130,0.45);
    color: #ffe082; font-size: 11.5px; padding: 3px 8px; border-radius: 999px;
    pointer-events: none;
  }
  .meta-list {
    margin: 0; padding-left: 18px; font-size: 12.5px; color: #e2d4be; line-height: 1.65;
  }
  .sliders {
    display: flex; align-items: center; gap: 14px; flex-wrap: wrap;
    background: rgba(255,255,255,0.04); padding: 8px 12px; border-radius: 6px;
    font-size: 12.5px; color: #d9c6aa;
  }
  .sliders label { display: flex; align-items: center; gap: 6px; }
  .sliders input[type=range] { width: 110px; accent-color: #e8b25d; }
  .zoom-row {
    display: grid; grid-template-columns: repeat(2, minmax(0, 1fr)); gap: 16px;
  }
  .zoom-box {
    background: rgba(24, 18, 22, 0.92); border: 1.5px solid rgba(232,178,93,0.4);
    border-radius: 8px; padding: 10px 12px; display: flex; flex-direction: column; gap: 8px;
  }
  .zoom-stage {
    width: 100%; aspect-ratio: 16 / 9; border-radius: 5px; overflow: hidden;
    background: #090b10; border: 1px solid rgba(255,255,255,0.12);
  }
  .tip {
    background: rgba(47, 104, 72, 0.22); border: 1px solid #66bb6a;
    border-radius: 8px; padding: 10px 14px; font-size: 13px; color: #e8f5e9; line-height: 1.6;
  }
</style>
</head>
<body>
<div class="wrap">
  <div class="topbar">
    <div>
      <h1>主角微动效果对比样片：方案 A（实时局部骨骼 Shader） vs 方案 B（3 帧像素关键帧动画）</h1>
      <div class="sub">两幕代表镜头（静态海岸站立 vs 激烈 Boss 对决）同屏 1:1 实时对比，右侧还支持切换「B 纯逐帧」与「A+B 融合」</div>
    </div>
    <div class="controls">
      <button id="shot06Btn" class="btn shot-active">第 06 幕 · 梦中绿洲（静态站立）</button>
      <button id="shot21Btn" class="btn">第 21 幕 · 恶魔君主（激烈战斗）</button>
      <button id="zoomBtn" class="btn">🔍 聚焦主角特写：关</button>
      <button id="audioBtn" class="btn">🔊 试听配乐+旁白</button>
    </div>
  </div>

  <div class="grid">
    <!-- PLAN A -->
    <div class="card">
      <div class="card-head">
        <div>
          <span class="badge a">方案 A</span>
          <span class="card-title"> 实时局部骨骼着色器（单图零增体积）</span>
        </div>
        <span style="font-size:12px;color:#b8d4f0;">60fps · +0 MB · 适合全 27 幕</span>
      </div>
      <div class="stage">
        <canvas id="canvasA" width="960" height="540"></canvas>
        <div class="pill-tag" id="tagA">WebGL 实时着色器 · 脚部钉地呼吸/衣角摆动/剑锋与恶魔翼微动</div>
      </div>
      <div class="sliders">
        <label>微动幅度 <input id="ampA" type="range" min="0.4" max="2.0" step="0.1" value="1.15" /><span id="ampAVal">1.15x</span></label>
        <label><input id="envA" type="checkbox" checked /> 叠加环境水波/气浪</label>
      </div>
      <ul class="meta-list">
        <li><b>原理</b>：在原图上按主角脚部锚点做局部骨骼微变形（胸肩呼吸、头部轻晃、衣摆/围巾飘动、战斗蓄力前倾、恶魔翼起伏）。</li>
        <li><b>优点</b>：<b>0 额外体积</b>、丝滑 60fps、背景 100% 不变、全 27 幕一次搞定。</li>
        <li><b>边界</b>：属于 Live2D 式局部弹性微动，不会做出「抬手扶肩带」「换剑角度」「张嘴咆哮」等跨姿态动作。</li>
      </ul>
    </div>

    <!-- PLAN B -->
    <div class="card highlight">
      <div class="card-head">
        <div>
          <span class="badge b">方案 B</span>
          <span class="card-title"> 3 帧手绘感像素循环动画（可叠加 Shader）</span>
        </div>
        <span style="font-size:12px;color:#e3c4ff;">经典像素动画感 · 每幕约 +0.7 MB</span>
      </div>
      <div class="stage">
        <canvas id="canvasB" width="960" height="540"></canvas>
        <div class="pill-tag" id="tagB">3 帧像素循环（F1 → F2 → F3 → F2）· 背景稳定锁帧</div>
      </div>
      <div class="sliders">
        <label>帧速 <input id="fpsB" type="range" min="1.5" max="6.5" step="0.5" value="3.5" /><span id="fpsBVal">3.5 fps</span></label>
        <label><input id="blendB" type="checkbox" checked /> 柔和过渡（防跳帧）</label>
        <label><input id="hybridB" type="checkbox" checked /> 叠加 A 方案水波/呼吸（A+B 融合）</label>
      </div>
      <ul class="meta-list">
        <li><b>第 06 幕动作</b>：主角衣角与头发被海风吹起 → <b>抬起右手轻扶背包肩带</b>，商亭紫风铃同步摇曳。</li>
        <li><b>第 21 幕动作</b>：围巾烈风翻飞、火焰环绕剑身、主角<b>咬牙抬剑反压</b>，恶魔君主<b>展翼张嘴咆哮 + 地面符文紫雷炸裂</b>！</li>
        <li><b>建议用法</b>：如果喜欢这种效果，可采用 <b>「全 27 幕方案 A 局部微动 + 精选 5~6 幕核心特写叠加方案 B 3 帧像素动画」</b>，兼顾体积与惊艳感。</li>
      </ul>
    </div>
  </div>

  <div class="tip">
    <b>怎么看最直观？</b> 可以点击右上角 <b>「🔍 聚焦主角特写：开」</b>，把画面放大 2 倍专门盯着主角（以及第 21 幕的火焰剑与恶魔君主）看左右两边的动作差异！看完告诉我你更喜欢 <b>纯方案 A</b>、<b>A+B 精选融合（5~6 幕特写逐帧 + 其余微动 Shader）</b>，还是想把某几幕的动作幅度再调大/调小。
  </div>
</div>

<script>
const SHOTS = {
  '06': {
    mode: 1, waterLine: 0.48, focal: [0.70, 0.50],
    // Hero box: [cx, feetY, halfW, height]
    hero: [0.268, 0.945, 0.095, 0.48],
    heroStyle: 1, // 1 = standing breeze + gentle breathing + head tilt
    // Secondary moving element: stall wind-chimes & lantern
    boss: [0.68, 0.42, 0.12, 0.17],
    bossStyle: 1, // 1 = hanging chime pendulum sway
    zoomCenter: [0.28, 0.70],
    bgm: '../../game/assets/bgm/intro_oasis.wav',
    vo: '../../game/assets/intro/voice/zh/shot_06.mp3',
    files: __FILES_06__,
    defaultFps: 2.5,
  },
  '21': {
    mode: 7, waterLine: 0.85, focal: [0.46, 0.63],
    hero: [0.31, 0.90, 0.145, 0.36],
    heroStyle: 2, // 2 = battle stance lunge + scarf whip + sword energy
    boss: [0.71, 0.88, 0.25, 0.76],
    bossStyle: 2, // 2 = demon wingbeat heave + cape whip
    zoomCenter: [0.45, 0.65],
    bgm: '../../game/assets/bgm/intro_battle.wav',
    vo: '../../game/assets/intro/voice/zh/shot_21.mp3',
    files: __FILES_21__,
    defaultFps: 4.5,
  }
};

const VS = `
attribute vec2 aPos;
varying vec2 vUv;
void main() {
  vUv = aPos * 0.5 + 0.5;
  vUv.y = 1.0 - vUv.y;
  gl_Position = vec4(aPos, 0.0, 1.0);
}`;

const FS = `
precision mediump float;
uniform sampler2D uTex0;
uniform sampler2D uTex1;
uniform float uMix;
uniform float uTime;
uniform float uAmp;
uniform float uEnvOn;
uniform int uMode;
uniform float uWaterLine;
uniform vec2 uFocal;
uniform vec4 uHero; // cx, feetY, halfW, height
uniform int uHeroStyle;
uniform vec4 uBoss;
uniform int uBossStyle;
uniform float uZoom;
uniform vec2 uZoomCenter;
varying vec2 vUv;

vec2 applyCharRig(vec2 uv, float t, float amp) {
  // 1) Protagonist localized rig (feet anchored, smooth elliptical falloff)
  {
    vec2 h = vec2((uv.x - uHero.x) / uHero.z, (uHero.y - uv.y) / uHero.w);
    // h.y = 0 at feet, 1 at top of head
    float inY = smoothstep(-0.05, 0.16, h.y) * smoothstep(1.18, 0.92, h.y);
    float inX = smoothstep(1.25, 0.68, abs(h.x));
    float mask = inX * inY;
    if (mask > 0.001) {
      float upper = smoothstep(0.10, 0.85, h.y);
      if (uHeroStyle == 1) {
        // Calm standing: chest breathing rise, subtle upper-body sway, hair/coat breeze flutter
        float breath = sin(t * 2.3) * 0.0048 * amp;
        float sway = sin(t * 1.45) * 0.0052 * amp;
        float coat = sin(t * 5.2 + uv.y * 28.0) * 0.0028 * amp * smoothstep(0.15, 0.45, h.y) * smoothstep(0.70, 0.35, h.y);
        float hair = sin(t * 6.4 + uv.x * 36.0) * 0.0024 * amp * smoothstep(0.72, 0.96, h.y);
        uv.y += breath * upper * mask;
        uv.x -= (sway * upper + coat + hair) * mask;
      } else if (uHeroStyle == 2) {
        // Battle stance: rhythmic push/lunge into sword clash + fast scarf whip
        float lunge = sin(t * 4.8) * 0.0085 * amp;
        float bob = abs(sin(t * 4.8)) * 0.0042 * amp;
        float scarfZone = smoothstep(-0.15, -0.75, h.x) * smoothstep(0.50, 0.92, h.y);
        float scarfWhip = sin(t * 11.5 - uv.x * 34.0) * 0.0085 * amp * scarfZone;
        uv.x -= lunge * upper * mask;
        uv.y += (bob * upper + scarfWhip) * mask;
      }
    }
  }
  // 2) Secondary subject (wind-chimes in Shot 06 / Demon Lord wings in Shot 21)
  {
    vec2 b = vec2((uv.x - uBoss.x) / uBoss.z, (uBoss.y - uv.y) / uBoss.w);
    if (uBossStyle == 1) {
      // Hanging wind-chimes & lantern anchored at TOP (b.y = 0 at top pivot, grows downward)
      float dy = (uv.y - uBoss.y) / uBoss.w;
      float m = smoothstep(1.2, 0.7, abs(b.x)) * smoothstep(0.0, 0.25, dy) * smoothstep(1.2, 0.85, dy);
      uv.x -= sin(t * 2.8 + uv.x * 16.0) * 0.0075 * amp * dy * m;
    } else if (uBossStyle == 2) {
      float inY = smoothstep(-0.04, 0.14, b.y) * smoothstep(1.15, 0.92, b.y);
      float inX = smoothstep(1.18, 0.72, abs(b.x));
      float m = inX * inY;
      if (m > 0.001) {
        float wingZone = smoothstep(0.45, 0.92, b.y) * smoothstep(0.18, 0.65, abs(b.x));
        float flap = sin(t * 3.4) * 0.015 * amp * wingZone;
        float heave = sin(t * 3.4 + 0.5) * 0.0055 * amp * smoothstep(0.15, 0.8, b.y);
        uv.y += (heave + flap) * m;
        uv.x -= sign(b.x) * flap * 0.55 * m;
      }
    }
  }
  return uv;
}

void main() {
  vec2 uv = (vUv - 0.5) / uZoom + uZoomCenter;
  uv = clamp(uv, vec2(0.002), vec2(0.998));

  float t = uTime;
  vec3 tintAdd = vec3(0.0);

  if (uAmp > 0.001) {
    uv = applyCharRig(uv, t, uAmp);
  }

  if (uEnvOn > 0.5) {
    if (uMode == 1) {
      float wmask = smoothstep(uWaterLine - 0.05, uWaterLine + 0.08, uv.y) * smoothstep(0.95, 0.72, uv.y);
      // Exclude protagonist body from water wave warp
      vec2 h = vec2((uv.x - uHero.x) / (uHero.z * 1.05), (uHero.y - uv.y) / (uHero.w * 1.05));
      float heroProtect = smoothstep(1.05, 0.75, abs(h.x)) * smoothstep(-0.02, 0.12, h.y) * smoothstep(1.05, 0.85, h.y);
      wmask *= (1.0 - heroProtect);
      uv.x += sin(uv.y * 54.0 - t * 3.4 + uv.x * 8.0) * 0.0030 * wmask;
      uv.y += cos(uv.x * 28.0 + t * 2.2) * 0.0012 * wmask;
      float glint = pow(max(0.0, sin(uv.x * 42.0 + t * 2.8) * cos(uv.y * 36.0 - t * 2.1)), 5.0);
      tintAdd += vec3(0.10, 0.12, 0.10) * glint * wmask;
    } else if (uMode == 7) {
      vec2 d = uv - uFocal;
      float dist = length(d);
      float wave = sin(dist * 28.0 - t * 9.0) * exp(-dist * 2.8) * 0.0035;
      uv += normalize(d + vec2(0.0001)) * wave;
      float energy = exp(-dist * 3.5) * (0.45 + 0.55 * sin(t * 8.0));
      tintAdd += vec3(0.14, 0.08, 0.06) * energy;
    }
  }

  uv = clamp(uv, vec2(0.002), vec2(0.998));
  vec4 c0 = texture2D(uTex0, uv);
  vec4 c1 = texture2D(uTex1, uv);
  vec4 col = mix(c0, c1, uMix);
  col.rgb += tintAdd;
  gl_FragColor = col;
}`;

function createGLRenderer(canvas) {
  const gl = canvas.getContext('webgl');
  const compile = (type, src) => {
    const s = gl.createShader(type);
    gl.shaderSource(s, src); gl.compileShader(s);
    if (!gl.getShaderParameter(s, gl.COMPILE_STATUS)) console.error(gl.getShaderInfoLog(s));
    return s;
  };
  const prog = gl.createProgram();
  gl.attachShader(prog, compile(gl.VERTEX_SHADER, VS));
  gl.attachShader(prog, compile(gl.FRAGMENT_SHADER, FS));
  gl.linkProgram(prog);
  gl.useProgram(prog);

  const buf = gl.createBuffer();
  gl.bindBuffer(gl.ARRAY_BUFFER, buf);
  gl.bufferData(gl.ARRAY_BUFFER, new Float32Array([-1,-1, 1,-1, -1,1, 1,1]), gl.STATIC_DRAW);
  const loc = gl.getAttribLocation(prog, 'aPos');
  gl.enableVertexAttribArray(loc);
  gl.vertexAttribPointer(loc, 2, gl.FLOAT, false, 0, 0);

  const u = {};
  ['uTex0','uTex1','uMix','uTime','uAmp','uEnvOn','uMode','uWaterLine','uFocal','uHero','uHeroStyle','uBoss','uBossStyle','uZoom','uZoomCenter']
    .forEach(k => u[k] = gl.getUniformLocation(prog, k));

  const texCache = {};
  function getTex(src) {
    if (texCache[src]) return texCache[src];
    const tex = gl.createTexture();
    gl.bindTexture(gl.TEXTURE_2D, tex);
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE);
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE);
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.LINEAR);
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MAG_FILTER, gl.LINEAR);
    gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, 1, 1, 0, gl.RGBA, gl.UNSIGNED_BYTE, new Uint8Array([15,15,24,255]));
    const img = new Image();
    img.onload = () => {
      gl.bindTexture(gl.TEXTURE_2D, tex);
      gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, gl.RGBA, gl.UNSIGNED_BYTE, img);
    };
    img.src = src;
    texCache[src] = tex;
    return tex;
  }

  return {
    draw(cfg, texSrc0, texSrc1, mixVal, t, amp, envOn, zoom) {
      gl.viewport(0, 0, canvas.width, canvas.height);
      gl.useProgram(prog);
      gl.activeTexture(gl.TEXTURE0); gl.bindTexture(gl.TEXTURE_2D, getTex(texSrc0)); gl.uniform1i(u.uTex0, 0);
      gl.activeTexture(gl.TEXTURE1); gl.bindTexture(gl.TEXTURE_2D, getTex(texSrc1)); gl.uniform1i(u.uTex1, 1);
      gl.uniform1f(u.uMix, mixVal);
      gl.uniform1f(u.uTime, t);
      gl.uniform1f(u.uAmp, amp);
      gl.uniform1f(u.uEnvOn, envOn ? 1.0 : 0.0);
      gl.uniform1i(u.uMode, cfg.mode);
      gl.uniform1f(u.uWaterLine, cfg.waterLine);
      gl.uniform2f(u.uFocal, cfg.focal[0], cfg.focal[1]);
      gl.uniform4f(u.uHero, cfg.hero[0], cfg.hero[1], cfg.hero[2], cfg.hero[3]);
      gl.uniform1i(u.uHeroStyle, cfg.heroStyle);
      gl.uniform4f(u.uBoss, cfg.boss[0], cfg.boss[1], cfg.boss[2], cfg.boss[3]);
      gl.uniform1i(u.uBossStyle, cfg.bossStyle);
      gl.uniform1f(u.uZoom, zoom ? 1.95 : 1.0);
      gl.uniform2f(u.uZoomCenter, zoom ? cfg.zoomCenter[0] : 0.5, zoom ? cfg.zoomCenter[1] : 0.5);
      gl.drawArrays(gl.TRIANGLE_STRIP, 0, 4);
    }
  };
}

const glA = createGLRenderer(document.getElementById('canvasA'));
const glB = createGLRenderer(document.getElementById('canvasB'));

let curShot = '06';
let zoomHero = false;
let audioOn = false;
const bgmAudio = new Audio(); bgmAudio.loop = true; bgmAudio.volume = 0.25;
const voAudio = new Audio(); voAudio.volume = 0.92;

const ampA = document.getElementById('ampA');
const ampAVal = document.getElementById('ampAVal');
const envA = document.getElementById('envA');
const fpsB = document.getElementById('fpsB');
const fpsBVal = document.getElementById('fpsBVal');
const blendB = document.getElementById('blendB');
const hybridB = document.getElementById('hybridB');
const shot06Btn = document.getElementById('shot06Btn');
const shot21Btn = document.getElementById('shot21Btn');
const zoomBtn = document.getElementById('zoomBtn');
const audioBtn = document.getElementById('audioBtn');
const tagB = document.getElementById('tagB');

function selectShot(id) {
  curShot = id;
  shot06Btn.classList.toggle('shot-active', id === '06');
  shot21Btn.classList.toggle('shot-active', id === '21');
  fpsB.value = SHOTS[id].defaultFps;
  fpsBVal.textContent = SHOTS[id].defaultFps + ' fps';
  if (audioOn) playShotAudio();
}

function playShotAudio() {
  const s = SHOTS[curShot];
  bgmAudio.src = s.bgm; bgmAudio.play().catch(() => {});
  voAudio.src = s.vo; voAudio.play().catch(() => {});
}

shot06Btn.onclick = () => selectShot('06');
shot21Btn.onclick = () => selectShot('21');
zoomBtn.onclick = () => {
  zoomHero = !zoomHero;
  zoomBtn.textContent = zoomHero ? '🔍 聚焦主角特写：开 (2x)' : '🔍 聚焦主角特写：关';
  zoomBtn.classList.toggle('active', zoomHero);
};
audioBtn.onclick = () => {
  audioOn = !audioOn;
  audioBtn.classList.toggle('active', audioOn);
  audioBtn.textContent = audioOn ? '🔊 音频：播放中' : '🔊 试听配乐+旁白';
  if (audioOn) playShotAudio();
  else { bgmAudio.pause(); voAudio.pause(); }
};
ampA.oninput = () => ampAVal.textContent = parseFloat(ampA.value).toFixed(2) + 'x';
fpsB.oninput = () => fpsBVal.textContent = parseFloat(fpsB.value).toFixed(1) + ' fps';

const SEQ = [0, 1, 2, 1]; // Ping-pong 3-frame loop: F1 -> F2 -> F3 -> F2
let startTs = 0;

function tick(ts) {
  if (!startTs) startTs = ts;
  const t = (ts - startTs) / 1000;
  const cfg = SHOTS[curShot];

  // Plan A: Single image + localized character shader
  glA.draw(cfg, cfg.files[0], cfg.files[0], 0.0, t, parseFloat(ampA.value), envA.checked, zoomHero);

  // Plan B: 3-frame ping-pong loop (+ optional smooth blend & Plan A shader hybrid)
  const fps = parseFloat(fpsB.value);
  const phase = t * fps;
  const stepIdx = Math.floor(phase) % SEQ.length;
  const nextIdx = (stepIdx + 1) % SEQ.length;
  const frac = phase - Math.floor(phase);
  // Subtle crossfade only in last 35% of each frame beat so poses stay crisp
  const mixVal = blendB.checked ? Math.max(0, Math.min(1, (frac - 0.65) / 0.35)) : 0.0;
  const useHybrid = hybridB.checked;
  tagB.textContent = useHybrid
    ? `A+B 融合：第 ${SEQ[stepIdx]+1} 帧像素动画 + 实时水波/呼吸`
    : `纯方案 B：第 ${SEQ[stepIdx]+1} 帧像素循环（F1→F2→F3→F2）`;

  glB.draw(
    cfg,
    cfg.files[SEQ[stepIdx]],
    cfg.files[SEQ[nextIdx]],
    mixVal,
    t,
    useHybrid ? 0.55 : 0.0,
    useHybrid,
    zoomHero
  );

  requestAnimationFrame(tick);
}

selectShot('06');
requestAnimationFrame(tick);
</script>
</body>
</html>
"""


def main() -> None:
    data_urls = prepare_frames()
    html = (
        HTML_TEMPLATE
        .replace("__FILES_06__", json.dumps(data_urls["06"]))
        .replace("__FILES_21__", json.dumps(data_urls["21"]))
    )
    out_html = INTRO_DIR / "compare_hero_motion.html"
    out_html.write_text(html, encoding="utf-8")
    print(f"Built A vs B interactive comparison demo: {out_html.relative_to(ROOT)} ({out_html.stat().st_size / 1024:.1f} KB)")


if __name__ == "__main__":
    main()
