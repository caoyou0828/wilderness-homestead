# 团队协作与 Git 规范指南 (Contributing Guide)

为保持多人协作清晰有序、版本发布稳定可控，本仓库采用 **简化版 GitFlow 分支模型** 与 **约定式提交（Conventional Commits）** 规范。

---

## 0. 首次参与协作（必做：一键启用本地防呆钩子）

克隆仓库后，先在仓库根目录运行一次初始化脚本，激活本地分支保护与 Commit 格式自动检查：

- **Windows (PowerShell)**：
  ```powershell
  .\tools\setup_git.ps1
  ```
- **Git Bash / macOS / Linux**：
  ```bash
  sh tools/setup_git.sh
  ```

启用后：
1. 若误在 `main` 或 `develop` 上直接 `git commit`，钩子会自动拦截并提示切分支（暂存的修改不会丢失）。
2. 提交信息格式不规范（如用了中文冒号 `：`、漏写前缀、或把版本号写进了 commit）时会自动提示修正。

---

## 1. 分支协作模型

我们只保留 **2 条长期分支** + **按任务新建的临时分支**：

```mermaid
flowchart LR
    F["feat/* · fix/* · docs/* · refactor/*"] -->|提 PR 合并| D["develop（日常开发集成分支）"]
    D -->|版本稳定后提 PR 发布| M["main（生产/发布分支）"]
    M -->|打 Tag: vX.Y.Z| R["GitHub Releases 自动打包发布"]
```

| 分支类型 | 分支名示例 | 职责与规则 |
| :--- | :--- | :--- |
| **生产发布分支** | `main` | 仅存放可随时正式发布的稳定代码。**严禁任何人（含仓库 Owner）直接往 `main` 改代码或直接 push**；只接收来自 `develop`（或紧急 `hotfix/*`）的 Pull Request。 |
| **开发集成分支** | `develop` | 团队日常开发主干。所有新功能、优化与常规 Bug 修复完成后，均向 `develop` 发起 PR 合并。 |
| **功能开发分支** | `feat/<功能简称>` | 从 `develop` 切出，开发单个新功能（例：`feat/fish-trap`、`feat/island-quest`），合并后删除。 |
| **问题修复分支** | `fix/<问题简称>` | 从 `develop` 切出，修复具体 Bug（例：`fix/bat-wander-ai`、`fix/knockback-overflow`），合并后删除。 |
| **文档 / 重构 / 杂项** | `docs/*`、`refactor/*`、`chore/*` | 从 `develop` 切出，用于整理文档、重构模块、调整构建或重绘美术资源（例：`refactor/animal-art`）。 |
| **线上紧急热修** | `hotfix/<问题简称>` | 仅当 `main` 已发布版本出现严重阻断 Bug 时从 `main` 切出；修完后同时向 `main` 和 `develop` 提 PR。 |

---

## 2. 日常开发标准流程（5 步速查）

每次开始写新功能或修 Bug 前，按以下顺序操作：

```bash
# 第 1 步：切到 develop 并拉取团队最新进度
git checkout develop
git pull origin develop

# 第 2 步：按本次任务新建临时分支（用英文短横线命名）
git checkout -b feat/add-fish-trap

# 第 3 步：开发完成后查看改动、暂存并规范提交（每个独立改动单独 commit）
git status
git add .
git commit -m "feat: add bamboo fish trap crafting and daily catch logic"

# 第 4 步：把临时分支推送到 GitHub
git push -u origin feat/add-fish-trap
```

**第 5 步**：打开 GitHub 仓库页面，点击 **Compare & pull request**：
- 注意确认页面上方箭头流向为 **`base: develop` ← `compare: feat/add-fish-trap`**（**不要**选成 `base: main`！）。
- 等待 GitHub Actions 自动检查（Commit 规范检查 + Godot 6 套无头回归测试 + Windows 导出冒烟测试）全部绿灯后合并，合并后可顺手点击 **Delete branch** 清理临时分支。

---

## 3. Commit Message 规范

每一条 Commit 必须**用清晰的一行简介写清楚这次提交具体做了什么**，标准格式如下：

```text
<type>: <简明改动说明>
```
或带模块作用域：
```text
<type>(<scope>): <简明改动说明>
```

> **格式要点**：`<type>` 后面必须是**英文半角冒号 + 一个空格**（`: `），首行不超过 100 字符；英文或中文说明均可，但必须具体明确。

### 类型前缀速查表

