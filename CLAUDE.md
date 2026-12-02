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
  其余 6 个（Bass、Lead、Chord、Pad、Arp、FX）用原图还是让 SpriteCook 生成，还没问定（Vocal 后来拿掉了，不用再管）。
- Technic（2026-12-02，选项单上用户写的）：不是图标的问题，是 Technic 的牌不好看，**换成唱片的样子，让 SpriteCook 设计**。
  第 1 张设计图 `docs/ui/concept_neon_04_technic_vinyl.png`（图 `78b25cd8-c375-4388-83fd-969a057d4bd1`，从 concept_neon_03 改的：每张 Technic 是一张黑胶唱片，
  中间发光的彩色圆标放图标，唱片压在一块圆角长条的左边、条上写名字和效果；空位是虚线圆 + 虚线长条；“RELICS”改成 TECHNIC、“CRATE”改成 CLIP），
  用户说“做得非常好”。已经照着做进霓虹 mockup：唱片是 shader（`ui/neon/neon_vinyl.gdshader`），长条是主题的 Technic，空位是 `NeonSlot.record`。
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
  还没做：字体（给候选挑）、Technic 的数据和商店、Live 开场过渡。
- 霓虹 UI 接进游戏（2026-12-02，用户：“图片我们暂时先不完成，先完成游戏框架”“把现在的样式融入到我们的游戏里吧”，
  还有“拖动 Clip 的时候要随着鼠标的动量有物理惯性……游戏整体不要死板板……得分的动态也要让玩家感到有活力……反馈感满满”）：
  霓虹的零件搬到 `ui/neon/`；编排画面 `screens/studio.tscn` 换成霓虹布局（照 mockup：顶栏、Technic 一排、Tracklist 一格一张卡片、段得分、横着滚的 Clip 栏），
  规则表拿掉了（规则以后是 Technic；现在 Technic 一排摆三条规则当示例，只是样子，算到它时那张牌亮一下；结算还是用全部规则）。
  拖着走的 Clip 带惯性（`DragPreview`：弹簧跟手、按横向速度歪、停下来回正），放下去从手上飞进格子、压扁弹回。
  还没换的：飘字、横幅、提示、结果面板、文字 tooltip 还是旧样子（`ui/theme.tres`）；整体的动感（背景跟拍子动、演奏时唱片转……）。下一步做得分的演出。
- 音部（2026-12-02）：用户先说拿掉 Arp、Vocal、FX，做完以后改主意：“其实只需要去掉Vocal就行了，其它挺好的”。
  所以只拿掉了 Vocal（数据、人声切片这张 Clip、声音都删了），剩 Drum、Bass、Lead、Chord、Pad、Arp、FX，开局 14 张 Clip。
  要 Vocal 的组合换了：“氛围”改成 Arp + Chord + Pad，“合唱高潮”改名“颂歌”（Drum + Bass + Lead + Pad，+150%）。
  Future Bass 现在没有 Clip（用户还没说要不要删）；“机率翻倍”的特效现在没有 Clip 带着（测试用测试的 Clip 查）。
- 叠的特例（2026-12-02，用户：“两种声部叠在一起肯定要扣分，但指定的几个可以特例，要确保叠在一起是好听的”）：`ClipData.stacks_with`，
  现在只有次低音 + 滚动贝斯（一个压低八度长音、一个在上面走十六分反拍）。
- 操作手感（2026-12-02，用户：“hover的时候这样移上来是个很糟糕的做法，也缺乏创意”“被容器截断了”“Tooltip的指标并没有衔接好”
  “ScrollContainer为什么不会按Mouse Middle Button来滚动”）：卡片悬停不再抬起来，改成一道斜光扫过（`ui/neon/neon_sheen.gdshader`）
  + 跟着 140 BPM 的拍子弹（光闪一下、图标弹一下）；Clip 栏的滚动框往外放大、里面垫一层边距，光不被裁；tooltip 的箭头尖正好碰到牌；
  所有滚动框都能按住中键拖着滚，松手带惯性（`DragScroll`）。
