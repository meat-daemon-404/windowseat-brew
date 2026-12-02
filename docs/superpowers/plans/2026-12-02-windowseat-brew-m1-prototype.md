# 窗台咖啡馆（Windowseat Brew）Plan 1：M1 最小原型与核心底座 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 在 Godot 4.3+（GL Compatibility）上搭建可独立运行的 Windows 透明异形穿透窗原型与核心基础设施：完成三种窗口形态布局数学与穿透多边形、系统托盘安全兜底、动态 30/60fps 帧率调度与低帧率省电监控、数据驱动资源模型、原子容错存档系统、`rain_glass` / `warm_lamp_glow` 两个核心 2D Shader（含省电降级），以及可用于录制 15 秒实机展示视频的程序化暖调绘本窗台主场景。

**Architecture:** 全部业务逻辑按「纯数据/纯几何逻辑」与「Godot 平台胶水层」解耦：窗口布局数学（`WindowLayoutMath`）、穿透多边形构建（`PassthroughGeometry`）、帧率状态机（`FrameRateGovernor`）、原子存档（`SaveManager`）与本地化校验均不依赖真机窗口系统，可在无头模式（`--headless`）通过 GUT 单元测试快速验证；`WindowManager`、`TrayBridge` 与 `MainController` 仅做信号与 `DisplayServer` / `StatusIndicator` 绑定。主场景严格遵循 `CityBackdrop -> GlassFX -> Interior -> CatsAndProps -> WarmLight -> UI` 六层渲染栈。

**Tech Stack:** Godot 4.3+（GL Compatibility 2D 后端）、GDScript 2.0（强类型静态声明）、GLSL 300 es CanvasItem Shader、GUT v9.3+（Godot Unit Test）、Windows 10/11（首选验证平台）。

**Spec:** [`docs/superpowers/specs/2026-12-02-windowseat-brew-design.md`](../specs/2026-12-02-windowseat-brew-design.md)

---

## 里程碑总览与分期计划映射（Spec §6.3 全覆盖）

因设计文档横跨 2026/12–2027/07 四个独立交付阶段，拆分为 4 份可独立验收的子计划，每份计划结束时均产出可运行、可测试的软件切片：

| 分期计划 | 对应时间窗 | 核心交付物 | 验收门禁 |
| :--- | :--- | :--- | :--- |
| **Plan 1（本文档）：M1 最小原型与核心底座** | 2026/12–2027/01 | Godot 4 工程与 GUT、数据资源基类、原子存档、`WindowManager` + `TrayBridge`、帧率调度与省电降级、`rain_glass` / `warm_lamp_glow` Shader、三语 CSV 基线、程序化绘本主场景 | GUT 全绿；Windows 透明穿透零误挡；可录制 15 秒实机原型视频发社媒测反馈 |
| **Plan 2（后续）：M2 核心玩法闭环与商店页版** | 2027/02 | `PlacementGrid`（5 区域约束/吸附/翻转）、`PresetStore`（3 套预设）、`WarmthEconomy`、`TimeSync` + `sky_time_blend` / `steam_wisp` Shader、`AmbientMixer`（5 轨混音与无设备容错）、基础 `cat.tscn` FSM + `cat_palette_swap` Shader、20 核心家具 + 3 花色猫 + 2 城市、装修抽屉/混音器/番茄钟/便利贴 UI | GUT 覆盖网格/经济/时序；双形态无缝装修；上线 Steam 商店页积累愿望单 |
| **Plan 3（后续）：M3 破壁互动、全量内容与 Steamworks** | 2027/03–04 | `ForegroundWindowTracker`（Win32 4Hz 轮询活动窗口顶边 + 全屏自动召回 + 出游猫子窗口）、敲玻璃水波纹与双猫贴贴、明信片 16:9 / 3:4 PNG 导出、60 家具 / 8 花色猫 / 4 城市 / 4 天气、完整三语 `translations.csv`、`GodotSteam` 20 项成就与离线补发、`user://packs/` 声明式扩展加载器（禁脚本） | GUT 覆盖全量资源与三语零缺键；Steam 实机成就与云存档联调通过 |
| **Plan 4（后续）：M4/M5 Next Fest Demo 与正式发售** | 2027/05–07 | Demo 裁剪构建（1 城市 + 2 猫 + 15 家具）、Steam Auto-Cloud 映射验证、1080p/2K/4K 高 DPI/双屏/核显 10 分钟空闲性能基准（CPU < 3%、内存 < 120 MB）、Steam Overlay 穿透恢复验证、商店包体 ≤ 80 MB 审计与正式发售 | Next Fest 试玩版零崩溃上线；Windows 实机验收矩阵全部打勾 |

> [!IMPORTANT]
> **本地环境前置条件（执行 Task 1 前由人工一次性准备）：**
> 当前开发机 `PATH` 中尚未检测到 Godot 可执行文件。开始执行本计划前需：
> 1. 下载 **Godot 4.3+ Standard (Windows 64-bit)**（含 `Godot_v4.3-stable_win64_console.exe`），设置环境变量 `$env:GODOT_BIN = "<路径>\Godot_v4.3-stable_win64_console.exe"` 或加入系统 `PATH`（命名为 `godot`）。
> 2. 从 GitHub (`bitwes/Gut`) 下载兼容 Godot 4.3 的 GUT v9.3+，解压其 `addons/gut` 目录到 `d:\explore\creative-coding\windowseat-brew\addons\gut\`。
> 3. 若 `d:\explore\creative-coding\windowseat-brew` 尚未初始化 Git 仓库，在 Task 1 第一步初始化独立仓库。

---

## Global Constraints

- 引擎版本与后端：Godot 4.3+，渲染器强制使用 **GL Compatibility**（`gl_compatibility`），确保核显办公本与老驱动稳定运行。
- 零后端与零隐私收集：纯单机本地存档（`user://save.json`），无网络请求、无遥测、无账号系统。
- 办公低功耗目标：陪伴条模式空闲默认 `Engine.max_fps = 30`；交互/大窗提升至 `60`；离开交互 **3.0 秒**后平滑回落至 `30`；核显笔记本 1080p 空闲目标 CPU < 3%、内存 < 120 MB。
- 透明穿透与安全兜底：启动配置 `transparent = true`、`transparent_bg = true`、`borderless = true`、`always_on_top = true`（可关闭）；非咖啡馆实体与非 UI 控件区域必须 100% 鼠标穿透；穿透多边形**仅在窗口形态变更或抽屉开合时重算，严禁每帧分配数组**；系统托盘始终提供「展开大窗」「贴回任务栏」「贴边小猫」「切换置顶」「重置窗口位置」「退出」。
- 工作区吸附：统一使用 `DisplayServer.screen_get_usable_rect(screen_idx)` 定位，绝不写死任务栏高度或方向；多屏拔插/越界时吸附回主屏可用区左下安全位。
- 窗体尺寸约束：
  - `COMPANION_BAR`（陪伴条，默认）：宽占主屏可用区 **60%–100%**（默认 `0.78`），高占 **16%–22%**（默认 `0.20`），底边贴合 `usable_rect.end.y`。
  - `FULL_WINDOW`（窗景大窗）：16:9 独立窗口（默认逻辑 `1280×720`，按 DPI 缩放并裁剪在可用区内），关闭鼠标穿透。
  - `EDGE_CAT`（贴边小猫）：逻辑 `160×120` 紧凑窗口贴任务栏角落，仅猫咪轮廓响应点击。
- 原子持久化：`user://save.json.tmp` 写入 → JSON 解析自校验 → 旧 `save.json` 备份为 `save.json.bak` → 替换主存档；每 **60 秒**自动保存，窗口退出前强制刷盘；主存档损坏自动回滚 `.bak`，两者皆坏安全初始化默认状态；未知家具/城市/猫咪 ID 静默忽略且不清空其余合法数据。
- 省电降级触发：非省电模式下若帧率持续低于 **24 fps** 达 **5.0 秒**，自动触发一次轻量提示建议开启「省电模式」；开启省电模式后 `rain_glass` 跳过 `hint_screen_texture` 采样、`warm_lamp_glow` 降级为静态加色光晕。
- 本地化：所有可见 UI 文案必须通过 `tr("KEY")` 从 `localization/translations.csv` 加载，强制保持 `zh_CN` / `en` / `ja` 三列零缺失键。

---

## File Structure

```text
windowseat-brew/
├── .gitignore
├── icon.svg                                    # 项目与窗口占位 SVG 图标
├── project.godot                               # Godot 4.3+ GL Compatibility + 透明无边框配置
├── addons/gut/                                 # GUT v9.3+（人工前置安装，不纳入业务代码修改）
├── localization/
│   └── translations.csv                        # zh_CN / en / ja M1 基础文案表
├── assets/
│   └── shaders/
│       ├── rain_glass.gdshader                 # 程序化雨滴 + 屏幕折射 + 窗格 UV 裁切 + 省电降级
│       └── warm_lamp_glow.gdshader             # 体积暖光晕 + 微风轻晃 + 省电降级
├── scripts/
│   ├── data/
│   │   ├── furniture_def.gd                    # FurnitureDef Resource (5 区域枚举)
│   │   ├── cat_coat_def.gd                     # CatCoatDef Resource
│   │   ├── city_def.gd                         # CityDef Resource
│   │   └── content_registry.gd                 # 已知家具/猫咪/城市 ID 注册与合法性过滤
│   ├── core/
│   │   ├── save_schema.gd                      # v1 存档默认结构、版本迁移与白名单净化
│   │   ├── save_manager.gd                     # 原子写入/自校验/.bak 回滚/60s 自动保存
│   │   └── frame_rate_governor.gd              # 30/60fps 动态调度 + 3s 回落 + <24fps 5s 省电提醒
│   ├── platform/
│   │   ├── window_layout_math.gd               # 多 DPI/多屏可用区布局计算与越界复位纯逻辑
│   │   ├── passthrough_geometry.gd             # 三种形态穿透多边形构建与合法性校验纯逻辑
│   │   ├── window_manager.gd                   # DisplayServer 窗口形态切换、热区刷新与信号监听
│   │   └── tray_bridge.gd                      # StatusIndicator 系统托盘菜单与安全兜底入口
│   └── visual/
│       ├── prototype_art.gd                    # 程序化暖调绘本窗台（城市天际线/窗框/猫/热饮/灯）
│       └── main_controller.gd                  # 主场景装配：窗口/存档/帧率/Shader/悬浮 HUD 联动
├── scenes/
│   ├── main.tscn                               # 6 层渲染管线主场景
│   └── ui/
│       └── floating_hud.tscn                   # 悬停可见悬浮工具条、省电提示与 F3 调试角标
└── tests/
    ├── test_localization_csv.gd                # 验证 translations.csv 三语零缺失键
    ├── test_content_registry.gd                # 验证 Resource 定义与区域/ID 合法性
    ├── test_save_manager.gd                    # 验证原子读写、损坏回滚 .bak、双坏默认、未知 ID 过滤
    ├── test_window_layout_and_passthrough.gd   # 验证三形态矩形、高 DPI、多屏复位、穿透多边形
    ├── test_frame_rate_governor.gd             # 验证 30/60 切换、3s 回落、固定上限与 <24fps 5s 提醒
    ├── test_window_manager_and_tray.gd         # 验证热区按需重算零冗余与托盘动作路由
    ├── test_shaders_compile.gd                 # 验证 rain_glass 与 warm_lamp_glow 编译及 uniform 存在
    └── test_main_scene_wiring.gd               # 验证 6 层渲染顺序、Shader 绑定与省电参数透传
```

---

### Task 1: Godot 4.3+ 工程初始化、GUT 测试基线与三语 CSV 校验

**Files:**
- Create: `.gitignore`
- Create: `icon.svg`
- Create: `project.godot`
- Create: `localization/translations.csv`
- Test: `tests/test_localization_csv.gd`

**Interfaces:**
- Consumes: 环境变量 `$env:GODOT_BIN`（或 `godot`）及已安装的 `addons/gut/gut_cmdln.gd`。
- Produces:
  - 可无头启动的 Godot 4.3+ GL Compatibility 工程 `project.godot` 与占位图标 `icon.svg`（透明无边框常置顶配置就绪）。
  - 统一本地化表 `localization/translations.csv`（列头：`keys,zh_CN,en,ja`）。
  - GUT 自动化测试入口与基线测试 `tests/test_localization_csv.gd`。

> **CLI 类缓存提示**：纯命令行模式下每新增带 `class_name` 的 GDScript 文件或 CSV 资源后，先执行一次 `& $godot --headless --path "d:\explore\creative-coding\windowseat-brew" --import` 刷新 `.godot/global_script_class_cache.cfg` 与 `.translation` 缓存，再运行 GUT。

- [ ] **Step 1: 初始化 Git 仓库、`.gitignore`、`icon.svg` 与 `project.godot`**

先确认项目目录已初始化 Git（若未初始化则执行 `git init`）：

```powershell
Set-Location "d:\explore\creative-coding\windowseat-brew"
if (-not (Test-Path ".git")) { git init }
```

创建 `.gitignore`：

```gitignore
# Godot 4+ caches and local imports
.godot/
*.tmp
*.bak
export_presets.cfg

# OS / IDE noise
.DS_Store
Thumbs.db
```

创建 `icon.svg`：

```xml
<svg xmlns="http://www.w3.org/2000/svg" width="128" height="128" viewBox="0 0 128 128">
  <rect width="128" height="128" rx="24" fill="#1c2238"/>
  <rect x="28" y="54" width="58" height="46" rx="10" fill="#f2b86b"/>
  <path d="M86 64h12a12 12 0 0 1 0 24H86" fill="none" stroke="#f2b86b" stroke-width="8"/>
  <rect x="28" y="52" width="58" height="8" rx="4" fill="#fff0d6"/>
  <path d="M46 42c0-8 8-8 8-16M64 42c0-8 8-8 8-16" fill="none" stroke="#ffe5ba" stroke-width="5" stroke-linecap="round"/>
</svg>
```

创建 `project.godot`：

```ini
; Engine configuration file.
; Best edited using the editor UI and not directly,
; since the parameters that go here are not all obvious.

config_version=5

[application]

config/name="Windowseat Brew"
config/description="Cozy desktop windowseat cafe companion built with Godot 4."
run/main_scene="res://scenes/main.tscn"
config/features=PackedStringArray("4.3", "GL Compatibility")
config/icon="res://icon.svg"

[display]

window/size/viewport_width=1280
window/size/viewport_height=720
window/size/resizable=true
window/size/borderless=true
window/size/always_on_top=true
window/size/transparent=true
window/per_pixel_transparency/allowed=true
window/stretch/mode="canvas_items"
window/stretch/aspect="expand"

[internationalization]

locale/fallback="zh_CN"

[rendering]

renderer/rendering_method="gl_compatibility"
renderer/rendering_method.mobile="gl_compatibility"
viewport/transparent_background=true
textures/vram_compression/import_etc2_astc=false
```

- [ ] **Step 2: 编写失败测试 `tests/test_localization_csv.gd`**

```gdscript
extends GutTest

const CSV_PATH := "res://localization/translations.csv"
const REQUIRED_LOCALES := ["zh_CN", "en", "ja"]
const REQUIRED_KEYS := [
	"APP_TITLE",
	"TRAY_EXPAND_FULL",
	"TRAY_DOCK_BAR",
	"TRAY_EDGE_CAT",
	"TRAY_TOGGLE_ON_TOP",
	"TRAY_RESET_POSITION",
	"TRAY_QUIT",
	"HUD_MODE_BAR",
	"HUD_MODE_FULL",
	"HUD_MODE_EDGE_CAT",
	"HUD_POWER_SAVE",
	"HUD_RAIN_LABEL",
	"TOAST_LOW_FPS_POWER_SAVE",
	"TOAST_SAVE_RECOVERED",
	"TOAST_SAVE_RESET",
]


func test_translations_csv_exists_and_has_no_missing_cells() -> void:
	assert_true(FileAccess.file_exists(CSV_PATH), "translations.csv must exist")
	var file := FileAccess.open(CSV_PATH, FileAccess.READ)
	assert_not_null(file, "translations.csv must be readable")

	var header: PackedStringArray = file.get_csv_line()
	assert_eq(header.size(), 4, "Header must contain keys + 3 locales")
	assert_eq(header[0], "keys")
	for i in range(REQUIRED_LOCALES.size()):
		assert_eq(header[i + 1], REQUIRED_LOCALES[i], "Locale column mismatch at index %d" % i)

	var seen_keys: Dictionary = {}
	while not file.eof_reached():
		var row: PackedStringArray = file.get_csv_line()
		if row.size() == 0 or (row.size() == 1 and row[0].strip_edges() == ""):
			continue
		assert_eq(row.size(), 4, "Row for key '%s' must have 4 columns" % row[0])
		var key := row[0].strip_edges()
		assert_false(seen_keys.has(key), "Duplicate translation key: %s" % key)
		seen_keys[key] = true
		for col in range(1, 4):
			assert_ne(row[col].strip_edges(), "", "Empty translation for key '%s' in locale '%s'" % [key, REQUIRED_LOCALES[col - 1]])

	for req_key in REQUIRED_KEYS:
		assert_true(seen_keys.has(req_key), "Missing required M1 key: %s" % req_key)
```

