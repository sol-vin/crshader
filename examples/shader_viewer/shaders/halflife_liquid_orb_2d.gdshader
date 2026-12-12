shader_type canvas_item;

struct OrbOptics {
	float absorption;
	float glow;
	float rim_pow;
	float spec_str;
};

group_uniforms Orb_Texture_Stack_Back_to_Front;
/** Use assigned `back_tex`, `liquid_mask_tex`, `face_tex`, and `eyes_tex` textures */
uniform bool use_orb_textures = false;
/** 1. Back layer (`potion_orb/back.png`): inner cavity wall behind the liquid */
uniform sampler2D back_tex : source_color, hint_default_transparent, filter_nearest;
/** Opacity of `back.png` backdrop layer */
uniform float back_opacity : hint_range(0.0, 1.0) = 1.0;
/** 2. Liquid mask (`potion_orb/liquid_mask.png`): Red/Alpha = internal liquid cavity */
uniform sampler2D liquid_mask_tex : hint_default_transparent, filter_nearest;
/** Opacity of the internal sloshing liquid layer */
uniform float liquid_opacity : hint_range(0.0, 1.0) = 1.0;
/** 3. Face/body layer (`potion_orb/face.png`): sits between liquid_mask and eyes; transparent mouth hole reveals raw liquid! */
uniform sampler2D face_tex : source_color, hint_default_transparent, filter_nearest;
/** Opacity of `face.png` middle layer (1.0 = solid skin outside mouth, < 1.0 = translucent orb body) */
uniform float face_opacity : hint_range(0.0, 1.0) = 1.0;
/** 4. Eyes layer (`potion_orb/eyes.png`): rendered in front of `face.png` */
uniform sampler2D eyes_tex : source_color, hint_default_transparent, filter_nearest;
/** Opacity of `eyes.png` top layer */
uniform float eyes_opacity : hint_range(0.0, 1.0) = 1.0;
/** Optional outer glass rim/specular opacity (0 = pure flat cel art, masked out inside open mouth) */
uniform float glass_opacity : hint_range(0.0, 1.0) = 0.25;
group_uniforms Cavity_Calibration_Procedural_Preview;
/** UV center of the liquid cavity (calibrated to `potion_orb/liquid_mask.png` [0.505, 0.460]) */
uniform vec2 cavity_center = vec2(0.505, 0.460);
/** Half-height / radius of the liquid cavity in UV space (`liquid_mask.png` = 0.285) */
uniform float cavity_radius : hint_range(0.10, 0.48) = 0.285;
/** Procedural mouth opening when `use_orb_textures` is false (preview mode) */
uniform float mouth_open : hint_range(0.0, 1.0) = 0.62;
/** Procedural preview colors matching `potion_orb` palette when no textures are bound */
uniform vec4 preview_back_color : source_color = vec4(0.4549, 0.6784, 0.7333, 1.0);
uniform vec4 preview_face_color : source_color = vec4(0.1961, 0.3255, 0.3725, 1.0);
group_uniforms Liquid_Ingredient_Mixing;
/** Normalized fill level inside the cavity (0.38 cuts right across `face.png`'s open mouth!) */
uniform float fill_amount : hint_range(0.0, 1.0) = 0.38;
/** Deep core potion color */
uniform vec4 liquid_color : source_color = vec4(0.0627, 0.7255, 0.5059, 1.0);
/** Translucent shallow / edge tint */
uniform vec4 shallow_tint : source_color = vec4(0.4314, 0.9059, 0.7176, 1.0);
/** Newly eaten ingredient color swirling into the orb */
uniform vec4 ingredient_color : source_color = vec4(0.9569, 0.2471, 0.3686, 1.0);
/** Ingredient mixing progress (0 = pure liquid_color, 0.5 = active vortex swirl, 1 = fully mixed) */
uniform float mix_progress : hint_range(0.0, 1.0) = 0.35;
/** Vortex twist intensity while mixing eaten ingredients */
uniform float swirl_strength : hint_range(0.0, 2.5) = 0.85;
/** Fluid viscosity (0 = thin fizzy potion, 1 = heavy viscous sludge) */
uniform float viscosity : hint_range(0.0, 1.0) = 0.22;
/** Beer-Lambert optical absorption across cavity chord thickness */
uniform float absorption_density : hint_range(0.1, 5.0) = 1.65;
/** Magical bioluminescent inner radiance */
uniform float inner_glow : hint_range(0.0, 3.0) = 0.32;
group_uniforms Slosh_Meniscus_Bubbles;
/** Rotational horizon tilt in radians driven by 2D spring-damper controller */
uniform float wobble_tilt : hint_range(-1.2, 1.2) = 0.0;
/** Extra manual container tilt offset in radians */
uniform float container_tilt : hint_range(-3.14159, 3.14159) = 0.0;
/** Kinetic slosh agitation (boosts surface ruffle, foam churn, and bubble fizz) */
uniform float agitation : hint_range(0.0, 1.5) = 0.30;
/** Radial gulp ripple impulse triggered when eating an ingredient */
uniform float eat_ripple : hint_range(0.0, 1.0) = 0.0;
/** Standalone idle slosh preview (set to 0.0 when driven by LiquidOrbController2D) */
uniform float auto_slosh : hint_range(0.0, 1.0) = 0.35;
/** Slosh wave spatial frequency */
uniform float wave_frequency : hint_range(2.0, 28.0) = 12.0;
/** Slosh wave base amplitude */
uniform float wave_amplitude : hint_range(0.0, 0.08) = 0.018;
/** Camera pitch foreshortening of the faux-3D elliptical top liquid cross-section */
uniform float perspective_tilt : hint_range(0.02, 0.45) = 0.18;
/** Top liquid cross-section surface color (replaces 3D backface / stencil cap) */
uniform vec4 top_color : source_color = vec4(0.6549, 0.9529, 0.8157, 1.0);
/** Meniscus & surface froth rim color */
uniform vec4 foam_color : source_color = vec4(0.9255, 0.9922, 0.9608, 1.0);
/** Width of the meniscus / top-cap foam band */
uniform float foam_width : hint_range(0.001, 0.06) = 0.013;
/** Capillary upward curve height where liquid meets inner cavity walls */
uniform float meniscus_height : hint_range(0.0, 0.08) = 0.022;
/** Cellular bubble grid scale */
uniform float bubble_scale : hint_range(4.0, 36.0) = 14.0;
/** Rising carbonation bubble intensity */
uniform float bubble_amount : hint_range(0.0, 1.5) = 0.72;
group_uniforms Glass_Optics;
/** Outer Fresnel rim highlight tint */
uniform vec4 rim_color : source_color = vec4(0.7294, 0.902, 0.9922, 1.0);
/** Fresnel rim falloff exponent */
uniform float rim_power : hint_range(0.5, 8.0) = 2.8;
/** Specular glass highlight intensity */
uniform float glass_specular : hint_range(0.0, 2.0) = 0.55;
group_uniforms Debug;
/** Live visual variable inspector (stripped automatically in --release) */
uniform int debug_view : hint_enum("Off", "cavity_mask_field", "liquid_horizon", "ingredient_swirl", "NaN_Inf_Detector") = 0;
group_uniforms;

