# 长风 · Galebound

Godot 4 俯视角生存肉鸽。

## 运行

用 Godot 4 导入 `project.godot`，按 F5 运行。已在 macOS 的 Godot 4.7.2 上验证。

- **WASD / 方向键** 移动。靠近发光的宝石会自动吸取经验。
- 剑刃自动瞄准附近的怪物。连续两次斩中后，下一次挥剑变成贯穿并击飞敌人的龙卷风。
- 第一层风会在剑尖拉出一道青色风痕，第二层会展开成分叉的长风刃。角色身外的琥珀色盾框表示护盾已经蓄满，可以抵挡下一次伤害。
- **空格** 沿移动方向突进。松开方向键时沿上次移动方向突进。满风时赶在下一次自动挥剑前按空格，可把这一发龙卷风变成环形吹飞。
- 弓手进入射程后会停步拉弓，锁定方向 0.36 秒后出箭。看箭尖方向横移可以躲开，击飞弓手可以打断蓄力。
- 初始 100 HP。普通怪和弓手碰撞扣 8 HP，箭矢扣 12 HP，精英和首领碰撞扣 16 HP，首领红圈扣 24 HP。受击后有 0.73 秒无敌，步行累积的护盾可抵挡一次伤害。
- 同一时刻有 4 个仍存活的敌人被击飞时，会自动瞬移并触发范围技「断空」，大招有独立冷却。
- **1 / 2 / 3** 或点击升级卡。每级分别需要 5、15、25、35… XP。经验够就暂停选卡，超出的经验留给下一次。选完回复 10 HP，恢复战斗时有短暂无敌。「护身」额外增加 15 HP 上限并回复 15 HP。
- 怪潮按战斗计时换阵容。开局是近战，16 秒加入弓手，32 秒怪潮加密，47 秒以较慢的节奏加入精英，62 秒再加密。75 秒后首领出现，击败它即通关。血量归零则失败。结算时按 **R** 或点击按钮重开。

## 验证与素材

在项目目录运行 `godot --headless --script res://smoke_test.gd`，可复查弓手预警与打断、攒风、击飞、突进、护盾、升级暂停、重开和完整通关。

| 用途 | 素材库 | 许可 |
| --- | --- | --- |
| 角色、怪物、石坪中的骷髅摆件、弓 | [0x72 · DungeonTileset II v1.7](https://0x72.itch.io/dungeontileset-ii)（[图集镜像](https://github.com/ernestwwchin/myworld/tree/main/public/assets/vendor/0x72_dungeon/0x72_DungeonTilesetII_v1.7)） | CC0 |
| 龙卷风 | [Pixor · Whirlwind](https://pixor.art/library/elements/tornado/) 的 48 像素八方向帧图 | CC0 |
| 刀光、旋斩、连斩、余波、冲击、护盾反馈、经验宝石 | [Patch · pixelfx](https://github.com/patch-gg/pixelfx)（[MotifDeck 发布的 PNG 图集](https://motifdeck.com/pixelfx)） | MIT，许可和声明随图集保存在 `assets/pixelfx/` |
| HUD、进度条、升级卡、按钮、状态圈和图标 | [Kenney · UI Pack – Pixel Adventure](https://kenney.nl/assets/ui-pack-pixel-adventure)（[OpenGameArt 下载](https://opengameart.org/content/ui-pack-pixel-adventure)） | CC0，许可文件在 `assets/kenney/` |

石坪以一张可平铺的像素图构成；风磨出的石径和残缺的罗盘都画在地面上。Godot 负责平铺、选帧、缩放和布局。音效为程序合成。