- [ ] **Step 3: 运行 GUT 验证测试失败（RED）**

```powershell
$godot = if ($env:GODOT_BIN) { $env:GODOT_BIN } else { "godot" }
& $godot --headless --path "d:\explore\creative-coding\windowseat-brew" -s addons/gut/gut_cmdln.gd -gtest=res://tests/test_localization_csv.gd -gexit
```

Expected: FAIL — `translations.csv must exist`

- [ ] **Step 4: 创建 `localization/translations.csv` 并写入全部 M1 三语键**

```csv
keys,zh_CN,en,ja
APP_TITLE,窗台咖啡馆,Windowseat Brew,窓辺のカフェ
TRAY_EXPAND_FULL,展开大窗,Expand Window,フルウィンドウに展開
TRAY_DOCK_BAR,贴回任务栏,Dock to Taskbar,タスクバーにドック
TRAY_EDGE_CAT,贴边小猫,Edge Cat Mode,窓辺の猫モード
TRAY_TOGGLE_ON_TOP,置顶显示,Always on Top,常に最前面に表示
TRAY_RESET_POSITION,重置窗口位置,Reset Window Position,ウィンドウ位置をリセット
TRAY_QUIT,退出窗台咖啡馆,Quit Windowseat Brew,終了
HUD_MODE_BAR,陪伴条,Bar,バー
HUD_MODE_FULL,大窗,Window,大画面
HUD_MODE_EDGE_CAT,小猫,Cat,猫
HUD_POWER_SAVE,省电模式,Power Save,省電力
HUD_RAIN_LABEL,雨势,Rain,雨量
TOAST_LOW_FPS_POWER_SAVE,检测到帧率偏低，建议开启「省电模式」以保持办公流畅。,Low FPS detected. Consider enabling Power Save mode.,フレームレートが低下しています。省電力モードをおすすめします。
TOAST_SAVE_RECOVERED,主存档异常，已自动从备份恢复窗台布局。,Primary save was corrupted and restored from backup.,セーブデータをバックアップから自動復元しました。
TOAST_SAVE_RESET,存档文件无法读取，已为您准备全新的默认窗台。,Save data could not be read; initialized a fresh windowseat.,セーブを読み込めなかったため初期状態を作成しました。
```

- [ ] **Step 5: 刷新 Godot 导入缓存并运行 GUT 验证测试通过（GREEN）**

```powershell
$godot = if ($env:GODOT_BIN) { $env:GODOT_BIN } else { "godot" }
& $godot --headless --path "d:\explore\creative-coding\windowseat-brew" --import
& $godot --headless --path "d:\explore\creative-coding\windowseat-brew" -s addons/gut/gut_cmdln.gd -gtest=res://tests/test_localization_csv.gd -gexit
```

Expected: PASS (1/1)

- [ ] **Step 6: 提交**

```powershell
git add .gitignore icon.svg project.godot localization/translations.csv tests/test_localization_csv.gd
git commit -m "chore(windowseat-brew): init Godot 4.3 GL Compatibility project, GUT baseline and zh/en/ja CSV"
```

---

### Task 2: 核心数据资源定义（`FurnitureDef` / `CatCoatDef` / `CityDef`）与 `ContentRegistry`

**Files:**
- Create: `scripts/data/furniture_def.gd`
- Create: `scripts/data/cat_coat_def.gd`
- Create: `scripts/data/city_def.gd`
- Create: `scripts/data/content_registry.gd`
- Test: `tests/test_content_registry.gd`

**Interfaces:**
- Consumes: Godot 4 `Resource`。
- Produces:
  - `FurnitureDef` (`class_name FurnitureDef`):
    - `const VALID_ZONES: PackedStringArray = ["windowsill", "counter", "floor", "wall", "ceiling"]`
    - `@export var id: StringName`
    - `@export var zone: StringName`
    - `@export var grid_size: Vector2i`
    - `@export var warmth_cost: int`
    - `@export var glow_color: Color`
    - `@export var sprite: Texture2D`
    - `@export var is_core: bool`
    - `func is_valid() -> bool`
  - `CatCoatDef` (`class_name CatCoatDef`):
    - `@export var id: StringName`
    - `@export var palette_tex: Texture2D`
    - `@export var mark_tex: Texture2D`
    - `@export var personality: StringName`
    - `@export var warmth_cost: int`
    - `func is_valid() -> bool`
  - `CityDef` (`class_name CityDef`):
    - `@export var id: StringName`
    - `@export var sky_palettes: PackedColorArray`
    - `@export var skyline_layers: Array[Texture2D]`
    - `@export var warmth_cost: int`
    - `func is_valid() -> bool`
  - `ContentRegistry` (`class_name ContentRegistry`):
    - `func register_furniture(def: FurnitureDef) -> bool`
    - `func register_cat_coat(def: CatCoatDef) -> bool`
    - `func register_city(def: CityDef) -> bool`
    - `func has_furniture(id: String) -> bool`
    - `func has_cat_coat(id: String) -> bool`
    - `func has_city(id: String) -> bool`
    - `func has_any_unlockable(id: String) -> bool`
    - `static func create_m1_default() -> ContentRegistry`

- [ ] **Step 1: 编写失败测试 `tests/test_content_registry.gd`**

```gdscript
extends GutTest


func test_furniture_def_validates_five_spec_zones() -> void:
	for zone in ["windowsill", "counter", "floor", "wall", "ceiling"]:
		var item := FurnitureDef.new()
		item.id = StringName("test_" + zone)
		item.zone = StringName(zone)
		item.grid_size = Vector2i(2, 2)
		item.warmth_cost = 50
		assert_true(item.is_valid(), "Zone '%s' must be accepted" % zone)

	var invalid_zone := FurnitureDef.new()
	invalid_zone.id = &"bad_roof"
	invalid_zone.zone = &"roof"
	invalid_zone.grid_size = Vector2i(1, 1)
	assert_false(invalid_zone.is_valid(), "Unknown zone must be rejected")

	var invalid_size := FurnitureDef.new()
	invalid_size.id = &"bad_size"
	invalid_size.zone = &"floor"
	invalid_size.grid_size = Vector2i(0, 2)
	assert_false(invalid_size.is_valid(), "Non-positive grid_size must be rejected")


func test_content_registry_tracks_known_ids_and_rejects_invalid_defs() -> void:
	var reg := ContentRegistry.create_m1_default()
	assert_true(reg.has_city("old_town"))
	assert_true(reg.has_cat_coat("orange_tabby"))
	assert_true(reg.has_furniture("pendant_lamp_warm"))
	assert_true(reg.has_any_unlockable("old_town"))
	assert_false(reg.has_any_unlockable("unknown_dlc_item_999"))

	var bad_cat := CatCoatDef.new()
	bad_cat.id = &""
	assert_false(reg.register_cat_coat(bad_cat), "Empty ID cat must fail registration")
```

- [ ] **Step 2: 运行 GUT 验证测试失败（RED）**

```powershell
$godot = if ($env:GODOT_BIN) { $env:GODOT_BIN } else { "godot" }
& $godot --headless --path "d:\explore\creative-coding\windowseat-brew" -s addons/gut/gut_cmdln.gd -gtest=res://tests/test_content_registry.gd -gexit
```

Expected: FAIL — `FurnitureDef` / `ContentRegistry` 未定义。

- [ ] **Step 3: 实现资源定义与 `ContentRegistry`**

创建 `scripts/data/furniture_def.gd`：

```gdscript
class_name FurnitureDef
extends Resource

const VALID_ZONES: PackedStringArray = [
	"windowsill",
	"counter",
	"floor",
	"wall",
	"ceiling",
]

@export var id: StringName = &""
@export var zone: StringName = &"windowsill"
@export var grid_size: Vector2i = Vector2i(1, 1)
@export var warmth_cost: int = 0
@export var glow_color: Color = Color(0.0, 0.0, 0.0, 0.0)
@export var sprite: Texture2D = null
@export var is_core: bool = true


func is_valid() -> bool:
	if String(id).strip_edges().is_empty():
		return false
	if not VALID_ZONES.has(String(zone)):
		return false
	if grid_size.x <= 0 or grid_size.y <= 0:
		return false
	if warmth_cost < 0:
		return false
	return true
```

创建 `scripts/data/cat_coat_def.gd`：

```gdscript
class_name CatCoatDef
extends Resource

@export var id: StringName = &""
@export var palette_tex: Texture2D = null
@export var mark_tex: Texture2D = null
@export var personality: StringName = &"calm"
@export var warmth_cost: int = 0


func is_valid() -> bool:
	if String(id).strip_edges().is_empty():
		return false
	if warmth_cost < 0:
		return false
	return true
```

创建 `scripts/data/city_def.gd`：

```gdscript
class_name CityDef
extends Resource

@export var id: StringName = &""
@export var sky_palettes: PackedColorArray = PackedColorArray()
@export var skyline_layers: Array[Texture2D] = []
@export var warmth_cost: int = 0


func is_valid() -> bool:
	if String(id).strip_edges().is_empty():
		return false
	if warmth_cost < 0:
		return false
	return true
```

创建 `scripts/data/content_registry.gd`：

```gdscript
class_name ContentRegistry
extends RefCounted

var furniture: Dictionary = {}
var cat_coats: Dictionary = {}
var cities: Dictionary = {}


func register_furniture(def: FurnitureDef) -> bool:
	if def == null or not def.is_valid():
		return false
	furniture[String(def.id)] = def
	return true


func register_cat_coat(def: CatCoatDef) -> bool:
	if def == null or not def.is_valid():
		return false
	cat_coats[String(def.id)] = def
	return true


func register_city(def: CityDef) -> bool:
	if def == null or not def.is_valid():
		return false
	cities[String(def.id)] = def
	return true


func has_furniture(id: String) -> bool:
	return furniture.has(id)


func has_cat_coat(id: String) -> bool:
	return cat_coats.has(id)


func has_city(id: String) -> bool:
	return cities.has(id)


func has_any_unlockable(id: String) -> bool:
	return furniture.has(id) or cat_coats.has(id) or cities.has(id)


static func create_m1_default() -> ContentRegistry:
	var reg := ContentRegistry.new()

	var lamp := FurnitureDef.new()
	lamp.id = &"pendant_lamp_warm"
	lamp.zone = &"ceiling"
	lamp.grid_size = Vector2i(2, 2)
	lamp.warmth_cost = 0
	lamp.glow_color = Color(1.0, 0.72, 0.36, 1.0)
	reg.register_furniture(lamp)

	var mug := FurnitureDef.new()
	mug.id = &"pour_over_mug"
	mug.zone = &"windowsill"
	mug.grid_size = Vector2i(1, 1)
	mug.warmth_cost = 0
	reg.register_furniture(mug)

	var plant := FurnitureDef.new()
	plant.id = &"potted_ivy"
	plant.zone = &"windowsill"
	plant.grid_size = Vector2i(1, 2)
	plant.warmth_cost = 0
	reg.register_furniture(plant)

	var cat := CatCoatDef.new()
	cat.id = &"orange_tabby"
	cat.personality = &"sleepy"
	cat.warmth_cost = 0
	reg.register_cat_coat(cat)

	var city := CityDef.new()
	city.id = &"old_town"
	city.sky_palettes = PackedColorArray([
		Color(0.11, 0.14, 0.22, 1.0),
		Color(0.24, 0.20, 0.28, 1.0),
		Color(0.45, 0.28, 0.24, 1.0),
		Color(0.08, 0.10, 0.16, 1.0),
	])
	city.warmth_cost = 0
	reg.register_city(city)

	return reg
```

- [ ] **Step 4: 运行 GUT 验证测试通过（GREEN）**

```powershell
$godot = if ($env:GODOT_BIN) { $env:GODOT_BIN } else { "godot" }
& $godot --headless --path "d:\explore\creative-coding\windowseat-brew" -s addons/gut/gut_cmdln.gd -gtest=res://tests/test_content_registry.gd -gexit
```

Expected: PASS (2/2)

- [ ] **Step 5: 提交**

```powershell
git add scripts/data/furniture_def.gd scripts/data/cat_coat_def.gd scripts/data/city_def.gd scripts/data/content_registry.gd tests/test_content_registry.gd
git commit -m "feat(data): add FurnitureDef, CatCoatDef, CityDef resources and ContentRegistry"
```

---

### Task 3: 原子存档与容错系统（`SaveSchema` & `SaveManager`）

**Files:**
- Create: `scripts/core/save_schema.gd`
- Create: `scripts/core/save_manager.gd`
- Test: `tests/test_save_manager.gd`

**Interfaces:**
- Consumes: `ContentRegistry`（`has_furniture`, `has_cat_coat`, `has_city`, `has_any_unlockable`）。
- Produces:
  - `SaveSchema` (`class_name SaveSchema`):
    - `const CURRENT_VERSION: int = 1`
    - `const PRESET_COUNT: int = 3`
    - `const VALID_WEATHERS: PackedStringArray = ["clear_stars", "rain", "petals", "snow"]`
    - `const VALID_TIME_MODES: PackedStringArray = ["realtime", "dawn", "afternoon", "dusk", "night"]`
    - `const VALID_WINDOW_MODES: PackedStringArray = ["companion_bar", "full_window", "edge_cat"]`
    - `const VALID_FPS_MODES: PackedStringArray = ["auto", "30", "60"]`
    - `const VALID_LOCALES: PackedStringArray = ["zh_CN", "en", "ja"]`
    - `static func create_default() -> Dictionary`
    - `static func sanitize(raw: Dictionary, registry: ContentRegistry = null) -> Dictionary`
  - `SaveManager` (`class_name SaveManager`):
    - `signal save_recovered_from_backup()`
    - `signal save_reset_to_default()`
    - `signal save_completed(path: String)`
    - `const AUTO_SAVE_INTERVAL_SEC: float = 60.0`
    - `var save_path: String = "user://save.json"`
    - `var data: Dictionary`
    - `func configure(p_save_path: String, p_registry: ContentRegistry = null) -> void`
    - `func load_save() -> Dictionary`
    - `func save_atomic(payload: Dictionary = {}) -> bool`

- [ ] **Step 1: 编写失败测试 `tests/test_save_manager.gd`**