varying vec2 v_gravity_up;

vec2 liquid2d_gravity_up(mat4 m_mat, float tilt_offset) {
	vec2 raw_x = (m_mat * vec4(1.0, 0.0, 0.0, 0.0)).xy;
	vec2 raw_y = (m_mat * vec4(0.0, 1.0, 0.0, 0.0)).xy;
	vec2 x_axis = (raw_x / max(length(raw_x), 0.0001));
	vec2 y_axis = (raw_y / max(length(raw_y), 0.0001));
	vec2 base_up_raw = vec2(-x_axis.y, y_axis.y);
	vec2 base_up = (base_up_raw / max(length(base_up_raw), 0.0001));
	float s = sin(tilt_offset);
	float c = cos(tilt_offset);
	return vec2(((base_up.x * c) - (base_up.y * s)), ((base_up.x * s) + (base_up.y * c)));
}

vec2 liquid2d_rotate_dir(vec2 in_dir, float rot_angle) {
	float s = sin(rot_angle);
	float c = cos(rot_angle);
	vec2 rot = vec2(((in_dir.x * c) - (in_dir.y * s)), ((in_dir.x * s) + (in_dir.y * c)));
	return (rot / max(length(rot), 0.0001));
}

float sdf2d_circle(vec2 p, float radius) {
	return (length(p) - radius);
}

float liquid2d_mask_sample(sampler2D m_tex, vec2 sample_uv) {
	vec2 uv_c = clamp(sample_uv, vec2(0.0, 0.0), vec2(1.0, 1.0));
	vec4 s = texture(m_tex, uv_c);
	float in_bounds = (((step(0.0, sample_uv.x) * step(sample_uv.x, 1.0)) * step(0.0, sample_uv.y)) * step(sample_uv.y, 1.0));
	return (max(s.r, s.a) * in_bounds);
}

