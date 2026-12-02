class_name DragPreview
extends Control
## 拖着走的那张 Clip。Godot 每帧把这个节点（根）放在鼠标上；里面的卡片（%Card，一个 ClipBlock）不是死死贴着，
## 而是像被手捏着甩：
## - 位置：弹簧跟着鼠标，晚半拍跟上；甩得快拖得远，停下来稍微冲过头再回来。
## - 倾斜：按横向的速度往运动方向歪（往右甩，卡片下半截落在后面），停下来摆一摆回正。转的中心是手捏着的那一点。
## - 拿起来时放大一点、亮起来，影子（%Shadow）落得远一点，像离开了桌面。
## 拖到格子上也一直跟着鼠标（格子只亮一个落点框）；放下去时格子用 card_pose() 让新的 Clip 从这里飞进格子。
## 弹簧按真实的帧间隔算（Engine.time_scale 调速时跟着变快），一帧太长就拆成几步，不会弹飞。

## 位置的弹簧：硬度、阻尼（阻尼比 1 以下会冲过头一点）。
const STIFFNESS := 460.0
const DAMPING := 24.0
## 倾斜：每 1 像素 / 秒的横向速度歪多少（弧度），最多歪多少；回正的弹簧。
const TILT_PER_SPEED := 0.00042
const MAX_TILT := 0.3
const TILT_STIFFNESS := 300.0
const TILT_DAMPING := 14.0
## 鼠标速度的平滑（越大越跟手）。
const SPEED_SMOOTH := 16.0
## 拿起来时放大多少、影子落多远。
const LIFT := 1.07
const SHADOW_OFFSET := Vector2(12, 20)
const MAX_STEP := 1.0 / 120.0

@onready var _card: ClipBlock = %Card
@onready var _shadow: Control = %Shadow

var _grab := Vector2.ZERO
var _clip: ClipData
## 手捏着的那一点现在在哪（画面坐标）、速度。
var _pos := Vector2.ZERO
var _vel := Vector2.ZERO
var _tilt: float = 0.0
var _tilt_vel: float = 0.0
var _mouse_vel := Vector2.ZERO
var _last := Vector2.ZERO
var _started: bool = false
var _lift: float = 1.0


## grab：鼠标离卡片左上角多远（手捏着的那一点）。在 set_drag_preview 之前叫（那时还没进场景树），进了场景树才摆（_ready）。
func setup(clip: ClipData, grab: Vector2) -> void:
	_clip = clip
	_grab = grab
	if is_node_ready():
		_apply()


func _ready() -> void:
	if _clip:
		_apply()


func _apply() -> void:
	for c: Control in [_card, _shadow]:
		c.size = StudioGrid.CELL
		c.pivot_offset = _grab
		c.position = -_grab
	_card.show_clip(_clip)
	_card.flash(0.8, Color(0, 0, 0, 0), 0.5)
	var t: Tween = create_tween()
	t.tween_property(self, "_lift", LIFT, 0.18).from(0.96).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## 拖着的是哪一个 Clip（自测用）。
func clip() -> ClipData:
	return _card.clip if _card else null


func _process(delta: float) -> void:
	var target: Vector2 = global_position
	if not _started:
		_started = true
		_pos = target
		_last = target
	if delta > 0.0:
		var mouse_vel: Vector2 = (target - _last) / delta
		_mouse_vel = _mouse_vel.lerp(mouse_vel, clampf(delta * SPEED_SMOOTH, 0.0, 1.0))
	_last = target
	var left: float = delta
	while left > 0.0:
		var dt: float = minf(left, MAX_STEP)
		left -= dt
		_vel += ((target - _pos) * STIFFNESS - _vel * DAMPING) * dt
		_pos += _vel * dt
		var want: float = clampf(_mouse_vel.x * TILT_PER_SPEED, -MAX_TILT, MAX_TILT)
		_tilt_vel += ((want - _tilt) * TILT_STIFFNESS - _tilt_vel * TILT_DAMPING) * dt
		_tilt += _tilt_vel * dt
	var at: Vector2 = _pos - target - _grab
	_card.position = at
	_card.rotation = _tilt
	_card.scale = Vector2.ONE * _lift
	_shadow.position = at + SHADOW_OFFSET * (_lift - 0.9) / (LIFT - 0.9)
	_shadow.rotation = _tilt
	_shadow.scale = _card.scale


## 卡片现在的样子（画面坐标的中心、角度、大小倍数）：放下去时格子从这里开始飞。
func card_pose() -> Dictionary:
	var center: Vector2 = _card.get_global_transform_with_canvas() * (StudioGrid.CELL * 0.5)
	return {"center": center, "rotation": _card.rotation, "scale": _lift}


## 现在歪了多少（自测用）。
func tilt() -> float:
	return _tilt


## 卡片落后鼠标多远（自测用，画面坐标）。
func lag() -> Vector2:
	return global_position - _pos
