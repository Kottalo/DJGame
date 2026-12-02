# DJGame（暂名）

Godot 4.7 项目。DJ 编排游戏：玩家把 Clip 摆进 Tracklist，按演奏，随着进度一小节一小节结算。结算的手感参考 Luck Be A Landlord（只借它“摆好一起结算、互相加成”的机制，不照搬它的内容和样子），放在音乐的语境里。

**这份文件只放规则和索引。** 设计（暂定）在 `docs/design.md`；各文件开头的注释写着它做什么、怎么用。全局规则在用户的全局 CLAUDE.md，这里不重复。

GitHub：私有仓库 `Kottalo/DJGame`（2026-12-02 建的），分支 `main`。提交身份只设在这个仓库里（GitHub noreply 邮箱，和 CapitalHero 一样）。

## 用户的原始需求（2026-12-02）
- Clip 分音部（Lead、Bass、Chord、Drum 等，其余的让我补）和风格（Trance、Dubstep、DnB 等）；长度 1、2、4、8 小节。
- 像 FL Studio 的 Tracklist 那样摆 Clip，摆好开始演奏，演奏时随进度结算。
- 结算参考 Luck Be A Landlord：同一小段里凑出特定组合（比如 Lead 1 + Bass 1 + Drum 2）有加成。
- 关卡给一个 Tracklist 容器，有的段落指定要用某种 Lead / Drum：达成有加成，没达成有 debuff。
- 用钱币买新 Clip。

## 现在做到哪
- 第 1 步（2026-12-02）：核心循环的可玩 mockup，就是编排画面 `screens/studio.tscn`（F5）。用户试过，说做得好。
- 第 2 步（2026-12-02，用户要的）：Tracklist 改成 4 轨 × 4 段、Clip 一律 4 小节吸到格子；加了扣分；“叠 / 接 / 位置”三类加分扣分规则（`data/rules/`，规则表三页）；
  顶栏的大号分数条和通关线（到了才通关）；得分的演出（金币、横幅、红框抖、震屏、粒子）。还没定的在 Ctrl+D 里切。
- 用户接着要的（2026-12-02）：规则改成可以买的 Technic（像 Joker / Relic），不再常驻；UI 不要像 DAW 那么死板，要有 DJ 游戏的感觉；
  按演奏要有 Live Performance 的开场过渡（欢呼声）；Tracklist 的内容放大。UI 方向用户选了“潮流漫画 / 杂志风”（粗黑描边、网点、斜色块、贴纸字、爆炸框）。
  SpriteCook 出的设计图（UI kit `6621de3b-57e6-4e58-8cca-b3e04afae4f5`）：第 1 版 `docs/ui/concept_comic_01.png`（图 `26e65cba-b040-4b4d-a6fb-1e111b56e7b9`），
  用户说“太散了，要 solid 一些”；第 2 版 `docs/ui/concept_comic_02.png`（图 `c544996b-75e5-461b-b8c9-64625ee8f94e`：背景压暗、四块大面板对齐、Tracklist 连成一整块、唱片箱卡片放正）。
  用户又想试 C“唱盘赛博霓虹”：`docs/ui/concept_neon_01.png`（UI kit `e92b8880-5757-4547-ae1b-42ff4a982af6`，图 `afc6951c-e398-45bf-a784-5d43501e3006`：
  深蓝夜色、霓虹网格地面、明黄切角卡片、霓虹描边）。用户说“调是对的，再极简一点点”：
  `docs/ui/concept_neon_02.png`（图 `ec875ab3-ba2a-47e4-8dd7-6f686cf64085`：去掉音箱和两边装饰，只有 LIVE! 和 Tracklist 外框发光，格子平涂、小图标）。用户说“方向对了，要增加美感”：
  `docs/ui/concept_neon_03.png`（图 `053d7b28-2787-476c-981f-187036a7e0f4`：卡片渐变 + 顶部高光 + 边缘微光，磨砂玻璃面板，Tracklist 后面一层紫蓝光晕，音部标签加字距）。
- 用户要用 StyleBox 把设计图复刻出来，做成 procedural（“免得中途要改细节”）：霓虹 mockup `mockups/neon_studio.tscn`（F6，还没接进游戏），
  照 concept_neon_03 搭，只有样子和悬停。第 1 版用 StyleBoxFlat，用户说“Clip 卡片的光太糟糕，影子也不好，Clip 的角要圆角，整体还是欠缺美感”。
  第 2 版（2026-12-02）：自己写的 `NeonStyleBox`（渐变底色、渐变描边、指数衰减的光）换掉 StyleBoxFlat；Clip 卡片圆角、颜色往蓝紫渐变；
  黄色的光改成琥珀色（淡黄在深蓝上发橄榄绿）；字放大（用户的屏幕见下面）。Ctrl+D 切发光 / Clip 卡片（渐变、平涂、深色）/ 面板的角 / 背景。
  用户看了说 Clip 卡片“用 B 是对了”（B = 平涂，已经是默认），接着挑图标。
