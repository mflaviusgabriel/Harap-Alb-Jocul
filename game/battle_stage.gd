extends Node2D

const HERO_SHEET := preload("res://assets/sheets/harap-battle.png")
const BEAR_SHEET := preload("res://assets/sheets/bear-battle.png")
const HIDE := preload("res://assets/sheets/piele-battle.webp")
const Timing := preload("res://battle_timing.gd")
const ACTION_FPS := 10.0
const HERO_CELL := Vector2i(360, 348)
const BEAR_CELL := Vector2i(410, 288)
const HERO_HOME := Vector2(323, 453)
const BEAR_HOME := Vector2(902, 453)
const HIDE_LANDING := Vector2(754, 449)
const HERO_ROWS := [&"idle", &"guard", &"recoil", &"throw", &"escape", &"gather"]
const BEAR_ROWS := [&"sleep", &"wake", &"charge", &"turn", &"distract"]
const FRAME_COUNT := 4

var _hero: AnimatedSprite2D
var _bear: AnimatedSprite2D
var _phase := ""
var _reduced := false
var _busy := false
var _effect: StringName
var _progress := 0.0
var _impact_at := Vector2.ZERO


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_hero = _add_actor(HERO_SHEET, HERO_CELL, HERO_ROWS, HERO_HOME)
	_bear = _add_actor(BEAR_SHEET, BEAR_CELL, BEAR_ROWS, BEAR_HOME)
	visible = false


func set_reduced_motion(reduced: bool) -> void:
	_reduced = reduced
	if is_node_ready() and not _busy and visible:
		_pose()


func present(phase: String, phase_art: String) -> void:
	_phase = phase
	visible = not phase.is_empty() and not phase_art.is_empty()
	if visible and not _busy:
		_pose()


func resolve(command: String, reduced: bool, on_contact: Callable) -> void:
	if _busy:
		return
	_busy = true
	_reduced = reduced
	var phase := _phase
	var hero_pose: StringName = &"idle"
	var bear_pose := _bear_pose()
	var hero_end := HERO_HOME
	var bear_end := BEAR_HOME
	_impact_at = Vector2(443, 447)
	match command:
		"observe", "retry":
			_impact_at = BEAR_HOME
		"gather":
			hero_pose = &"gather"
			bear_pose = &"wake"
			hero_end.x += 78
			_impact_at = hero_end + Vector2(44, -8)
			_effect = &"leaves"
		"guard":
			hero_pose = &"guard"
			bear_pose = &"charge"
			bear_end.x -= 374
			_effect = &"dust"
		"throw_hide":
			hero_pose = &"throw"
			bear_pose = &"charge" if phase == "charge" else &"distract"
			bear_end.x -= 306 if phase == "charge" else 54
			_impact_at = HIDE_LANDING
			_effect = &"hide"
		"escape":
			hero_pose = &"escape" if phase == "stagger" else &"recoil"
			hero_end.x -= 515 if phase == "stagger" else 52
			if phase != "stagger":
				bear_pose = &"charge"
				bear_end.x -= 356
			_impact_at = Vector2(326, 446)
			_effect = &"leaves" if phase == "stagger" else &"contact"
	_play(_hero, hero_pose, reduced)
	_play(_bear, bear_pose, reduced)
	if reduced or command == "retry":
		_progress = 0.75
		queue_redraw()
		on_contact.call()
		if _effect != &"" and visible:
			await get_tree().create_timer(0.16).timeout
	else:
		var contact_time := Timing.contact_frame(command) / ACTION_FPS
		var recovery_time := (Timing.frames_for(command) - Timing.contact_frame(command)) / ACTION_FPS
		var movement := create_tween()
		movement.tween_method(_move.bind(hero_end, bear_end), 0.0, 0.72, contact_time)
		movement.tween_callback(on_contact)
		movement.tween_method(_move.bind(hero_end, bear_end), 0.72, 1.0, recovery_time)
		await movement.finished
	_busy = false
	_effect = &""
	_progress = 0.0
	if visible:
		_pose()
	queue_redraw()