```gdscript
extends GutTest

var _tmp_dir: String = ""
var _registry: ContentRegistry = null


func before_each() -> void:
	_registry = ContentRegistry.create_m1_default()
	_tmp_dir = "user://gut_save_tests_%d" % Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(_tmp_dir)


func after_each() -> void:
	if _tmp_dir.is_empty():
		return
	var dir := DirAccess.open(_tmp_dir)
	if dir != null:
		dir.list_dir_begin()
		var fname := dir.get_next()
		while fname != "":
			if not dir.current_is_dir():
				dir.remove(fname)
			fname = dir.get_next()
		dir.list_dir_end()
	DirAccess.remove_absolute(_tmp_dir)


func test_atomic_save_roundtrip_and_backup_creation() -> void:
	var path := _tmp_dir.path_join("save.json")
	var mgr := SaveManager.new()
	mgr.configure(path, _registry)

	var state := SaveSchema.create_default()
	state["warmth"] = 320
	state["weather_id"] = "snow"
	state["window_prefs"]["power_save"] = true
	assert_true(mgr.save_atomic(state))
	assert_true(FileAccess.file_exists(path))
	assert_false(FileAccess.file_exists(path + ".tmp"), ".tmp must not remain after atomic replace")

	# Second save must populate .bak with previous valid version (warmth = 320)
	state["warmth"] = 500
	assert_true(mgr.save_atomic(state))
	assert_true(FileAccess.file_exists(path + ".bak"), ".bak must exist after second save")

	var reloaded := mgr.load_save()
	assert_eq(reloaded["warmth"], 500)
	assert_eq(reloaded["weather_id"], "snow")
	assert_true(reloaded["window_prefs"]["power_save"])


func test_corrupted_primary_falls_back_to_bak() -> void:
	var path := _tmp_dir.path_join("save.json")
	var mgr := SaveManager.new()
	mgr.configure(path, _registry)
	watch_signals(mgr)

	var v1 := SaveSchema.create_default()
	v1["warmth"] = 410
	assert_true(mgr.save_atomic(v1))
	var v2 := v1.duplicate(true)
	v2["warmth"] = 999
	assert_true(mgr.save_atomic(v2))

	# Truncate primary save to simulate crash corruption
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string("{ \"version\": 1, \"warmth\": ")
	f.close()

	var recovered := mgr.load_save()
	assert_eq(recovered["warmth"], 410, "Must roll back to .bak value")
	assert_signal_emitted(mgr, "save_recovered_from_backup")


func test_both_corrupted_resets_cleanly_without_crash() -> void:
	var path := _tmp_dir.path_join("save.json")
	var mgr := SaveManager.new()
	mgr.configure(path, _registry)
	watch_signals(mgr)

	for target in [path, path + ".bak"]:
		var f := FileAccess.open(target, FileAccess.WRITE)
		f.store_string("not valid json!!!")
		f.close()

	var loaded := mgr.load_save()
	assert_eq(loaded["version"], SaveSchema.CURRENT_VERSION)
	assert_eq(loaded["warmth"], 0)
	assert_eq(loaded["presets"].size(), 3)
	assert_signal_emitted(mgr, "save_reset_to_default")


func test_unknown_ids_are_ignored_without_wiping_valid_data() -> void:
	var raw := SaveSchema.create_default()
	raw["warmth"] = 777
	raw["city_id"] = "future_mars_station"
	raw["unlocked_ids"] = ["old_town", "pendant_lamp_warm", "unknown_v2_chair"]
	raw["cats"] = [
		{"coat_id": "orange_tabby", "accessory": "scarf"},
		{"coat_id": "unknown_cyber_cat", "accessory": "visor"},
	]
	raw["presets"][0]["items"] = [
		{"id": "pendant_lamp_warm", "zone": "ceiling", "x": 4, "y": 1, "flip_h": false},
		{"id": "deleted_mod_prop", "zone": "floor", "x": 2, "y": 2, "flip_h": true},
	]

	var clean := SaveSchema.sanitize(raw, _registry)
	assert_eq(clean["warmth"], 777, "Valid warmth must be preserved")
	assert_eq(clean["city_id"], "old_town", "Unknown city falls back to default")
	assert_eq(clean["unlocked_ids"], ["old_town", "pendant_lamp_warm"])
	assert_eq(clean["cats"].size(), 1)
	assert_eq(clean["cats"][0]["coat_id"], "orange_tabby")
	assert_eq(clean["presets"][0]["items"].size(), 1)
	assert_eq(clean["presets"][0]["items"][0]["id"], "pendant_lamp_warm")
```

- [ ] **Step 2: 运行 GUT 验证测试失败（RED）**

```powershell
$godot = if ($env:GODOT_BIN) { $env:GODOT_BIN } else { "godot" }
& $godot --headless --path "d:\explore\creative-coding\windowseat-brew" -s addons/gut/gut_cmdln.gd -gtest=res://tests/test_save_manager.gd -gexit
```

Expected: FAIL — `SaveSchema` / `SaveManager` 未定义。

- [ ] **Step 3: 实现 `scripts/core/save_schema.gd` 与 `scripts/core/save_manager.gd`**

创建 `scripts/core/save_schema.gd`：

```gdscript
class_name SaveSchema
extends RefCounted

const CURRENT_VERSION: int = 1
const PRESET_COUNT: int = 3

const VALID_WEATHERS: PackedStringArray = ["clear_stars", "rain", "petals", "snow"]
const VALID_TIME_MODES: PackedStringArray = ["realtime", "dawn", "afternoon", "dusk", "night"]
const VALID_WINDOW_MODES: PackedStringArray = ["companion_bar", "full_window", "edge_cat"]
const VALID_FPS_MODES: PackedStringArray = ["auto", "30", "60"]
const VALID_LOCALES: PackedStringArray = ["zh_CN", "en", "ja"]


static func create_default() -> Dictionary:
	return {
		"version": CURRENT_VERSION,
		"warmth": 0,
		"active_preset": 0,
		"presets": [
			{"name": "Preset 1", "items": []},
			{"name": "Preset 2", "items": []},
			{"name": "Preset 3", "items": []},
		],
		"unlocked_ids": ["old_town", "orange_tabby", "pendant_lamp_warm", "pour_over_mug", "potted_ivy"],
		"cats": [
			{"coat_id": "orange_tabby", "accessory": ""},
		],
		"city_id": "old_town",
		"weather_id": "rain",
		"time_mode": "realtime",
		"mixer_volumes": {
			"lofi": 0.65,
			"rain": 0.70,
			"fireplace": 0.45,
			"steam": 0.35,
			"purr": 0.50,
			"muted": false,
		},
		"window_prefs": {
			"mode": "companion_bar",
			"width_ratio": 0.78,
			"height_ratio": 0.20,
			"always_on_top": true,
			"power_save": false,
			"fps_cap_mode": "auto",
			"locale": "zh_CN",
			"cat_window_hop": true,
			"cat_glass_knock": true,
		},
		"achievements_pending": [],
	}


static func sanitize(raw: Dictionary, registry: ContentRegistry = null) -> Dictionary:
	var result := create_default()
	if raw.is_empty():
		return result

	result["version"] = CURRENT_VERSION
	result["warmth"] = maxi(0, int(raw.get("warmth", 0)))
	result["active_preset"] = clampi(int(raw.get("active_preset", 0)), 0, PRESET_COUNT - 1)

	# City
	var raw_city := str(raw.get("city_id", "old_town"))
	if registry == null or registry.has_city(raw_city):
		result["city_id"] = raw_city

	# Weather & Time mode
	var raw_weather := str(raw.get("weather_id", "rain"))
	if VALID_WEATHERS.has(raw_weather):
		result["weather_id"] = raw_weather

	var raw_time := str(raw.get("time_mode", "realtime"))
	if VALID_TIME_MODES.has(raw_time):
		result["time_mode"] = raw_time

	# Unlocked IDs (deduplicated, unknown IDs ignored)
	if raw.get("unlocked_ids") is Array:
		var clean_unlocked: Array[String] = []
		var seen: Dictionary = {}
		for entry in raw["unlocked_ids"]:
			var id_str := str(entry)
			if seen.has(id_str):
				continue
			if registry != null and not registry.has_any_unlockable(id_str):
				continue
			seen[id_str] = true
			clean_unlocked.append(id_str)
		if not clean_unlocked.is_empty():
			result["unlocked_ids"] = clean_unlocked

	# Cats (max 3 on screen per spec §2.2, unknown coats ignored)
	if raw.get("cats") is Array:
		var clean_cats: Array = []
		for entry in raw["cats"]:
			if not (entry is Dictionary):
				continue
			var coat_id := str(entry.get("coat_id", ""))
			if coat_id.is_empty():
				continue
			if registry != null and not registry.has_cat_coat(coat_id):
				continue
			clean_cats.append({
				"coat_id": coat_id,
				"accessory": str(entry.get("accessory", "")),
			})
			if clean_cats.size() >= 3:
				break
		if not clean_cats.is_empty():
			result["cats"] = clean_cats

	# Presets (always 3 slots, unknown furniture ignored)
	if raw.get("presets") is Array:
		var raw_presets: Array = raw["presets"]
		for i in range(PRESET_COUNT):
			if i >= raw_presets.size() or not (raw_presets[i] is Dictionary):
				continue
			var src_preset: Dictionary = raw_presets[i]
			var clean_items: Array = []
			if src_preset.get("items") is Array:
				for item in src_preset["items"]:
					if not (item is Dictionary):
						continue
					var fid := str(item.get("id", ""))
					if fid.is_empty():
						continue
					if registry != null and not registry.has_furniture(fid):
						continue
					clean_items.append({
						"id": fid,
						"zone": str(item.get("zone", "windowsill")),
						"x": int(item.get("x", 0)),
						"y": int(item.get("y", 0)),
						"flip_h": bool(item.get("flip_h", false)),
						"z_offset": int(item.get("z_offset", 0)),
					})
			result["presets"][i] = {
				"name": str(src_preset.get("name", "Preset %d" % (i + 1))),
				"items": clean_items,
			}

	# Mixer volumes
	if raw.get("mixer_volumes") is Dictionary:
		var mv: Dictionary = raw["mixer_volumes"]
		for track in ["lofi", "rain", "fireplace", "steam", "purr"]:
			result["mixer_volumes"][track] = clampf(float(mv.get(track, result["mixer_volumes"][track])), 0.0, 1.0)
		result["mixer_volumes"]["muted"] = bool(mv.get("muted", false))

	# Window prefs
	if raw.get("window_prefs") is Dictionary:
		var wp: Dictionary = raw["window_prefs"]
		var mode := str(wp.get("mode", "companion_bar"))
		if VALID_WINDOW_MODES.has(mode):
			result["window_prefs"]["mode"] = mode
		result["window_prefs"]["width_ratio"] = clampf(float(wp.get("width_ratio", 0.78)), 0.60, 1.00)
		result["window_prefs"]["height_ratio"] = clampf(float(wp.get("height_ratio", 0.20)), 0.16, 0.22)
		result["window_prefs"]["always_on_top"] = bool(wp.get("always_on_top", true))
		result["window_prefs"]["power_save"] = bool(wp.get("power_save", false))
		var fps_mode := str(wp.get("fps_cap_mode", "auto"))
		if VALID_FPS_MODES.has(fps_mode):
			result["window_prefs"]["fps_cap_mode"] = fps_mode
		var loc := str(wp.get("locale", "zh_CN"))
		if VALID_LOCALES.has(loc):
			result["window_prefs"]["locale"] = loc
		result["window_prefs"]["cat_window_hop"] = bool(wp.get("cat_window_hop", true))
		result["window_prefs"]["cat_glass_knock"] = bool(wp.get("cat_glass_knock", true))

	# Pending Steam achievements
	if raw.get("achievements_pending") is Array:
		var pending: Array[String] = []
		var seen_ach: Dictionary = {}
		for a in raw["achievements_pending"]:
			var aid := str(a)
			if not aid.is_empty() and not seen_ach.has(aid):
				seen_ach[aid] = true
				pending.append(aid)
		result["achievements_pending"] = pending

	return result
```

创建 `scripts/core/save_manager.gd`：

```gdscript
class_name SaveManager
extends Node

signal save_recovered_from_backup()
signal save_reset_to_default()
signal save_completed(path: String)

const AUTO_SAVE_INTERVAL_SEC: float = 60.0

var save_path: String = "user://save.json"
var data: Dictionary = SaveSchema.create_default()

var _registry: ContentRegistry = null
var _auto_save_timer: Timer = null


func configure(p_save_path: String, p_registry: ContentRegistry = null) -> void:
	save_path = p_save_path
	_registry = p_registry


func _ready() -> void:
	_auto_save_timer = Timer.new()
	_auto_save_timer.wait_time = AUTO_SAVE_INTERVAL_SEC
	_auto_save_timer.autostart = true
	_auto_save_timer.one_shot = false
	_auto_save_timer.timeout.connect(_on_auto_save_timeout)
	add_child(_auto_save_timer)


func _on_auto_save_timeout() -> void:
	save_atomic(data)


func load_save() -> Dictionary:
	var primary_existed := FileAccess.file_exists(save_path)
	var primary := _try_read_json(save_path)
	if not primary.is_empty():
		data = SaveSchema.sanitize(primary, _registry)
		return data

	var bak_path := save_path + ".bak"
	var bak_existed := FileAccess.file_exists(bak_path)
	var backup := _try_read_json(bak_path)
	if not backup.is_empty():
		data = SaveSchema.sanitize(backup, _registry)
		save_recovered_from_backup.emit()
		return data

	data = SaveSchema.create_default()
	if primary_existed or bak_existed:
		save_reset_to_default.emit()
	return data


func save_atomic(payload: Dictionary = {}) -> bool:
	var to_save: Dictionary = data if payload.is_empty() else payload
	var sanitized := SaveSchema.sanitize(to_save, _registry)
	var json_text := JSON.stringify(sanitized, "\t")

	var abs_save := ProjectSettings.globalize_path(save_path)
	var abs_tmp := abs_save + ".tmp"
	var abs_bak := abs_save + ".bak"
	DirAccess.make_dir_recursive_absolute(abs_save.get_base_dir())

	# 1. Write to .tmp
	var tmp_file := FileAccess.open(abs_tmp, FileAccess.WRITE)
	if tmp_file == null:
		return false
	tmp_file.store_string(json_text)
	tmp_file.flush()
	tmp_file.close()

	# 2. Self-verify .tmp by parsing back
	if _try_read_json(abs_tmp).is_empty():
		DirAccess.remove_absolute(abs_tmp)
		return false

	# 3. Backup existing save.json -> save.json.bak
	if FileAccess.file_exists(abs_save):
		if FileAccess.file_exists(abs_bak):
			DirAccess.remove_absolute(abs_bak)
		var bak_err := DirAccess.copy_absolute(abs_save, abs_bak)
		if bak_err != OK:
			DirAccess.remove_absolute(abs_tmp)
			return false
		DirAccess.remove_absolute(abs_save)

	# 4. Atomic rename .tmp -> save.json
	var rename_err := DirAccess.rename_absolute(abs_tmp, abs_save)
	if rename_err != OK:
		# Best-effort restore from backup if primary was removed
		if not FileAccess.file_exists(abs_save) and FileAccess.file_exists(abs_bak):
			DirAccess.copy_absolute(abs_bak, abs_save)
		DirAccess.remove_absolute(abs_tmp)
		return false

	data = sanitized
	save_completed.emit(save_path)
	return true


func _try_read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var text := file.get_as_text()
	file.close()
	if text.strip_edges().is_empty():
		return {}
	var parser := JSON.new()
	if parser.parse(text) != OK:
		return {}
	if parser.data is Dictionary:
		return parser.data
	return {}
```

- [ ] **Step 4: 运行 GUT 验证测试通过（GREEN）**

```powershell
$godot = if ($env:GODOT_BIN) { $env:GODOT_BIN } else { "godot" }
& $godot --headless --path "d:\explore\creative-coding\windowseat-brew" -s addons/gut/gut_cmdln.gd -gtest=res://tests/test_save_manager.gd -gexit
```

Expected: PASS (4/4)

- [ ] **Step 5: 提交**

```powershell
git add scripts/core/save_schema.gd scripts/core/save_manager.gd tests/test_save_manager.gd
git commit -m "feat(save): implement v1 SaveSchema and atomic SaveManager with .bak recovery"
```

---

### Task 4: 窗口布局计算与穿透多边形纯逻辑（`WindowLayoutMath` & `PassthroughGeometry`）

**Files:**
- Create: `scripts/platform/window_layout_math.gd`
- Create: `scripts/platform/passthrough_geometry.gd`
- Test: `tests/test_window_layout_and_passthrough.gd`

