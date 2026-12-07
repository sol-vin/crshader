# ==============================================================================
# CrShader Language: Standard Library Modules Reference
# ==============================================================================

module CrShader
  module Language
    # CrShader standard library modules available via `require "std/<name>"`.
    #
    # The standard library bundles battle-tested, high-performance shading algorithms
    # that can be imported on-demand into any `.crshader` file with zero runtime overhead.
    # Unused routines are automatically tree-shaken by the CrShader compiler.
    module Std
      # **Standard Math & Geometry (`require "std/math"`)**:
      #
      # Provides essential mathematical functions and utility curves:
      # - `saturate(x)`: Clamps input to `[0.0, 1.0]`.
      # - `lerp(a, b, t)`: Linear interpolation alias.
      # - `remap(val, in_min, in_max, out_min, out_max)`: Linear range remapping.
      # - `rotate_2d(p, angle)`: Fast 2D vector rotation around origin.
      # - `fresnel(power, normal, view)`: Power-law optical Fresnel reflection factor.
      # - `rand(uv)`: 2D UV hashing pseudo-random generator.
      module Math
      end

      # **Procedural Noise & Hashes (`require "std/noise"`)**:
      #
      # Procedural noise routines requiring zero texture fetches:
      # - `hash11(p)` .. `hash33(p)`: Jarzynski & Olano hash functions for procedural seeds.
      # - `value_noise(p)`: Smooth 2D value noise.
      # - `voronoi(p)`: Cellular Voronoi distance calculation.
      # - `simplex_noise_2d(p)`: 2D simplex noise gradient.
      # - `fbm(p, octaves)`: Multi-octave Fractal Brownian Motion for clouds, terrain, and smoke.
      module Noise
      end

      # **Color Science & Grading (`require "std/color"`)**:
      #
      # Professional color space conversion and grading algorithms:
      # - `hsv2rgb(c)`: Converts Hue/Saturation/Value to RGB.
      # - `rgb2hsv(c)`: Converts RGB to Hue/Saturation/Value.
      # - `grayscale(c)`: Photometric ITU-R BT.709 grayscale luminance.
      # - `adjust_contrast(c, contrast)`: S-curve contrast adjustment around midpoint.
      # - `adjust_saturation(c, saturation)`: Saturation adjustment preserving luminance.
      module Color
      end

      # **Stylized & PBR Lighting (`require "std/lighting"`)**:
      #
      # Custom lighting models for the `light` stage:
      # - `cel_shade(n_dot_l, steps)`: Quantized cel/toon shading bands.
      # - `blinn_phong(normal, light_dir, view_dir, shininess)`: Blinn-Phong specular lobe.
      module Lighting
      end

      # **Signed Distance Fields (`require "std/sdf"`)**:
      #
      # Raymarching and procedural geometry SDF primitives:
      # - `sdf_sphere(p, radius)`: Exact distance to a sphere.
      # - `sdf_box(p, b)`: Exact distance to a 3D box.
      # - `smin(a, b, k)`: Polynomial smooth minimum for organic union blending.
      # - `smax(a, b, k)`: Polynomial smooth maximum for organic carving.
      module Sdf
      end

      # **Tonemapping Curves (`require "std/tonemap"`)**:
      #
      # High dynamic range (HDR) display curves:
      # - `aces_tonemap(x)`: Stephen Hill's fitted ACES filmic tonemapper.
      # - `reinhard_tonemap(x)`: Classic photographic Reinhard compression curve.
      module Tonemap
      end

      # **Triplanar Mapping (`require "std/triplanar"`)**:
      #
      # Texture mapping utilities without UV unwrap requirements:
      # - `triplanar_weights(normal)`: Normalized blending weights for X, Y, and Z projections.
      module Triplanar
      end

      # **Post-Processing Utilities (`require "std/post_processing"`)**:
      #
      # Camera and screen-space viewport shader operations:
      # - `linear_depth(depth_sample, inv_proj)`: Linear camera view distance reconstruction.
      # - `luminance(c)`: Perceptual luminance calculation.
      # - `barrel_distortion(uv, distortion)`: Optical lens barrel/pincushion curvature.
      # - `vignette(uv, radius, softness)`: Smooth radial vignette darkening factor.
      module PostProcessing
      end

      # **2D Liquid Vessels & Alchemical Orbs (`require "std/liquid2d"`)**:
      #
      # Single-pass analytical 2D translation of Half-Life: Alyx & bottle liquid shaders
      # for `canvas_item` sprites, SubViewport HUD orbs, and procedural vials:
      # - `liquid2d_gravity_up(model_mat, extra_tilt)`: Extracts scale-safe world-up in local UV space inside `vertex()`.
      # - `liquid2d_horizon_height(p, up_dir, fill_amount, cavity_radius)`: Volume-mapped signed distance to the tilted horizon plane.
      # - `liquid2d_slosh_wave(x_along, time, agitation, viscosity, freq, amp)`: Dual-harmonic inertia ruffle damped by viscosity.
      # - `liquid2d_meniscus_offset(wall_prox, height, power)`: Capillary wall-climb offset near inner glass walls.
      # - `liquid2d_top_cap_sdf(x_along, signed_h, half_width, perspective_tilt)`: Analytical SDF of the faux-3D elliptical top cross-section.
      # - `liquid2d_mask_wall_probe(mask_tex, uv, right_dir, max_radius)`: 6-tap symmetric cavity mask chord probe returning `vec3(x_norm, half_width, wall_prox)`.
      # - `liquid2d_sphere_normal(norm_xy, ripple_slope)`: Pseudo-3D spherical/cylindrical normal for Beer-Lambert depth, Fresnel rim, and UV refraction.
      # - `liquid2d_bubbles(p_grav, time, density, speed, agitation, viscosity)`: Dual-layer gravity-aligned rising carbonation bubbles.
      # - `liquid2d_vortex_swirl(p_grav, time, mix_progress, swirl_strength)`: Spiral marbling weight for swirling eaten ingredients into base liquid.
      # - `liquid2d_mix_oklab(c1, c2, t)`: Gamut-safe perceptual Oklab color mixing without muddy RGB midtones.
      # - `liquid2d_layer_over(dst, src_rgb, src_a)`: Straight-alpha Porter-Duff `over` compositor for multi-layer orb textures with independent opacities.
      module Liquid2D
      end
    end
  end
end