- 声音（2026-12-02，用户：“我们目前做的音乐听起来有些土”，选了用真正的合成器渲染，问能不能直接连到他的 Vital）：
  `tools/render_vital.py` 在后台加载用户装的 Vital（VST3）和用户 `Documents/Vital` 里的音色。第 1 轮是旧的和弦、旋律换 Vital 的音色出声的对比试听（试听的部分后来删了）。
- 用户听了说“调子很土”“音色其实也土”，要“听起来酷的那种”，参考 **One Step From Eden 的原声**
  （`C:\Program Files (x86)\Steam\steamapps\music\One Step From Eden Soundtrack`，只量、学方向，不抄旋律）。用户选了“我重做一段小样”：
  `shots/audio/demo_v1.wav`（8 小节 + 收尾，140 BPM；做它的 `demo_track.py` 后来被 Synthwave 小样取代、删了）：FL Studio 自带的鼓采样（`Packs/Drums`）+ Vital，
  和弦 Am9–Fmaj9–Dm9–E7sus4→E7♭9。`tools/audio_stats.py` 量出来各项都在参考曲的范围里（冲击 13.8 dB、低频 43%、高频 9%……）。用户说“方向对了”。
  挑 Vital 音色时踩过的坑：有的音色按一个键会自己弹出一串音（Remedial Shikari），有的带着固定在中央 C 的杂音（Super Pluck、Crescendo Bells、Keystation），
  有的整体偏一个半音（Swiss Army Knife，弹的时候往下移一个半音）；换音色前先量音准和“不跟键盘走的谱线”。
- **整个游戏只用一种曲风：Synthwave**（2026-12-02）。用户问整个游戏定一种曲风（比如 lofi）会不会更好，要“受欢迎又百搭，好做，又符合我们现在美术风格的”；
  我选了 Synthwave（霓虹 UI 就是它的样子：深蓝夜色、霓虹网格、紫蓝光），用户说“我也是想着 synthwave 不错”。理由：任意几张 Clip 叠在一起都要好听，
  不同曲风原本速度就不一样（House 约 125、DnB 约 170），硬压在一个速度上互相打架；lofi 慢（一场要拖到 45 秒）、太放松，跟 LIVE / 欢呼 / 得分爆炸的方向反着。
  小样 `tools/demo_synthwave.py` → `shots/audio/synthwave_v1.wav`（120 BPM，8 小节 + 收尾，7 个音部都有）：Linn 鼓机采样 + 门限混响军鼓；
  Vital 音色：贝斯 Moog Pluck（出声低一个八度）、铺底 Strings Section、和弦切音 Analog Pad（起音、释音改短）、琶音 Plucked String、主音 Synthetic Quartet（起音改快）。
  量过不用的：Distant Majestic Lead、Salomon、Smoker's Lounge、Ceramic、Chorusy Keys、Fleet（固定音高的杂音或音不准），Feeder（偏 40 音分）。用户说“方向对了”。
- Synthwave 接进游戏了（2026-12-03）：14 张 Clip 的声音由 `tools/render_clips.py` 渲染（每张的做法写在它的函数里），游戏改成 120 BPM（`LevelData.BPM`），
  Clip 是立体声、4 小节本体 + 1 小节尾巴，`Mixdown` 把尾巴另拼一条流叠到下一段上。新加的：次低音 Jupiter Bass、摇摆贝斯 Digestive Trauma + 自己算的 LFO 低通、
  拨弦 Moog Pluck（滤波器开到 80）；鼓四张各自的节奏型（四踩、工业、半拍、碎拍）都用 Linn 鼓机。`gen_audio.py` 只做界面音效了，旧的 140 BPM 小样 `demo_track.py` 删了。
  侧链“泵”要 4 毫秒滑下去（一下子掉下去每拍都会“咔”一声，旧的占位声音就有这个毛病）。
  还没做：“风格”这条轴（结算的同风格组合、按风格的特效、关卡指定 Trance / DnB、同轨同风格的规则）换成 Synthwave 里的几种“色彩”；
  Clip 的名字和风格标签还是旧的（“超锯齿”现在是 Synthetic Quartet 的主音），跟着“色彩”一起改；鼓的采样授权（FL 自带的，发布前要换或者核对）。