vec3 liquid2d_mask_wall_probe(sampler2D m_tex, vec2 sample_uv, vec2 r_dir, float max_rad) {
	float r = max(max_rad, 0.02);
	float d1 = (r * 0.22);
	float d2 = (r * 0.52);
	float d3 = (r * 0.88);
	float ml1 = liquid2d_mask_sample(m_tex, (sample_uv - (r_dir * d1)));
	float ml2 = liquid2d_mask_sample(m_tex, (sample_uv - (r_dir * d2)));
	float ml3 = liquid2d_mask_sample(m_tex, (sample_uv - (r_dir * d3)));
	float mr1 = liquid2d_mask_sample(m_tex, (sample_uv + (r_dir * d1)));
	float mr2 = liquid2d_mask_sample(m_tex, (sample_uv + (r_dir * d2)));
	float mr3 = liquid2d_mask_sample(m_tex, (sample_uv + (r_dir * d3)));
	float open_l = (((ml1 + ml2) + ml3) * 0.33333334);
	float open_r = (((mr1 + mr2) + mr3) * 0.33333334);
	float x_n = clamp((open_l - open_r), -1.0, 1.0);
	float est_hw = (clamp(((open_l + open_r) * 0.56), 0.02, 1.0) * r);
	float w_prox = clamp((1.0 - (min(open_l, open_r) * 1.45)), 0.0, 1.0);
	return vec3(x_n, est_hw, w_prox);
}

float liquid2d_horizon_height(vec2 pt, vec2 up_vec, float f_amt, float c_rad) {
	float f = clamp(f_amt, 0.0, 1.0);
	float span = (max(c_rad, 0.01) * 1.08);
	float fill_offset = mix(-span, span, f);
	return (dot(pt, up_vec) - fill_offset);
}

float liquid2d_slosh_wave(float x_coord, float t_sec, float agit_val, float visc_val, float w_freq, float w_amp) {
	float visc = clamp(visc_val, 0.0, 1.0);
	float agit = clamp(agit_val, 0.0, 1.5);
	float visc_damp = mix(1.0, 0.30, visc);
	float spd = mix(4.2, 1.35, visc);
	float eff_amp = ((w_amp * visc_damp) * (0.22 + (agit * 1.35)));
	float w1 = sin(((x_coord * w_freq) + (t_sec * spd)));
	float w2 = (cos(((x_coord * (w_freq * 1.73)) - (t_sec * (spd * 1.37)))) * 0.45);
	float w3 = (sin(((x_coord * (w_freq * 2.91)) + (t_sec * (spd * 2.15)))) * (0.22 * clamp(agit, 0.0, 1.0)));
	return (((w1 + w2) + w3) * eff_amp);
}

float liquid2d_meniscus_offset(float w_prox, float m_height, float m_power) {
	float w = clamp(w_prox, 0.0, 1.0);
	return (pow(w, max(m_power, 0.5)) * m_height);
}

float liquid2d_top_cap_sdf(float x_coord, float h_dist, float h_width, float persp_tilt) {
	float res_d = 1.0;
	float rx;
	float ry;
	vec2 q;
	if ((h_width > 0.003)) {
		rx = max(h_width, 0.003);
		ry = max((rx * clamp(persp_tilt, 0.015, 0.65)), 0.0015);
		q = vec2((x_coord / rx), (h_dist / ry));
		res_d = ((length(q) - 1.0) * ry);
	}
	return res_d;
}

float liquid2d_vortex_swirl(vec2 s_grav, float t_sec, float mix_prog, float swirl_str) {
	float prog = clamp(mix_prog, 0.0, 1.0);
	float swirl_out = 0.0;
	float r;
	float angle;
	float envelope;
	float twist;
	float spiral;
	float ribbon_a;
	float ribbon_b;
	float pattern;
	float softness;
	float threshold;
	if ((prog >= 0.999)) {
		swirl_out = 1.0;
	} else if ((prog > 0.001)) {
		r = length(s_grav);
		angle = atan(s_grav.y, s_grav.x);
		envelope = sin((prog * 3.14159265));
		twist = ((swirl_str * (1.2 + (envelope * 3.8))) * exp((-r * 2.6)));
		spiral = (((angle + twist) - (t_sec * (1.8 + (swirl_str * 1.6)))) + (r * 9.5));
		ribbon_a = ((sin(((spiral * 2.0) + (sin(((r * 14.0) - (t_sec * 2.3))) * 1.4))) * 0.5) + 0.5);
		ribbon_b = ((cos((((spiral * 3.0) - (r * 11.0)) + (t_sec * 1.7))) * 0.5) + 0.5);
		pattern = clamp(((ribbon_a * 0.68) + (ribbon_b * 0.32)), 0.0, 1.0);
		softness = mix(0.14, 0.46, prog);
		threshold = mix(1.08, -0.12, prog);
		swirl_out = smoothstep((threshold - softness), (threshold + softness), pattern);
	}
	return swirl_out;
}

