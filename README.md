# 荒野小农庄 (Wilderness Homestead)

基于 **Godot 4.8 (GDScript)** 开发的《饥荒 × 星露谷物语》轻量融合单机生存种田游戏。

## 核心玩法特色

- **[动物与牧场手册](docs/动物与牧场手册.md)**　按 V 查图鉴，靠近野生动物按 F 互动，装鞍后按 R 骑乘。

- **可扩展随机分块山谷大世界**：包含中心平地家园（木桥、河流、瀑布、池塘与自助货摊）以及开阔草原、密林区、采石矿区与野外古老遗迹宝箱。
- **深度四季种植与地力星级系统**：每季 30 天，48 种可种植四季作物，包含地下块茎（锄头挖取）、谷物叶菜（镰刀收割）、藤架作物、地力养护施肥与星级品质，按 **`G`** 键随时查阅交互式作物图鉴与跨季生长试算。
- **多加工站与美食烹饪体系**：手摇石磨、堆肥箱、腌菜缸、揉面案板、油炸锅、砖砌烤炉与四格烹饪锅（60 道固定名菜 + 7 道家常菜），按 **`K`** 键打开完整食谱追溯链。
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
  - [动物与牧场手册.md](./docs/动物与牧场手册.md)：28 种动物驯养、牧场自动化与骑乘指南
  - [四季种植手册.md](./docs/四季种植手册.md)：48 种作物日历、地力与采收指南
  - [美食食谱.md](./docs/美食食谱.md)：加工设备与全料理配方速查
- [`tools/`](./tools/)：像素美术图集生成辅助脚本（Python）
- [`.github/workflows/build.yml`](./.github/workflows/build.yml)：GitHub Actions 云端自动回归测试与 Windows 64 位免安装版打包工作流

## 本地开发运行

1. 使用 **Godot Engine 4.8** 打开并导入 `game/project.godot`。
2. 按 **`F5`** 直接运行游戏（详细操作按键见 [`game/README.md`](./game/README.md)）。

## 团队协作与 GitHub 云端自动构建发布

多人协作请遵循 **[团队协作与 Git 规范](./CONTRIBUTING.md)**（首次克隆后请先运行 `.\tools\setup_git.ps1` 启用本地防呆钩子）：

1. **日常开发流程（禁止直接 push 到 `main`）**：从 `develop` 切出功能或修复分支（如 `feat/xxx`、`fix/xxx`），按约定式提交规范（`feat: ...`、`fix: ...`、`docs: ...`、`refactor: ...`、`chore: ...`）提交后，向 **`develop`** 发起 Pull Request。流水线会自动校验分支流向与 Commit 规范、运行 6 套无头回归测试，并导出 Windows x64 免安装包进行启动验证。
2. **下载测试构建**：构建成功后，可从该次 Actions 运行的 **Artifacts** 下载 `Homestead-<版本号>-Windows-x64`，解压其中的 `Homestead-<版本号>-Windows-x64.zip` 后双击 `Homestead/Homestead.exe` 即可游玩。
3. **正式发版与打 Tag**：当 `develop` 版本稳定后，更新 `game/project.godot` 版本号与 `CHANGELOG.md`，通过 PR 将 `develop` 合并至 **`main`**，再在 `main` 上推送语义化版本标签（例如 `git tag -a v0.6.0 -m "Release v0.6.0" && git push origin v0.6.0`）。全部检查通过后，工作流会自动将该免安装 ZIP 发布到 **GitHub Releases**。