- 色彩 mockup（2026-12-03，用户：“做色彩 mockup”）：`mockups/color_studio.tscn`（F6，从霓虹 mockup 继承，还没接进游戏）。Ctrl+D 切三样：
  色彩是什么（A 霓虹四色，只是标签 / B Synthwave 子风格 Outrun、Darksynth、Dreamwave、Chillwave / C 夜晚时段 黄昏、深夜、凌晨、破晓 / D 不分色彩），
  卡片上怎么显示（名字行 / 色条 / 角标 / 外圈光 / 底色），段上的色彩组合（同色：至少 3 张一种 / 四色齐 / 两种都算）。
  段的要求改成“要 ● <色彩> · 音部”；点卡片换下一种色彩试组合。对比图发给用户了（`shots/colors_compare_identity.png`、`colors_compare_show.png`），**等用户挑**。
  挑完再接进游戏（换掉 `genre`：组合“纯正”、PER_GENRE 特效、关卡的 need_genre、同轨同风格的规则；Clip 改名；选 B / C 的话声音要按色彩重做）。
- 没做：商店和钱币（顶栏的钱币先显示 `Game.coins`）、关卡之间的进度、第 2 场以后的关卡、正式美术和声音。

## 这个项目的规则
- 叫法（用户定的，2026-12-02）：可以买的、改结算规则的牌叫 **Technic**（不叫 Relic / 遗物 / Joker）；放 Clip 的那一栏叫 **Clip**（不叫 Crate / 唱片箱）。
  画面上的字、新写的代码和文档都用这两个名字。旧代码里还有 crate（`Game.crate`、`CrateData`、`crate_panel.gd`、`%Crate`），画面上的字已经改了，代码以后改。
- Clip 卡片是圆角、平涂（一整块提亮的音部色；用户定的，2026-12-02）。面板的角（切角 / 圆角 / 直角）还没定，在霓虹 mockup 的 Ctrl+D 里切（游戏里用主题的切角）。
- tooltip 一律圆角，不要切角（用户原话：“tooltip就圆角，别再弄那个钝角了，难看死了”，2026-12-02）。SpriteCook 的设计图里是切角的，照着做时也改圆角。
  Technic 的长条两头是半圆。贴在控件旁边的 tooltip，箭头尖要正好碰到那个控件（`NeonTechnicTip.tip_overhang`，TipLayer 按它挪）。
- 卡片悬停不抬起来、不挪位置（用户说抬起来“很糟糕，也缺乏创意”）：用光（扫光、跟拍子闪）表现。
- 能滚的框（ScrollContainer）都能按住鼠标中键拖着滚、松手带惯性：`DragScroll`（Game 里的节点）自动管，不用每个框自己写。
  滚动框里放着会发光的卡片时，框要留出光的位置（框往外放大、里面垫一层 MarginContainer），不让光被裁掉。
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
- 霓虹 UI 的样子用 `NeonStyleBox`（`ui/neon/neon_style_box.gd`），不用 StyleBoxFlat 的 shadow 当光（线性淡出，叠在一起发脏）。
  黄色的东西发光用琥珀色（`Color(1, 0.58, 0.1)`），不用黄色。
- 分数条满格就是通关线：必须满了才算通关，条上不画别的线（用户定的，2026-12-02：“这个不要，必须满了才算通关”，指的是原来 72% 处那道线）。
- 数值都在 `data/` 的 `.tres` 里（音部、风格、组合、规则、Clip、关卡、开局唱片箱），改数值改那里，不写在代码里。定通关线前用 `tools/level_sim.gd` 估分。
- Tracklist 一格 = 一轨里的一段（4 小节），一格只放一个 Clip；Clip 一律 `ClipData.BARS` = 4 小节。
- 分数在按下演奏时用 `Scorer.evaluate` 一次算好（带种子，机率类特效也定了），画面只是跟着进度放出来，所以画面上的分和结算一定对得上（自测查这一点）。改结算只改 `scripts/core/scorer.gd`。
- 演奏的时钟 `GigClock` 跟着音频走（播放位置 + 混音延迟），不跟帧数；无头运行没有声音时退回按帧计时。
- 音乐只有一种曲风 Synthwave：120 BPM（`LevelData.BPM`，一小节 88200 个采样）、A 小调、和弦 Am9–Fmaj9–Dm9–E7sus4→E7♭9。
  Clip 的声音一律用 `tools/render_clips.py` 做：44.1 kHz、16 位、立体声，4 小节本体（从静音开始）+ 1 小节尾巴（接着本体，1 秒内淡到 0）。
  `Mixdown` 按小节拼字节，改速度、改格式要整个游戏一起改，不留两种。界面音效是 `tools/gen_audio.py`（单声道，和速度无关）。