- 图标（2026-12-02）：第 1 轮候选发给用户了：8 个音部各 4 个（A–D），从 Flaticon 找的黑色单色图标，预览图 `shots/icons_round1.png`（不进 git），
  编号和作者记在 `docs/ui/icon_candidates.md`。用户在选项单网页上挑定了（Drum A、Bass C、Lead B、Chord A、Pad C、Arp B、Vocal A、FX A，表在同一个文件）；
  接着让 SpriteCook 照着生成正式的图标（一次一张，先出一张定风格），再放进卡片（`NeonTile.set_icon`）。
  第 1 张 Drum 让 SpriteCook 生成了（图 `c1714b96-f0aa-40dc-8076-736f0ec9fce2`），用户比过以后**选了 Flaticon 原图**（2026-12-02）：
  原图做成白色遮罩放在 `ui/icons/parts/drum.png`，`data/parts/drum.tres` 的 `icon` 指着它，霓虹 mockup 的 Clip 卡片自动用上；署名在 `CREDITS.md`。
  其余 7 个用原图还是让 SpriteCook 生成，还没问定。
- Technic（2026-12-02，选项单上用户写的）：不是图标的问题，是 Technic 的牌不好看，**换成唱片的样子，让 SpriteCook 设计**。
  第 1 张设计图 `docs/ui/concept_neon_04_technic_vinyl.png`（图 `78b25cd8-c375-4388-83fd-969a057d4bd1`，从 concept_neon_03 改的：每张 Technic 是一张黑胶唱片，
  中间发光的彩色圆标放图标，唱片压在一块圆角长条的左边、条上写名字和效果；空位是虚线圆 + 虚线长条；“RELICS”改成 TECHNIC、“CRATE”改成 CLIP），
  用户说“做得非常好”。已经照着做进霓虹 mockup：唱片是 shader（`mockups/neon/neon_vinyl.gdshader`），长条是主题的 Technic，空位是 `NeonSlot.record`。
  用户接着定的（2026-12-02）：长条两头是半圆的圆头（不跟“面板的角”）；牌上只写名字，留白要够；效果放进 tooltip——
  固定贴在牌旁边（先下面，放不下换对面再换左右，沿边挪回屏幕：`TipLayer.place_beside`，控件给 `_tooltip_anchor()` 就是这种）。
  tooltip 的样子交给 SpriteCook 设计：`docs/ui/concept_neon_05_technic_tip.png`（图 `59ebc6f3-9605-4eeb-818f-f86535e3e25c`：
  粉色霓虹面板、左边一张大唱片露出来、名字、TECHNIC 小标签、说明、黄色分数牌），**照着做时改成圆角**。现在 mockup 里是我先搭的占位样子（`neon_technic_tip`）。
  Technic 的唱片上放“卡牌那种图片，契合我们的风格”（只用在 Technic，音部图标不换）：SpriteCook 生成。
  第 1 张“引爆”是写实的霓虹风（图 `862bfbae-…`），用户说“太他妈难看了，我们要那种潮流漫画风”“就是那种轮廓线较粗的风格”；
  按粗轮廓线重出的（图 `0eda6862-1c49-4524-8a36-2e8f059573d6`，`ui/technic_art/detonate.png`），用户说“我要的就是这个风格，这个画风”。
  用户接着定的（2026-12-02）：图**铺满整张唱片**（画片唱片），中间留一个小孔，不再只放在小圆标里（`neon_vinyl.gdshader` 的 `has_art`）。
  注意：SpriteCook 下载下来的图可能是 JPEG（扩展名却是 .png），Godot 按扩展名读会卡死；先看文件头。
  扣分的规则（打架、冷场、硬切……）留着、一直生效；Technic 用来绕开或者反过来利用它们。DJ 手法当 Technic（Beatmatch、Spinback……）用户这次没选，先不做。
- 选项单网页（Artifact，只有用户能开）：`https://claude.ai/artifact/M1ZocqakiqYEa1wnXgCVu6`。用户说过“弄个网页来收集我的选项”；
  用户按保存以后，选择在它的数据库 `picks/latest`（`ArtifactData` get）。页面的源文件和裁好的候选图在临时文件夹，不进仓库。
  还没挑的图标：金币、Technic 栏和 Clip 栏的小图标、轨道头、每张 Technic 自己的图标。
  还没做：字体（给候选挑）、接进编排画面（顺便把代码里的 crate / 唱片箱改名 Clip 栏）、Technic 的数据和商店、Live 开场过渡。