**Interfaces:**
- Consumes: Godot `Rect2i`、`Vector2i`、`PackedVector2Array`。
- Produces:
  - `WindowLayoutMath` (`class_name WindowLayoutMath`):
    - `enum WindowMode { COMPANION_BAR, FULL_WINDOW, EDGE_CAT }`
    - `static func mode_from_string(name: String) -> WindowMode`
    - `static func mode_to_string(mode: WindowMode) -> String`
    - `static func compute_dpi_scale(dpi: int) -> float`
    - `static func compute_target_rect(mode: WindowMode, usable_rect: Rect2i, dpi: int, width_ratio: float = 0.78, height_ratio: float = 0.20) -> Rect2i`
    - `static func recover_if_out_of_bounds(current_rect: Rect2i, all_usable_rects: Array[Rect2i], primary_usable: Rect2i) -> Rect2i`
  - `PassthroughGeometry` (`class_name PassthroughGeometry`):
    - `static func build_polygon(mode: WindowLayoutMath.WindowMode, window_size: Vector2i, hud_visible: bool = false) -> PackedVector2Array`
    - `static func is_valid_polygon(poly: PackedVector2Array, window_size: Vector2i, expect_empty: bool = false) -> bool`
    - `static func signed_area(poly: PackedVector2Array) -> float`

- [ ] **Step 1: 编写失败测试 `tests/test_window_layout_and_passthrough.gd`**

```gdscript
extends GutTest


func test_companion_bar_docks_to_usable_rect_bottom_respecting_ratios() -> void:
	# 1080p screen with 48px bottom taskbar -> usable height = 1032
	var usable := Rect2i(0, 0, 1920, 1032)
	var rect := WindowLayoutMath.compute_target_rect(
		WindowLayoutMath.WindowMode.COMPANION_BAR,
		usable,
		96,
		0.80,
		0.20
	)
	assert_eq(rect.size.x, int(round(1920 * 0.80)))
	assert_eq(rect.size.y, int(round(1032 * 0.20)))
	assert_eq(rect.end.y, usable.end.y, "Companion bar bottom must sit flush on usable_rect.end.y")
	assert_eq(rect.position.x, int((1920 - rect.size.x) / 2))


func test_companion_bar_respects_left_and_top_taskbar_offsets() -> void:
	# Left taskbar (80px) and top taskbar (40px)
	var usable := Rect2i(80, 40, 1840, 1040)
	var rect := WindowLayoutMath.compute_target_rect(
		WindowLayoutMath.WindowMode.COMPANION_BAR,
		usable,
		96,
		0.50, # below 0.60 -> clamped to 0.60
		0.30  # above 0.22 -> clamped to 0.22
	)
	assert_eq(rect.size.x, int(round(1840 * 0.60)))
	assert_eq(rect.size.y, int(round(1040 * 0.22)))
	assert_eq(rect.end.y, usable.end.y)
	assert_gte(rect.position.x, usable.position.x)


func test_full_window_scales_with_dpi_and_fits_inside_usable_rect() -> void:
	# 4K @ 150% DPI (144 dpi) -> 1280x720 * 1.5 = 1920x1080
	var usable_4k := Rect2i(0, 0, 3840, 2088)
	var r_4k := WindowLayoutMath.compute_target_rect(WindowLayoutMath.WindowMode.FULL_WINDOW, usable_4k, 144)
	assert_eq(r_4k.size, Vector2i(1920, 1080))

	# Small 1080p @ 150% DPI -> must clamp inside usable_rect while keeping 16:9
	var usable_1080 := Rect2i(0, 0, 1920, 1008)
	var r_small := WindowLayoutMath.compute_target_rect(WindowLayoutMath.WindowMode.FULL_WINDOW, usable_1080, 144)
	assert_lte(r_small.size.x, usable_1080.size.x)
	assert_lte(r_small.size.y, usable_1080.size.y)
	var aspect := float(r_small.size.x) / float(r_small.size.y)
	assert_almost_eq(aspect, 16.0 / 9.0, 0.02)


func test_edge_cat_docks_to_bottom_right_corner_scaled_by_dpi() -> void:
	var usable := Rect2i(0, 0, 1920, 1032)
	var rect := WindowLayoutMath.compute_target_rect(WindowLayoutMath.WindowMode.EDGE_CAT, usable, 144)
	assert_eq(rect.size, Vector2i(240, 180)) # 160x120 * 1.5
	assert_eq(rect.end.x, usable.end.x - 18) # 12 * 1.5 margin
	assert_eq(rect.end.y, usable.end.y)


func test_out_of_bounds_window_snaps_back_to_primary_bottom_left() -> void:
	var primary := Rect2i(0, 0, 1920, 1032)
	var screens: Array[Rect2i] = [primary]
	# Window left behind on unplugged right monitor at x = 2500
	var orphaned := Rect2i(2500, 300, 800, 200)
	var recovered := WindowLayoutMath.recover_if_out_of_bounds(orphaned, screens, primary)
	assert_eq(recovered.position.x, primary.position.x + 16)
	assert_eq(recovered.end.y, primary.end.y)


func test_passthrough_polygons_valid_for_all_three_modes() -> void:
	var bar_poly := PassthroughGeometry.build_polygon(WindowLayoutMath.WindowMode.COMPANION_BAR, Vector2i(1500, 210), false)
	assert_true(PassthroughGeometry.is_valid_polygon(bar_poly, Vector2i(1500, 210), false))
	assert_gt(absf(PassthroughGeometry.signed_area(bar_poly)), 1000.0)

	var bar_hud_poly := PassthroughGeometry.build_polygon(WindowLayoutMath.WindowMode.COMPANION_BAR, Vector2i(1500, 210), true)
	assert_true(PassthroughGeometry.is_valid_polygon(bar_hud_poly, Vector2i(1500, 210), false))
	assert_gt(absf(PassthroughGeometry.signed_area(bar_hud_poly)), absf(PassthroughGeometry.signed_area(bar_poly)))

	var full_poly := PassthroughGeometry.build_polygon(WindowLayoutMath.WindowMode.FULL_WINDOW, Vector2i(1280, 720), true)
	assert_true(PassthroughGeometry.is_valid_polygon(full_poly, Vector2i(1280, 720), true))

	var cat_poly := PassthroughGeometry.build_polygon(WindowLayoutMath.WindowMode.EDGE_CAT, Vector2i(160, 120), false)
	assert_true(PassthroughGeometry.is_valid_polygon(cat_poly, Vector2i(160, 120), false))
```

- [ ] **Step 2: 运行 GUT 验证测试失败（RED）**

```powershell
$godot = if ($env:GODOT_BIN) { $env:GODOT_BIN } else { "godot" }
& $godot --headless --path "d:\explore\creative-coding\windowseat-brew" -s addons/gut/gut_cmdln.gd -gtest=res://tests/test_window_layout_and_passthrough.gd -gexit
```

Expected: FAIL — `WindowLayoutMath` / `PassthroughGeometry` 未定义。

- [ ] **Step 3: 实现 `scripts/platform/window_layout_math.gd` 与 `scripts/platform/passthrough_geometry.gd`**

创建 `scripts/platform/window_layout_math.gd`：

```gdscript
class_name WindowLayoutMath
extends RefCounted

enum WindowMode {
	COMPANION_BAR,
	FULL_WINDOW,
	EDGE_CAT,
}

const MIN_BAR_WIDTH_RATIO: float = 0.60
const MAX_BAR_WIDTH_RATIO: float = 1.00
const MIN_BAR_HEIGHT_RATIO: float = 0.16
const MAX_BAR_HEIGHT_RATIO: float = 0.22

const FULL_BASE_WIDTH: int = 1280
const FULL_BASE_HEIGHT: int = 720
const EDGE_CAT_BASE_WIDTH: int = 160
const EDGE_CAT_BASE_HEIGHT: int = 120
const EDGE_CAT_BASE_MARGIN_X: int = 12
const SAFE_RECOVERY_MARGIN_X: int = 16
const MIN_VISIBLE_OVERLAP_PX: int = 64


static func mode_from_string(mode_name: String) -> WindowMode:
	match mode_name:
		"full_window":
			return WindowMode.FULL_WINDOW
		"edge_cat":
			return WindowMode.EDGE_CAT
		_:
			return WindowMode.COMPANION_BAR


static func mode_to_string(mode: WindowMode) -> String:
	match mode:
		WindowMode.FULL_WINDOW:
			return "full_window"
		WindowMode.EDGE_CAT:
			return "edge_cat"
		_:
			return "companion_bar"


static func compute_dpi_scale(dpi: int) -> float:
	if dpi <= 0:
		return 1.0
	return clampf(float(dpi) / 96.0, 1.0, 2.0)


static func compute_target_rect(
	mode: WindowMode,
	usable_rect: Rect2i,
	dpi: int,
	width_ratio: float = 0.78,
	height_ratio: float = 0.20
) -> Rect2i:
	var scale := compute_dpi_scale(dpi)
	match mode:
		WindowMode.COMPANION_BAR:
			var wr := clampf(width_ratio, MIN_BAR_WIDTH_RATIO, MAX_BAR_WIDTH_RATIO)
			var hr := clampf(height_ratio, MIN_BAR_HEIGHT_RATIO, MAX_BAR_HEIGHT_RATIO)
			var w := maxi(320, int(round(float(usable_rect.size.x) * wr)))
			var h := maxi(120, int(round(float(usable_rect.size.y) * hr)))
			var x := usable_rect.position.x + int((usable_rect.size.x - w) / 2)
			var y := usable_rect.end.y - h
			return Rect2i(x, y, w, h)

		WindowMode.FULL_WINDOW:
			var max_w := maxi(320, usable_rect.size.x - int(round(32.0 * scale)))
			var max_h := maxi(180, usable_rect.size.y - int(round(32.0 * scale)))
			var target_w := int(round(float(FULL_BASE_WIDTH) * scale))
			var target_h := int(round(float(FULL_BASE_HEIGHT) * scale))
			var fit_scale := minf(1.0, minf(float(max_w) / float(target_w), float(max_h) / float(target_h)))
			var w := int(round(float(target_w) * fit_scale))
			var h := int(round(float(target_h) * fit_scale))
			var x := usable_rect.position.x + int((usable_rect.size.x - w) / 2)
			var y := usable_rect.position.y + int((usable_rect.size.y - h) / 2)
			return Rect2i(x, y, w, h)

		WindowMode.EDGE_CAT:
			var w := int(round(float(EDGE_CAT_BASE_WIDTH) * scale))
			var h := int(round(float(EDGE_CAT_BASE_HEIGHT) * scale))
			var margin_x := int(round(float(EDGE_CAT_BASE_MARGIN_X) * scale))
			var x := usable_rect.end.x - w - margin_x
			var y := usable_rect.end.y - h
			return Rect2i(x, y, w, h)

	return usable_rect


static func recover_if_out_of_bounds(
	current_rect: Rect2i,
	all_usable_rects: Array[Rect2i],
	primary_usable: Rect2i
) -> Rect2i:
	for screen_rect in all_usable_rects:
		var overlap := current_rect.intersection(screen_rect)
		if overlap.size.x >= MIN_VISIBLE_OVERLAP_PX and overlap.size.y >= MIN_VISIBLE_OVERLAP_PX:
			return current_rect

	var w := mini(current_rect.size.x, primary_usable.size.x)
	var h := mini(current_rect.size.y, primary_usable.size.y)
	var safe_x := primary_usable.position.x + SAFE_RECOVERY_MARGIN_X
	var safe_y := primary_usable.end.y - h
	return Rect2i(safe_x, safe_y, w, h)
```

创建 `scripts/platform/passthrough_geometry.gd`：

```gdscript
class_name PassthroughGeometry
extends RefCounted


## Builds the clickable (NON-passthrough) polygon in window-local coordinates.
## Returning an empty PackedVector2Array disables passthrough (full window clickable).
static func build_polygon(
	mode: WindowLayoutMath.WindowMode,
	window_size: Vector2i,
	hud_visible: bool = false
) -> PackedVector2Array:
	if mode == WindowLayoutMath.WindowMode.FULL_WINDOW:
		return PackedVector2Array()

	var w := float(maxi(1, window_size.x))
	var h := float(maxi(1, window_size.y))

	if mode == WindowLayoutMath.WindowMode.EDGE_CAT:
		# Rounded cat sleeping silhouette centered toward bottom of 160x120 logical box
		return _clamp_polygon(PackedVector2Array([
			Vector2(w * 0.16, h * 0.98),
			Vector2(w * 0.12, h * 0.56),
			Vector2(w * 0.24, h * 0.24),
			Vector2(w * 0.36, h * 0.12),
			Vector2(w * 0.48, h * 0.24),
			Vector2(w * 0.72, h * 0.28),
			Vector2(w * 0.88, h * 0.52),
			Vector2(w * 0.86, h * 0.98),
		]), window_size)

	# COMPANION_BAR: cafe sill + arched window bay; top corners remain transparent & click-through
	var top_bay_y := h * (0.04 if hud_visible else 0.18)
	var sill_y := h * 0.42
	return _clamp_polygon(PackedVector2Array([
		Vector2(w * 0.02, h),
		Vector2(w * 0.02, sill_y),
		Vector2(w * 0.14, sill_y),
		Vector2(w * 0.18, top_bay_y),
		Vector2(w * 0.82, top_bay_y),
		Vector2(w * 0.86, sill_y),
		Vector2(w * 0.98, sill_y),
		Vector2(w * 0.98, h),
	]), window_size)


static func is_valid_polygon(
	poly: PackedVector2Array,
	window_size: Vector2i,
	expect_empty: bool = false
) -> bool:
	if expect_empty:
		return poly.is_empty()
	if poly.size() < 3:
		return false
	for p in poly:
		if is_nan(p.x) or is_nan(p.y) or is_inf(p.x) or is_inf(p.y):
			return false
		if p.x < 0.0 or p.y < 0.0 or p.x > float(window_size.x) or p.y > float(window_size.y):
			return false
	return absf(signed_area(poly)) > 1.0


static func signed_area(poly: PackedVector2Array) -> float:
	if poly.size() < 3:
		return 0.0
	var area := 0.0
	for i in range(poly.size()):
		var a := poly[i]
		var b := poly[(i + 1) % poly.size()]
		area += (a.x * b.y) - (b.x * a.y)
	return area * 0.5


static func _clamp_polygon(poly: PackedVector2Array, window_size: Vector2i) -> PackedVector2Array:
	var out := PackedVector2Array()
	out.resize(poly.size())
	var max_x := float(maxi(1, window_size.x))
	var max_y := float(maxi(1, window_size.y))
	for i in range(poly.size()):
		out[i] = Vector2(clampf(poly[i].x, 0.0, max_x), clampf(poly[i].y, 0.0, max_y))
	return out
```

- [ ] **Step 4: 运行 GUT 验证测试通过（GREEN）**

```powershell
$godot = if ($env:GODOT_BIN) { $env:GODOT_BIN } else { "godot" }
& $godot --headless --path "d:\explore\creative-coding\windowseat-brew" -s addons/gut/gut_cmdln.gd -gtest=res://tests/test_window_layout_and_passthrough.gd -gexit
```

Expected: PASS (6/6)

- [ ] **Step 5: 提交**

```powershell
git add scripts/platform/window_layout_math.gd scripts/platform/passthrough_geometry.gd tests/test_window_layout_and_passthrough.gd
git commit -m "feat(window): add multi-DPI layout math and passthrough polygon builder"
```


---

### Task 5: 动态帧率调度器与低帧率省电监控（`FrameRateGovernor`）

**Files:**
- Create: `scripts/core/frame_rate_governor.gd`
- Test: `tests/test_frame_rate_governor.gd`

**Interfaces:**
- Consumes: `SaveSchema.VALID_FPS_MODES`。
- Produces:
  - `FrameRateGovernor` (`class_name FrameRateGovernor`):
    - `signal target_fps_changed(fps: int)`
    - `signal power_save_changed(enabled: bool)`
    - `signal low_fps_power_save_recommended()`
    - `const IDLE_FPS: int = 30`
    - `const ACTIVE_FPS: int = 60`
    - `const COOLDOWN_SEC: float = 3.0`
    - `const LOW_FPS_THRESHOLD: float = 24.0`
    - `const LOW_FPS_SUSTAIN_SEC: float = 5.0`
    - `var fps_cap_mode: String = "auto"`
    - `var power_save: bool = false`
    - `var current_target_fps: int = IDLE_FPS`
    - `func set_fps_cap_mode(mode: String) -> void`
    - `func set_power_save(enabled: bool) -> void`
    - `func step(delta: float, measured_fps: float, is_interacting: bool, is_full_window: bool) -> int`

- [ ] **Step 1: 编写失败测试 `tests/test_frame_rate_governor.gd`**

