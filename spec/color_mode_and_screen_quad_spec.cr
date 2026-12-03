require "./spec_helper"
require "../src/crshader/generator/node_generator"

describe "CrShader ColorMode & ScreenQuad" do
  sample_shader = <<-CR
    shader_type :spatial
    sampler grad_tex, hint: :source_color
    def fragment
      vcol = srgb_to_working(COLOR.rgb)
      gcol = source_tex_to_working(texture(grad_tex, UV).rgb)
      srgb = working_to_srgb(vcol * gcol)
      ALBEDO = vcol * gcol
      EMISSION = srgb
    end
  CR

  it "emits OUTPUT_IS_SRGB-branched conversions in default :auto mode for GDShader" do
    code = CrShader::Compiler.new.compile(sample_shader)
    code.should contain("((OUTPUT_IS_SRGB) ? (c) : (srgb_to_linear(c)))")
    code.should contain("((OUTPUT_IS_SRGB) ? (linear_to_srgb(c)) : (c))")
  end

  it "emits direct linear conversions and shakes unused linear_to_srgb when color_mode is :linear" do
    vcol_only = <<-CR
      shader_type :spatial
      sampler grad_tex, hint: :source_color
      def fragment
        ALBEDO = srgb_to_working(COLOR.rgb) * source_tex_to_working(texture(grad_tex, UV).rgb)
      end
    CR
    code = CrShader::Compiler.new(color_mode: CrShader::ColorMode::Linear).compile(vcol_only)
    code.should_not contain("OUTPUT_IS_SRGB")
    code.should contain("srgb_to_linear(c)")
    code.should_not contain("linear_to_srgb")
  end

  it "emits identity vertex color and linear_to_srgb texture decode when color_mode is :srgb" do
    vcol_only = <<-CR
      shader_type :spatial
      sampler grad_tex, hint: :source_color
      def fragment
        ALBEDO = srgb_to_working(COLOR.rgb) * source_tex_to_working(texture(grad_tex, UV).rgb)
      end
    CR
    code = CrShader::Compiler.new(color_mode: CrShader::ColorMode::Srgb).compile(vcol_only)
    code.should_not contain("OUTPUT_IS_SRGB")
    code.should_not contain("srgb_to_linear")
    code.should contain("linear_to_srgb(c)")
  end

  it "supports per-emit_target color_mode and when_feature :color_mode specialization" do
    multi = <<-CR
      emit_target "forward.gdshader", color_mode: :linear
      emit_target "web.gdshader", color_mode: :srgb
      shader_type :spatial
      def fragment
        c = srgb_to_working(COLOR.rgb)
        when_feature :color_mode, :srgb do
          c = c * vec3(1.0, 1.0, 1.0)
        end
        ALBEDO = c
      end
    CR
    outputs = CrShader::Compiler.new.compile_emit_targets(multi, write_disk: false)
    outputs.size.should eq(2)
    outputs[0][2].should contain("srgb_to_linear(c)")
    outputs[1][2].should_not contain("srgb_to_linear")
    outputs[1][2].should contain("vec3(1.0, 1.0, 1.0)")
  end

  it "configures spatial screen_effect with clip-safe Z=0.0, filter_nearest, and blend_mix" do
    post = <<-CR
      screen_effect mode: :spatial, depth: true, filter: :nearest, blend: :mix do |uv, scene_col|
        d = textureLod(depth_texture, uv, 0.0).r
        ALBEDO = scene_col.rgb
        ALPHA = d > 0.5 ? 1.0 : 0.0
      end
    CR
    code = CrShader::Compiler.new.compile(post)
    code.should contain("shader_type spatial;")
    code.should contain("depth_draw_never")
    code.should contain("shadows_disabled")
    code.should contain("ambient_light_disabled")
    code.should contain("blend_mix")
    code.should contain("filter_nearest")
    code.should contain("POSITION = vec4(VERTEX.xy, 0.0, 1.0);")
    code.should contain("textureLod(screen_texture, uv, 0.0)")
  end

  it "emits flip_faces and camera sync in ScreenSpaceMesh NodeGenerator" do
    post = <<-CR
      screen_effect mode: :spatial, depth: true, filter: :nearest do |uv, scene_col|
        scene_col
      end
    CR
    parser = CrShader::DslParser.new
    prog = parser.parse(post)
    node_code = CrShader::NodeGenerator.generate(
      prog,
      CrShader::NodeGenerator::NodeType::ScreenSpaceMesh,
      "OutlineScreenQuadNode",
      "res://shaders/post.crshader",
      post
    )
    node_code.should contain("set_flip_faces")
    node_code.should contain("16384.0_f32")
    node_code.should contain("sync_to_viewport_camera")
  end

  it "lowers pp_if / pp_elif / pp_else / pp_ifdef / pp_ifndef / pp_endif without trailing semicolons" do
    shader = <<-CR
      shader_type :spatial
      uniform albedo_color : Color = Color.new(1.0, 1.0, 1.0, 1.0), hint: :source_color

      def fragment
        srgb = vec3(0.0)
        pp_if("CURRENT_RENDERER == RENDERER_COMPATIBILITY")
        branch_tmp = albedo_color.rgb
        srgb = clamp(branch_tmp, vec3(0.0), vec3(1.0))
        pp_elif("CURRENT_RENDERER == RENDERER_MOBILE")
        branch_tmp = working_to_srgb(albedo_color.rgb)
        srgb = branch_tmp
        pp_else()
        branch_tmp = working_to_srgb(albedo_color.rgb)
        srgb = branch_tmp
        pp_endif()

        pp_ifdef(:EXTRA_TINT)
        srgb = srgb * 0.5
        pp_endif()

        pp_ifndef("DISABLE_EMISSION")
        EMISSION = srgb
        pp_endif()

        ALBEDO = srgb
      end
    CR

    code = CrShader::Compiler.new.compile(shader)
    code.should_not contain("pp_if")
    code.should_not contain("pp_elif")
    code.should_not contain("pp_else")
    code.should_not contain("pp_ifdef")
    code.should_not contain("pp_ifndef")
    code.should_not contain("pp_endif")
    code.should contain("\n#if CURRENT_RENDERER == RENDERER_COMPATIBILITY\n")
    code.should contain("\n#elif CURRENT_RENDERER == RENDERER_MOBILE\n")
    code.should contain("\n#else\n")
    code.should contain("\n#ifdef EXTRA_TINT\n")
    code.should contain("\n#ifndef DISABLE_EMISSION\n")
    code.should contain("\n#endif\n")
    # Mutually exclusive preprocessor branches must each declare branch_tmp
    code.scan("vec3 branch_tmp = ").size.should eq(3)
  end
end