- 没做：商店和钱币、关卡之间的进度、第 2 场以后的关卡、正式美术和声音。

## 这个项目的规则
- 叫法（用户定的，2026-12-02）：可以买的、改结算规则的牌叫 **Technic**（不叫 Relic / 遗物 / Joker）；放 Clip 的那一栏叫 **Clip**（不叫 Crate / 唱片箱）。
  画面上的字、新写的代码和文档都用这两个名字。旧代码里的 crate / 唱片箱还没改，接新 UI 时一起改。
- Clip 卡片是圆角、平涂（一整块提亮的音部色；用户定的，2026-12-02）。面板的角（切角 / 圆角 / 直角）还没定，在霓虹 mockup 的 Ctrl+D 里切。
- tooltip 一律圆角，不要切角（用户原话：“tooltip就圆角，别再弄那个钝角了，难看死了”，2026-12-02）。SpriteCook 的设计图里是切角的，照着做时也改圆角。
  Technic 的长条两头是半圆。
- Technic 唱片上的图（用户定的，2026-12-02）：**潮流漫画风、很粗的统一黑色轮廓线**（像贴纸），平涂大色块（荧光绿、粉、青、黄、深蓝底），
  少量网点和粗速度线，不要细碎的草稿线和小碎点，缩小了也认得出主体；不要字。
  **让 SpriteCook 出方形、铺满整张（主体在正中间），不要自己画圆框或唱片的圈**：圆形由我们的 shader 裁（用户原话：“以后让Cook生成方形的就行了，
  我们自己的程序自动处理成圆形”）。参考：`edit_asset_id` / `style_asset_ids` 用引爆那张 `0eda6862-1c49-4524-8a36-2e8f059573d6`。
  下载下来先看文件头（常常是 JPEG），缩成 512 的 PNG 放 `ui/technic_art/`（.import 开 mipmaps）。
- 图标照全局规矩来：不自己画，去 Flaticon 找候选。Flaticon 的搜索页用命令抓会被拦（403），用应用里的浏览器打开，
  读 `li.icon--item` 的 data-id / data-name / data-author_name（`data-premium="0"` 是免费的）；预览图是
  `https://cdn-icons-png.flaticon.com/512/<编号去掉后三位>/<编号>.png`（128 的把 512 换成 128），能直接下载。
  图标在游戏里是白色、透明底的贴图，用 modulate 上色（`icon_option.gd` 的 `load_mask` 把黑色的候选图转成这样）。
  定下来的图标用 `tools/make_icon_mask.gd` 做成白色遮罩放进 `ui/icons/`（.import 开 mipmaps），音部的挂在 `PartData.icon`；
  Flaticon 的要署名，记进 `CREDITS.md`。
- 用户的屏幕是 1366×768：游戏最大化以后只有设计尺寸的 64% 左右（约 1232×693）。字在设计稿上至少 17 px（到屏幕上约 11 px），
  调样子的时候除了 1920×1080 的截图，再按 `--shot-size 1232x693` 截一张看实际的样子。
- 霓虹 UI 的样子用 `NeonStyleBox`（`mockups/neon/neon_style_box.gd`），不用 StyleBoxFlat 的 shadow 当光（线性淡出，叠在一起发脏）。
  黄色的东西发光用琥珀色（`Color(1, 0.58, 0.1)`），不用黄色。
- 数值都在 `data/` 的 `.tres` 里（音部、风格、组合、规则、Clip、关卡、开局唱片箱），改数值改那里，不写在代码里。定通关线前用 `tools/level_sim.gd` 估分。
- Tracklist 一格 = 一轨里的一段（4 小节），一格只放一个 Clip；Clip 一律 `ClipData.BARS` = 4 小节。
- 分数在按下演奏时用 `Scorer.evaluate` 一次算好（带种子，机率类特效也定了），画面只是跟着进度放出来，所以画面上的分和结算一定对得上（自测查这一点）。改结算只改 `scripts/core/scorer.gd`。
- 演奏的时钟 `GigClock` 跟着音频走（播放位置 + 混音延迟），不跟帧数；无头运行没有声音时退回按帧计时。
- 声音是占位：`tools/gen_audio.py` 合成，140 BPM、A 小调，一小节 75600 个采样。换成真素材时保持同样的 BPM、调和小节长度（`Mixdown` 按小节拼字节）。
- 调试工具只在 debug 版里有（`debug/`，Game 载入）。命令行加 `-- --as-release` 模拟 release。

