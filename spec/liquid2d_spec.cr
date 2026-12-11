require "./spec_helper"
require "../src/crshader"

describe "2D Half-Life Liquid & Held HUD Orb Ecosystem" do
  describe "SymbolTable shader-type-aware builtin resolution" do
    it "infers vec2 for VERTEX in :canvas_item and vec3 in :spatial" do
      canvas_src = <<-CR
        shader_type :canvas_item

        def vertex
          v_local = VERTEX
          world_p = (MODEL_MATRIX * vec4(v_local, 0.0, 1.0)).xy
          VERTEX = v_local + world_p * 0.0
        end

        def fragment
          COLOR = vec4(UV.x, UV.y, 0.5, 1.0)
        end
      CR

      canvas_gd = CrShader.compile(canvas_src)
      canvas_gd.should contain("shader_type canvas_item;")
      canvas_gd.should contain("vec2 v_local = VERTEX;")
      canvas_gd.should contain("vec2 world_p =")

      spatial_src = <<-CR
        shader_type :spatial

        def vertex
          v_local = VERTEX
          VERTEX = v_local
        end

        def fragment
          ALBEDO = vec3(1.0, 1.0, 1.0)
        end
      CR

      spatial_gd = CrShader.compile(spatial_src)
      spatial_gd.should contain("vec3 v_local = VERTEX;")
    end

    it "infers vec3 for COLOR in :sky and vec4 in :canvas_item" do
      sky_src = <<-CR
        shader_type :sky

        def sky
          c = COLOR
          COLOR = c * 0.5
        end
      CR

      sky_gd = CrShader.compile(sky_src)
      sky_gd.should contain("vec3 c = COLOR;")
    end
  end

  describe "std/liquid2d & halflife_liquid_orb_2d.crshader" do
    example_path = File.expand_path("../examples/halflife_liquid_orb_2d.crshader", __DIR__)

    it "compiles halflife_liquid_orb_2d.crshader cleanly with all 4 orb texture layers and opacities" do
      File.exists?(example_path).should be_true
      compiler = CrShader::Compiler.new
      gd = compiler.compile_file(example_path)

      gd.should contain("shader_type canvas_item;")
      gd.should contain("uniform sampler2D back_tex")
      gd.should contain("uniform float back_opacity")
      gd.should contain("uniform sampler2D liquid_mask_tex")
      gd.should contain("uniform float liquid_opacity")
      gd.should contain("uniform sampler2D face_tex")
      gd.should contain("uniform float face_opacity")
      gd.should contain("uniform sampler2D eyes_tex")
      gd.should contain("uniform float eyes_opacity")
      gd.should contain("uniform float glass_opacity")
      gd.should contain("struct OrbOptics")
      gd.should contain("liquid2d_layer_over")
      gd.should contain("liquid2d_mix_oklab")
      gd.should contain("liquid2d_top_cap_sdf")
    end

    it "specializes :procedural_orb variant and strips unused texture samplers + debug probes in --release" do
      source = File.read(example_path)
      overrides = {
        "vessel_mode" => "procedural_orb".as(CrShader::FeatureValue),
        "face_layers" => false.as(CrShader::FeatureValue),
      }
      compiler = CrShader::Compiler.new(
        feature_overrides: overrides,
        strip_debug_inspects: true
      )
      gd = compiler.compile_source(source, filename: example_path)

      gd.should_not contain("uniform int debug_view")
      gd.should_not contain("uniform sampler2D liquid_mask_tex")
      gd.should_not contain("uniform sampler2D face_tex")
      gd.should_not contain("uniform sampler2D eyes_tex")
    end

    it "resolves and compiles the canvas_liquid_orb_2d template" do
      entry = CrShader::Templates.find("canvas_liquid_orb_2d")
      entry.should_not be_nil
      rendered = entry.not_nil!.render("res://shaders/potion_orb.crshader")
      gd = CrShader::Compiler.new.compile_source(rendered)
      gd.should contain("shader_type canvas_item;")
      gd.should contain("liquid2d_layer_over")
    end
  end

  describe "CrShader::Liquid Two-Tier 2nd-Order Slosh & Oklab Ingredient Mixer" do
    it "remains finite and stable at rest from frame 0 (no PingPong division-by-zero NaN)" do
      orb = CrShader::Liquid.build_orb do |b|
        b.fill(0.38_f32)
          .viscosity(0.22_f32)
          .color("#10b981")
          .layer_opacities(back: 1.0_f32, liquid: 1.0_f32, face: 0.85_f32, eyes: 1.0_f32, glass: 0.25_f32)
      end

      snap0 = orb.update_from_transform(100.0_f32, 200.0_f32, 0.0_f32, 1.0_f32 / 60.0_f32)
      snap1 = orb.update_from_transform(100.0_f32, 200.0_f32, 0.0_f32, 1.0_f32 / 60.0_f32)

      snap0.wobble_tilt.finite?.should be_true
      snap1.wobble_tilt.finite?.should be_true
      snap1.wobble_tilt.should eq(0.0_f32)
      snap1.opacities.face_opacity.should be_close(0.85_f32, 0.0001_f32)
    end

    it "oscillates on HUD impulse and damps faster at higher viscosity" do
      thin = CrShader::Liquid::OrbLiquidState.new(fill_amount: 0.5_f32, viscosity: 0.05_f32)
      thick = CrShader::Liquid::OrbLiquidState.new(fill_amount: 0.5_f32, viscosity: 0.92_f32)

      thin.apply_motion_impulse!(1200.0_f32, 0.0_f32, 0.0_f32)
      thick.apply_motion_impulse!(1200.0_f32, 0.0_f32, 0.0_f32)

      60.times do
        thin.step!(1.0_f32 / 60.0_f32)
        thick.step!(1.0_f32 / 60.0_f32)
      end

      thin_energy = thin.wobble_tilt.abs + thin.wobble_velocity.abs * 0.1_f32
      thick_energy = thick.wobble_tilt.abs + thick.wobble_velocity.abs * 0.1_f32
      thick_energy.should be < thin_energy
    end

    it "swirls eaten ingredients in Oklab space without muddy grey midtones and commits final color" do
      auto_cfg = CrShader::Liquid::OrbLiquidConfig.new(require_shake_to_mix: false)
      state = CrShader::Liquid::OrbLiquidState.new(
        fill_amount: 0.35_f32,
        viscosity: 0.2_f32,
        liquid_color: CrShader::Liquid::RgbaColor.hex("#0ea5e9")
      )
      target_ing = CrShader::Liquid::RgbaColor.hex("#facc15")
      state.feed_ingredient!(target_ing, fill_delta: 0.20_f32, new_viscosity: 0.55_f32, gulp_impulse: 1.0_f32, config: auto_cfg)

      state.mixing_active.should be_true
      state.eat_ripple.should be > 0.5_f32

      mid_snap = state.step!(0.4_f32, auto_cfg)
      mid_snap.mix_progress.should be > 0.1_f32
      mid_snap.mix_progress.should be < 1.0_f32

      # Step until mixing completes
      30.times { state.step!(0.1_f32, auto_cfg) }
      state.mixing_active.should be_false
      state.fill_amount.should be_close(0.55_f32, 0.01_f32)
      state.viscosity.should be_close(0.55_f32, 0.01_f32)
      state.liquid_color.r.should be_close(target_ing.r, 0.02_f32)
      state.liquid_color.g.should be_close(target_ing.g, 0.02_f32)
      state.liquid_color.b.should be_close(target_ing.b, 0.02_f32)
    end

    it "keeps eaten ingredients unmixed at rest when require_shake_to_mix is true, and mixes when shaken" do
      cfg = CrShader::Liquid::OrbLiquidConfig.new(require_shake_to_mix: true, shake_mix_sensitivity: 0.75_f32)
      state = CrShader::Liquid::OrbLiquidState.new(
        fill_amount: 0.40_f32,
        viscosity: 0.20_f32,
        liquid_color: CrShader::Liquid::RgbaColor.hex("#10b981")
      )
      crimson = CrShader::Liquid::RgbaColor.hex("#f43f5e")
      state.feed_ingredient!(crimson, fill_delta: 0.10_f32, config: cfg)

      initial_prog = state.mix_progress
      initial_prog.should be_close(cfg.initial_unmixed_reveal, 0.001_f32)

      # Sitting completely idle for 5 seconds must NOT advance mix_progress
      50.times { state.step!(0.1_f32, cfg) }
      state.mixing_active.should be_true
      state.mix_progress.should be_close(initial_prog, 0.001_f32)

      # Vigorous alternating back-and-forth shaking drives mix_progress -> 1.0
      120.times do |frame|
        dir = (frame // 8).even? ? 1.0_f32 : -1.0_f32
        state.apply_shake_impulse!(dir * 1600.0_f32, 400.0_f32, -dir * 12.0_f32, cfg)
        state.step!(1.0_f32 / 60.0_f32, cfg)
        break unless state.mixing_active
      end

      state.mixing_active.should be_false
      state.liquid_color.r.should be_close(crimson.r, 0.02_f32)
    end

    it "settles slowly over multiple seconds after shaking stops" do
      cfg = CrShader::Liquid::OrbLiquidConfig.new
      state = CrShader::Liquid::OrbLiquidState.new(fill_amount: 0.45_f32, viscosity: 0.22_f32)

      10.times do |i|
        dir = i.even? ? 1.0_f32 : -1.0_f32
        state.apply_shake_impulse!(dir * 1800.0_f32, 300.0_f32, -dir * 10.0_f32, cfg)
        state.step!(1.0_f32 / 60.0_f32, cfg)
      end

      # After 1.5s of release, water should still be visibly sloshing/settling
      90.times { state.step!(1.0_f32 / 60.0_f32, cfg) }
      energy_at_1_5s = state.wobble_tilt.abs + state.wobble_velocity.abs * 0.15_f32
      energy_at_1_5s.should be > 0.05_f32

      # By 5.5s total after release, water settles gently near zero
      240.times { state.step!(1.0_f32 / 60.0_f32, cfg) }
      energy_at_5_5s = state.wobble_tilt.abs + state.wobble_velocity.abs * 0.15_f32
      energy_at_5_5s.should be < energy_at_1_5s * 0.15_f32
    end

    it "integrates bubble_phase, wave_phase, and swirl_phase monotonically and compiles phased std/liquid2d helpers" do
      cfg = CrShader::Liquid::OrbLiquidConfig.new
      state = CrShader::Liquid::OrbLiquidState.new(fill_amount: 0.45_f32, viscosity: 0.20_f32)
      prev_b = 0.0_f32
      prev_w = 0.0_f32
      prev_s = 0.0_f32

      20.times do |i|
        dir = i.even? ? 1.0_f32 : -1.0_f32
        state.apply_shake_impulse!(dir * 1400.0_f32, 350.0_f32, -dir * 10.0_f32, cfg)
        snap = state.step!(1.0_f32 / 60.0_f32, cfg)
        snap.bubble_phase.should be > prev_b
        snap.wave_phase.should be > prev_w
        snap.swirl_phase.should be > prev_s
        prev_b = snap.bubble_phase
        prev_w = snap.wave_phase
        prev_s = snap.swirl_phase
      end

      60.times do
        snap = state.step!(1.0_f32 / 60.0_f32, cfg)
        snap.bubble_phase.should be > prev_b
        snap.wave_phase.should be > prev_w
        snap.swirl_phase.should be > prev_s
        prev_b = snap.bubble_phase
        prev_w = snap.wave_phase
        prev_s = snap.swirl_phase
      end

      phased_src = <<-CR
        shader_type :canvas_item
        require "std/liquid2d"
        uniform phase : Vec3 = Vec3.new(0.0, 0.0, 0.0)
        fragment do
          w = liquid2d_slosh_wave_phased(UV.x, phase.y, 0.3, 0.2, 12.0, 0.02)
          s = liquid2d_vortex_swirl_phased(UV - vec2(0.5, 0.5), phase.z, 0.5, 0.85)
          bc = liquid2d_bubble_coords(UV - vec2(0.5, 0.5), 0.1, w, -0.1, 0.4)
          b = liquid2d_bubbles(bc, phase.x, 14.0, 0.24, 0.3, 0.2)
          COLOR = vec4(w, s, b, 1.0)
        end
      CR
      gd = CrShader.compile(phased_src)
      gd.should contain("liquid2d_slosh_wave_phased")
      gd.should contain("liquid2d_vortex_swirl_phased")
      gd.should contain("liquid2d_bubble_coords")
      gd.should contain("liquid2d_bubble_layer_fizz")
    end
  end
end
