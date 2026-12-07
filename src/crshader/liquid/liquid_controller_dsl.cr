require "./liquid_physics_core"

module CrShader
  module Liquid
    # Declarative Two-Tier DSL builder for configuring a 2D Held Liquid Orb solver.
    class OrbLiquidBuilder
      getter config : OrbLiquidConfig
      getter state : OrbLiquidState

      def initialize
        @config = OrbLiquidConfig.new
        @state = OrbLiquidState.new
      end

      def fill(amount : Float32) : self
        @state.fill_amount = amount.clamp(0.0_f32, 1.0_f32)
        @state.target_fill = @state.fill_amount
        self
      end

      def viscosity(val : Float32) : self
        @state.viscosity = val.clamp(0.0_f32, 1.0_f32)
        @state.target_viscosity = @state.viscosity
        self
      end

      def color(hex_or_rgba : String) : self
        c = RgbaColor.hex(hex_or_rgba)
        @state.liquid_color = c
        @state.ingredient_color = c
        self
      end

      def color(rgba : RgbaColor) : self
        @state.liquid_color = rgba
        @state.ingredient_color = rgba
        self
      end

      def swirl_strength(val : Float32) : self
        @state.swirl_strength = val.clamp(0.0_f32, 2.5_f32)
        self
      end

      def layer_opacities(
        back : Float32 = 1.0_f32,
        liquid : Float32 = 1.0_f32,
        face : Float32 = 1.0_f32,
        eyes : Float32 = 1.0_f32,
        glass : Float32 = 0.25_f32,
      ) : self
        @state.opacities = OrbLayerOpacities.new(
          back_opacity: back.clamp(0.0_f32, 1.0_f32),
          liquid_opacity: liquid.clamp(0.0_f32, 1.0_f32),
          face_opacity: face.clamp(0.0_f32, 1.0_f32),
          eyes_opacity: eyes.clamp(0.0_f32, 1.0_f32),
          glass_opacity: glass.clamp(0.0_f32, 1.0_f32)
        )
        self
      end

      def physics(
        max_tilt_rad : Float32 = 0.85_f32,
        linear_impulse_scale : Float32 = 0.0045_f32,
        angular_impulse_scale : Float32 = 1.35_f32,
        require_shake_to_mix : Bool = true,
        shake_mix_sensitivity : Float32 = 0.62_f32,
        settle_damping_scale : Float32 = 1.0_f32,
        base_mix_rate : Float32 = 0.85_f32,
      ) : self
        @config.max_tilt_rad = max_tilt_rad
        @config.linear_impulse_scale = linear_impulse_scale
        @config.angular_impulse_scale = angular_impulse_scale
        @config.require_shake_to_mix = require_shake_to_mix
        @config.shake_mix_sensitivity = shake_mix_sensitivity
        @config.settle_damping_scale = settle_damping_scale
        @config.base_mix_rate = base_mix_rate
        self
      end
    end

    # Stateful 2D motion tracker + controller wrapping `OrbLiquidState` and `OrbLiquidConfig`.
    class OrbLiquidController
      property config : OrbLiquidConfig
      property state : OrbLiquidState

      @has_prev_kinematics : Bool = false
      @prev_x : Float32 = 0.0_f32
      @prev_y : Float32 = 0.0_f32
      @prev_rot : Float32 = 0.0_f32
      @prev_vx : Float32 = 0.0_f32
      @prev_vy : Float32 = 0.0_f32
      @prev_omega : Float32 = 0.0_f32

      def initialize(@config : OrbLiquidConfig = OrbLiquidConfig.new, @state : OrbLiquidState = OrbLiquidState.new)
      end

      # Updates slosh from current 2D HUD/world position `(pos_x, pos_y)` and `rotation_rad`,
      # computing frame-to-frame linear & angular accelerations safely without NaN.
      def update_from_transform(pos_x : Float32, pos_y : Float32, rotation_rad : Float32, dt : Float32) : ShaderUniformSnapshot
        if dt > 0.0001_f32 && dt.finite?
          if @has_prev_kinematics
            vx = (pos_x - @prev_x) / dt
            vy = (pos_y - @prev_y) / dt
            omega = (rotation_rad - @prev_rot) / dt

            ax = (vx - @prev_vx) / dt
            ay = (vy - @prev_vy) / dt
            alpha = (omega - @prev_omega) / dt

            @state.apply_motion_impulse!(
              ax.clamp(-8000.0_f32, 8000.0_f32),
              ay.clamp(-8000.0_f32, 8000.0_f32),
              alpha.clamp(-80.0_f32, 80.0_f32),
              @config
            )

            @prev_vx = vx
            @prev_vy = vy
            @prev_omega = omega
          else
            @has_prev_kinematics = true
          end

          @prev_x = pos_x
          @prev_y = pos_y
          @prev_rot = rotation_rad
        end

        @state.step!(dt, @config)
      end

      def feed_ingredient(
        color_hex : String,
        fill_delta : Float32 = 0.12_f32,
        new_viscosity : Float32? = nil,
        gulp_impulse : Float32 = 1.0_f32,
      ) : Void
        @state.feed_ingredient!(RgbaColor.hex(color_hex), fill_delta, new_viscosity, gulp_impulse, @config)
      end

      def feed_ingredient(
        color : RgbaColor,
        fill_delta : Float32 = 0.12_f32,
        new_viscosity : Float32? = nil,
        gulp_impulse : Float32 = 1.0_f32,
      ) : Void
        @state.feed_ingredient!(color, fill_delta, new_viscosity, gulp_impulse, @config)
      end
    end

    def self.build_orb(& : OrbLiquidBuilder ->) : OrbLiquidController
      builder = OrbLiquidBuilder.new
      yield builder
      OrbLiquidController.new(builder.config, builder.state)
    end
  end
end
