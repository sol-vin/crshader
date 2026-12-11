module CrShader
  module Liquid
    # Lightweight RGBA color value struct for zero-allocation Oklab mixing on the CPU.
    struct RgbaColor
      property r : Float32
      property g : Float32
      property b : Float32
      property a : Float32

      def initialize(@r : Float32 = 1.0_f32, @g : Float32 = 1.0_f32, @b : Float32 = 1.0_f32, @a : Float32 = 1.0_f32)
      end

      def self.hex(hex_str : String) : RgbaColor
        s = hex_str.lstrip('#')
        case s.size
        when 6
          r = s[0, 2].to_i(16).to_f32 / 255.0_f32
          g = s[2, 2].to_i(16).to_f32 / 255.0_f32
          b = s[4, 2].to_i(16).to_f32 / 255.0_f32
          new(r, g, b, 1.0_f32)
        when 8
          r = s[0, 2].to_i(16).to_f32 / 255.0_f32
          g = s[2, 2].to_i(16).to_f32 / 255.0_f32
          b = s[4, 2].to_i(16).to_f32 / 255.0_f32
          a = s[6, 2].to_i(16).to_f32 / 255.0_f32
          new(r, g, b, a)
        else
          new(1.0_f32, 1.0_f32, 1.0_f32, 1.0_f32)
        end
      end

      # Perceptual Oklab interpolation matching `std/liquid2d`'s `liquid2d_mix_oklab`.
      def self.mix_oklab(c1 : RgbaColor, c2 : RgbaColor, t : Float32) : RgbaColor
        tc = t.clamp(0.0_f32, 1.0_f32)
        r1 = Math.max(c1.r, 0.0_f32)
        g1 = Math.max(c1.g, 0.0_f32)
        b1 = Math.max(c1.b, 0.0_f32)

        r2 = Math.max(c2.r, 0.0_f32)
        g2 = Math.max(c2.g, 0.0_f32)
        b2 = Math.max(c2.b, 0.0_f32)

        la = Math.cbrt(Math.max(0.41222147_f32 * r1 + 0.53633254_f32 * g1 + 0.05144599_f32 * b1, 0.0_f32))
        ma = Math.cbrt(Math.max(0.21190350_f32 * r1 + 0.68069955_f32 * g1 + 0.10739696_f32 * b1, 0.0_f32))
        sa = Math.cbrt(Math.max(0.08830246_f32 * r1 + 0.28171884_f32 * g1 + 0.62997870_f32 * b1, 0.0_f32))

        lb = Math.cbrt(Math.max(0.41222147_f32 * r2 + 0.53633254_f32 * g2 + 0.05144599_f32 * b2, 0.0_f32))
        mb = Math.cbrt(Math.max(0.21190350_f32 * r2 + 0.68069955_f32 * g2 + 0.10739696_f32 * b2, 0.0_f32))
        sb = Math.cbrt(Math.max(0.08830246_f32 * r2 + 0.28171884_f32 * g2 + 0.62997870_f32 * b2, 0.0_f32))

        l1_ok = 0.21045426_f32 * la + 0.79361779_f32 * ma - 0.00407205_f32 * sa
        a1_ok = 1.97799850_f32 * la - 2.42859221_f32 * ma + 0.45059371_f32 * sa
        b1_ok = 0.02590404_f32 * la + 0.78277177_f32 * ma - 0.80867577_f32 * sa

        l2_ok = 0.21045426_f32 * lb + 0.79361779_f32 * mb - 0.00407205_f32 * sb
        a2_ok = 1.97799850_f32 * lb - 2.42859221_f32 * mb + 0.45059371_f32 * sb
        b2_ok = 0.02590404_f32 * lb + 0.78277177_f32 * mb - 0.80867577_f32 * sb

        l_m = l1_ok + (l2_ok - l1_ok) * tc
        a_m = a1_ok + (a2_ok - a1_ok) * tc
        b_m = b1_ok + (b2_ok - b1_ok) * tc

        l_ = l_m + 0.39633778_f32 * a_m + 0.21580376_f32 * b_m
        m_ = l_m - 0.10556135_f32 * a_m - 0.06385417_f32 * b_m
        s_ = l_m - 0.08948418_f32 * a_m - 1.29148555_f32 * b_m

        lc = l_ * l_ * l_
        mc = m_ * m_ * m_
        sc = s_ * s_ * s_

        r_out = (4.07674166_f32 * lc - 3.30771159_f32 * mc + 0.23096993_f32 * sc).clamp(0.0_f32, 1.0_f32)
        g_out = (-1.26843800_f32 * lc + 2.60975740_f32 * mc - 0.34131940_f32 * sc).clamp(0.0_f32, 1.0_f32)
        b_out = (-0.00419609_f32 * lc - 0.70341861_f32 * mc + 1.70761470_f32 * sc).clamp(0.0_f32, 1.0_f32)
        a_out = c1.a + (c2.a - c1.a) * tc
        new(r_out, g_out, b_out, a_out)
      end
    end

    # Tuning parameters for the 2nd-order slosh, slow settling, and shake-to-mix solver.
    struct OrbLiquidConfig
      property max_tilt_rad : Float32 = 0.85_f32
      property linear_impulse_scale : Float32 = 0.0045_f32
      property angular_impulse_scale : Float32 = 1.35_f32
      property require_shake_to_mix : Bool = true
      property shake_mix_sensitivity : Float32 = 0.62_f32
      property initial_unmixed_reveal : Float32 = 0.14_f32
      property base_mix_rate : Float32 = 0.85_f32
      property settle_damping_scale : Float32 = 1.0_f32
      property ripple_decay_rate : Float32 = 1.8_f32
      property agitation_decay_rate : Float32 = 0.68_f32
      property wall_restitution : Float32 = 0.42_f32

      def initialize(
        @max_tilt_rad : Float32 = 0.85_f32,
        @linear_impulse_scale : Float32 = 0.0045_f32,
        @angular_impulse_scale : Float32 = 1.35_f32,
        @require_shake_to_mix : Bool = true,
        @shake_mix_sensitivity : Float32 = 0.62_f32,
        @initial_unmixed_reveal : Float32 = 0.14_f32,
        @base_mix_rate : Float32 = 0.85_f32,
        @settle_damping_scale : Float32 = 1.0_f32,
        @ripple_decay_rate : Float32 = 1.8_f32,
        @agitation_decay_rate : Float32 = 0.68_f32,
        @wall_restitution : Float32 = 0.42_f32,
      )
      end
    end

    # Per-layer `[0.0..1.0]` opacity controls matching `potion_orb` back-to-front textures.
    struct OrbLayerOpacities
      property back_opacity : Float32 = 1.0_f32
      property liquid_opacity : Float32 = 1.0_f32
      property face_opacity : Float32 = 1.0_f32
      property eyes_opacity : Float32 = 1.0_f32
      property glass_opacity : Float32 = 0.25_f32

      def initialize(
        @back_opacity : Float32 = 1.0_f32,
        @liquid_opacity : Float32 = 1.0_f32,
        @face_opacity : Float32 = 1.0_f32,
        @eyes_opacity : Float32 = 1.0_f32,
        @glass_opacity : Float32 = 0.25_f32,
      )
      end
    end

    # Snapshot of uniform values ready to push to `potion_orb.crshader`.
    struct ShaderUniformSnapshot
      getter fill_amount : Float32
      getter wobble_tilt : Float32
      getter agitation : Float32
      getter eat_ripple : Float32
      getter viscosity : Float32
      getter liquid_color : RgbaColor
      getter shallow_tint : RgbaColor
      getter top_color : RgbaColor
      getter ingredient_color : RgbaColor
      getter mix_progress : Float32
      getter swirl_strength : Float32
      getter opacities : OrbLayerOpacities
      getter bubble_phase : Float32
      getter wave_phase : Float32
      getter swirl_phase : Float32

      def initialize(
        @fill_amount : Float32,
        @wobble_tilt : Float32,
        @agitation : Float32,
        @eat_ripple : Float32,
        @viscosity : Float32,
        @liquid_color : RgbaColor,
        @shallow_tint : RgbaColor,
        @top_color : RgbaColor,
        @ingredient_color : RgbaColor,
        @mix_progress : Float32,
        @swirl_strength : Float32,
        @opacities : OrbLayerOpacities,
        @bubble_phase : Float32 = 0.0_f32,
        @wave_phase : Float32 = 0.0_f32,
        @swirl_phase : Float32 = 0.0_f32,
      )
      end
    end

    # Zero-allocation 2nd-order Hooke spring-damper slosh & Oklab ingredient-mixing state.
    struct OrbLiquidState
      MAX_SUBSTEP_DT = 1.0_f32 / 120.0_f32

      property fill_amount : Float32
      property target_fill : Float32
      property viscosity : Float32
      property target_viscosity : Float32

      property wobble_tilt : Float32 = 0.0_f32
      property wobble_velocity : Float32 = 0.0_f32
      property agitation : Float32 = 0.0_f32
      property eat_ripple : Float32 = 0.0_f32
      property shake_drive : Float32 = 0.0_f32

      property liquid_color : RgbaColor
      property ingredient_color : RgbaColor
      property mix_progress : Float32 = 0.0_f32
      property swirl_strength : Float32 = 0.85_f32
      property mixing_active : Bool = false

      property bubble_phase : Float32 = 0.0_f32
      property wave_phase : Float32 = 0.0_f32
      property swirl_phase : Float32 = 0.0_f32

      property opacities : OrbLayerOpacities

      def initialize(
        @fill_amount : Float32 = 0.38_f32,
        @viscosity : Float32 = 0.22_f32,
        @liquid_color : RgbaColor = RgbaColor.hex("#10b981"),
        @opacities : OrbLayerOpacities = OrbLayerOpacities.new,
      )
        @target_fill = @fill_amount.clamp(0.0_f32, 1.0_f32)
        @target_viscosity = @viscosity.clamp(0.0_f32, 1.0_f32)
        @ingredient_color = @liquid_color
      end

      # Injects passive locomotion / camera sway into the slosh oscillator without
      # counting as deliberate Right-Click brew shaking.
      def apply_motion_impulse!(
        accel_x : Float32,
        accel_y : Float32,
        angular_accel : Float32,
        config : OrbLiquidConfig = OrbLiquidConfig.new,
      ) : Void
        return unless accel_x.finite? && accel_y.finite? && angular_accel.finite?
        visc_scale = 1.0_f32 - @viscosity.clamp(0.0_f32, 1.0_f32) * 0.55_f32
        impulse = (-accel_x * config.linear_impulse_scale + angular_accel * config.angular_impulse_scale) * visc_scale
        @wobble_velocity += impulse
        vertical_jolt = accel_y.abs * config.linear_impulse_scale * 0.35_f32
        @agitation = (@agitation + impulse.abs * 0.18_f32 + vertical_jolt).clamp(0.0_f32, 1.5_f32)
      end

      # Injects deliberate diegetic Right-Click shaking kinematics (2D hand/orb acceleration
      # & wrist angular acceleration), driving both slosh AND shake-to-mix progression.
      def apply_shake_impulse!(
        accel_x : Float32,
        accel_y : Float32,
        angular_accel : Float32,
        config : OrbLiquidConfig = OrbLiquidConfig.new,
      ) : Void
        return unless accel_x.finite? && accel_y.finite? && angular_accel.finite?
        apply_motion_impulse!(accel_x, accel_y, angular_accel, config)
        raw_mag = accel_x.abs * config.linear_impulse_scale +
                  accel_y.abs * config.linear_impulse_scale * 0.50_f32 +
                  angular_accel.abs * config.angular_impulse_scale * 0.35_f32
        @shake_drive = (@shake_drive + raw_mag * 0.42_f32).clamp(0.0_f32, 2.4_f32)
      end

      # Feeds a new ingredient into the orb. When `config.require_shake_to_mix` is true,
      # the new color appears immediately as an unmixed swirled layer (`initial_unmixed_reveal`)
      # and waits for the player to shake the orb to blend to 100%.
      def feed_ingredient!(
        new_color : RgbaColor,
        fill_delta : Float32 = 0.12_f32,
        new_viscosity : Float32? = nil,
        gulp_impulse : Float32 = 1.0_f32,
        config : OrbLiquidConfig = OrbLiquidConfig.new,
      ) : Void
        if @mixing_active && @mix_progress > 0.0_f32
          @liquid_color = RgbaColor.mix_oklab(@liquid_color, @ingredient_color, @mix_progress)
        end

        @ingredient_color = new_color
        @mix_progress = config.require_shake_to_mix ? config.initial_unmixed_reveal.clamp(0.02_f32, 0.45_f32) : 0.0_f32
        @mixing_active = true
        @target_fill = (@target_fill + fill_delta).clamp(0.0_f32, 1.0_f32)
        if nv = new_viscosity
          @target_viscosity = nv.clamp(0.0_f32, 1.0_f32)
        end

        g = gulp_impulse.clamp(0.0_f32, 2.0_f32)
        @eat_ripple = (@eat_ripple + 0.85_f32 * g).clamp(0.0_f32, 1.0_f32)
        @agitation = (@agitation + 0.55_f32 * g).clamp(0.0_f32, 1.5_f32)
        @wobble_velocity += (@wobble_tilt >= 0.0_f32 ? 1.4_f32 : -1.4_f32) * g
      end

      # Advances the 2nd-order spring-damper ODE and Oklab ingredient mixer by `dt` seconds.
      def step!(dt : Float32, config : OrbLiquidConfig = OrbLiquidConfig.new) : ShaderUniformSnapshot
        if dt <= 0.0_f32 || !dt.finite?
          return snapshot
        end

        clamped_dt = Math.min(dt, 0.1_f32)
        steps = Math.max(1, (clamped_dt / MAX_SUBSTEP_DT).ceil.to_i32)
        sub_dt = clamped_dt / steps.to_f32

        steps.times do
          step_sub!(sub_dt, config)
        end

        snapshot
      end

      private def step_sub!(dt : Float32, config : OrbLiquidConfig) : Void
        lerp_k = Math.min(1.0_f32, dt * 5.0_f32)
        @fill_amount += (@target_fill - @fill_amount) * lerp_k
        @viscosity = (@viscosity + (@target_viscosity - @viscosity) * lerp_k).clamp(0.0_f32, 1.0_f32)

        # Underdamped Hooke spring + viscous damping tuned for slow, natural 3.5-4.5s settling:
        # Thin potion (visc=0): omega_0 = 8.2 rad/s, zeta = 0.045 (long gentle pendulum settle)
        # Thick sludge (visc=1): omega_0 = 3.8 rad/s, zeta = 0.42 (heavy viscous slump)
        omega_0 = 8.2_f32 + (3.8_f32 - 8.2_f32) * @viscosity
        base_zeta = 0.045_f32 + (0.42_f32 - 0.045_f32) * @viscosity
        zeta = (base_zeta * config.settle_damping_scale.clamp(0.1_f32, 4.0_f32)).clamp(0.015_f32, 0.95_f32)

        spring_acc = -(omega_0 * omega_0) * @wobble_tilt - (2.0_f32 * zeta * omega_0) * @wobble_velocity
        @wobble_velocity += spring_acc * dt
        @wobble_tilt += @wobble_velocity * dt

        if @wobble_tilt > config.max_tilt_rad
          @wobble_tilt = config.max_tilt_rad
          @wobble_velocity = -@wobble_velocity.abs * config.wall_restitution
        elsif @wobble_tilt < -config.max_tilt_rad
          @wobble_tilt = -config.max_tilt_rad
          @wobble_velocity = @wobble_velocity.abs * config.wall_restitution
        end

        # Kinetic slosh energy feeds agitation envelope; slowly settles over several seconds
        kinetic_energy = (@wobble_velocity.abs * 0.16_f32 + @wobble_tilt.abs * 0.42_f32).clamp(0.0_f32, 1.5_f32)
        decay_rate = config.agitation_decay_rate * config.settle_damping_scale.clamp(0.1_f32, 4.0_f32) * (0.85_f32 + @viscosity * 0.65_f32)
        decay = Math.exp(-decay_rate * dt)
        @agitation = Math.max(kinetic_energy, @agitation * decay).clamp(0.0_f32, 1.5_f32)
        @eat_ripple = (@eat_ripple * Math.exp(-config.ripple_decay_rate * dt)).clamp(0.0_f32, 1.0_f32)

        # Shake drive decays rapidly once active mouse rocking stops so mixing pauses cleanly
        @shake_drive = (@shake_drive * Math.exp(-5.0_f32 * dt)).clamp(0.0_f32, 2.4_f32)
        @shake_drive = 0.0_f32 if @shake_drive < 0.004_f32

        # Monotonically integrate bubble, wave, and swirl phases so dynamic agitation/viscosity
        # speed changes never scroll backward when motion stops
        eff_agit = (@agitation + @eat_ripple * 0.85_f32).clamp(0.0_f32, 1.5_f32)
        bubble_rate = (1.0_f32 + (0.28_f32 - 1.0_f32) * @viscosity) * (0.65_f32 + eff_agit * 0.85_f32)
        wave_rate = (4.2_f32 + (1.35_f32 - 4.2_f32) * @viscosity) * (1.0_f32 + eff_agit * 0.25_f32)
        swirl_rate = (1.8_f32 + (@swirl_strength + eff_agit * 0.45_f32) * 1.6_f32) * (1.0_f32 - @viscosity * 0.45_f32)
        @bubble_phase += bubble_rate * dt
        @wave_phase += wave_rate * dt
        @swirl_phase += swirl_rate * dt

        if @mixing_active
          visc_factor = 1.15_f32 - @viscosity * 0.55_f32
          mix_speed = if config.require_shake_to_mix
                        @shake_drive > 0.02_f32 ? (@shake_drive - 0.02_f32) * config.shake_mix_sensitivity * visc_factor : 0.0_f32
                      else
                        config.base_mix_rate * visc_factor * (1.0_f32 + @agitation * 0.45_f32)
                      end

          if mix_speed > 0.0_f32
            @mix_progress += mix_speed * dt
            if @mix_progress >= 1.0_f32
              @liquid_color = @ingredient_color
              @mix_progress = 0.0_f32
              @mixing_active = false
            end
          end
        end
      end

      def snapshot : ShaderUniformSnapshot
        eff_color = @mixing_active ? RgbaColor.mix_oklab(@liquid_color, @ingredient_color, @mix_progress) : @liquid_color
        white = RgbaColor.new(1.0_f32, 1.0_f32, 1.0_f32, eff_color.a)
        shallow = RgbaColor.mix_oklab(eff_color, white, 0.35_f32)
        top_c = RgbaColor.mix_oklab(eff_color, white, 0.55_f32)

        ShaderUniformSnapshot.new(
          fill_amount: @fill_amount,
          wobble_tilt: @wobble_tilt,
          agitation: @agitation,
          eat_ripple: @eat_ripple,
          viscosity: @viscosity,
          liquid_color: @liquid_color,
          shallow_tint: shallow,
          top_color: top_c,
          ingredient_color: @ingredient_color,
          mix_progress: @mix_progress,
          swirl_strength: @swirl_strength,
          opacities: @opacities,
          bubble_phase: @bubble_phase,
          wave_phase: @wave_phase,
          swirl_phase: @swirl_phase
        )
      end
    end
  end
end