| 前缀 | 适用场景 | 规范示例 |
| :--- | :--- | :--- |
| `feat` | 新增玩法、系统、UI 功能 | `feat: add hold-R mount picker and whistle summon` |
| `fix` | 修复 Bug、崩溃、数值/AI 异常 | `fix: prevent wild bat from freezing near safe zone border` |
| `docs` | 新增或修改文档、手册、README | `docs: add pasture migration and release instructions` |
| `refactor` | 重构代码结构（不改变外部玩法行为） | `refactor: split animal_art.py into sprites, buildings, and items` |
| `perf` | 性能或内存优化 | `perf: virtualize workshop recipe list rows` |
| `test` | 新增或调整 `game/tests/` 回归测试 | `test: add intro card playback and skip assertions` |
| `ci` | 修改 `.github/workflows/` 自动化流水线 | `ci: add PR branch flow and commit convention check` |
| `chore` | 零碎勘误、美术脚本产出、发版改版本号等杂项 | `chore: redraw 15 base ore and ingot icons` |

### 常见错误与正确写法对比

| 错误写法（会被拦截） | 为什么不对 | 正确写法 |
| :--- | :--- | :--- |
| `v0.5.5: redraw all 28 animals...` | 把 Tag 版本号塞进了 Commit，且一次混入太多事 | `chore: redraw 28 animal sprites and 12 ranch buildings` |
| `feat：add login function` | 用了中文全角冒号 `：` | `feat: add login function` |
| `fix: bug` / `chore: update` / `修改` | 描述过于含糊，看日志完全不知道改了哪里 | `fix: prevent knockback from pushing player across river` |
| 直接往 `main` 提交一长串改动 | 污染生产分支，导致多人代码冲突 | 开 `feat/...` 或 `fix/...` 分支提交，通过 PR 合入 `develop` |

---

## 4. 版本发布与 Tag 规范（`vX.Y.Z` 只用在 Tag 上）

版本号（如 `v0.5.6`、`v0.6.0`）**只用于 Git Tag 与发版记录**，日常开发 Commit 中不写版本号。当 `develop` 积累的功能测试稳定、准备发版时：

1. **更新版本号与更新日志**：
   从 `develop` 切出 `release/0.6.0`（或 `chore/release-0.6.0`），修改：
   - `game/project.godot` 中的 `config/version="0.6.0"`
   - `CHANGELOG.md` 补充 `[v0.6.0]` 章节
   提交并合入 `develop`：
   ```bash
   git commit -m "chore(release): bump version to 0.6.0"
   ```
2. **合并到 `main`**：
   在 GitHub 上发起 **`base: main` ← `compare: develop`** 的 Pull Request（标题可写 `chore(release): release v0.6.0`），测试通过后使用 **Create a merge commit** 合并（保留完整分支脉络，不要对 `develop -> main` 使用 Squash）。
3. **在 `main` 上打 Tag 触发自动发版**：
   ```bash
   git checkout main
   git pull origin main
   git tag -a v0.6.0 -m "Release v0.6.0"
   git push origin v0.6.0
   ```
   推送 `v0.6.0` 标签后，GitHub Actions 会自动校验 `project.godot` 版本一致，打包 Windows x64 免安装版 ZIP 并自动发布到 **GitHub Releases**。

---

## 5. GitHub 仓库后台分支保护设置（Owner 必配）

为了让 GitHub 云端彻底禁止任何人（包括仓库 Owner 自己手滑）直接往 `main` 和 `develop` 强推或直推代码，请仓库 Owner 在 GitHub 网页开启分支规则集（只需配置一次，约 1 分钟）：

1. 打开仓库网页 → **Settings** → 左侧 **Rules** → **Rulesets** → 点击 **New ruleset** → **New branch ruleset**。
2. **Ruleset Name** 填 `Protect main and develop`，**Enforcement status** 选 **Active**。
3. **Bypass list（关键）**：**保持为空**（不要把 Repository admin 加进绕过列表，这样连 Owner 自己本地误 `git push origin main` 也会被 GitHub 安全挡住）。
4. **Target branches**：点击 **Add target** → 勾选 **Include default branch (`main`)**，再点 **Add target** → **Include by pattern** 输入 `develop`。
5. 在下方 **Branch rules** 勾选：
   - ✅ **Restrict deletions**（禁止删除 `main` / `develop`）
   - ✅ **Require a pull request before merging**（必须通过 PR 合并，可按团队习惯设置 Required approvals 为 `0` 或 `1`）
   - ✅ **Require status checks to pass** → 点击 **+ Add checks** 搜索并添加：
     - `Validate Branch Flow & Commit Messages`
     - `Headless Tests & Windows x64 Export`
     - `Launch Standalone Build on Windows`
   - ✅ **Block force pushes**（禁止强制推送覆写历史）
6. 点击页面底部 **Create** 保存生效。
   - *补充建议*：在 **Settings → General** 中可将 **Default branch** 设为 `develop`（这样大家提 PR 时默认目标分支就是 `develop`，不会手滑提给 `main`），或者保持 `main` 为展示默认分支并在提 PR 时选择 `develop`。