vec3 liquid2d_mix_oklab(vec3 col_a, vec3 col_b, float mix_t) {
	float tc = clamp(mix_t, 0.0, 1.0);
	vec3 a = max(col_a, vec3(0.0, 0.0, 0.0));
	vec3 b = max(col_b, vec3(0.0, 0.0, 0.0));
	float la = pow(max((((0.41222147 * a.r) + (0.53633254 * a.g)) + (0.05144599 * a.b)), 0.0), 0.33333334);
	float ma = pow(max((((0.21190350 * a.r) + (0.68069955 * a.g)) + (0.10739696 * a.b)), 0.0), 0.33333334);
	float sa = pow(max((((0.08830246 * a.r) + (0.28171884 * a.g)) + (0.62997870 * a.b)), 0.0), 0.33333334);
	vec3 lab_a = vec3((((0.21045426 * la) + (0.79361779 * ma)) - (0.00407205 * sa)), (((1.97799850 * la) - (2.42859221 * ma)) + (0.45059371 * sa)), (((0.02590404 * la) + (0.78277177 * ma)) - (0.80867577 * sa)));
	float lb = pow(max((((0.41222147 * b.r) + (0.53633254 * b.g)) + (0.05144599 * b.b)), 0.0), 0.33333334);
	float mb = pow(max((((0.21190350 * b.r) + (0.68069955 * b.g)) + (0.10739696 * b.b)), 0.0), 0.33333334);
	float sb = pow(max((((0.08830246 * b.r) + (0.28171884 * b.g)) + (0.62997870 * b.b)), 0.0), 0.33333334);
	vec3 lab_b = vec3((((0.21045426 * lb) + (0.79361779 * mb)) - (0.00407205 * sb)), (((1.97799850 * lb) - (2.42859221 * mb)) + (0.45059371 * sb)), (((0.02590404 * lb) + (0.78277177 * mb)) - (0.80867577 * sb)));
	vec3 lab = mix(lab_a, lab_b, tc);
	float l_ = ((lab.x + (0.39633778 * lab.y)) + (0.21580376 * lab.z));
	float m_ = ((lab.x - (0.10556135 * lab.y)) - (0.06385417 * lab.z));
	float s_ = ((lab.x - (0.08948418 * lab.y)) - (1.29148555 * lab.z));
	float lc = ((l_ * l_) * l_);
	float mc = ((m_ * m_) * m_);
	float sc = ((s_ * s_) * s_);
	vec3 out_rgb = vec3((((4.07674166 * lc) - (3.30771159 * mc)) + (0.23096993 * sc)), (((-1.26843800 * lc) + (2.60975740 * mc)) - (0.34131940 * sc)), (((-0.00419609 * lc) - (0.70341861 * mc)) + (1.70761470 * sc)));
	return max(out_rgb, vec3(0.0, 0.0, 0.0));
}

vec3 liquid2d_sphere_normal(vec2 n_xy, float rip_slope) {
	float len_xy = length(n_xy);
	vec2 clamped_xy = (n_xy * min(1.0, (0.98 / max(len_xy, 0.98))));
	float z = sqrt(max((1.0 - dot(clamped_xy, clamped_xy)), 0.03));
	return normalize(vec3((clamped_xy.x + rip_slope), (clamped_xy.y + (rip_slope * 0.35)), z));
}

vec3 OrbOptics_shade_liquid(OrbOptics _self, vec3 core_col, vec3 shallow_col, vec3 n_vec) {
	float chord_thickness = clamp(n_vec.z, 0.05, 1.0);
	float beer_factor = (1.0 - exp(((-_self.absorption * chord_thickness) * 2.2)));
	vec3 absorbed = mix(shallow_col, core_col, clamp(beer_factor, 0.0, 1.0));
	float sub_fresnel = pow(clamp((1.0 - chord_thickness), 0.0, 1.0), 2.2);
	vec3 lit = mix(absorbed, (shallow_col * 1.25), (sub_fresnel * 0.40));
	return (lit * (1.0 + (_self.glow * chord_thickness)));
}

vec2 liquid2d_hash22(vec2 h_pt) {
	vec3 p3 = fract((vec3(h_pt.x, h_pt.y, h_pt.x) * vec3(0.1031, 0.1030, 0.0973)));
	p3 += dot(p3, (p3.yzx + 33.33));
	return fract(((p3.xx + p3.yz) * p3.zy));
}

float liquid2d_bubble_layer_fizz(vec2 b_pt, float b_time, float b_grid, float rise_spd, float b_rad, float agit_val, float visc_val) {
	vec2 uv_b = vec2((b_pt.x * b_grid), ((b_pt.y - (b_time * rise_spd)) * b_grid));
	vec2 cell = floor(uv_b);
	vec2 f = (fract(uv_b) - vec2(0.5, 0.5));
	vec2 rnd = liquid2d_hash22(cell);
	float r_cell = (b_rad * mix(0.48, 1.0, rnd.y));
	float margin = max((0.46 - r_cell), 0.05);
	float wobble_amp = min(mix(0.11, 0.04, clamp(visc_val, 0.0, 1.0)), (margin * 0.45));
	float wobble = (sin(((b_time * 2.8) + (rnd.x * 6.2831853))) * wobble_amp);
	float jitter_span = max(((margin - wobble_amp) * 2.0), 0.06);
	vec2 center = (((rnd - vec2(0.5, 0.5)) * jitter_span) + vec2(wobble, 0.0));
	float dist = length((f - center));
	float shell = smoothstep(r_cell, (r_cell * 0.60), dist);
	float hollow = (smoothstep((r_cell * 0.72), (r_cell * 0.15), dist) * 0.55);
	float thresh = mix(0.42, 0.16, clamp((agit_val / 1.2), 0.0, 1.0));
	float active = smoothstep((thresh - 0.08), (thresh + 0.08), rnd.x);
	return (clamp((shell - hollow), 0.0, 1.0) * active);
}

