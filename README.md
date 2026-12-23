# 裂雾群岛漂流录 (Chronicles of the Riftmist Isles)

在翠汐初岛醒来，沿溪开垦农田，去南岸等商船，穿过薄雾寻找回家的航线。游戏使用 **Godot 4.8** 和 **GDScript** 开发，支持单机游玩。

![翠汐初岛的南岸黄昏](docs/coast-preview/title.png)

## 核心玩法特色

- **[布置家园与拜访老潮](docs/海岛与家园.md)**　试试风铃路灯、野餐桌和能养 31 种水产的水族箱。按 N 查看老潮的每周委托。按住鼠标中键挪动设备和家具。常速下加工每批约 2～60 秒。
- **[大鱼与皇冠纪录](game/README.md#三种渔具)**　普通鱼一键收竿，稀有鱼和达到皇冠体长的渔获需要三拍命中两次。按 L 查看个人最佳体长。

- **[雾海回信与首航](game/README.md#雾海回信与首航)**　按 **N** 翻开漂流日志。在南岸寄出薄礼，收海图、修帆船，绕开礁石点亮浮灯，带着雾铃航灯回家。

- **[动物与牧场手册](docs/动物与牧场手册.md)**　按 V 查图鉴，靠近野生动物按 F 互动，装鞍后按 R 骑乘。

- **裂雾海岛**　新世界有 384×384 格。从南岸海滩出发，沿河向北探索湖泊、山脊、草原、密林和遗迹。每天清晨，商船穿过外海的裂雾，为月影商店送货。
- **[山海图鉴](game/README.md#去哪里捕鱼)**　按 **L** 查看 8 类水域与 31 种水产。垂钓、撒网、投饵下笼各有不同渔获。森林有纯林和混交林，10 种可栽树木按季节产出果实、树脂、树液、树皮和坚果。
- **[矿洞探险](game/README.md#寻找下层入口)**　穿过暗河栈桥与玄武岩林，扳动水闸、切换道岔或按序敲钟，寻找通向下一层的吊笼、矿车、渡筏与星门。
- **深度四季种植与地力星级系统**：每季 30 天，48 种可种植四季作物，包含地下块茎（锄头挖取）、谷物叶菜（镰刀收割）、藤架作物、地力养护施肥与星级品质，按 **G** 查阅作物图鉴与跨季生长试算。四种作物可获得[三星巨型收成](docs/四季种植手册.md#四种巨型作物)。
- **多加工站与美食烹饪**　按 **K** 查阅 35 个篝火配方、61 道锅中菜、7 道家常菜和各加工站配方。按 **L** 选中水产可直达对应食谱。
- **四阶矿物冶炼、自动化与温馨农舍**：铜 / 铁 / 金 / 钻石四阶矿脉与石制熔炉烧炭炼锭、三级自动洒水器（`3×3` / `4×4` / `5×5`）、蓄力范围农具，以及可推门进入自由布置家具的 `14×12` 恒温农舍木屋。
- **四方向纸娃娃、远程弓箭与休闲钓鱼**：支持角色发型/发色/肤色外观定制、6 部位防具饰品实时换装、木弓/铁弓狩猎、空格闪避与水面抛竿钓鱼。

## 目录结构

- [团队协作与 Git 规范](./CONTRIBUTING.md)　分支策略（`main` / `develop` / `feat/*`）、Commit Message 规范与发版打 Tag 流程。
- [操作与存档指南](./game/README.md)　查看配方搜索、收藏、缩放和历史备份的用法。
- [模块维护指南](./docs/模块维护指南.md)　按功能定位脚本，了解 JSON 配方、存档和界面更新流程。
- [`game/`](./game/)：Godot 4 游戏工程根目录（含 `project.godot`、GDScript 源码、Shader、JSON 数据配置表与无头回归测试套件 `tests/`）
- [`CHANGELOG.md`](./CHANGELOG.md)：各版本更新日志（玩法新增、优化调整与 Bug 修复记录）
- [`docs/`](./docs/)：玩法设计文档与参考手册
  - [GDD_MVP.md](./docs/GDD_MVP.md)：核心玩法架构与版本演进规格
  - [动物与牧场手册.md](./docs/动物与牧场手册.md)　41 种动物图鉴、牧场自动化与骑乘指南
  - [四季种植手册.md](./docs/四季种植手册.md)：48 种作物日历、地力与采收指南
  - [美食食谱.md](./docs/美食食谱.md)：加工设备与全料理配方速查
- [`tools/`](./tools/)：像素美术图集生成与网页中文字体子集化辅助脚本（Python）
- [`.github/workflows/build.yml`](./.github/workflows/build.yml)：GitHub Actions 云端自动回归测试与 Windows 64 位免安装版打包工作流
- [`.github/workflows/web.yml`](./.github/workflows/web.yml)：GitHub Actions 单线程 Web (WebGL 2 / WASM) 自动导出与 GitHub Pages 在线游玩部署工作流

## 本地开发运行

1. 使用 **Godot Engine 4.8** 打开并导入 `game/project.godot`。
2. 按 **`F5`** 直接运行游戏（详细操作按键见 [`game/README.md`](./game/README.md)）。

## 团队协作与 GitHub 云端自动构建发布

多人协作请遵循 **[团队协作与 Git 规范](./CONTRIBUTING.md)**（首次克隆后请先运行 `.\tools\setup_git.ps1` 启用本地防呆钩子）：

1. **日常开发流程（禁止直接 push 到 `main`）**：从 `develop` 切出功能或修复分支（如 `feat/xxx`、`fix/xxx`），按约定式提交规范（`feat: ...`、`fix: ...`、`docs: ...`、`refactor: ...`、`chore: ...`）提交后，向 **`develop`** 发起 Pull Request。流水线会自动校验分支流向与 Commit 规范、运行无头回归测试，并导出 Windows x64 免安装包进行启动验证。
2. **下载测试构建**：构建成功后，可从该次 Actions 运行的 **Artifacts** 下载 `Homestead-<版本号>-Windows-x64`，解压其中的 `Homestead-<版本号>-Windows-x64.zip` 后双击 `Homestead/Homestead.exe` 即可游玩。
3. **正式发版与打 Tag**：当 `develop` 版本稳定后，更新 `game/project.godot` 版本号与 `CHANGELOG.md`，通过 PR 将 `develop`（或 `release/*`）合并至 **`main`**，再在 `main` 上推送语义化版本标签（例如 `git tag -a v0.6.1 -m "Release v0.6.1" && git push origin v0.6.1`）。全部检查通过后，工作流会自动将该免安装 ZIP 发布到 **GitHub Releases**。

## 网页游玩（GitHub Pages 纯静态免服务器部署）

本仓库提供单线程 Web 导出与 **GitHub Pages** 自动部署流水线（无需后端服务器与自定义 COOP/COEP 响应头）：

1. 在仓库 **Settings → Pages → Build and deployment → Source** 选择 **`GitHub Actions`**。
2. 推送到 `main`，或在 **Actions → Web Build & Pages** 手动运行工作流，流水线会自动提取游戏内用到的中文字符子集生成轻量字体、导出 WebGL 2 / WASM 包并发布到 GitHub Pages（Pull Request 阶段仅执行构建与校验，不触发部署；若暂不启用 Pages，可在仓库 Variables 中设置 `DISABLE_WEB_PAGES=true`）。
3. **浏览器本地存档与跨端互通**：网页版自动将 3 个存档槽与偏好设置保存在当前浏览器本地（IndexedDB），并在标题界面与暂停菜单提供 **「导出 / 导入 JSON 存档」**（导入时复用 `SaveSchema` 校验并自动保留历史备份，可与 Windows 桌面版存档完全互通）。全屏游玩时可按 **`P`** 键或点击右上角「菜单」打开暂停面板。
4. 如需在本地测试 Web 导出，可先运行 `python3 tools/build_web_font.py`（依赖 `fonttools` 与本地中文字体）生成 `game/assets/fonts/web_cjk.{otf,ttf}`，再使用 Godot 4.8 中的 `Web` 导出预设导出至 `dist/web/`。