```gdscript
extends GutTest


func test_auto_mode_boosts_to_60_on_interaction_and_cools_down_after_3s() -> void:
	var gov := FrameRateGovernor.new()
	assert_eq(gov.current_target_fps, 30)

	# Hover/interact boosts immediately to 60
	var fps := gov.step(0.1, 30.0, true, false)
	assert_eq(fps, 60)

	# Leaving interaction holds 60 for 2.9s, then drops to 30 at >= 3.0s
	fps = gov.step(2.9, 60.0, false, false)
	assert_eq(fps, 60, "Must stay 60fps before 3s cooldown completes")
	fps = gov.step(0.15, 60.0, false, false)
	assert_eq(fps, 30, "Must return to 30fps after 3s idle")


func test_full_window_keeps_60_in_auto_mode_and_manual_caps_override() -> void:
	var gov := FrameRateGovernor.new()
	assert_eq(gov.step(0.5, 60.0, false, true), 60, "Full window runs at 60fps in auto mode")

	gov.set_fps_cap_mode("30")
	assert_eq(gov.step(0.5, 60.0, true, true), 30, "Manual 30 cap overrides interaction/full window")

	gov.set_fps_cap_mode("60")
	assert_eq(gov.step(5.0, 60.0, false, false), 60, "Manual 60 cap never cools down")


func test_low_fps_below_24_for_5s_emits_power_save_recommendation_once() -> void:
	var gov := FrameRateGovernor.new()
	watch_signals(gov)

	# 4.5s below 24fps -> no prompt yet
	for _i in range(9):
		gov.step(0.5, 20.0, false, false)
	assert_signal_not_emitted(gov, "low_fps_power_save_recommended")

	# Brief recovery above 24fps resets accumulator
	gov.step(0.5, 28.0, false, false)
	for _i in range(9):
		gov.step(0.5, 18.0, false, false)
	assert_signal_not_emitted(gov, "low_fps_power_save_recommended")

	# Crossing 5.0s continuous low FPS triggers exactly once
	gov.step(0.6, 18.0, false, false)
	assert_signal_emit_count(gov, "low_fps_power_save_recommended", 1)
	gov.step(2.0, 15.0, false, false)
	assert_signal_emit_count(gov, "low_fps_power_save_recommended", 1, "Must not spam prompt")


func test_low_fps_watchdog_is_silent_when_power_save_already_enabled() -> void:
	var gov := FrameRateGovernor.new()
	gov.set_power_save(true)
	watch_signals(gov)

	for _i in range(15):
		gov.step(0.5, 16.0, false, false)
	assert_signal_not_emitted(gov, "low_fps_power_save_recommended")
```

- [ ] **Step 2: 运行 GUT 验证测试失败（RED）**

```powershell
$godot = if ($env:GODOT_BIN) { $env:GODOT_BIN } else { "godot" }
& $godot --headless --path "d:\explore\creative-coding\windowseat-brew" -s addons/gut/gut_cmdln.gd -gtest=res://tests/test_frame_rate_governor.gd -gexit
```

Expected: FAIL — `FrameRateGovernor` 未定义。

- [ ] **Step 3: 实现 `scripts/core/frame_rate_governor.gd`**

```gdscript
class_name FrameRateGovernor
extends RefCounted

signal target_fps_changed(fps: int)
signal power_save_changed(enabled: bool)
signal low_fps_power_save_recommended()

const IDLE_FPS: int = 30
const ACTIVE_FPS: int = 60
const COOLDOWN_SEC: float = 3.0
const LOW_FPS_THRESHOLD: float = 24.0
const LOW_FPS_SUSTAIN_SEC: float = 5.0

var fps_cap_mode: String = "auto"
var power_save: bool = false
var current_target_fps: int = IDLE_FPS

var _cooldown_remaining: float = 0.0
var _low_fps_elapsed: float = 0.0
var _low_fps_prompted: bool = false


func set_fps_cap_mode(mode: String) -> void:
	if not SaveSchema.VALID_FPS_MODES.has(mode):
		return
	fps_cap_mode = mode


func set_power_save(enabled: bool) -> void:
	if power_save == enabled:
		return
	power_save = enabled
	_low_fps_elapsed = 0.0
	if not enabled:
		_low_fps_prompted = false
	power_save_changed.emit(power_save)


func step(delta: float, measured_fps: float, is_interacting: bool, is_full_window: bool) -> int:
	var dt := maxf(0.0, delta)
	var desired := IDLE_FPS

	match fps_cap_mode:
		"30":
			desired = IDLE_FPS
			_cooldown_remaining = 0.0
		"60":
			desired = ACTIVE_FPS
			_cooldown_remaining = 0.0
		_:
			if is_interacting or is_full_window:
				desired = ACTIVE_FPS
				_cooldown_remaining = COOLDOWN_SEC
			elif _cooldown_remaining > 0.0:
				_cooldown_remaining = maxf(0.0, _cooldown_remaining - dt)
				desired = ACTIVE_FPS if _cooldown_remaining > 0.0 else IDLE_FPS
			else:
				desired = IDLE_FPS

	if desired != current_target_fps:
		current_target_fps = desired
		target_fps_changed.emit(current_target_fps)

	# Low-FPS watchdog (Spec §4): <24fps continuously for 5s when not in power save
	if power_save or _low_fps_prompted:
		_low_fps_elapsed = 0.0
	elif measured_fps > 0.0 and measured_fps < LOW_FPS_THRESHOLD:
		_low_fps_elapsed += dt
		if _low_fps_elapsed >= LOW_FPS_SUSTAIN_SEC:
			_low_fps_prompted = true
			low_fps_power_save_recommended.emit()
	else:
		_low_fps_elapsed = 0.0

	return current_target_fps
```

- [ ] **Step 4: 运行 GUT 验证测试通过（GREEN）**

```powershell
$godot = if ($env:GODOT_BIN) { $env:GODOT_BIN } else { "godot" }
& $godot --headless --path "d:\explore\creative-coding\windowseat-brew" -s addons/gut/gut_cmdln.gd -gtest=res://tests/test_frame_rate_governor.gd -gexit
```

Expected: PASS (4/4)

- [ ] **Step 5: 提交**

```powershell
git add scripts/core/frame_rate_governor.gd tests/test_frame_rate_governor.gd
git commit -m "feat(perf): add FrameRateGovernor with 30/60 cooldown and <24fps power-save watchdog"
```

---

### Task 6: 运行时窗口控制器（`WindowManager`）与系统托盘兜底（`TrayBridge`）

**Files:**
- Create: `scripts/platform/window_manager.gd`
- Create: `scripts/platform/tray_bridge.gd`
- Test: `tests/test_window_manager_and_tray.gd`

**Interfaces:**
- Consumes:
  - `WindowLayoutMath`（`WindowMode`, `compute_target_rect`, `recover_if_out_of_bounds`, `mode_from_string`, `mode_to_string`）
  - `PassthroughGeometry`（`build_polygon`）
- Produces:
  - `WindowManager` (`class_name WindowManager`):
    - `signal mode_changed(mode: WindowLayoutMath.WindowMode)`
    - `signal always_on_top_changed(enabled: bool)`
    - `signal passthrough_updated(poly: PackedVector2Array)`
    - `var current_mode: WindowLayoutMath.WindowMode`
    - `var always_on_top: bool`
    - `var width_ratio: float`
    - `var height_ratio: float`
    - `var passthrough_recalc_count: int`
    - `var last_passthrough_polygon: PackedVector2Array`
    - `var headless_safe_mode: bool`
    - `func apply_preferences(window_prefs: Dictionary) -> void`
    - `func set_mode(mode: WindowLayoutMath.WindowMode) -> void`
    - `func set_hud_visible(visible: bool) -> void`
    - `func set_always_on_top(enabled: bool) -> void`
    - `func reset_to_safe_position() -> void`
    - `func export_preferences() -> Dictionary`
  - `TrayBridge` (`class_name TrayBridge`):
    - `signal action_requested(action_id: int)`
    - `enum TrayAction { EXPAND_FULL = 1, DOCK_BAR = 2, EDGE_CAT = 3, TOGGLE_ON_TOP = 4, RESET_POSITION = 5, QUIT = 6 }`
    - `func bind(window_manager: WindowManager, on_quit: Callable) -> void`
    - `func trigger_action(action_id: int) -> void`
    - `func sync_labels() -> void`

- [ ] **Step 1: 编写失败测试 `tests/test_window_manager_and_tray.gd`**

```gdscript
extends GutTest


func test_window_manager_recalculates_passthrough_only_on_dirty_changes() -> void:
	var wm := WindowManager.new()
	wm.headless_safe_mode = true
	add_child_autofree(wm)
	wm.apply_preferences({
		"mode": "companion_bar",
		"width_ratio": 0.78,
		"height_ratio": 0.20,
		"always_on_top": true,
	})
	var initial_count := wm.passthrough_recalc_count
	assert_eq(initial_count, 1, "Initial apply_preferences calculates passthrough once")

	# Setting same mode and same HUD state must NOT reallocate/recalculate
	wm.set_mode(WindowLayoutMath.WindowMode.COMPANION_BAR)
	wm.set_hud_visible(false)
	assert_eq(wm.passthrough_recalc_count, initial_count, "No redundant passthrough recalculations")

	# Opening HUD triggers exactly one recalculation
	wm.set_hud_visible(true)
	assert_eq(wm.passthrough_recalc_count, initial_count + 1)

	# Switching to FULL_WINDOW triggers exactly one recalculation and clears passthrough
	wm.set_mode(WindowLayoutMath.WindowMode.FULL_WINDOW)
	assert_eq(wm.passthrough_recalc_count, initial_count + 2)
	assert_true(wm.last_passthrough_polygon.is_empty(), "FULL_WINDOW disables passthrough")


func test_tray_bridge_routes_actions_to_window_manager_and_quit_callback() -> void:
	var wm := WindowManager.new()
	wm.headless_safe_mode = true
	add_child_autofree(wm)

	var quit_called := [false]
	var tray := TrayBridge.new()
	add_child_autofree(tray)
	tray.bind(wm, func() -> void: quit_called[0] = true)

	tray.trigger_action(TrayBridge.TrayAction.EXPAND_FULL)
	assert_eq(wm.current_mode, WindowLayoutMath.WindowMode.FULL_WINDOW)

	tray.trigger_action(TrayBridge.TrayAction.EDGE_CAT)
	assert_eq(wm.current_mode, WindowLayoutMath.WindowMode.EDGE_CAT)

	tray.trigger_action(TrayBridge.TrayAction.DOCK_BAR)
	assert_eq(wm.current_mode, WindowLayoutMath.WindowMode.COMPANION_BAR)

	var prev_top := wm.always_on_top
	tray.trigger_action(TrayBridge.TrayAction.TOGGLE_ON_TOP)
	assert_eq(wm.always_on_top, not prev_top)

	tray.trigger_action(TrayBridge.TrayAction.QUIT)
	assert_true(quit_called[0], "QUIT action must invoke flush-and-quit callback")
```

- [ ] **Step 2: 运行 GUT 验证测试失败（RED）**

```powershell
$godot = if ($env:GODOT_BIN) { $env:GODOT_BIN } else { "godot" }
& $godot --headless --path "d:\explore\creative-coding\windowseat-brew" -s addons/gut/gut_cmdln.gd -gtest=res://tests/test_window_manager_and_tray.gd -gexit
```

Expected: FAIL — `WindowManager` / `TrayBridge` 未定义。

- [ ] **Step 3: 实现 `scripts/platform/window_manager.gd` 与 `scripts/platform/tray_bridge.gd`**

创建 `scripts/platform/window_manager.gd`：

```gdscript
class_name WindowManager
extends Node

signal mode_changed(mode: WindowLayoutMath.WindowMode)
signal always_on_top_changed(enabled: bool)
signal passthrough_updated(poly: PackedVector2Array)

var current_mode: WindowLayoutMath.WindowMode = WindowLayoutMath.WindowMode.COMPANION_BAR
var always_on_top: bool = true
var width_ratio: float = 0.78
var height_ratio: float = 0.20
var hud_visible: bool = false
var headless_safe_mode: bool = false

var passthrough_recalc_count: int = 0
var last_passthrough_polygon: PackedVector2Array = PackedVector2Array()
var last_applied_rect: Rect2i = Rect2i(0, 0, 1280, 720)

var _initialized: bool = false
var _last_screen_signature: String = ""
var _screen_check_timer: Timer = null


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		headless_safe_mode = true

	var root_win := get_tree().root
	if root_win != null and not headless_safe_mode:
		root_win.transparent_bg = true
		root_win.size_changed.connect(_on_window_size_changed)

	# Lightweight 1Hz monitor for multi-monitor unplug / resolution / DPI changes (Spec §4)
	_screen_check_timer = Timer.new()
	_screen_check_timer.wait_time = 1.0
	_screen_check_timer.autostart = not headless_safe_mode
	_screen_check_timer.timeout.connect(_check_screen_topology)
	add_child(_screen_check_timer)


func apply_preferences(window_prefs: Dictionary) -> void:
	width_ratio = clampf(float(window_prefs.get("width_ratio", 0.78)), 0.60, 1.00)
	height_ratio = clampf(float(window_prefs.get("height_ratio", 0.20)), 0.16, 0.22)
	always_on_top = bool(window_prefs.get("always_on_top", true))
	current_mode = WindowLayoutMath.mode_from_string(str(window_prefs.get("mode", "companion_bar")))
	_initialized = true
	_apply_window_flags()
	_apply_geometry_and_passthrough()
	mode_changed.emit(current_mode)
	always_on_top_changed.emit(always_on_top)


func set_mode(mode: WindowLayoutMath.WindowMode) -> void:
	if _initialized and current_mode == mode:
		return
	current_mode = mode
	_initialized = true
	_apply_window_flags()
	_apply_geometry_and_passthrough()
	mode_changed.emit(current_mode)


func set_hud_visible(visible: bool) -> void:
	if hud_visible == visible:
		return
	hud_visible = visible
	_refresh_passthrough_only()


func set_always_on_top(enabled: bool) -> void:
	if always_on_top == enabled:
		return
	always_on_top = enabled
	_apply_window_flags()
	always_on_top_changed.emit(always_on_top)


func reset_to_safe_position() -> void:
	current_mode = WindowLayoutMath.WindowMode.COMPANION_BAR
	_apply_window_flags()
	var screen_idx := 0 if headless_safe_mode else DisplayServer.get_primary_screen()
	var usable := Rect2i(0, 0, 1920, 1032) if headless_safe_mode else DisplayServer.screen_get_usable_rect(screen_idx)
	var dpi := 96 if headless_safe_mode else DisplayServer.screen_get_dpi(screen_idx)
	var target := WindowLayoutMath.compute_target_rect(current_mode, usable, dpi, width_ratio, height_ratio)
	target.position.x = usable.position.x + WindowLayoutMath.SAFE_RECOVERY_MARGIN_X
	_commit_window_rect(target)
	_refresh_passthrough_only()
	mode_changed.emit(current_mode)


func export_preferences() -> Dictionary:
	return {
		"mode": WindowLayoutMath.mode_to_string(current_mode),
		"width_ratio": width_ratio,
		"height_ratio": height_ratio,
		"always_on_top": always_on_top,
	}


func _apply_window_flags() -> void:
	if headless_safe_mode:
		return
	var is_full := current_mode == WindowLayoutMath.WindowMode.FULL_WINDOW
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, not is_full)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_TRANSPARENT, not is_full)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP, always_on_top)
	var root_win := get_tree().root
	if root_win != null:
		root_win.transparent_bg = not is_full


func _apply_geometry_and_passthrough() -> void:
	var screen_idx := 0
	var usable := Rect2i(0, 0, 1920, 1032)
	var dpi := 96
	if not headless_safe_mode:
		screen_idx = DisplayServer.window_get_current_screen()
		if screen_idx < 0 or screen_idx >= DisplayServer.get_screen_count():
			screen_idx = DisplayServer.get_primary_screen()
		usable = DisplayServer.screen_get_usable_rect(screen_idx)
		dpi = DisplayServer.screen_get_dpi(screen_idx)

	var target := WindowLayoutMath.compute_target_rect(current_mode, usable, dpi, width_ratio, height_ratio)
	_commit_window_rect(target)
	_refresh_passthrough_only()


func _commit_window_rect(rect: Rect2i) -> void:
	last_applied_rect = rect
	if headless_safe_mode:
		return
	DisplayServer.window_set_size(rect.size)
	DisplayServer.window_set_position(rect.position)


func _refresh_passthrough_only() -> void:
	var win_size := last_applied_rect.size
	if not headless_safe_mode:
		var live_size := DisplayServer.window_get_size()
		if live_size.x > 0 and live_size.y > 0:
			win_size = live_size
	last_passthrough_polygon = PassthroughGeometry.build_polygon(current_mode, win_size, hud_visible)
	passthrough_recalc_count += 1
	if not headless_safe_mode:
		DisplayServer.window_set_mouse_passthrough(last_passthrough_polygon)
	passthrough_updated.emit(last_passthrough_polygon)


func _on_window_size_changed() -> void:
	if _initialized:
		_refresh_passthrough_only()


func _check_screen_topology() -> void:
	if headless_safe_mode:
		return
	var count := DisplayServer.get_screen_count()
	var parts: PackedStringArray = []
	var all_usable: Array[Rect2i] = []
	for i in range(count):
		var r := DisplayServer.screen_get_usable_rect(i)
		all_usable.append(r)
		parts.append("%d:%s:%d" % [i, str(r), DisplayServer.screen_get_dpi(i)])
	var sig := "|".join(parts)
	if _last_screen_signature.is_empty():
		_last_screen_signature = sig
		return
	if sig == _last_screen_signature:
		return
	_last_screen_signature = sig

	var primary_usable := DisplayServer.screen_get_usable_rect(DisplayServer.get_primary_screen())
	var current_rect := Rect2i(DisplayServer.window_get_position(), DisplayServer.window_get_size())
	var safe_rect := WindowLayoutMath.recover_if_out_of_bounds(current_rect, all_usable, primary_usable)
	if safe_rect != current_rect:
		_commit_window_rect(safe_rect)
		_refresh_passthrough_only()
```

