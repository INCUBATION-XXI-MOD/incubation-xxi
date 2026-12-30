// The XXI lighting's layered material (XxiMaterials; Sprint 17, `--xxi-light`
// only): an opaque textured face whose page has a material set. Bound in place
// of scene_opaque while the look is active, and only then -- see the XXI_MAT
// blocks of scene.gdshaderinc. The maps follow the material set's contract
// (`godot_hd_mat_proto/materials.json`, round r4).
//
// Sprint 18: this file is a TEMPLATE. Each map's sampler is declared only when
// XXI_HAS_<LAYER>_<MAP> is defined, and XxiMaterials.variant_shader() prepends
// those defines to this source for the maps an entry supplies, so a map an
// entry leaves out has no sampler (and the sampler budget follows the entry).
// Loaded as it stands it declares none: every map is neutral. The emissive
// sampler is declared by the include.
//
// Sprint 21: the same template draws the scenery form (XXI_SCENERY, defined by
// XxiMaterials.variant_shader() for an entry with `"form": "scenery"`): a page
// that is not a floor -- the crates -- keeps its own picture as albedo and
// takes a page-space normal and the packed `masks` map (roughness, occlusion,
// wear, dirt), lit per pixel with a specular term; no detail layer, wet zones,
// puddles or reflection pass.
//
// Sprint 22: the scenery form also draws the wall add-ons (XxiProps, with
// XXI_PROP defined): `page` is the add-on material's own tiled picture.
shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, cull_back, depth_draw_opaque;
#define TEXTURED
#define LIT
#define XXI_MAT
#define XXI_GRADE

