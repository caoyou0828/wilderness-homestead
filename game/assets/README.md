# 自定义美术与音效替换目录

当前 v0.1 已内置**全套程序化像素贴图与复古合成音效**，无需任何外部资源即可直接运行游玩。

当你以后想替换成自己画的或下载的素材时，只需将同名文件放入对应子目录，游戏启动时会自动优先加载你的素材（无需改代码）：

- `assets/items/<物品ID>.png`（推荐 `24×24` 或 `32×32`，例如 `wood.png`、`stone_axe.png`）
- `assets/props/<地物或建筑ID>.png`（例如 `tree.png`、`rock.png`、`campfire.png`、`tent.png`、`shop_stall.png`）
- `assets/entities/<角色或生物ID>.png`（`player.png`、`wild_rabbit.png`、`forest_slime.png`、`rock_boar.png`）
- `assets/sfx/<音效名>.wav`（如 `chop.wav`、`mine.wav`、`pickup.wav`、`craft.wav`、`coin.wav`）

## 田园像素图集

`meadow.png` 和 `meadow.gd` 分别保存图集和区域坐标。运行游戏只需要 Godot。需要重新生成时，在项目根目录安装好 Pillow 后运行 `python tools/meadow.py`，再回到 Godot 等待重新导入。生成脚本会覆盖这两个文件。单个物品或地物依然可以按上面的目录和命名方式替换。

河谷环境和角色的图集分别由 `python tools/valley_art.py`、`python tools/farmer_art.py` 生成，共用 `tools/pixel_art.py`。运行时使用已导入的图集，无需 Python。

海滩、中央云巅和地下矿洞共用 `expedition.png`。要修改椰树、招潮蟹、水母、听风灯、矿车或物品图标，请编辑 [expedition_art.py](../../tools/expedition_art.py)，再从仓库根目录运行 `python tools/expedition_art.py`，图集和区域坐标会一并更新。