创建 `scripts/platform/tray_bridge.gd`：

```gdscript
class_name TrayBridge
extends Node

signal action_requested(action_id: int)

enum TrayAction {
	EXPAND_FULL = 1,
	DOCK_BAR = 2,
	EDGE_CAT = 3,
	TOGGLE_ON_TOP = 4,
	RESET_POSITION = 5,
	QUIT = 6,
}

var _window_manager: WindowManager = null
var _on_quit: Callable = Callable()
var _popup: PopupMenu = null
var _indicator: StatusIndicator = null


func bind(window_manager: WindowManager, on_quit: Callable) -> void:
	_window_manager = window_manager
	_on_quit = on_quit
	if _window_manager != null:
		_window_manager.always_on_top_changed.connect(_on_always_on_top_changed)
	_build_status_indicator()


func trigger_action(action_id: int) -> void:
	action_requested.emit(action_id)
	if _window_manager == null:
		return
	match action_id:
		TrayAction.EXPAND_FULL:
			_window_manager.set_mode(WindowLayoutMath.WindowMode.FULL_WINDOW)
		TrayAction.DOCK_BAR:
			_window_manager.set_mode(WindowLayoutMath.WindowMode.COMPANION_BAR)
		TrayAction.EDGE_CAT:
			_window_manager.set_mode(WindowLayoutMath.WindowMode.EDGE_CAT)
		TrayAction.TOGGLE_ON_TOP:
			_window_manager.set_always_on_top(not _window_manager.always_on_top)
		TrayAction.RESET_POSITION:
			_window_manager.reset_to_safe_position()
		TrayAction.QUIT:
			if _on_quit.is_valid():
				_on_quit.call()


func sync_labels() -> void:
	if _popup == null:
		return
	_popup.clear()
	_popup.add_item(tr("TRAY_EXPAND_FULL"), TrayAction.EXPAND_FULL)
	_popup.add_item(tr("TRAY_DOCK_BAR"), TrayAction.DOCK_BAR)
	_popup.add_item(tr("TRAY_EDGE_CAT"), TrayAction.EDGE_CAT)
	_popup.add_separator()
	_popup.add_check_item(tr("TRAY_TOGGLE_ON_TOP"), TrayAction.TOGGLE_ON_TOP)
	if _window_manager != null:
		var idx := _popup.get_item_index(TrayAction.TOGGLE_ON_TOP)
		_popup.set_item_checked(idx, _window_manager.always_on_top)
	_popup.add_item(tr("TRAY_RESET_POSITION"), TrayAction.RESET_POSITION)
	_popup.add_separator()
	_popup.add_item(tr("TRAY_QUIT"), TrayAction.QUIT)


func _build_status_indicator() -> void:
	if DisplayServer.get_name() == "headless":
		return
	if not DisplayServer.has_feature(DisplayServer.FEATURE_STATUS_INDICATOR):
		return

	_popup = PopupMenu.new()
	_popup.name = "TrayPopupMenu"
	_popup.id_pressed.connect(trigger_action)
	add_child(_popup)
	sync_labels()

	_indicator = StatusIndicator.new()
	_indicator.tooltip = tr("APP_TITLE")
	_indicator.icon = _make_tray_icon_texture()
	_indicator.menu = _popup.get_path()
	add_child(_indicator)


func _on_always_on_top_changed(enabled: bool) -> void:
	if _popup == null:
		return
	var idx := _popup.get_item_index(TrayAction.TOGGLE_ON_TOP)
	if idx >= 0:
		_popup.set_item_checked(idx, enabled)


func _make_tray_icon_texture() -> ImageTexture:
	# 16x16 warm amber coffee-cup fallback icon so tray works before final .ico art arrives
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var cup := Color(0.95, 0.72, 0.42, 1.0)
	var rim := Color(1.0, 0.92, 0.78, 1.0)
	for y in range(6, 14):
		for x in range(3, 12):
			img.set_pixel(x, y, cup)
	for x in range(3, 12):
		img.set_pixel(x, 6, rim)
	# Handle
	for y in range(7, 12):
		img.set_pixel(12, y, cup)
		img.set_pixel(13, y, cup)
	return ImageTexture.create_from_image(img)
```

- [ ] **Step 4: 运行 GUT 验证测试通过（GREEN）**

```powershell
$godot = if ($env:GODOT_BIN) { $env:GODOT_BIN } else { "godot" }
& $godot --headless --path "d:\explore\creative-coding\windowseat-brew" -s addons/gut/gut_cmdln.gd -gtest=res://tests/test_window_manager_and_tray.gd -gexit
```

Expected: PASS (2/2)

- [ ] **Step 5: 提交**

```powershell
git add scripts/platform/window_manager.gd scripts/platform/tray_bridge.gd tests/test_window_manager_and_tray.gd
git commit -m "feat(platform): add WindowManager passthrough lifecycle and StatusIndicator TrayBridge"
```

---

### Task 7: 首批核心 2D Shader（`rain_glass.gdshader` & `warm_lamp_glow.gdshader`）

**Files:**
- Create: `assets/shaders/rain_glass.gdshader`
- Create: `assets/shaders/warm_lamp_glow.gdshader`
- Test: `tests/test_shaders_compile.gd`

**Interfaces:**
- Consumes: Godot 4.3+ GL Compatibility CanvasItem Shader 管线。
- Produces:
  - `assets/shaders/rain_glass.gdshader`
    - Uniforms: `rain_intensity` (`float`, 0.0–1.0), `refraction_strength` (`float`, 0.0–0.05), `drop_speed` (`float`, 0.1–3.0), `bay_uv_rect` (`vec4`, x/y/w/h 窗格裁切，避免透明角落绘制雨丝), `power_save` (`bool`).
  - `assets/shaders/warm_lamp_glow.gdshader`
    - Uniforms: `glow_color` (`vec4`), `glow_intensity` (`float`, 0.0–2.0), `sway_speed` (`float`, 0.0–5.0), `sway_amplitude` (`float`, 0.0–0.1), `pulse_amplitude` (`float`, 0.0–0.3), `power_save` (`bool`).

- [ ] **Step 1: 编写失败测试 `tests/test_shaders_compile.gd`**

```gdscript
extends GutTest


func test_rain_glass_shader_loads_and_exposes_power_save_uniforms() -> void:
	var shader := load("res://assets/shaders/rain_glass.gdshader") as Shader
	assert_not_null(shader, "rain_glass.gdshader must load")
	assert_ne(shader.code.strip_edges(), "")

	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("rain_intensity", 0.8)
	mat.set_shader_parameter("refraction_strength", 0.018)
	mat.set_shader_parameter("drop_speed", 0.9)
	mat.set_shader_parameter("power_save", true)
	assert_almost_eq(float(mat.get_shader_parameter("rain_intensity")), 0.8, 0.001)
	assert_true(bool(mat.get_shader_parameter("power_save")))

	# Verify GL Compatibility safe syntax: declares canvas_item + hint_screen_texture + power_save branch
	assert_true(shader.code.contains("shader_type canvas_item;"))
	assert_true(shader.code.contains("hint_screen_texture"))
	assert_true(shader.code.contains("if (power_save)"))


func test_warm_lamp_glow_shader_loads_and_exposes_power_save_uniforms() -> void:
	var shader := load("res://assets/shaders/warm_lamp_glow.gdshader") as Shader
	assert_not_null(shader, "warm_lamp_glow.gdshader must load")
	assert_ne(shader.code.strip_edges(), "")

	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("glow_color", Color(1.0, 0.72, 0.36, 1.0))
	mat.set_shader_parameter("glow_intensity", 1.1)
	mat.set_shader_parameter("power_save", true)
	assert_almost_eq(float(mat.get_shader_parameter("glow_intensity")), 1.1, 0.001)
	assert_true(bool(mat.get_shader_parameter("power_save")))

	assert_true(shader.code.contains("render_mode blend_add;"))
	assert_true(shader.code.contains("if (power_save)"))
```

- [ ] **Step 2: 运行 GUT 验证测试失败（RED）**

```powershell
$godot = if ($env:GODOT_BIN) { $env:GODOT_BIN } else { "godot" }
& $godot --headless --path "d:\explore\creative-coding\windowseat-brew" -s addons/gut/gut_cmdln.gd -gtest=res://tests/test_shaders_compile.gd -gexit
```

Expected: FAIL — `rain_glass.gdshader` 与 `warm_lamp_glow.gdshader` 不存在。

- [ ] **Step 3: 编写 `assets/shaders/rain_glass.gdshader` 与 `assets/shaders/warm_lamp_glow.gdshader`**

创建 `assets/shaders/rain_glass.gdshader`：

```glsl
shader_type canvas_item;

uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap;
uniform float rain_intensity : hint_range(0.0, 1.0) = 0.75;
uniform float refraction_strength : hint_range(0.0, 0.05) = 0.018;
uniform float drop_speed : hint_range(0.1, 3.0) = 0.85;
uniform vec4 bay_uv_rect = vec4(0.18, 0.16, 0.64, 0.64);
uniform bool power_save = false;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

vec3 rain_layer(vec2 uv, float t) {
	vec2 aspect = vec2(2.0, 1.0);
	vec2 st = uv * vec2(14.0, 6.0) * aspect;
	st.y -= t * 0.45;
	vec2 id = floor(st);
	vec2 gv = fract(st) - 0.5;

	float n = hash21(id);
	float local_t = t + n * 6.28318;
	float w = uv.y * 10.0;
	float x = (n - 0.5) * 0.7;
	x += (0.35 - abs(x)) * sin(3.0 * w) * pow(sin(w), 6.0) * 0.4;

	float y = -sin(local_t + sin(local_t + sin(local_t) * 0.5)) * 0.42;
	y -= (gv.x - x) * (gv.x - x);

	vec2 drop_pos = (gv - vec2(x, y)) / aspect;
	float drop = smoothstep(0.06, 0.025, length(drop_pos));

	vec2 trail_pos = (gv - vec2(x, t * 0.25)) / aspect;
	trail_pos.y = (fract(trail_pos.y * 8.0) - 0.5) / 8.0;
	float trail = smoothstep(0.028, 0.008, length(trail_pos));
	float fog_trail = smoothstep(-0.04, 0.04, drop_pos.y);
	fog_trail *= smoothstep(0.45, y, gv.y);
	trail *= fog_trail;
	fog_trail *= smoothstep(0.045, 0.035, abs(drop_pos.x));

	float mask = clamp(drop + trail * 0.65, 0.0, 1.0);
	vec2 normal_xy = drop_pos * drop + trail_pos * trail * 0.5;
	return vec3(normal_xy, mask + fog_trail * 0.25);
}

void fragment() {
	bool inside_bay = UV.x >= bay_uv_rect.x && UV.x <= bay_uv_rect.x + bay_uv_rect.z
		&& UV.y >= bay_uv_rect.y && UV.y <= bay_uv_rect.y + bay_uv_rect.w;
	if (!inside_bay || rain_intensity <= 0.001) {
		COLOR = vec4(0.0);
	} else if (power_save) {
		// Low-power fallback (Spec §3.4): skip screen_texture sampling, draw cheap rain streaks
		vec2 st = UV * vec2(28.0, 4.0);
		st.y -= TIME * drop_speed * 2.4;
		float col_rand = hash21(vec2(floor(st.x), 3.0));
		float streak = smoothstep(0.08, 0.0, abs(fract(st.x) - 0.5)) * smoothstep(0.0, 0.6, fract(st.y + col_rand));
		COLOR = vec4(0.84, 0.91, 1.0, streak * 0.22 * rain_intensity);
	} else {
		float t = TIME * drop_speed;
		vec3 l1 = rain_layer(UV, t);
		vec3 l2 = rain_layer(UV * 1.45 + vec2(0.37, 0.19), t * 0.82);

		vec2 offset = (l1.xy + l2.xy * 0.6) * refraction_strength * rain_intensity;
		float highlight = clamp((l1.z + l2.z * 0.5) * 0.28 * rain_intensity, 0.0, 0.45);

		vec4 refracted = texture(screen_texture, clamp(SCREEN_UV + offset, vec2(0.001), vec2(0.999)));
		// Subtle warm-blue rainy glass tint + droplet rim specular
		vec3 glass_rgb = mix(refracted.rgb, vec3(0.76, 0.85, 0.96), 0.06 * rain_intensity);
		glass_rgb += vec3(0.95, 0.92, 0.86) * highlight;
		COLOR = vec4(glass_rgb, refracted.a);
	}
}
```

创建 `assets/shaders/warm_lamp_glow.gdshader`：

```glsl
shader_type canvas_item;
render_mode blend_add;

uniform vec4 glow_color : source_color = vec4(1.0, 0.72, 0.36, 1.0);
uniform float glow_intensity : hint_range(0.0, 2.0) = 0.95;
uniform float sway_speed : hint_range(0.0, 5.0) = 1.4;
uniform float sway_amplitude : hint_range(0.0, 0.1) = 0.025;
uniform float pulse_amplitude : hint_range(0.0, 0.3) = 0.08;
uniform bool power_save = false;

void fragment() {
	if (power_save) {
		// Low-power fallback (Spec §3.4): static radial additive glow, zero trig animation
		vec2 d = UV - vec2(0.5, 0.35);
		float falloff = pow(clamp(1.0 - length(d) * 1.65, 0.0, 1.0), 2.2);
		COLOR = vec4(glow_color.rgb * glow_intensity * 0.75 * falloff, falloff * glow_color.a);
	} else {
		float sway = sin(TIME * sway_speed) * sway_amplitude;
		float flicker = 1.0 + sin(TIME * 3.1) * pulse_amplitude * 0.6 + sin(TIME * 7.3) * pulse_amplitude * 0.4;

		vec2 origin = vec2(0.5 + sway * UV.y, 0.18);
		vec2 rel = UV - origin;

		// Soft volumetric downward lamp cone + warm bulb core
		float cone_width = mix(0.16, 0.62, clamp(rel.y * 1.2, 0.0, 1.0));
		float cone_x = smoothstep(cone_width, 0.0, abs(rel.x));
		float cone_y = smoothstep(-0.08, 0.08, rel.y) * smoothstep(0.95, 0.05, rel.y);
		float cone = cone_x * cone_y * 0.72;

		float core = pow(clamp(1.0 - length(rel * vec2(1.4, 1.8)), 0.0, 1.0), 2.6);
		float energy = clamp((cone + core) * glow_intensity * flicker, 0.0, 1.8);
		COLOR = vec4(glow_color.rgb * energy, clamp(energy, 0.0, 1.0) * glow_color.a);
	}
}
```

