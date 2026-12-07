class_name LiquidOrbController2D
extends Node
## 2D Half-Life: Alyx / Held Potion Orb HUD Controller (`halflife_liquid_orb_2d.crshader`)
##
## Drives `halflife_liquid_orb_2d` inside a 2D SubViewport HUD:
## - Binds the 4-layer orb stack (`back.png`, `liquid_mask.png`, `face.png`, `eyes.png`)
## - Exposes independent `[0.0..1.0]` opacity controls for every layer
## - Runs an unconditionally stable 2nd-order Hooke spring-damper slosh ODE
## - Animates perceptual Oklab swirling when `eat_ingredient()` is called

@export_group("Target Material & Motion Source")
@export var target_material: ShaderMaterial
@export var tracked_node_2d: CanvasItem

@export_group("Orb Texture Stack (Back to Front)")
@export var use_orb_textures: bool = true
@export var back_texture: Texture2D
@export_range(0.0, 1.0) var back_opacity: float = 1.0
@export var liquid_mask_texture: Texture2D
@export_range(0.0, 1.0) var liquid_opacity: float = 1.0
@export var face_texture: Texture2D
@export_range(0.0, 1.0) var face_opacity: float = 1.0
@export var eyes_texture: Texture2D
@export_range(0.0, 1.0) var eyes_opacity: float = 1.0
@export_range(0.0, 1.0) var glass_opacity: float = 0.25

@export_group("Liquid Properties & Physics")
@export_range(0.0, 1.0) var fill_amount: float = 0.38
@export_range(0.0, 1.0) var viscosity: float = 0.22
@export var liquid_color: Color = Color("#10b981")
@export_range(0.1, 2.5) var swirl_strength: float = 0.85
@export var max_tilt_rad: float = 0.85
@export var linear_impulse_scale: float = 0.0045
@export var angular_impulse_scale: float = 1.35
@export var base_mix_rate: float = 0.85

var wobble_tilt: float = 0.0
var wobble_velocity: float = 0.0
var agitation: float = 0.0
var eat_ripple: float = 0.0

var _target_fill: float = 0.38
var _target_viscosity: float = 0.22
var _ingredient_color: Color = Color("#10b981")
var _mix_progress: float = 0.0
var _mixing_active: bool = false

var _has_prev: bool = false
var _prev_pos: Vector2 = Vector2.ZERO
var _prev_rot: float = 0.0
var _prev_vel: Vector2 = Vector2.ZERO
var _prev_omega: float = 0.0


func _ready() -> void:
	_target_fill = fill_amount
	_target_viscosity = viscosity
	_ingredient_color = liquid_color
	sync_textures()
	_push_uniforms()


func sync_textures() -> void:
	if target_material == null:
		return
	target_material.set_shader_parameter("use_orb_textures", use_orb_textures)
	target_material.set_shader_parameter("auto_slosh", 0.0)
	if back_texture != null:
		target_material.set_shader_parameter("back_tex", back_texture)
	if liquid_mask_texture != null:
		target_material.set_shader_parameter("liquid_mask_tex", liquid_mask_texture)
	if face_texture != null:
		target_material.set_shader_parameter("face_tex", face_texture)
	if eyes_texture != null:
		target_material.set_shader_parameter("eyes_tex", eyes_texture)


## Call when the held HUD orb chomps/swallows an ingredient.
func eat_ingredient(
	new_color: Color,
	add_fill: float = 0.12,
	new_viscosity: float = -1.0,
	gulp_impulse: float = 1.0
) -> void:
	if _mixing_active and _mix_progress > 0.0:
		liquid_color = _mix_oklab(liquid_color, _ingredient_color, _mix_progress)
	_ingredient_color = new_color
	_mix_progress = 0.0
	_mixing_active = true
	_target_fill = clampf(_target_fill + add_fill, 0.0, 1.0)
	if new_viscosity >= 0.0:
		_target_viscosity = clampf(new_viscosity, 0.0, 1.0)

	var g := clampf(gulp_impulse, 0.0, 2.0)
	eat_ripple = clampf(eat_ripple + 0.85 * g, 0.0, 1.0)
	agitation = clampf(agitation + 0.65 * g, 0.0, 1.5)
	wobble_velocity += (1.8 if wobble_tilt >= 0.0 else -1.8) * g


