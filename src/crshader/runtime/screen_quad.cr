module CrShader
  # Quick-setup helper for Godot 4 / Lapis full-screen 3D `QuadMesh` post-processing passes
  # paired with `CrShader`'s `screen_effect mode: :spatial` archetype.
  module ScreenQuad
    extend self

    QUAD_SIZE               =     2.0_f32
    EXTRA_CULL_MARGIN       = 16384.0_f32
    DEFAULT_RENDER_PRIORITY =     120_i64

    {% if @top_level.has_constant?("Godot") %}
      # Creates a `2x2` `Godot::QuadMesh` configured for NDC `POSITION = vec4(VERTEX.xy, 0.0, 1.0)` full-screen passes.
      def create_quad_mesh(flip_faces : Bool = true) : Godot::QuadMesh
        quad = Godot.create(Godot::QuadMesh)
        quad.size = Godot::Vector2.new(QUAD_SIZE, QUAD_SIZE)
        quad.flip_faces = flip_faces
        quad
      end

      # Loads `shader_path` and creates a `Godot::ShaderMaterial` at `render_priority` (draws after scene geometry).
      def create_material(
        shader_path : String,
        render_priority : Int64 = DEFAULT_RENDER_PRIORITY,
      ) : Godot::ShaderMaterial?
        shader = Godot::ResourceLoader.load(
          shader_path,
          "",
          Godot::ResourceLoader::CacheMode::CacheModeReuse
        ).try(&.godot_as?(Godot::Shader))
        return nil if shader.nil? || shader.pointer.null? || !shader.alive?

        mat = Godot.create(Godot::ShaderMaterial)
        mat.shader = shader
        mat.render_priority = render_priority
        mat
      end

      # Creates a configured `Godot::MeshInstance3D` screen-space quad (`extra_cull_margin = 16384.0`, shadows & GI disabled).
      def create_mesh_instance(
        name : String,
        material : Godot::Material? = nil,
        layers : Int64 = 1_i64,
        flip_faces : Bool = true,
        extra_cull_margin : Float32 = EXTRA_CULL_MARGIN,
      ) : Godot::MeshInstance3D
        mi = Godot.create(Godot::MeshInstance3D)
        mi.set_name(name)
        mi.set_mesh(create_quad_mesh(flip_faces: flip_faces))
        mi.set_material_override(material) if material
        mi.extra_cull_margin = extra_cull_margin
        mi.layers = layers
        mi.cast_shadow = Godot::GeometryInstance3D::ShadowCastingSetting::ShadowCastingSettingOff
        mi.gi_mode = Godot::GeometryInstance3D::GIMode::GiModeDisabled
        mi
      end

      # Aligns `quad` to `camera`'s world transform so Godot's frustum & layer culling always keeps the post-pass active.
      def sync_to_camera!(quad : Godot::MeshInstance3D?, camera : Godot::Camera3D?) : Bool
        return false unless q = quad
        return false if q.pointer.null? || !q.alive?
        return false unless cam = camera
        return false if cam.pointer.null? || !cam.alive?
        q.global_transform = cam.global_transform
        true
      end

      # Aligns `quad` to the active `Camera3D` of `viewport` (or `quad.get_viewport` when omitted).
      def sync_to_viewport_camera!(
        quad : Godot::MeshInstance3D?,
        viewport : Godot::Viewport? = nil,
      ) : Bool
        return false unless q = quad
        return false if q.pointer.null? || !q.alive?
        vp = viewport || (q.is_inside_tree ? q.get_viewport : nil)
        return false if vp.nil? || vp.pointer.null? || !vp.alive?
        sync_to_camera!(q, vp.get_camera_3d)
      end
    {% end %}
  end
end