- [ ] **Step 4: 运行 GUT 验证测试通过（GREEN）**

```powershell
$godot = if ($env:GODOT_BIN) { $env:GODOT_BIN } else { "godot" }
& $godot --headless --path "d:\explore\creative-coding\windowseat-brew" -s addons/gut/gut_cmdln.gd -gtest=res://tests/test_shaders_compile.gd -gexit
```

Expected: PASS (2/2)

- [ ] **Step 5: 提交**

```powershell
git add assets/shaders/rain_glass.gdshader assets/shaders/warm_lamp_glow.gdshader tests/test_shaders_compile.gd
git commit -m "feat(shaders): implement rain_glass and warm_lamp_glow CanvasItem shaders with power-save fallback"
```

---

### Task 8: M1 主场景六层渲染管线、程序化绘本原型与实机验收闭环

**Files:**
- Create: `scripts/visual/prototype_art.gd`
- Create: `scripts/visual/main_controller.gd`
- Create: `scenes/ui/floating_hud.tscn`
- Create: `scenes/main.tscn`
- Test: `tests/test_main_scene_wiring.gd`

**Interfaces:**
- Consumes:
  - `ContentRegistry.create_m1_default()`
  - `SaveManager` (`configure`, `load_save`, `save_atomic`)
  - `FrameRateGovernor` (`step`, `set_fps_cap_mode`, `set_power_save`)
  - `WindowManager` (`apply_preferences`, `set_mode`, `set_hud_visible`, `set_always_on_top`, `reset_to_safe_position`, `export_preferences`)
  - `TrayBridge` (`bind`, `sync_labels`)
  - `assets/shaders/rain_glass.gdshader` & `assets/shaders/warm_lamp_glow.gdshader`
- Produces:
  - `scenes/main.tscn`：符合 Spec §3.2 的六层节点树（`CityBackdrop -> GlassFX -> Interior -> CatsAndProps -> WarmLight -> UI`）。
  - `scenes/ui/floating_hud.tscn`：悬停显现的紧凑工具栏（形态切换 / 省电模式 / 雨量滑条 / Toast 提示 / `F3` 调试角标）。
  - `scripts/visual/main_controller.gd`：完整主控脚本，接入退出前强制刷盘（`NOTIFICATION_WM_CLOSE_REQUEST`）、帧率应用（`Engine.max_fps`）、省电 Shader 同步与低帧率自动提示。

- [ ] **Step 1: 编写失败测试 `tests/test_main_scene_wiring.gd`**

```gdscript
extends GutTest


func test_main_scene_has_spec_six_layer_render_order_and_wires_shaders() -> void:
	var packed := load("res://scenes/main.tscn") as PackedScene
	assert_not_null(packed, "scenes/main.tscn must exist and load")

	var root := packed.instantiate()
	add_child_autofree(root)

	var expected_layers := [
		"CityBackdrop",
		"GlassFX",
		"Interior",
		"CatsAndProps",
		"WarmLight",
		"UI",
	]
	var prev_idx := -1
	for layer_name in expected_layers:
		var node := root.get_node_or_null(layer_name)
		assert_not_null(node, "Missing required render layer: %s" % layer_name)
		var idx := node.get_index()
		assert_gt(idx, prev_idx, "Layer '%s' is out of spec order" % layer_name)
		prev_idx = idx

	var rain_rect := root.get_node_or_null("GlassFX/RainGlassRect") as ColorRect
	assert_not_null(rain_rect, "GlassFX/RainGlassRect must exist")
	assert_true(rain_rect.material is ShaderMaterial)

	var glow_rect := root.get_node_or_null("WarmLight/LampGlowRect") as ColorRect
	assert_not_null(glow_rect, "WarmLight/LampGlowRect must exist")
	assert_true(glow_rect.material is ShaderMaterial)

	# Toggling power_save via MainController propagates to both shaders
	root.call("set_power_save_enabled", true)
	assert_true(bool((rain_rect.material as ShaderMaterial).get_shader_parameter("power_save")))
	assert_true(bool((glow_rect.material as ShaderMaterial).get_shader_parameter("power_save")))
```

- [ ] **Step 2: 运行 GUT 验证测试失败（RED）**

```powershell
$godot = if ($env:GODOT_BIN) { $env:GODOT_BIN } else { "godot" }
& $godot --headless --path "d:\explore\creative-coding\windowseat-brew" -s addons/gut/gut_cmdln.gd -gtest=res://tests/test_main_scene_wiring.gd -gexit
```

Expected: FAIL — `scenes/main.tscn` 不存在。

- [ ] **Step 3: 编写程序化绘本绘制脚本 `scripts/visual/prototype_art.gd`**

```gdscript
class_name PrototypeArt
extends Control

## Procedural warm storybook cafe prototype renderer so M1 looks publishable
## in 15-second Xiaohongshu/Bilibili/Twitter clips before external PNGs arrive.

@export_enum("backdrop", "interior", "cats_and_props") var layer_role: String = "backdrop"

var window_mode: WindowLayoutMath.WindowMode = WindowLayoutMath.WindowMode.COMPANION_BAR
var _anim_time: float = 0.0


func set_window_mode(mode: WindowLayoutMath.WindowMode) -> void:
	window_mode = mode
	queue_redraw()


func _process(delta: float) -> void:
	_anim_time += delta
	if layer_role == "cats_and_props":
		queue_redraw()


func _draw() -> void:
	var s := size
	if s.x <= 4.0 or s.y <= 4.0:
		return

	if window_mode == WindowLayoutMath.WindowMode.EDGE_CAT:
		if layer_role == "cats_and_props":
			_draw_sleeping_cat(Vector2(s.x * 0.50, s.y * 0.72), minf(s.x, s.y) * 0.36)
		return

	var bay_rect := _get_window_bay_rect(s)
	match layer_role:
		"backdrop":
			_draw_city_backdrop(bay_rect)
		"interior":
			_draw_wooden_window_and_sill(s, bay_rect)
		"cats_and_props":
			_draw_sill_props_and_cat(s, bay_rect)


func _get_window_bay_rect(s: Vector2) -> Rect2:
	if window_mode == WindowLayoutMath.WindowMode.FULL_WINDOW:
		return Rect2(s.x * 0.08, s.y * 0.08, s.x * 0.84, s.y * 0.64)
	# COMPANION_BAR: central bay leaves top-left & top-right corners transparent
	return Rect2(s.x * 0.18, s.y * 0.16, s.x * 0.64, s.y * 0.64)


func _draw_city_backdrop(bay: Rect2) -> void:
	# Deep twilight old-town sky
	draw_rect(bay, Color(0.10, 0.13, 0.22, 0.96), true)
	draw_rect(Rect2(bay.position.x, bay.position.y + bay.size.y * 0.45, bay.size.x, bay.size.y * 0.55), Color(0.17, 0.16, 0.26, 0.88), true)

	# Distant warm horizon glow
	draw_rect(Rect2(bay.position.x, bay.end.y - bay.size.y * 0.22, bay.size.x, bay.size.y * 0.22), Color(0.42, 0.26, 0.24, 0.45), true)

	# Layered old-town silhouettes
	var bldg_count := 10
	var bw := bay.size.x / float(bldg_count)
	var heights := [0.46, 0.62, 0.38, 0.70, 0.52, 0.44, 0.66, 0.48, 0.58, 0.40]
	for i in range(bldg_count):
		var bh := bay.size.y * heights[i]
		var bx := bay.position.x + float(i) * bw
		var by := bay.end.y - bh
		draw_rect(Rect2(bx, by, bw + 1.0, bh), Color(0.08, 0.09, 0.15, 0.95), true)

		# Warm bokeh apartment windows
		for wy in range(3):
			var y_pos := by + 12.0 + float(wy) * 16.0
			if y_pos + 6.0 >= bay.end.y - 8.0:
				continue
			if (i + wy) % 2 == 0:
				draw_rect(Rect2(bx + bw * 0.25, y_pos, bw * 0.18, 6.0), Color(0.98, 0.78, 0.42, 0.72), true)
			if (i * 3 + wy) % 3 == 0:
				draw_rect(Rect2(bx + bw * 0.58, y_pos, bw * 0.16, 6.0), Color(0.95, 0.64, 0.36, 0.55), true)


func _draw_wooden_window_and_sill(s: Vector2, bay: Rect2) -> void:
	var frame_wood := Color(0.24, 0.15, 0.11, 1.0)
	var sill_top := Color(0.38, 0.24, 0.16, 1.0)
	var sill_front := Color(0.20, 0.12, 0.09, 1.0)
	var border := 10.0

	# Window outer wooden frame around bay
	draw_rect(Rect2(bay.position.x - border, bay.position.y - border, bay.size.x + border * 2.0, border), frame_wood, true)
	draw_rect(Rect2(bay.position.x - border, bay.position.y, border, bay.size.y), frame_wood, true)
	draw_rect(Rect2(bay.end.x, bay.position.y, border, bay.size.y), frame_wood, true)
	# Center mullions
	draw_rect(Rect2(bay.position.x + bay.size.x * 0.33, bay.position.y, 4.0, bay.size.y), frame_wood, true)
	draw_rect(Rect2(bay.position.x + bay.size.x * 0.66, bay.position.y, 4.0, bay.size.y), frame_wood, true)

	# Cafe windowsill / counter bar spanning lower body
	var sill_x := s.x * 0.02
	var sill_w := s.x * 0.96
	var sill_y := bay.end.y - 4.0
	draw_rect(Rect2(sill_x, sill_y, sill_w, 16.0), sill_top, true)
	draw_rect(Rect2(sill_x, sill_y + 16.0, sill_w, maxf(12.0, s.y - sill_y - 16.0)), sill_front, true)

	# Hanging pendant lamp shade at top center
	var lamp_x := bay.position.x + bay.size.x * 0.5
	var lamp_y := bay.position.y + 22.0
	draw_line(Vector2(lamp_x, bay.position.y - border), Vector2(lamp_x, lamp_y), Color(0.14, 0.10, 0.08, 1.0), 2.5)
	draw_colored_polygon(PackedVector2Array([
		Vector2(lamp_x - 24.0, lamp_y + 16.0),
		Vector2(lamp_x - 10.0, lamp_y),
		Vector2(lamp_x + 10.0, lamp_y),
		Vector2(lamp_x + 24.0, lamp_y + 16.0),
	]), Color(0.32, 0.21, 0.14, 1.0))
	draw_circle(Vector2(lamp_x, lamp_y + 16.0), 6.0, Color(1.0, 0.88, 0.62, 1.0))


func _draw_sill_props_and_cat(s: Vector2, bay: Rect2) -> void:
	var sill_y := bay.end.y + 2.0

	# Steaming pour-over ceramic mug on left windowsill
	var mug_pos := Vector2(bay.position.x + bay.size.x * 0.20, sill_y)
	draw_rect(Rect2(mug_pos.x - 12.0, mug_pos.y - 22.0, 24.0, 22.0), Color(0.92, 0.86, 0.78, 1.0), true)
	draw_arc(Vector2(mug_pos.x + 12.0, mug_pos.y - 11.0), 6.0, -PI * 0.5, PI * 0.5, 10, Color(0.92, 0.86, 0.78, 1.0), 3.0)
	# Animated steam wisps
	for i in range(2):
		var phase := _anim_time * 1.6 + float(i) * 1.8
		var sx := mug_pos.x - 4.0 + float(i) * 8.0 + sin(phase) * 3.0
		var sy := mug_pos.y - 28.0 - fmod(phase * 6.0, 18.0)
		draw_circle(Vector2(sx, sy), 3.5, Color(1.0, 0.96, 0.90, 0.35))

	# Small potted ivy on right windowsill
	var pot_pos := Vector2(bay.position.x + bay.size.x * 0.82, sill_y)
	draw_rect(Rect2(pot_pos.x - 14.0, pot_pos.y - 20.0, 28.0, 20.0), Color(0.68, 0.36, 0.24, 1.0), true)
	draw_circle(Vector2(pot_pos.x - 8.0, pot_pos.y - 26.0), 9.0, Color(0.24, 0.48, 0.30, 1.0))
	draw_circle(Vector2(pot_pos.x + 7.0, pot_pos.y - 28.0), 10.0, Color(0.30, 0.56, 0.34, 1.0))
	draw_circle(Vector2(pot_pos.x, pot_pos.y - 34.0), 8.0, Color(0.36, 0.62, 0.38, 1.0))

	# Sleeping orange tabby cat curled up near center-right
	var cat_pos := Vector2(bay.position.x + bay.size.x * 0.56, sill_y)
	var cat_scale := clampf(s.y * 0.14, 24.0, 44.0)
	_draw_sleeping_cat(cat_pos, cat_scale)


func _draw_sleeping_cat(anchor: Vector2, r: float) -> void:
	var fur := Color(0.92, 0.56, 0.26, 1.0)
	var stripe := Color(0.74, 0.38, 0.16, 1.0)
	var breathe := 1.0 + sin(_anim_time * 1.8) * 0.035

	# Curled body
	draw_circle(Vector2(anchor.x, anchor.y - r * 0.42 * breathe), r * 0.56, fur)
	draw_circle(Vector2(anchor.x + r * 0.38, anchor.y - r * 0.34 * breathe), r * 0.42, fur)
	# Head & triangular ears
	var head := Vector2(anchor.x - r * 0.42, anchor.y - r * 0.52)
	draw_circle(head, r * 0.34, fur)
	draw_colored_polygon(PackedVector2Array([
		head + Vector2(-r * 0.28, -r * 0.14),
		head + Vector2(-r * 0.18, -r * 0.48),
		head + Vector2(-r * 0.02, -r * 0.24),
	]), fur)
	draw_colored_polygon(PackedVector2Array([
		head + Vector2(r * 0.02, -r * 0.24),
		head + Vector2(r * 0.18, -r * 0.48),
		head + Vector2(r * 0.28, -r * 0.14),
	]), fur)
	# Closed happy eyes
	draw_line(head + Vector2(-r * 0.16, 0.0), head + Vector2(-r * 0.05, 0.0), stripe, 2.0)
	draw_line(head + Vector2(r * 0.05, 0.0), head + Vector2(r * 0.16, 0.0), stripe, 2.0)
	# Gently swaying tail tip
	var tail_tip := Vector2(anchor.x + r * 0.85, anchor.y - r * 0.16 + sin(_anim_time * 2.2) * r * 0.10)
	draw_line(Vector2(anchor.x + r * 0.62, anchor.y - r * 0.12), tail_tip, stripe, 5.0)
```

- [ ] **Step 4: 编写主控制器 `scripts/visual/main_controller.gd`**