- 调试工具只在 debug 版里有（`debug/`，Game 载入）。命令行加 `-- --as-release` 模拟 release。

## 命令（在项目根目录；GODOT 见全局 CLAUDE.md）
- 规则测试：`GODOT --headless --path . res://tests/test_runner.tscn`
- 编排画面自测（布局对齐、拖放和惯性、演奏、调试面板、tooltip 的箭头、悬停、中键拖着滚）：`GODOT --headless --path . res://screens/studio.tscn -- --check`
- 霓虹 mockup 自测（布局、对齐、Clip 栏滚动、NeonStyleBox、旋钮、调试面板）：`GODOT --headless --path . res://mockups/neon_studio.tscn -- --check`
- 色彩 mockup 自测（每一档放得下、卡片的五种显示、图例和 tooltip、点卡片换色彩、组合和要求、调试面板）：`GODOT --headless --path . res://mockups/color_studio.tscn -- --check`
- 不弹窗截图（Godot 开在一个看不见的 Windows 桌面上，真的渲染；用户的屏幕上什么都不出现，不抢焦点、不出声）：
  `python -I tools/offscreen.py GODOT -- --path . res://screens/studio.tscn -- --shot shots/名字.png`
  可以再带 `--shot-do "demo_good;play"`（截图前调画面的方法，霓虹 mockup 的像 `set_tile=2`）、`--shot-wait 秒`（演奏中的截图等几秒）、
  `--shot-hover "x,y"`、`--shot-size 1232x693`（用户屏幕上的大小）。
  `--shot` 是 `debug/debug_tools.gd` 里的，任何画面都能截；要真的渲染，所以只通过 `tools/offscreen.py` 跑，不直接跑（会弹窗）。
- 图标候选的预览图（清单 JSON 的格式见 `mockups/icon_picker.gd`；候选图放在仓库外面）：
  `python -I tools/offscreen.py GODOT -- --path . res://mockups/icon_picker.tscn -- --icons <清单.json> --shot shots/icons.png`
- 单色图标做成游戏用的白色遮罩：`GODOT --headless -s res://tools/make_icon_mask.gd --path . -- <输入.png> <输出.png>`
- 所有脚本编一遍：`GODOT --headless --path . -s res://tools/parse_scripts.gd`
- 估一场的分数范围：`GODOT --headless --path . -s res://tools/level_sim.gd -- level_01 [one_use|reuse]`
- 重新生成界面音效：`python -I tools/gen_audio.py [名字…]`
- 重新渲染 Clip 的声音（用户的 Vital 在后台跑 VST3，不开窗口；FL 的鼓采样；uv 自己装 pedalboard、numpy）：
  `uv run tools/render_clips.py [文件名或 Clip id…]` → `assets/audio/clips/`，然后 `GODOT --headless --path . --import`
- 量音乐的听感指标、和参考曲（One Step From Eden）比：`uv run tools/audio_stats.py <wav…>`（列出不在参考范围里的项）
- Synthwave 小样（120 BPM）：`uv run tools/demo_synthwave.py` → `shots/audio/synthwave_v1.wav`，每一轨在 `synthwave_v1_stems/`

## 文件索引
- `scripts/data/`：数据类（`ClipData` 和它的特效、`ComboData`、`RuleData`（叠 / 接 / 位置的规则）、`SectionData`、`LevelData`、`Catalog` 按 id 找音部 / 风格）。
- `scripts/core/`：`game.gd`（自动加载 Game：数据、规则开关、音效、tooltip 层）、`arrangement.gd`（编排：放、挪、互换、拿掉）、`scorer.gd`（结算）、`demos.gd`（两套示例编排）、`mixdown.gd`（拼声音：每轨一条本体 + 一条尾巴）、`waveform.gd`（波形）。
- `screens/studio.tscn` + `studio.gd`：编排画面（霓虹）。`screens/studio/`：格子 `grid.gd`（`StudioGrid`：一格多大、缝多宽、播放头怎么走、落地动画）、
  Clip 栏接“拖回来拿掉” `crate_panel.gd`、`GigClock`。