float liquid2d_bubbles(vec2 b_grav, float t_sec, float b_freq, float b_spd, float agit_val, float visc_val) {
	float visc = clamp(visc_val, 0.0, 1.0);
	float agit = clamp(agit_val, 0.0, 1.5);
	float b1 = liquid2d_bubble_layer_fizz(b_grav, t_sec, max(b_freq, 2.0), b_spd, 0.24, agit, visc);
	float b2 = (liquid2d_bubble_layer_fizz((b_grav + vec2(0.37, 0.71)), t_sec, max((b_freq * 1.85), 4.0), (b_spd * 1.35), 0.19, agit, visc) * 0.7);
	return (clamp((b1 + b2), 0.0, 1.0) * clamp((0.42 + (agit * 0.68)), 0.0, 1.25));
}

vec4 liquid2d_layer_over(vec4 dst_col, vec3 src_rgb, float src_alpha) {
	float sa = clamp(src_alpha, 0.0, 1.0);
	float out_a = (sa + (dst_col.a * (1.0 - sa)));
	vec4 out_col = vec4(dst_col.rgb, 0.0);
	vec3 out_rgb;
	if ((out_a > 0.0001)) {
		out_rgb = (((src_rgb * sa) + ((dst_col.rgb * dst_col.a) * (1.0 - sa))) / out_a);
		out_col = vec4(out_rgb, out_a);
	}
	return out_col;
}

float sdf_fill(float d) {
	float aa = max(fwidth(d), 0.0005);
	return (1.0 - smoothstep(-aa, aa, d));
}

vec3 OrbOptics_glass_sheen(OrbOptics _self, vec3 n_vec, vec3 rim_col) {
	float ndotv = clamp(n_vec.z, 0.0, 1.0);
	float fresnel_rim = pow((1.0 - ndotv), max(_self.rim_pow, 0.5));
	vec3 light_dir = normalize(vec3(-0.48, 0.58, 0.66));
	vec3 half_dir = normalize((light_dir + vec3(0.0, 0.0, 1.0)));
	float spec_lobe = (pow(clamp(dot(n_vec, half_dir), 0.0, 1.0), 38.0) * _self.spec_str);
	return ((rim_col * fresnel_rim) + (vec3(1.0, 1.0, 1.0) * spec_lobe));
}

void vertex() {
	v_gravity_up = liquid2d_gravity_up(MODEL_MATRIX, container_tilt);
}

