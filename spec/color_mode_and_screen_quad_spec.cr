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
end