- `screens/kit/`：编排画面的小场景，霓虹的继承 `ui/neon/` 的零件：Clip 栏的卡片 `clip_card`、轨道上的 Clip `clip_block`（都继承 `neon_tile`）、
  拖着走的那张 `drag_preview`（惯性）、段头 `section_head`、轨道头 `track_head`、段得分 `segment_cell`、分数条 `score_meter`；
  还是旧样子的：金币 `coin`、粒子 `burst`、飘字和横幅 `float_plate`、结果面板、文字 tooltip；小工具（`Fx`、`KitScroll`、`FitPlate`）。
- `ui/neon/`：霓虹 UI 的零件（游戏和 mockup 共用）：`neon_style_box.gd`（`NeonStyleBox`：脚本画的 StyleBox）、
  主题 `neon_theme.tres`（每个面板的形状、渐变、描边、光、字号）、背景 `neon_bg.tres`（shader 参数）、
  `neon_look.gd` / `.tres`（`NeonLook`：旋钮，和 Clip 卡片的颜色怎么从音部颜色算）、卡片 `neon_tile`（`NeonTile`）、虚线空位 `neon_slot`、
  Technic `neon_technic`（`NeonTechnic`，唱片：`neon_vinyl.gdshader`）和它的 tooltip `neon_technic_tip`（Clip 的 tooltip 也用它）、横着滚的框 `neon_hscroll`；
  mockup 才用的段头、轨道头、段得分（`neon_section_head` 等）。
- `ui/theme.tres`：旧样式（飘字、横幅、结果面板、文字 tooltip、调试面板还在用）；`ui/tip_layer`：tooltip 层（跟着鼠标的，和固定贴在控件旁边的）；
  `ui/drag_scroll.gd`：鼠标中键拖着滚（`DragScroll`，管所有 ScrollContainer）；`ui/neon/neon_sheen.gdshader`：卡片悬停的扫光；
  `ui/icons/`：定下来的图标（白色遮罩）；`ui/technic_art/`：Technic 唱片上的图（方形，shader 裁圆；`RuleData.art` 指着它）。`CREDITS.md`：别人的素材的署名。
- `mockups/`：还没接进游戏的 mockup。`neon_studio.tscn` + `.gd`：霓虹 UI 的样子和旋钮（它自己的调试面板 `mockups/neon/neon_debug_panel`：
  场景有 `debug_panel_scene()` 时 `debug_overlay` 换成它）。
- `mockups/color_studio.tscn` + `.gd`：色彩 mockup（继承 `neon_studio.tscn`，换掉 Technic 一排、段得分、卡片）。零件在 `mockups/colors/`：
  卡片 `color_tile`（继承 `neon_tile.tscn`；`NeonTile.tint_color()` 给它换底色）、段头 `color_section_head`、段上的组合 `color_combo`、
  图例一格 `color_swatch`、调试面板 `color_debug_panel`；几套色彩在 `mockups/colors/sets/`（`MockColorSet`）。
- `mockups/icon_picker.tscn` + `.gd`：挑图标用的预览画面（每个音部一行，候选放大 + 放进真的 Clip 卡片里）；一行、一格是 `mockups/neon/icon_row`、`icon_option`。
- `tools/offscreen.py`：在看不见的桌面上跑 Godot（不弹窗截图用）。`shots/`：截图（不进 git）。
- `docs/ui/icon_candidates.md`：图标候选的 Flaticon 编号和作者（挑定的要署名）。
- `docs/ui/`：SpriteCook 出的设计图（`docs/.gdignore`：Godot 不导入）。
- `debug/`：调试工具、调试面板（Ctrl+D）、`checks/`（画面自测）。`tests/`：规则测试。`tools/`：上面的命令。