```gdscript
class_name MainController
extends Control

@onready var _backdrop_art: PrototypeArt = $CityBackdrop/BackdropArt
@onready var _rain_rect: ColorRect = $GlassFX/RainGlassRect
@onready var _interior_art: PrototypeArt = $Interior/InteriorArt
@onready var _props_art: PrototypeArt = $CatsAndProps/PropsArt
@onready var _lamp_glow_rect: ColorRect = $WarmLight/LampGlowRect
@onready var _hud_root: Control = $UI/FloatingHUD

var _registry: ContentRegistry = null
var _save_manager: SaveManager = null
var _window_manager: WindowManager = null
var _tray_bridge: TrayBridge = null
var _fps_governor: FrameRateGovernor = null

var _is_mouse_interacting: bool = false
var _debug_visible: bool = false


func _ready() -> void:
	_registry = ContentRegistry.create_m1_default()
	_fps_governor = FrameRateGovernor.new()

	_save_manager = SaveManager.new()
	_save_manager.name = "SaveManager"
	_save_manager.configure("user://save.json", _registry)
	add_child(_save_manager)
	_save_manager.save_recovered_from_backup.connect(func() -> void: _show_toast(tr("TOAST_SAVE_RECOVERED")))
	_save_manager.save_reset_to_default.connect(func() -> void: _show_toast(tr("TOAST_SAVE_RESET")))

	var state := _save_manager.load_save()
	var wp: Dictionary = state["window_prefs"]
	TranslationServer.set_locale(str(wp.get("locale", "zh_CN")))

	_window_manager = WindowManager.new()
	_window_manager.name = "WindowManager"
	add_child(_window_manager)
	_window_manager.mode_changed.connect(_on_window_mode_changed)
	_window_manager.apply_preferences(wp)

	_tray_bridge = TrayBridge.new()
	_tray_bridge.name = "TrayBridge"
	add_child(_tray_bridge)
	_tray_bridge.bind(_window_manager, _flush_and_quit)

	_fps_governor.set_fps_cap_mode(str(wp.get("fps_cap_mode", "auto")))
	_fps_governor.power_save_changed.connect(_apply_power_save_to_shaders)
	_fps_governor.target_fps_changed.connect(_apply_engine_fps)
	_fps_governor.low_fps_power_save_recommended.connect(func() -> void: _show_toast(tr("TOAST_LOW_FPS_POWER_SAVE")))
	set_power_save_enabled(bool(wp.get("power_save", false)))

	_wire_hud()
	_apply_engine_fps(_fps_governor.current_target_fps)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_flush_and_quit()
	elif what == NOTIFICATION_WM_MOUSE_ENTER:
		_is_mouse_interacting = true
		if _window_manager != null:
			_window_manager.set_hud_visible(true)
		_set_hud_controls_visible(true)
	elif what == NOTIFICATION_WM_MOUSE_EXIT:
		_is_mouse_interacting = false
		if _window_manager != null and _window_manager.current_mode != WindowLayoutMath.WindowMode.FULL_WINDOW:
			_window_manager.set_hud_visible(false)
			_set_hud_controls_visible(false)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_F3:
			_debug_visible = not _debug_visible
			var dbg := _hud_root.get_node_or_null("DebugBadge") as Control
			if dbg != null:
				dbg.visible = _debug_visible


func _process(delta: float) -> void:
	if _fps_governor == null or _window_manager == null:
		return
	var is_full := _window_manager.current_mode == WindowLayoutMath.WindowMode.FULL_WINDOW
	var measured := Engine.get_frames_per_second()
	_fps_governor.step(delta, measured, _is_mouse_interacting, is_full)

	if _debug_visible:
		var dbg := _hud_root.get_node_or_null("DebugBadge") as Label
		if dbg != null:
			dbg.text = "FPS: %d / Cap: %d | Mode: %s | Recalcs: %d | PowerSave: %s" % [
				int(measured),
				_fps_governor.current_target_fps,
				WindowLayoutMath.mode_to_string(_window_manager.current_mode),
				_window_manager.passthrough_recalc_count,
				str(_fps_governor.power_save),
			]


func set_power_save_enabled(enabled: bool) -> void:
	if _fps_governor != null:
		_fps_governor.set_power_save(enabled)
	_apply_power_save_to_shaders(enabled)
	if _save_manager != null:
		_save_manager.data["window_prefs"]["power_save"] = enabled


func set_rain_intensity(value: float) -> void:
	var mat := _rain_rect.material as ShaderMaterial
	if mat != null:
		mat.set_shader_parameter("rain_intensity", clampf(value, 0.0, 1.0))


func _apply_power_save_to_shaders(enabled: bool) -> void:
	var rain_mat := _rain_rect.material as ShaderMaterial
	if rain_mat != null:
		rain_mat.set_shader_parameter("power_save", enabled)
	var glow_mat := _lamp_glow_rect.material as ShaderMaterial
	if glow_mat != null:
		glow_mat.set_shader_parameter("power_save", enabled)


func _apply_engine_fps(fps: int) -> void:
	if DisplayServer.get_name() != "headless":
		Engine.max_fps = fps


func _on_window_mode_changed(mode: WindowLayoutMath.WindowMode) -> void:
	_backdrop_art.set_window_mode(mode)
	_interior_art.set_window_mode(mode)
	_props_art.set_window_mode(mode)
	var is_edge_cat := mode == WindowLayoutMath.WindowMode.EDGE_CAT
	_rain_rect.visible = not is_edge_cat
	_lamp_glow_rect.visible = not is_edge_cat
	var rain_mat := _rain_rect.material as ShaderMaterial
	if rain_mat != null:
		var bay_uv := Vector4(0.08, 0.08, 0.84, 0.64) if mode == WindowLayoutMath.WindowMode.FULL_WINDOW else Vector4(0.18, 0.16, 0.64, 0.64)
		rain_mat.set_shader_parameter("bay_uv_rect", bay_uv)
	_set_hud_controls_visible(mode == WindowLayoutMath.WindowMode.FULL_WINDOW or _is_mouse_interacting)


func _wire_hud() -> void:
	var bar_btn := _hud_root.get_node_or_null("TopBar/BtnBar") as Button
	var full_btn := _hud_root.get_node_or_null("TopBar/BtnFull") as Button
	var cat_btn := _hud_root.get_node_or_null("TopBar/BtnCat") as Button
	var ps_btn := _hud_root.get_node_or_null("TopBar/BtnPowerSave") as CheckButton
	var rain_slider := _hud_root.get_node_or_null("TopBar/RainSlider") as HSlider

	if bar_btn != null:
		bar_btn.text = tr("HUD_MODE_BAR")
		bar_btn.pressed.connect(func() -> void: _window_manager.set_mode(WindowLayoutMath.WindowMode.COMPANION_BAR))
	if full_btn != null:
		full_btn.text = tr("HUD_MODE_FULL")
		full_btn.pressed.connect(func() -> void: _window_manager.set_mode(WindowLayoutMath.WindowMode.FULL_WINDOW))
	if cat_btn != null:
		cat_btn.text = tr("HUD_MODE_EDGE_CAT")
		cat_btn.pressed.connect(func() -> void: _window_manager.set_mode(WindowLayoutMath.WindowMode.EDGE_CAT))
	if ps_btn != null:
		ps_btn.text = tr("HUD_POWER_SAVE")
		ps_btn.button_pressed = _fps_governor.power_save
		ps_btn.toggled.connect(set_power_save_enabled)
	if rain_slider != null:
		rain_slider.value_changed.connect(set_rain_intensity)


func _set_hud_controls_visible(visible: bool) -> void:
	var top_bar := _hud_root.get_node_or_null("TopBar") as Control
	if top_bar != null:
		top_bar.visible = visible


func _show_toast(message: String) -> void:
	var toast := _hud_root.get_node_or_null("ToastLabel") as Label
	if toast == null:
		return
	toast.text = message
	toast.visible = true
	var timer := get_tree().create_timer(4.5)
	timer.timeout.connect(func() -> void: toast.visible = false)


func _flush_and_quit() -> void:
	if _save_manager != null and _window_manager != null:
		var wp: Dictionary = _save_manager.data["window_prefs"]
		var exported := _window_manager.export_preferences()
		for k in exported.keys():
			wp[k] = exported[k]
		wp["power_save"] = _fps_governor.power_save
		wp["fps_cap_mode"] = _fps_governor.fps_cap_mode
		_save_manager.save_atomic(_save_manager.data)
	get_tree().quit()
```

- [ ] **Step 5: 创建 `scenes/ui/floating_hud.tscn` 与 `scenes/main.tscn`**

创建 `scenes/ui/floating_hud.tscn`：

```tscn
[gd_scene format=3]

[node name="FloatingHUD" type="Control"]
layout_mode = 3
anchors_preset = 15
anchor_right = 1.0
anchor_bottom = 1.0
grow_horizontal = 2
grow_vertical = 2
mouse_filter = 2

[node name="TopBar" type="HBoxContainer" parent="."]
visible = false
layout_mode = 1
anchors_preset = 5
anchor_left = 0.5
anchor_right = 0.5
offset_left = -220.0
offset_top = 8.0
offset_right = 220.0
offset_bottom = 40.0
grow_horizontal = 2
theme_override_constants/separation = 8

[node name="BtnBar" type="Button" parent="TopBar"]
layout_mode = 2
text = "陪伴条"

[node name="BtnFull" type="Button" parent="TopBar"]
layout_mode = 2
text = "大窗"

[node name="BtnCat" type="Button" parent="TopBar"]
layout_mode = 2
text = "小猫"

[node name="BtnPowerSave" type="CheckButton" parent="TopBar"]
layout_mode = 2
text = "省电模式"

[node name="RainSlider" type="HSlider" parent="TopBar"]
custom_minimum_size = Vector2(90, 24)
layout_mode = 2
max_value = 1.0
step = 0.05
value = 0.75

[node name="ToastLabel" type="Label" parent="."]
visible = false
layout_mode = 1
anchors_preset = 7
anchor_left = 0.5
anchor_top = 1.0
anchor_right = 0.5
anchor_bottom = 1.0
offset_left = -240.0
offset_top = -34.0
offset_right = 240.0
offset_bottom = -8.0
grow_horizontal = 2
grow_vertical = 0
horizontal_alignment = 1

[node name="DebugBadge" type="Label" parent="."]
visible = false
layout_mode = 1
offset_left = 10.0
offset_top = 6.0
offset_right = 520.0
offset_bottom = 28.0
text = "FPS: 30"
```

创建 `scenes/main.tscn`：

```tscn
[gd_scene load_steps=8 format=3]

[ext_resource type="Script" path="res://scripts/visual/main_controller.gd" id="1_main"]
[ext_resource type="Script" path="res://scripts/visual/prototype_art.gd" id="2_art"]
[ext_resource type="Shader" path="res://assets/shaders/rain_glass.gdshader" id="3_rain"]
[ext_resource type="Shader" path="res://assets/shaders/warm_lamp_glow.gdshader" id="4_glow"]
[ext_resource type="PackedScene" path="res://scenes/ui/floating_hud.tscn" id="5_hud"]

[sub_resource type="ShaderMaterial" id="ShaderMaterial_rain"]
shader = ExtResource("3_rain")
shader_parameter/rain_intensity = 0.75
shader_parameter/refraction_strength = 0.018
shader_parameter/drop_speed = 0.85
shader_parameter/power_save = false

[sub_resource type="ShaderMaterial" id="ShaderMaterial_glow"]
shader = ExtResource("4_glow")
shader_parameter/glow_color = Color(1, 0.72, 0.36, 1)
shader_parameter/glow_intensity = 0.95
shader_parameter/sway_speed = 1.4
shader_parameter/sway_amplitude = 0.025
shader_parameter/pulse_amplitude = 0.08
shader_parameter/power_save = false

[node name="Main" type="Control"]
layout_mode = 3
anchors_preset = 15
anchor_right = 1.0
anchor_bottom = 1.0
grow_horizontal = 2
grow_vertical = 2
script = ExtResource("1_main")

[node name="CityBackdrop" type="Control" parent="."]
layout_mode = 1
anchors_preset = 15
anchor_right = 1.0
anchor_bottom = 1.0
grow_horizontal = 2
grow_vertical = 2
mouse_filter = 2

[node name="BackdropArt" type="Control" parent="CityBackdrop"]
layout_mode = 1
anchors_preset = 15
anchor_right = 1.0
anchor_bottom = 1.0
grow_horizontal = 2
grow_vertical = 2
mouse_filter = 2
script = ExtResource("2_art")
layer_role = "backdrop"

[node name="GlassFX" type="Control" parent="."]
layout_mode = 1
anchors_preset = 15
anchor_right = 1.0
anchor_bottom = 1.0
grow_horizontal = 2
grow_vertical = 2
mouse_filter = 2

[node name="RainGlassRect" type="ColorRect" parent="GlassFX"]
material = SubResource("ShaderMaterial_rain")
layout_mode = 1
anchors_preset = 15
anchor_right = 1.0
anchor_bottom = 1.0
grow_horizontal = 2
grow_vertical = 2
mouse_filter = 2
color = Color(1, 1, 1, 1)

[node name="Interior" type="Control" parent="."]
layout_mode = 1
anchors_preset = 15
anchor_right = 1.0
anchor_bottom = 1.0
grow_horizontal = 2
grow_vertical = 2
mouse_filter = 2

[node name="InteriorArt" type="Control" parent="Interior"]
layout_mode = 1
anchors_preset = 15
anchor_right = 1.0
anchor_bottom = 1.0
grow_horizontal = 2
grow_vertical = 2
mouse_filter = 2
script = ExtResource("2_art")
layer_role = "interior"

[node name="CatsAndProps" type="Control" parent="."]
layout_mode = 1
anchors_preset = 15
anchor_right = 1.0
anchor_bottom = 1.0
grow_horizontal = 2
grow_vertical = 2
mouse_filter = 2

[node name="PropsArt" type="Control" parent="CatsAndProps"]
layout_mode = 1
anchors_preset = 15
anchor_right = 1.0
anchor_bottom = 1.0
grow_horizontal = 2
grow_vertical = 2
mouse_filter = 2
script = ExtResource("2_art")
layer_role = "cats_and_props"

[node name="WarmLight" type="Control" parent="."]
layout_mode = 1
anchors_preset = 15
anchor_right = 1.0
anchor_bottom = 1.0
grow_horizontal = 2
grow_vertical = 2
mouse_filter = 2

[node name="LampGlowRect" type="ColorRect" parent="WarmLight"]
material = SubResource("ShaderMaterial_glow")
layout_mode = 1
anchors_preset = 15
anchor_right = 1.0
anchor_bottom = 1.0
grow_horizontal = 2
grow_vertical = 2
mouse_filter = 2
color = Color(1, 1, 1, 1)

[node name="UI" type="CanvasLayer" parent="."]
layer = 10

[node name="FloatingHUD" parent="UI" instance=ExtResource("5_hud")]
```

- [ ] **Step 6: 刷新导入缓存并运行全部 GUT 单元测试（全套回归）**

```powershell
$godot = if ($env:GODOT_BIN) { $env:GODOT_BIN } else { "godot" }
& $godot --headless --path "d:\explore\creative-coding\windowseat-brew" --import
& $godot --headless --path "d:\explore\creative-coding\windowseat-brew" -s addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit
```

Expected: ALL PASS（8 个测试文件，22 项测试用例全绿，0 failures，0 errors）。

- [ ] **Step 7: Windows 实机启动与 M1 原型验收**

启动实机窗口：

```powershell
$godot = if ($env:GODOT_BIN) { $env:GODOT_BIN } else { "godot" }
& $godot --path "d:\explore\creative-coding\windowseat-brew"
```

逐项打勾验收（对应 Spec §1.3、§3.3、§5.2）：

- [ ] **透明与穿透**：陪伴条默认贴合主屏任务栏上方；点击窗框左上/右上透明角落，鼠标事件 100% 穿透到底层桌面/浏览器窗口。
- [ ] **三形态切换**：点击悬浮条或系统托盘菜单，在「陪伴条 / 大窗（16:9）/ 贴边小猫（160×120）」间连续切换 5 次，无残影、无假死、大窗关闭穿透。
- [ ] **托盘兜底与置顶切换**：托盘菜单「置顶显示」「重置窗口位置」「退出窗台咖啡馆」全部生效，退出后 `%APPDATA%\Godot\app_userdata\Windowseat Brew\save.json` 已落盘且格式合法。
- [ ] **帧率调度与功耗初测**：按 `F3` 打开调试角标，移开鼠标 3 秒后 `Cap` 从 `60` 回落至 `30`，且空闲时 `Recalcs` 数值保持恒定（零每帧穿透重算）；打开任务管理器观察空闲 3 分钟核显本 CPU < 3%、内存 < 120 MB。
- [ ] **Shader 与省电降级**：拖动雨势滑条观察玻璃折射雨滴变化；勾选「省电模式」后雨滴立即降级为轻量雨丝且吊灯暖光停止摆动，取消勾选恢复。
- [ ] **15 秒市场反馈录屏**：使用 OBS / Xbox Game Bar 录制 15 秒陪伴条雨夜窗景 + 一键展开大窗的实机片段，留作小红书 / B站 / Twitter 测反馈素材。

- [ ] **Step 8: 提交**

```powershell
git add scripts/visual/prototype_art.gd scripts/visual/main_controller.gd scenes/ui/floating_hud.tscn scenes/main.tscn tests/test_main_scene_wiring.gd
git commit -m "feat(m1): assemble 6-layer main scene, procedural storybook prototype and floating HUD"
```