## 命令（在项目根目录；GODOT 见全局 CLAUDE.md）
- 规则测试：`GODOT --headless --path . res://tests/test_runner.tscn`
- 编排画面自测（拖放、布局、演奏、调试面板、tooltip）：`GODOT --headless --path . res://screens/studio.tscn -- --check`
- 霓虹 mockup 自测（布局、对齐、Clip 栏滚动、NeonStyleBox、旋钮、调试面板）：`GODOT --headless --path . res://mockups/neon_studio.tscn -- --check`
- 不弹窗截图（Godot 开在一个看不见的 Windows 桌面上，真的渲染；用户的屏幕上什么都不出现，不抢焦点、不出声）：
  `python -I tools/offscreen.py GODOT -- --path . res://mockups/neon_studio.tscn -- --shot shots/名字.png`
  可以再带 `--shot-do "set_tile=2;set_corner=1"`（截图前调画面的方法）、`--shot-hover "x,y"`、`--shot-size 1232x693`（用户屏幕上的大小）。
  `--shot` 是 `debug/debug_tools.gd` 里的，任何画面都能截；要真的渲染，所以只通过 `tools/offscreen.py` 跑，不直接跑（会弹窗）。
- 图标候选的预览图（清单 JSON 的格式见 `mockups/icon_picker.gd`；候选图放在仓库外面）：
  `python -I tools/offscreen.py GODOT -- --path . res://mockups/icon_picker.tscn -- --icons <清单.json> --shot shots/icons.png`
- 单色图标做成游戏用的白色遮罩：`GODOT --headless -s res://tools/make_icon_mask.gd --path . -- <输入.png> <输出.png>`
- 所有脚本编一遍：`GODOT --headless --path . -s res://tools/parse_scripts.gd`
- 估一场的分数范围：`GODOT --headless --path . -s res://tools/level_sim.gd -- level_01 [one_use|reuse]`
- 重新生成占位声音：`python -I tools/gen_audio.py`

## 文件索引
- `scripts/data/`：数据类（`ClipData` 和它的特效、`ComboData`、`RuleData`（叠 / 接 / 位置的规则）、`SectionData`、`LevelData`、`Catalog` 按 id 找音部 / 风格）。
- `scripts/core/`：`game.gd`（自动加载 Game：数据、规则开关、音效、tooltip 层）、`arrangement.gd`（编排：放、挪、互换、拿掉）、`scorer.gd`（结算）、`demos.gd`（两套示例编排）、`mixdown.gd`（拼声音）、`waveform.gd`（波形）。
- `screens/studio.tscn` + `studio.gd`：编排画面。`screens/studio/`：格子、小节尺、唱片箱、`GigClock`。
- `screens/kit/`：小场景（卡片、轨道上的 Clip、段落、轨道头、每段的结算格 `segment_cell` 和它的小牌子 `rule_chip`、组合行、规则行 `rule_row`、
  分数条 `score_meter`、金币 `coin`、粒子 `burst`、飘字和横幅 `float_plate`、结果面板、tooltip）和小工具（`Fx`、`KitScroll`、`FitPlate`）。
- `ui/theme.tres`：所有样式；`ui/tip_layer`：tooltip 层（跟着鼠标的，和固定贴在控件旁边的）；`ui/icons/`：定下来的图标（白色遮罩）；
  `ui/technic_art/`：Technic 唱片上的图（方形，shader 裁圆）。`CREDITS.md`：别人的素材的署名。
- `mockups/`：还没接进游戏的 mockup。`neon_studio.tscn` + `.gd`：霓虹 UI；`mockups/neon/`：`neon_style_box.gd`（`NeonStyleBox`：脚本画的 StyleBox）、
  主题 `neon_theme.tres`（每个面板的形状、渐变、描边、光、字号）、背景 `neon_bg.tres`（shader 参数）、
  `neon_look.gd` / `.tres`（`NeonLook`：旋钮，和 Clip 卡片的颜色怎么从音部颜色算）、小场景（卡片 `neon_tile`、虚线空位 `neon_slot`、段头、轨道头、段得分、
  Technic `neon_technic`（唱片：`neon_vinyl.gdshader`））、
  它自己的调试面板（场景有 `debug_panel_scene()` 时 `debug_overlay` 换成它）。
- `mockups/icon_picker.tscn` + `.gd`：挑图标用的预览画面（每个音部一行，候选放大 + 放进真的 Clip 卡片里）；一行、一格是 `mockups/neon/icon_row`、`icon_option`。
- `tools/offscreen.py`：在看不见的桌面上跑 Godot（不弹窗截图用）。`shots/`：截图（不进 git）。
- `docs/ui/icon_candidates.md`：图标候选的 Flaticon 编号和作者（挑定的要署名）。
- `docs/ui/`：SpriteCook 出的设计图（`docs/.gdignore`：Godot 不导入）。
- `debug/`：调试工具、调试面板（Ctrl+D）、`checks/`（画面自测）。`tests/`：规则测试。`tools/`：上面的命令。