void fragment() {
	float _cr_dbg_1 = 0.0;
	float _cr_dbg_2 = 0.0;
	float _cr_dbg_3 = 0.0;
	float duv_x = length(vec2(dFdx(UV.x), dFdy(UV.x)));
	float duv_y = length(vec2(dFdx(UV.y), dFdy(UV.y)));
	float ui_aspect = ((((duv_x > 0.000001) && (duv_y > 0.000001))) ? ((duv_y / duv_x)) : (1.3597));
	vec2 p = vec2(((UV.x - cavity_center.x) * ui_aspect), (cavity_center.y - UV.y));
	float idle_tilt = ((sin((TIME * 1.65)) * 0.13) * auto_slosh);
	vec2 up_dir = liquid2d_rotate_dir(v_gravity_up, (wobble_tilt + idle_tilt));
	vec2 right_dir = vec2(up_dir.y, -up_dir.x);
	vec2 uv_right = vec2((right_dir.x / max(ui_aspect, 0.001)), -right_dir.y);
	vec2 p_grav = vec2(dot(p, right_dir), dot(p, up_dir));
	vec4 back_sample = vec4(0.0, 0.0, 0.0, 0.0);
	float cavity_alpha = 0.0;
	float outer_orb_alpha = 0.0;
	float top_half_w = cavity_radius;
	float wall_prox = 0.0;
	vec2 norm_xy = vec2(0.0, 0.0);
	float r_outer = (cavity_radius * 1.14);
	float d_outer_sdf = sdf2d_circle(p, r_outer);
	float d_inner_sdf = sdf2d_circle(p, cavity_radius);
	float aa_sdf = max(fwidth(d_inner_sdf), 0.0015);
	float fill_clamped = clamp(fill_amount, 0.0, 1.0);
	float fill_y = mix((-cavity_radius * 1.08), (cavity_radius * 1.08), fill_clamped);
	float clamped_fy = clamp(fill_y, -cavity_radius, cavity_radius);
	float sdf_top_hw = sqrt(max(((cavity_radius * cavity_radius) - (clamped_fy * clamped_fy)), 0.0));
	float fill_norm_centered = ((fill_clamped * 2.0) - 1.0);
	float mask_top_hw = (((cavity_radius * ui_aspect) * 1.06) * sqrt(max((1.0 - ((fill_norm_centered * fill_norm_centered) * 0.68)), 0.30)));
	float sdf_wall_prox = clamp((1.0 - (-d_inner_sdf / max((cavity_radius * 0.35), 0.01))), 0.0, 1.0);
	float raw_h;
	vec3 probe_h;
	if (use_orb_textures) {
		back_sample = texture(back_tex, UV);
		raw_h = liquid2d_mask_sample(liquid_mask_tex, UV);
		cavity_alpha = step(0.5, raw_h);
		probe_h = liquid2d_mask_wall_probe(liquid_mask_tex, UV, uv_right, cavity_radius);
		top_half_w = mask_top_hw;
		wall_prox = probe_h.z;
		norm_xy = vec2(probe_h.x, clamp((-p_grav.y / max(cavity_radius, 0.02)), -1.0, 1.0));
		outer_orb_alpha = max(back_sample.a, cavity_alpha);
	} else {
		cavity_alpha = (1.0 - smoothstep(-aa_sdf, aa_sdf, d_inner_sdf));
		outer_orb_alpha = (1.0 - smoothstep(-aa_sdf, aa_sdf, d_outer_sdf));
		back_sample = vec4(preview_back_color.rgb, outer_orb_alpha);
		top_half_w = sdf_top_hw;
		wall_prox = sdf_wall_prox;
		norm_xy = (p / max(r_outer, 0.02));
	}
	_cr_dbg_1 = cavity_alpha;
	vec4 comp = vec4(back_sample.rgb, (back_sample.a * back_opacity));
	float eff_agit = clamp(((agitation + (auto_slosh * 0.32)) + (eat_ripple * 0.85)), 0.0, 1.5);
	float h_plane = liquid2d_horizon_height(p, up_dir, fill_clamped, cavity_radius);
	float slosh_w = liquid2d_slosh_wave(p_grav.x, TIME, eff_agit, viscosity, wave_frequency, wave_amplitude);
	float gulp_ring = ((sin(((length(p) * 30.0) - (TIME * 9.5))) * exp((-length(p) * 3.8))) * (eat_ripple * 0.026));
	float meniscus_up = liquid2d_meniscus_offset(wall_prox, meniscus_height, 2.3);
	float h_surf = (((h_plane - slosh_w) - gulp_ring) - meniscus_up);
	float aa_surf = max(fwidth(h_surf), 0.0015);
	float body_mask = ((1.0 - smoothstep(-aa_surf, aa_surf, h_surf)) * cavity_alpha);
	float has_surface = (step(0.008, fill_clamped) * step(fill_clamped, 0.992));
	float top_d = liquid2d_top_cap_sdf(p_grav.x, (h_plane - ((slosh_w + gulp_ring) * 0.65)), top_half_w, perspective_tilt);
	float aa_top = max(fwidth(top_d), 0.0015);
	float top_cap_mask = (((1.0 - smoothstep(-aa_top, aa_top, top_d)) * cavity_alpha) * has_surface);
	_cr_dbg_2 = -h_surf;
	float swirl_factor = liquid2d_vortex_swirl(p_grav, TIME, mix_progress, (swirl_strength + (eff_agit * 0.45)));
	_cr_dbg_3 = swirl_factor;
	vec3 mixed_core = liquid2d_mix_oklab(liquid_color.rgb, ingredient_color.rgb, swirl_factor);
	vec3 mixed_shallow = liquid2d_mix_oklab(shallow_tint.rgb, min(((ingredient_color.rgb * 1.32) + vec3(0.08, 0.08, 0.08)), vec3(1.0, 1.0, 1.0)), swirl_factor);
	vec3 mixed_top = liquid2d_mix_oklab(top_color.rgb, min(((ingredient_color.rgb * 1.45) + vec3(0.15, 0.15, 0.15)), vec3(1.0, 1.0, 1.0)), (swirl_factor * 0.85));
	vec3 n_sphere = liquid2d_sphere_normal(norm_xy, (slosh_w * 5.5));
	OrbOptics optics = OrbOptics(absorption_density, inner_glow, rim_power, glass_specular);
	vec3 body_rgb = OrbOptics_shade_liquid(optics, mixed_core, mixed_shallow, n_sphere);
	float depth_below = clamp((-h_surf / max((cavity_radius * 2.0), 0.05)), 0.0, 1.0);
	body_rgb = mix((mixed_shallow * (1.0 + (inner_glow * 0.40))), body_rgb, clamp((depth_below * 1.35), 0.0, 1.0));
	float bub = liquid2d_bubbles(p_grav, TIME, bubble_scale, 0.24, eff_agit, viscosity);
	float sub_fade = smoothstep(0.0, 0.045, -h_surf);
	body_rgb = ((body_rgb + (mixed_shallow * (((bub * bubble_amount) * sub_fade) * 0.72))) + (foam_color.rgb * (((bub * bubble_amount) * sub_fade) * 0.28)));
	float cap_shade = (0.90 + ((0.10 * sin(((p_grav.x * 18.0) + (TIME * 3.2)))) * clamp(eff_agit, 0.0, 1.0)));
	vec3 raw_liquid_rgb = mix(body_rgb, (mixed_top * cap_shade), (top_cap_mask * 0.88));
	float horizon_foam = (((1.0 - smoothstep(0.0, max(foam_width, (aa_surf * 1.5)), abs(h_surf))) * cavity_alpha) * has_surface);
	float cap_foam = (((1.0 - smoothstep(0.0, max((foam_width * 0.8), (aa_top * 1.5)), abs(top_d))) * cavity_alpha) * has_surface);
	float foam_band = clamp((max(horizon_foam, (cap_foam * 0.85)) * (0.72 + (eff_agit * 0.45))), 0.0, 1.0);
	raw_liquid_rgb = mix(raw_liquid_rgb, foam_color.rgb, (foam_band * foam_color.a));
	float raw_liquid_cov = (clamp(max(body_mask, top_cap_mask), 0.0, 1.0) * liquid_opacity);
	comp = liquid2d_layer_over(comp, raw_liquid_rgb, raw_liquid_cov);
	float mouth_hole_mask = 0.0;
	vec3 face_rgb = preview_face_color.rgb;
	float face_a = 0.0;
	vec4 f_sample;
	float chomp_open;
	vec2 mouth_center;
	vec2 mouth_half;
	vec2 q_mouth;
	float d_mouth;
	float aa_mouth;
	float open_gate;
	if (use_orb_textures) {
		f_sample = texture(face_tex, UV);
		face_rgb = f_sample.rgb;
		face_a = f_sample.a;
		mouth_hole_mask = (clamp((1.0 - f_sample.a), 0.0, 1.0) * cavity_alpha);
	} else {
		chomp_open = clamp(((mouth_open + ((sin((TIME * 2.2)) * 0.08) * auto_slosh)) + (eat_ripple * 0.35)), 0.0, 1.0);
		mouth_center = vec2((cavity_radius * 0.24), (-cavity_radius * 0.36));
		mouth_half = vec2((cavity_radius * (0.22 + (0.34 * chomp_open))), max(((cavity_radius * 0.28) * chomp_open), 0.004));
		q_mouth = ((p - mouth_center) / max(mouth_half, vec2(0.004, 0.004)));
		d_mouth = ((length(q_mouth) - 1.0) * min(mouth_half.x, mouth_half.y));
		aa_mouth = max(fwidth(d_mouth), 0.0015);
		open_gate = smoothstep(0.02, 0.08, chomp_open);
		mouth_hole_mask = (((1.0 - smoothstep(-aa_mouth, aa_mouth, d_mouth)) * open_gate) * cavity_alpha);
		face_a = (outer_orb_alpha * (1.0 - mouth_hole_mask));
		face_rgb = preview_face_color.rgb;
	}
	comp = liquid2d_layer_over(comp, face_rgb, (face_a * face_opacity));
	vec3 eyes_rgb = vec3(1.0, 0.976, 0.894);
	float eyes_a = 0.0;
	vec4 e_sample;
	vec2 eye_look;
	float d_eye_l;
	float d_eye_r;
	float d_pup_l;
	float d_pup_r;
	float sclera;
	float pupils;
	if (use_orb_textures) {
		e_sample = texture(eyes_tex, UV);
		eyes_rgb = e_sample.rgb;
		eyes_a = e_sample.a;
	} else {
		eye_look = vec2((-up_dir.x * 0.02), 0.0);
		d_eye_l = sdf2d_circle(((p - vec2((-cavity_radius * 0.56), (cavity_radius * 0.08))) - eye_look), (cavity_radius * 0.14));
		d_eye_r = sdf2d_circle(((p - vec2((cavity_radius * 0.42), (cavity_radius * 0.22))) - eye_look), (cavity_radius * 0.13));
		d_pup_l = sdf2d_circle(((p - vec2((-cavity_radius * 0.62), (cavity_radius * 0.04))) - (eye_look * 1.3)), (cavity_radius * 0.055));
		d_pup_r = sdf2d_circle(((p - vec2((cavity_radius * 0.44), (cavity_radius * 0.18))) - (eye_look * 1.3)), (cavity_radius * 0.055));
		sclera = (sdf_fill(min(d_eye_l, d_eye_r)) * outer_orb_alpha);
		pupils = (sdf_fill(min(d_pup_l, d_pup_r)) * outer_orb_alpha);
		eyes_rgb = mix(vec3(1.0, 0.976, 0.894), vec3(0.05, 0.03, 0.05), pupils);
		eyes_a = sclera;
	}
	comp = liquid2d_layer_over(comp, eyes_rgb, (eyes_a * eyes_opacity));
	float glass_mask = ((outer_orb_alpha * (1.0 - mouth_hole_mask)) * glass_opacity);
	vec3 sheen_rgb = OrbOptics_glass_sheen(optics, n_sphere, rim_color.rgb);
	vec3 out_rgb = (comp.rgb + ((sheen_rgb * glass_mask) * comp.a));
	COLOR = vec4(out_rgb, (comp.a * COLOR.a));
	vec2 _cr_px;
	vec3 _cr_chk;
	vec3 _cr_dbg_rgb;
	vec3 _cr_ref;
	float _cr_luma;
	if ((debug_view > 0)) {
		_cr_px = FRAGCOORD.xy;
		_cr_chk = (((mod((floor((_cr_px.x * 0.125)) + floor((_cr_px.y * 0.125))), 2.0) < 0.5)) ? (vec3(1.0, 0.0, 1.0)) : (vec3(0.12, 0.0, 0.12)));
		_cr_dbg_rgb = vec3(0.0, 0.0, 0.0);
		if ((debug_view == 1)) {
			if ((isnan(_cr_dbg_1) || isinf(_cr_dbg_1))) {
				_cr_dbg_rgb = _cr_chk;
			} else if ((_cr_dbg_1 < 0.0)) {
				_cr_dbg_rgb = mix(vec3(0.05, 0.18, 0.48), vec3(0.0, 0.72, 1.0), clamp(-_cr_dbg_1, 0.0, 1.0));
			} else if ((_cr_dbg_1 > 1.0)) {
				_cr_dbg_rgb = mix(vec3(1.0, 0.85, 0.2), vec3(1.0, 0.22, 0.0), clamp(((_cr_dbg_1 - 1.0) * 0.25), 0.0, 1.0));
			} else {
				_cr_dbg_rgb = vec3(_cr_dbg_1, _cr_dbg_1, _cr_dbg_1);
			}
		} else if ((debug_view == 2)) {
			if ((isnan(_cr_dbg_2) || isinf(_cr_dbg_2))) {
				_cr_dbg_rgb = _cr_chk;
			} else if ((_cr_dbg_2 < 0.0)) {
				_cr_dbg_rgb = mix(vec3(0.05, 0.18, 0.48), vec3(0.0, 0.72, 1.0), clamp(-_cr_dbg_2, 0.0, 1.0));
			} else if ((_cr_dbg_2 > 1.0)) {
				_cr_dbg_rgb = mix(vec3(1.0, 0.85, 0.2), vec3(1.0, 0.22, 0.0), clamp(((_cr_dbg_2 - 1.0) * 0.25), 0.0, 1.0));
			} else {
				_cr_dbg_rgb = vec3(_cr_dbg_2, _cr_dbg_2, _cr_dbg_2);
			}
		} else if ((debug_view == 3)) {
			if ((isnan(_cr_dbg_3) || isinf(_cr_dbg_3))) {
				_cr_dbg_rgb = _cr_chk;
			} else if ((_cr_dbg_3 < 0.0)) {
				_cr_dbg_rgb = mix(vec3(0.05, 0.18, 0.48), vec3(0.0, 0.72, 1.0), clamp(-_cr_dbg_3, 0.0, 1.0));
			} else if ((_cr_dbg_3 > 1.0)) {
				_cr_dbg_rgb = mix(vec3(1.0, 0.85, 0.2), vec3(1.0, 0.22, 0.0), clamp(((_cr_dbg_3 - 1.0) * 0.25), 0.0, 1.0));
			} else {
				_cr_dbg_rgb = vec3(_cr_dbg_3, _cr_dbg_3, _cr_dbg_3);
			}
		} else if ((debug_view == 4)) {
			_cr_ref = COLOR.rgb;
			if ((any(isnan(_cr_ref)) || any(isinf(_cr_ref)))) {
				_cr_dbg_rgb = _cr_chk;
			} else {
				_cr_luma = (dot(clamp(_cr_ref, vec3(0.0, 0.0, 0.0), vec3(1.0, 1.0, 1.0)), vec3(0.2126, 0.7152, 0.0722)) * 0.25);
				_cr_dbg_rgb = vec3(_cr_luma, _cr_luma, _cr_luma);
			}
		}
		COLOR = vec4(_cr_dbg_rgb, 1.0);
	}
}