## Optional direct impulse hook for FPS player camera bob / mouse look sway!
func apply_hud_sway(linear_accel: Vector2, angular_accel: float = 0.0) -> void:
	var visc_scale := 1.0 - clampf(viscosity, 0.0, 1.0) * 0.55
	var imp := (-linear_accel.x * linear_impulse_scale + angular_accel * angular_impulse_scale) * visc_scale
	wobble_velocity += imp
	var vert_jolt := absf(linear_accel.y) * linear_impulse_scale * 0.35
	agitation = clampf(agitation + absf(imp) * 0.18 + vert_jolt, 0.0, 1.5)


func _process(delta: float) -> void:
	if delta <= 0.0:
		return

	if tracked_node_2d != null:
		var xform := tracked_node_2d.get_global_transform()
		var pos := xform.origin
		var rot := xform.get_rotation()
		if _has_prev:
			var vel := (pos - _prev_pos) / delta
			var omega := (rot - _prev_rot) / delta
			var acc := (vel - _prev_vel) / delta
			var alpha := (omega - _prev_omega) / delta
			apply_hud_sway(
				Vector2(clampf(acc.x, -8000.0, 8000.0), clampf(acc.y, -8000.0, 8000.0)),
				clampf(alpha, -80.0, 80.0)
			)
			_prev_vel = vel
			_prev_omega = omega
		else:
			_has_prev = true
		_prev_pos = pos
		_prev_rot = rot

	var clamped_dt := minf(delta, 0.1)
	var steps := maxi(1, int(ceilf(clamped_dt / (1.0 / 120.0))))
	var sub_dt := clamped_dt / float(steps)
	for _i in range(steps):
		_step_sub(sub_dt)

	_push_uniforms()


func _step_sub(dt: float) -> void:
	var k := minf(1.0, dt * 5.0)
	fill_amount += (_target_fill - fill_amount) * k
	viscosity = clampf(viscosity + (_target_viscosity - viscosity) * k, 0.0, 1.0)

	var omega_0 := lerpf(11.5, 4.5, viscosity)
	var zeta := lerpf(0.11, 0.88, viscosity)
	var spring_acc := -(omega_0 * omega_0) * wobble_tilt - (2.0 * zeta * omega_0) * wobble_velocity
	wobble_velocity += spring_acc * dt
	wobble_tilt += wobble_velocity * dt

	if wobble_tilt > max_tilt_rad:
		wobble_tilt = max_tilt_rad
		wobble_velocity = -absf(wobble_velocity) * 0.35
	elif wobble_tilt < -max_tilt_rad:
		wobble_tilt = -max_tilt_rad
		wobble_velocity = absf(wobble_velocity) * 0.35

	var kinetic := clampf(absf(wobble_velocity) * 0.22 + absf(wobble_tilt) * 0.45, 0.0, 1.5)
	agitation = clampf(maxf(kinetic, agitation * exp(-1.8 * (1.0 + viscosity) * dt)), 0.0, 1.5)
	eat_ripple = clampf(eat_ripple * exp(-2.4 * dt), 0.0, 1.0)

	if _mixing_active:
		var mix_speed := base_mix_rate * (1.15 - viscosity * 0.55) * (1.0 + agitation * 0.45)
		_mix_progress += mix_speed * dt
		if _mix_progress >= 1.0:
			liquid_color = _ingredient_color
			_mix_progress = 0.0
			_mixing_active = false


