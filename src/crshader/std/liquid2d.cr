module CrShader
  module Std
    # ==========================================================================
    # `std/liquid2d` - Analytical 2D Bottle / Held Orb Liquid Shading Primitives
    # ==========================================================================
    # Translates 3D Half-Life: Alyx & bottle liquid techniques (gravity-aligned
    # signed horizon planes, inertia ruffle waves, capillary wall meniscus,
    # faux-3D elliptical top cross-sections, painted cavity mask wall probes,
    # pseudo-spherical normals, Beer-Lambert absorption, rising carbonation
    # bubbles, and perceptual Oklab ingredient vortex mixing) to single-pass
    # Godot 4 `canvas_item` shaders.
    LIQUID2D_LIB = <<-CR
      def liquid2d_gravity_up(m_mat : Mat4, tilt_offset : Float32) : Vec2
        raw_x = (m_mat * vec4(1.0, 0.0, 0.0, 0.0)).xy
        raw_y = (m_mat * vec4(0.0, 1.0, 0.0, 0.0)).xy
        x_axis = raw_x / max(length(raw_x), 0.0001)
        y_axis = raw_y / max(length(raw_y), 0.0001)
        base_up_raw = vec2(-x_axis.y, y_axis.y)
        base_up = base_up_raw / max(length(base_up_raw), 0.0001)
        s = sin(tilt_offset)
        c = cos(tilt_offset)
        vec2(base_up.x * c - base_up.y * s, base_up.x * s + base_up.y * c)
      end

      def liquid2d_rotate_dir(in_dir : Vec2, rot_angle : Float32) : Vec2
        s = sin(rot_angle)
        c = cos(rot_angle)
        rot = vec2(in_dir.x * c - in_dir.y * s, in_dir.x * s + in_dir.y * c)
        rot / max(length(rot), 0.0001)
      end

      def liquid2d_horizon_height(pt : Vec2, up_vec : Vec2, f_amt : Float32, c_rad : Float32) : Float32
        f = clamp(f_amt, 0.0, 1.0)
        span = max(c_rad, 0.01) * 1.08
        fill_offset = mix(-span, span, f)
        dot(pt, up_vec) - fill_offset
      end

      def liquid2d_slosh_wave(x_coord : Float32, t_sec : Float32, agit_val : Float32, visc_val : Float32, w_freq : Float32, w_amp : Float32) : Float32
        visc = clamp(visc_val, 0.0, 1.0)
        agit = clamp(agit_val, 0.0, 1.5)
        visc_damp = mix(1.0, 0.30, visc)
        spd = mix(4.2, 1.35, visc)
        eff_amp = w_amp * visc_damp * (0.22 + agit * 1.35)
        w1 = sin(x_coord * w_freq + t_sec * spd)
        w2 = cos(x_coord * (w_freq * 1.73) - t_sec * (spd * 1.37)) * 0.45
        w3 = sin(x_coord * (w_freq * 2.91) + t_sec * (spd * 2.15)) * (0.22 * clamp(agit, 0.0, 1.0))
        (w1 + w2 + w3) * eff_amp
      end

      def liquid2d_slosh_wave_phased(x_coord : Float32, w_phase : Float32, agit_val : Float32, visc_val : Float32, w_freq : Float32, w_amp : Float32) : Float32
        visc = clamp(visc_val, 0.0, 1.0)
        agit = clamp(agit_val, 0.0, 1.5)
        visc_damp = mix(1.0, 0.30, visc)
        eff_amp = w_amp * visc_damp * (0.22 + agit * 1.35)
        w1 = sin(x_coord * w_freq + w_phase)
        w2 = cos(x_coord * (w_freq * 1.73) - w_phase * 1.37) * 0.45
        w3 = sin(x_coord * (w_freq * 2.91) + w_phase * 2.15) * (0.22 * clamp(agit, 0.0, 1.0))
        (w1 + w2 + w3) * eff_amp
      end

      def liquid2d_meniscus_offset(w_prox : Float32, m_height : Float32, m_power : Float32) : Float32
        w = clamp(w_prox, 0.0, 1.0)
        pow(w, max(m_power, 0.5)) * m_height
      end

      def liquid2d_top_cap_sdf(x_coord : Float32, h_dist : Float32, h_width : Float32, persp_tilt : Float32) : Float32
        res_d = 1.0
        if h_width > 0.003
          rx = max(h_width, 0.003)
          ry = max(rx * clamp(persp_tilt, 0.015, 0.65), 0.0015)
          q = vec2(x_coord / rx, h_dist / ry)
          res_d = (length(q) - 1.0) * ry
        end
        res_d
      end

      def liquid2d_mask_sample(m_tex : Sampler2D, sample_uv : Vec2) : Float32
        uv_c = clamp(sample_uv, vec2(0.0, 0.0), vec2(1.0, 1.0))
        s = texture(m_tex, uv_c)
        in_bounds = step(0.0, sample_uv.x) * step(sample_uv.x, 1.0) * step(0.0, sample_uv.y) * step(sample_uv.y, 1.0)
        max(s.r, s.a) * in_bounds
      end

      def liquid2d_mask_wall_probe(m_tex : Sampler2D, sample_uv : Vec2, r_dir : Vec2, max_rad : Float32) : Vec3
        r = max(max_rad, 0.02)
        d1 = r * 0.22
        d2 = r * 0.52
        d3 = r * 0.88

        ml1 = liquid2d_mask_sample(m_tex, sample_uv - r_dir * d1)
        ml2 = liquid2d_mask_sample(m_tex, sample_uv - r_dir * d2)
        ml3 = liquid2d_mask_sample(m_tex, sample_uv - r_dir * d3)

        mr1 = liquid2d_mask_sample(m_tex, sample_uv + r_dir * d1)
        mr2 = liquid2d_mask_sample(m_tex, sample_uv + r_dir * d2)
        mr3 = liquid2d_mask_sample(m_tex, sample_uv + r_dir * d3)

        open_l = (ml1 + ml2 + ml3) * 0.33333334
        open_r = (mr1 + mr2 + mr3) * 0.33333334

        x_n = clamp(open_l - open_r, -1.0, 1.0)
        est_hw = clamp((open_l + open_r) * 0.56, 0.02, 1.0) * r
        w_prox = clamp(1.0 - min(open_l, open_r) * 1.45, 0.0, 1.0)
        vec3(x_n, est_hw, w_prox)
      end

      def liquid2d_sphere_normal(n_xy : Vec2, rip_slope : Float32) : Vec3
        len_xy = length(n_xy)
        clamped_xy = n_xy * min(1.0, 0.98 / max(len_xy, 0.98))
        z = sqrt(max(1.0 - dot(clamped_xy, clamped_xy), 0.03))
        normalize(vec3(clamped_xy.x + rip_slope, clamped_xy.y + rip_slope * 0.35, z))
      end

      def liquid2d_bubble_coords(p_up : Vec2, tilt_angle : Float32, slosh_disp : Float32, h_plane : Float32, c_rad : Float32) : Vec2
        r_safe = max(c_rad, 0.02)
        r_norm = clamp(length(p_up) / r_safe, 0.0, 1.2)
        radial_contain = 1.0 - smoothstep(0.30, 1.02, r_norm) * 0.78
        depth_norm = clamp(-h_plane / max(r_safe * 1.5, 0.04), 0.0, 1.0)
        surf_weight = 1.0 - depth_norm * 0.68
        s_tilt = clamp(sin(tilt_angle), -0.85, 0.85)
        shift_x = s_tilt * r_safe * 0.16 * radial_contain * surf_weight
        shift_y = slosh_disp * 0.45 * surf_weight + p_up.x * s_tilt * 0.24 * radial_contain
        vec2(p_up.x - shift_x, p_up.y - shift_y)
      end

      def liquid2d_hash22(h_pt : Vec2) : Vec2
        p3 = fract(vec3(h_pt.x, h_pt.y, h_pt.x) * vec3(0.1031, 0.1030, 0.0973))
        p3 += dot(p3, p3.yzx + 33.33)
        fract((p3.xx + p3.yz) * p3.zy)
      end

      def liquid2d_bubble_layer(b_pt : Vec2, t_sec : Float32, b_grid : Float32, rise_spd : Float32, b_rad : Float32) : Float32
        uv_b = vec2(b_pt.x * b_grid, (b_pt.y - t_sec * rise_spd) * b_grid)
        cell = floor(uv_b)
        f = fract(uv_b) - vec2(0.5, 0.5)
        rnd = liquid2d_hash22(cell)
        wobble = sin(t_sec * 2.8 + rnd.x * 6.2831853) * 0.16
        center = (rnd - vec2(0.5, 0.5)) * 0.48 + vec2(wobble, 0.0)
        dist = length(f - center)
        r_cell = b_rad * mix(0.45, 1.0, rnd.y)
        shell = smoothstep(r_cell, r_cell * 0.62, dist)
        hollow = smoothstep(r_cell * 0.72, r_cell * 0.15, dist) * 0.55
        active = step(0.32, rnd.x)
        clamp(shell - hollow, 0.0, 1.0) * active
      end

      def liquid2d_bubble_layer_fizz(b_pt : Vec2, b_time : Float32, b_grid : Float32, rise_spd : Float32, b_rad : Float32, agit_val : Float32, visc_val : Float32) : Float32
        uv_b = vec2(b_pt.x * b_grid, (b_pt.y - b_time * rise_spd) * b_grid)
        cell = floor(uv_b)
        f = fract(uv_b) - vec2(0.5, 0.5)
        rnd = liquid2d_hash22(cell)
        r_cell = b_rad * mix(0.48, 1.0, rnd.y)
        margin = max(0.46 - r_cell, 0.05)
        wobble_amp = min(mix(0.11, 0.04, clamp(visc_val, 0.0, 1.0)), margin * 0.45)
        wobble = sin(b_time * 2.8 + rnd.x * 6.2831853) * wobble_amp
        jitter_span = max((margin - wobble_amp) * 2.0, 0.06)
        center = (rnd - vec2(0.5, 0.5)) * jitter_span + vec2(wobble, 0.0)
        dist = length(f - center)
        shell = smoothstep(r_cell, r_cell * 0.60, dist)
        hollow = smoothstep(r_cell * 0.72, r_cell * 0.15, dist) * 0.55
        thresh = mix(0.42, 0.16, clamp(agit_val / 1.2, 0.0, 1.0))
        active = smoothstep(thresh - 0.08, thresh + 0.08, rnd.x)
        clamp(shell - hollow, 0.0, 1.0) * active
      end

      def liquid2d_bubbles(b_grav : Vec2, t_sec : Float32, b_freq : Float32, b_spd : Float32, agit_val : Float32, visc_val : Float32) : Float32
        visc = clamp(visc_val, 0.0, 1.0)
        agit = clamp(agit_val, 0.0, 1.5)
        b1 = liquid2d_bubble_layer_fizz(b_grav, t_sec, max(b_freq, 2.0), b_spd, 0.24, agit, visc)
        b2 = liquid2d_bubble_layer_fizz(b_grav + vec2(0.37, 0.71), t_sec, max(b_freq * 1.85, 4.0), b_spd * 1.35, 0.19, agit, visc) * 0.7
        clamp(b1 + b2, 0.0, 1.0) * clamp(0.42 + agit * 0.68, 0.0, 1.25)
      end

      def liquid2d_vortex_swirl(s_grav : Vec2, t_sec : Float32, mix_prog : Float32, swirl_str : Float32) : Float32
        prog = clamp(mix_prog, 0.0, 1.0)
        swirl_out = 0.0
        if prog >= 0.999
          swirl_out = 1.0
        elsif prog > 0.001
          r = length(s_grav)
          angle = atan(s_grav.y, s_grav.x)
          envelope = sin(prog * 3.14159265)
          twist = swirl_str * (1.2 + envelope * 3.8) * exp(-r * 2.6)
          spiral = angle + twist - t_sec * (1.8 + swirl_str * 1.6) + r * 9.5
          ribbon_a = sin(spiral * 2.0 + sin(r * 14.0 - t_sec * 2.3) * 1.4) * 0.5 + 0.5
          ribbon_b = cos(spiral * 3.0 - r * 11.0 + t_sec * 1.7) * 0.5 + 0.5
          pattern = clamp(ribbon_a * 0.68 + ribbon_b * 0.32, 0.0, 1.0)
          softness = mix(0.14, 0.46, prog)
          threshold = mix(1.08, -0.12, prog)
          swirl_out = smoothstep(threshold - softness, threshold + softness, pattern)
        end
        swirl_out
      end

      def liquid2d_vortex_swirl_phased(s_grav : Vec2, s_phase : Float32, mix_prog : Float32, swirl_str : Float32) : Float32
        prog = clamp(mix_prog, 0.0, 1.0)
        swirl_out = 0.0
        if prog >= 0.999
          swirl_out = 1.0
        elsif prog > 0.001
          r = length(s_grav)
          angle = atan(s_grav.y, s_grav.x)
          envelope = sin(prog * 3.14159265)
          twist = swirl_str * (1.2 + envelope * 3.8) * exp(-r * 2.6)
          spiral = angle + twist - s_phase + r * 9.5
          ribbon_a = sin(spiral * 2.0 + sin(r * 14.0 - s_phase * 0.82) * 1.4) * 0.5 + 0.5
          ribbon_b = cos(spiral * 3.0 - r * 11.0 + s_phase * 0.61) * 0.5 + 0.5
          pattern = clamp(ribbon_a * 0.68 + ribbon_b * 0.32, 0.0, 1.0)
          softness = mix(0.14, 0.46, prog)
          threshold = mix(1.08, -0.12, prog)
          swirl_out = smoothstep(threshold - softness, threshold + softness, pattern)
        end
        swirl_out
      end

      def liquid2d_mix_oklab(col_a : Vec3, col_b : Vec3, mix_t : Float32) : Vec3
        tc = clamp(mix_t, 0.0, 1.0)
        a = max(col_a, vec3(0.0, 0.0, 0.0))
        b = max(col_b, vec3(0.0, 0.0, 0.0))

        la = pow(max(0.41222147 * a.r + 0.53633254 * a.g + 0.05144599 * a.b, 0.0), 0.33333334)
        ma = pow(max(0.21190350 * a.r + 0.68069955 * a.g + 0.10739696 * a.b, 0.0), 0.33333334)
        sa = pow(max(0.08830246 * a.r + 0.28171884 * a.g + 0.62997870 * a.b, 0.0), 0.33333334)
        lab_a = vec3(
          0.21045426 * la + 0.79361779 * ma - 0.00407205 * sa,
          1.97799850 * la - 2.42859221 * ma + 0.45059371 * sa,
          0.02590404 * la + 0.78277177 * ma - 0.80867577 * sa
        )

        lb = pow(max(0.41222147 * b.r + 0.53633254 * b.g + 0.05144599 * b.b, 0.0), 0.33333334)
        mb = pow(max(0.21190350 * b.r + 0.68069955 * b.g + 0.10739696 * b.b, 0.0), 0.33333334)
        sb = pow(max(0.08830246 * b.r + 0.28171884 * b.g + 0.62997870 * b.b, 0.0), 0.33333334)
        lab_b = vec3(
          0.21045426 * lb + 0.79361779 * mb - 0.00407205 * sb,
          1.97799850 * lb - 2.42859221 * mb + 0.45059371 * sb,
          0.02590404 * lb + 0.78277177 * mb - 0.80867577 * sb
        )

        lab = mix(lab_a, lab_b, tc)
        l_ = lab.x + 0.39633778 * lab.y + 0.21580376 * lab.z
        m_ = lab.x - 0.10556135 * lab.y - 0.06385417 * lab.z
        s_ = lab.x - 0.08948418 * lab.y - 1.29148555 * lab.z
        lc = l_ * l_ * l_
        mc = m_ * m_ * m_
        sc = s_ * s_ * s_
        out_rgb = vec3(
          4.07674166 * lc - 3.30771159 * mc + 0.23096993 * sc,
          -1.26843800 * lc + 2.60975740 * mc - 0.34131940 * sc,
          -0.00419609 * lc - 0.70341861 * mc + 1.70761470 * sc
        )
        max(out_rgb, vec3(0.0, 0.0, 0.0))
      end

      def liquid2d_layer_over(dst_col : Vec4, src_rgb : Vec3, src_alpha : Float32) : Vec4
        sa = clamp(src_alpha, 0.0, 1.0)
        out_a = sa + dst_col.a * (1.0 - sa)
        out_col = vec4(dst_col.rgb, 0.0)
        if out_a > 0.0001
          out_rgb = (src_rgb * sa + dst_col.rgb * dst_col.a * (1.0 - sa)) / out_a
          out_col = vec4(out_rgb, out_a)
        end
        out_col
      end
    CR
  end
end