func _add_actor(sheet: Texture2D, cell: Vector2i, rows: Array, home: Vector2) -> AnimatedSprite2D:
	var sprite := AnimatedSprite2D.new()
	var frames := SpriteFrames.new()
	for row in rows.size():
		var name: StringName = rows[row]
		frames.add_animation(name)
		frames.set_animation_speed(name, 3.0 if name in [&"idle", &"sleep"] else ACTION_FPS)
		frames.set_animation_loop(name, name in [&"idle", &"sleep", &"escape"])
		for column in FRAME_COUNT:
			var cell_texture := AtlasTexture.new()
			cell_texture.atlas = sheet
			cell_texture.region = Rect2(Vector2i(column, row) * cell, cell)
			cell_texture.filter_clip = true
			frames.add_frame(name, cell_texture)
	sprite.sprite_frames = frames
	sprite.offset.y = -float(cell.y) * 0.5 + 12
	sprite.position = home
	add_child(sprite)
	return sprite


func _pose() -> void:
	_hero.position = HERO_HOME
	_bear.position = BEAR_HOME
	_play(_hero, &"recoil" if _phase == "failed" else &"idle", _reduced or _phase == "failed")
	_play(_bear, _bear_pose(), _reduced or _phase in ["charge", "opening", "stagger", "failed"])
	queue_redraw()


func _bear_pose() -> StringName:
	match _phase:
		"charge", "failed":
			return &"wake"
		"opening":
			return &"turn"
		"stagger":
			return &"distract"
	return &"sleep"


func _play(actor: AnimatedSprite2D, pose: StringName, still: bool) -> void:
	actor.animation = pose
	if still:
		actor.pause()
		actor.set_frame_and_progress(2 if pose in [&"guard", &"recoil", &"throw", &"wake", &"charge", &"turn", &"distract"] else 0, 0.0)
	else:
		actor.set_frame_and_progress(0, 0.0)
		actor.play()


func _move(progress: float, hero_end: Vector2, bear_end: Vector2) -> void:
	_progress = progress
	var reach := smoothstep(0.0, 0.72, progress)
	var settle := smoothstep(0.72, 1.0, progress)
	var return_weight := reach * (1.0 - settle)
	_hero.position = HERO_HOME.lerp(hero_end, smoothstep(0.0, 1.0, progress) if hero_end.x < 0 else return_weight)
	_bear.position = BEAR_HOME.lerp(bear_end, return_weight)
	queue_redraw()


func _draw() -> void:
	if _hero == null or _bear == null:
		return
	draw_set_transform(_hero.position, 0.0, Vector2(1.0, 0.16))
	draw_circle(Vector2.ZERO, 62, Color(0.02, 0.04, 0.03, 0.43), true, -1.0, true)
	draw_set_transform(_bear.position, 0.0, Vector2(1.0, 0.12))
	draw_circle(Vector2.ZERO, 154, Color(0.02, 0.04, 0.03, 0.47), true, -1.0, true)
	draw_set_transform(Vector2.ZERO)
	if _effect == &"hide" and _progress >= 0.39:
		var fly := clampf(inverse_lerp(0.39, 0.72, _progress), 0.0, 1.0)
		var hide_position := Vector2(HERO_HOME.x + 68, 294).lerp(HIDE_LANDING, fly)
		hide_position.y -= sin(fly * PI) * 117.0
		draw_set_transform(hide_position, lerpf(-0.74, TAU, fly))
		draw_texture_rect(HIDE, Rect2(-44, -22, 88, 44), false)
		draw_set_transform(Vector2.ZERO)
	elif _phase == "stagger":
		draw_texture_rect(HIDE, Rect2(HIDE_LANDING - Vector2(44, 22), Vector2(88, 44)), false)
	if _effect in [&"dust", &"leaves", &"contact", &"hide"] and _progress >= 0.45:
		var spread := clampf((_progress - 0.45) / 0.55, 0.0, 1.0)
		var ink := Color("d0a977") if _effect in [&"dust", &"contact"] else Color("bcc071")
		ink.a = 0.64 * (1.0 - spread)
		for index in 6:
			var offset := Vector2(index * 24.0 - 58.0, -float((index * 11) % 36)) * (0.35 + spread)
			if _effect in [&"dust", &"contact"]:
				draw_circle(_impact_at + offset, 6 + spread * 9, ink, true, -1.0, true)
			else:
				draw_line(_impact_at + offset, _impact_at + offset + Vector2(8, -4), ink, 2.8, true)