func _push_uniforms() -> void:
	if target_material == null:
		return
	var eff := _mix_oklab(liquid_color, _ingredient_color, _mix_progress) if _mixing_active else liquid_color
	var shallow := _mix_oklab(eff, Color.WHITE, 0.35)
	var top_c := _mix_oklab(eff, Color.WHITE, 0.55)

	target_material.set_shader_parameter("back_opacity", back_opacity)
	target_material.set_shader_parameter("liquid_opacity", liquid_opacity)
	target_material.set_shader_parameter("face_opacity", face_opacity)
	target_material.set_shader_parameter("eyes_opacity", eyes_opacity)
	target_material.set_shader_parameter("glass_opacity", glass_opacity)

	target_material.set_shader_parameter("fill_amount", fill_amount)
	target_material.set_shader_parameter("wobble_tilt", wobble_tilt)
	target_material.set_shader_parameter("agitation", agitation)
	target_material.set_shader_parameter("eat_ripple", eat_ripple)
	target_material.set_shader_parameter("viscosity", viscosity)
	target_material.set_shader_parameter("liquid_color", liquid_color)
	target_material.set_shader_parameter("shallow_tint", shallow)
	target_material.set_shader_parameter("top_color", top_c)
	target_material.set_shader_parameter("ingredient_color", _ingredient_color)
	target_material.set_shader_parameter("mix_progress", _mix_progress)
	target_material.set_shader_parameter("swirl_strength", swirl_strength)


func _mix_oklab(c1: Color, c2: Color, t: float) -> Color:
	var tc := clampf(t, 0.0, 1.0)
	var la := pow(maxf(0.41222147 * c1.r + 0.53633254 * c1.g + 0.05144599 * c1.b, 0.0), 1.0 / 3.0)
	var ma := pow(maxf(0.21190350 * c1.r + 0.68069955 * c1.g + 0.10739696 * c1.b, 0.0), 1.0 / 3.0)
	var sa := pow(maxf(0.08830246 * c1.r + 0.28171884 * c1.g + 0.62997870 * c1.b, 0.0), 1.0 / 3.0)
	var lb := pow(maxf(0.41222147 * c2.r + 0.53633254 * c2.g + 0.05144599 * c2.b, 0.0), 1.0 / 3.0)
	var mb := pow(maxf(0.21190350 * c2.r + 0.68069955 * c2.g + 0.10739696 * c2.b, 0.0), 1.0 / 3.0)
	var sb := pow(maxf(0.08830246 * c2.r + 0.28171884 * c2.g + 0.62997870 * c2.b, 0.0), 1.0 / 3.0)

	var l_m := lerpf(0.21045426 * la + 0.79361779 * ma - 0.00407205 * sa, 0.21045426 * lb + 0.79361779 * mb - 0.00407205 * sb, tc)
	var a_m := lerpf(1.97799850 * la - 2.42859221 * ma + 0.45059371 * sa, 1.97799850 * lb - 2.42859221 * mb + 0.45059371 * sb, tc)
	var b_m := lerpf(0.02590404 * la + 0.78277177 * ma - 0.80867577 * sa, 0.02590404 * lb + 0.78277177 * mb - 0.80867577 * sb, tc)

	var l_ := l_m + 0.39633778 * a_m + 0.21580376 * b_m
	var m_ := l_m - 0.10556135 * a_m - 0.06385417 * b_m
	var s_ := l_m - 0.08948418 * a_m - 1.29148555 * b_m
	var lc := l_ * l_ * l_
	var mc := m_ * m_ * m_
	var sc := s_ * s_ * s_

	return Color(
		clampf(4.07674166 * lc - 3.30771159 * mc + 0.23096993 * sc, 0.0, 1.0),
		clampf(-1.26843800 * lc + 2.60975740 * mc - 0.34131940 * sc, 0.0, 1.0),
		clampf(-0.00419609 * lc - 0.70341861 * mc + 1.70761470 * sc, 0.0, 1.0),
		lerpf(c1.a, c2.a, tc)
	)