// The page layer, in the face's own uv.
#ifdef XXI_HAS_PAGE_ALBEDO
uniform sampler2D xxi_page_albedo : filter_linear_mipmap_anisotropic, repeat_enable;
#endif
#ifdef XXI_HAS_PAGE_NORMAL
#ifdef XXI_SCENERY
// The scenery form reads its relief trilinear: anisotropic taps on a crate at a
// grazing angle cost more than they show, and the spread of normals the mips
// average is turned into roughness (xxi_scenery()).
uniform sampler2D xxi_page_normal : filter_linear_mipmap, repeat_enable;
#else
uniform sampler2D xxi_page_normal : filter_linear_mipmap_anisotropic, repeat_enable;
#endif
#endif
#ifdef XXI_HAS_PAGE_ROUGHNESS_OFFSET
uniform sampler2D xxi_page_rough : filter_linear_mipmap, repeat_enable;
#endif
#ifdef XXI_HAS_PAGE_METALNESS_ADD
uniform sampler2D xxi_page_metal : filter_linear_mipmap, repeat_enable;
#endif
#ifdef XXI_HAS_PAGE_WET
uniform sampler2D xxi_page_wet : filter_linear_mipmap, repeat_enable;
#endif
#ifdef XXI_HAS_PAGE_DAMP
uniform sampler2D xxi_page_damp : filter_linear_mipmap, repeat_enable;
#endif
#ifdef XXI_HAS_PAGE_RIM
uniform sampler2D xxi_page_rim : filter_linear_mipmap, repeat_enable;
#endif
#ifdef XXI_HAS_PAGE_DEPTH
uniform sampler2D xxi_page_depth : filter_linear_mipmap, repeat_enable;
#endif
#ifdef XXI_HAS_PAGE_WEAR
uniform sampler2D xxi_page_wear : filter_linear_mipmap, repeat_enable;
#endif
#ifdef XXI_HAS_PAGE_RUST
uniform sampler2D xxi_page_rust : filter_linear_mipmap, repeat_enable;
#endif
#ifdef XXI_HAS_PAGE_DIRT
uniform sampler2D xxi_page_dirt : filter_linear_mipmap, repeat_enable;
#endif
#ifdef XXI_HAS_PAGE_AO
uniform sampler2D xxi_page_ao : filter_linear_mipmap, repeat_enable;
#endif
// Sprint 22: the layered form's packed grey masks (XxiMaterials.PACKS), each in
// place of its four maps: surface (roughness_offset, metalness_add, wear, rust),
// water (wet, damp, rim, depth), grime (dirt, ao).
#ifdef XXI_HAS_PAGE_SURFACE
uniform sampler2D xxi_page_surface : filter_linear_mipmap, repeat_enable;
#endif
#ifdef XXI_HAS_PAGE_WATER
uniform sampler2D xxi_page_water : filter_linear_mipmap, repeat_enable;
#endif
#ifdef XXI_HAS_PAGE_GRIME
uniform sampler2D xxi_page_grime : filter_linear_mipmap, repeat_enable;
#endif
// The scenery form's packed masks: r roughness, g occlusion, b wear, a dirt.
#ifdef XXI_HAS_PAGE_MASKS
uniform sampler2D xxi_page_masks : filter_linear_mipmap, repeat_enable;
#endif
uniform vec2 xxi_page_normal_bias = vec2(0.0);
// The detail layer, tiled by world XZ every `xxi_detail_period` metres from
// `xxi_detail_origin` (the faces' own corner, so the plate seams fall on
// their grid).
#ifdef XXI_HAS_DETAIL_ALBEDO
uniform sampler2D xxi_detail_albedo : filter_linear_mipmap_anisotropic, repeat_enable;
#endif
#ifdef XXI_HAS_DETAIL_NORMAL
uniform sampler2D xxi_detail_normal : filter_linear_mipmap_anisotropic, repeat_enable;
#endif
#ifdef XXI_HAS_DETAIL_ROUGHNESS
uniform sampler2D xxi_detail_rough : filter_linear_mipmap_anisotropic, repeat_enable;
#endif
#ifdef XXI_HAS_DETAIL_METALNESS
uniform sampler2D xxi_detail_metal : filter_linear_mipmap_anisotropic, repeat_enable;
#endif
uniform vec2 xxi_detail_normal_bias = vec2(0.0);
#ifdef XXI_PROP
// Sprint 23: an add-on's grime towards its foot (XxiMaterials.PROP_GRADE_PARAMS)
// and its height over the floor (XxiProps' UV2).
uniform float xxi_prop_grime_height = 0.0;
uniform float xxi_prop_grime_dark = 0.0;
uniform float xxi_prop_grime_rough = 0.0;
varying float xxi_prop_height;
#endif
uniform float xxi_detail_period = 4.0;
uniform vec2 xxi_detail_origin = vec2(0.0);
// Sprint 90, the surface enablers (XxiMaterials; each only where its entry has the data, so
// a set without it compiles exactly the code before them):
// the layered form's parallax height (1 the plate's top) and its tuning
// (XxiMaterials.parallax_uniforms: x depth in metres, y steps, z..w the distance fade in
// metres), with the camera's position for the fade;
#ifdef XXI_HAS_PAGE_HEIGHT
uniform sampler2D xxi_page_height : filter_linear_mipmap, repeat_enable;
uniform vec4 xxi_parallax = vec4(0.012, 3.0, 6.0, 20.0);
varying vec3 xxi_eye_at;
#endif
// the scenery form's own picture, in place of the page (never the `page` uniform);
#ifdef XXI_SCENERY_ALBEDO
uniform sampler2D xxi_scenery_albedo : filter_linear_mipmap_anisotropic, repeat_disable;
#endif
// the per-bay variation (XxiMaterials.vary_uniforms): x the bay in metres, y the variants
// (a 2 x 2 atlas above 1), z the turn (0 none, 1 flip, 2 d4), w the offset (0 or 1; -1 the
// first variant everywhere, the variation left out); the
// grid's origin (x, z); the bits of the maps that vary; half a texel of the atlas.
#ifdef XXI_VARY
uniform vec4 xxi_vary = vec4(2.0, 1.0, 0.0, 0.0);
uniform vec2 xxi_vary_origin = vec2(-1.0);
uniform int xxi_vary_maps = 0;
uniform float xxi_vary_texel = 0.0;
#endif

#include "res://game/shaders/scene.gdshaderinc"
