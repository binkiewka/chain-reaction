"""Headless Blender 5.2.4 Cycles OptiX asset pipeline for Workbench — Chain Reaction."""

import json
import math
import os
import sys

import addon_utils
import bpy
from mathutils import Vector

REPO_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
BLEND_OUT = os.path.join(REPO_ROOT, "art", "blender", "workbench_scene.blend")
MASTERS_DIR = os.path.join(REPO_ROOT, "art", "masters")
GAME_ART_DIR = os.path.join(REPO_ROOT, "game", "assets", "art")
AMBIENTCG_DIR = os.path.expanduser("~/.cache/ambientcg")

SPRITE_SCALE = 2.0  # 2.0 rendered px per 1.0 sim px (2000 px / meter)
PX_PER_M = 1000.0 * SPRITE_SCALE
SIM_W = 1200.0
SIM_H = 700.0


def ensure_dirs() -> None:
    os.makedirs(os.path.dirname(BLEND_OUT), exist_ok=True)
    os.makedirs(MASTERS_DIR, exist_ok=True)
    os.makedirs(GAME_ART_DIR, exist_ok=True)


def sim_to_b(x_sim: float, y_sim: float, z_m: float = 0.0) -> Vector:
    return Vector((x_sim * 0.001, (SIM_H - y_sim) * 0.001, z_m))


def reset_scene() -> bpy.types.Scene:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    try:
        addon_utils.enable("bl_ext.blender_org.ambientcg_material_importer")
    except Exception:
        pass
    scene = bpy.context.scene
    scene.unit_settings.system = "METRIC"
    scene.unit_settings.scale_length = 1.0
    return scene


def configure_cycles(scene: bpy.types.Scene, samples: int = 96) -> None:
    scene.render.engine = "CYCLES"
    prefs = bpy.context.preferences.addons["cycles"].preferences
    configured = False
    for dev_type in ("OPTIX", "CUDA"):
        try:
            prefs.compute_device_type = dev_type
            prefs.get_devices()
            gpu_found = False
            for d in prefs.devices:
                if d.type in ("OPTIX", "CUDA"):
                    d.use = True
                    gpu_found = True
                else:
                    d.use = False
            if gpu_found:
                scene.cycles.device = "GPU"
                scene.cycles.denoiser = "OPTIX" if dev_type == "OPTIX" else "OPENIMAGEDENOISE"
                configured = True
                print(f"[Cycles] Using GPU backend: {dev_type}")
                break
        except Exception as exc:
            print(f"[Cycles] Backend {dev_type} unavailable: {exc}")
    if not configured:
        scene.cycles.device = "CPU"
        scene.cycles.denoiser = "OPENIMAGEDENOISE"
        print("[Cycles] Falling back to CPU")

    scene.cycles.samples = samples
    scene.cycles.use_adaptive_sampling = True
    scene.cycles.adaptive_threshold = 0.015
    scene.cycles.use_denoising = True
    scene.cycles.max_bounces = 8
    scene.cycles.diffuse_bounces = 3
    scene.cycles.glossy_bounces = 4
    scene.cycles.transmission_bounces = 8
    scene.cycles.transparent_max_bounces = 6

    scene.view_settings.view_transform = "AgX"
    try:
        scene.view_settings.look = "AgX - Medium High Contrast"
    except Exception:
        scene.view_settings.look = "None"
    scene.view_settings.exposure = -0.35

    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.render.image_settings.color_depth = "8"


def setup_compositor(scene: bpy.types.Scene) -> None:
    ng = bpy.data.node_groups.new("WorkbenchGlareComp", "CompositorNodeTree")
    scene.compositing_node_group = ng
    ng.interface.new_socket(name="Image", in_out="OUTPUT", socket_type="NodeSocketColor")
    rl = ng.nodes.new("CompositorNodeRLayers")
    glare = ng.nodes.new("CompositorNodeGlare")
    out = ng.nodes.new("NodeGroupOutput")

    for sock_name, val in (
        ("Type", "Fog Glow"),
        ("Quality", "High"),
        ("Threshold", 1.35),
        ("Strength", 0.22),
        ("Size", 0.68),
    ):
        if sock_name in glare.inputs:
            try:
                glare.inputs[sock_name].default_value = val
            except Exception:
                pass
    ng.links.new(rl.outputs["Image"], glare.inputs["Image"])
    ng.links.new(glare.outputs["Image"], out.inputs["Image"])


def setup_workshop_world(scene: bpy.types.Scene) -> None:
    world = bpy.data.worlds.new("WorkshopStudioWorld")
    scene.world = world
    world.use_nodes = True
    nt = world.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputWorld")
    lp = nt.nodes.new("ShaderNodeLightPath")
    mix_cam = nt.nodes.new("ShaderNodeMixShader")
    bg_cam = nt.nodes.new("ShaderNodeBackground")
    bg_cam.inputs["Color"].default_value = (0.015, 0.013, 0.011, 1.0)
    bg_cam.inputs["Strength"].default_value = 0.06

    # Studio softbox reflection environment for chrome steel & glass marbles
    bg_refl = nt.nodes.new("ShaderNodeBackground")
    bg_refl.inputs["Strength"].default_value = 0.85

    tex_coord = nt.nodes.new("ShaderNodeTexCoord")
    sep = nt.nodes.new("ShaderNodeSeparateXYZ")
    nt.links.new(tex_coord.outputs["Generated"], sep.inputs["Vector"])

    ramp_z = nt.nodes.new("ShaderNodeValToRGB")
    ramp_z.color_ramp.elements[0].position = 0.28
    ramp_z.color_ramp.elements[0].color = (0.02, 0.018, 0.016, 1.0)
    ramp_z.color_ramp.elements[1].position = 0.72
    ramp_z.color_ramp.elements[1].color = (0.35, 0.32, 0.29, 1.0)
    e_warm = ramp_z.color_ramp.elements.new(0.88)
    e_warm.color = (1.10, 0.84, 0.56, 1.0)

    ramp_x = nt.nodes.new("ShaderNodeValToRGB")
    ramp_x.color_ramp.elements[0].position = 0.20
    ramp_x.color_ramp.elements[0].color = (1.05, 0.82, 0.52, 1.0)
    ramp_x.color_ramp.elements[1].position = 0.80
    ramp_x.color_ramp.elements[1].color = (0.48, 0.66, 0.94, 1.0)

    mix_col = nt.nodes.new("ShaderNodeMix")
    mix_col.data_type = "RGBA"
    mix_col.blend_type = "MULTIPLY"
    mix_col.inputs["Factor"].default_value = 0.78

    nt.links.new(sep.outputs["Z"], ramp_z.inputs["Fac"])
    nt.links.new(sep.outputs["X"], ramp_x.inputs["Fac"])
    rgba_in_w = lambda n, k: next(s for s in n.inputs if s.name == k and s.type == "RGBA")
    rgba_out_w = lambda n, k: next(s for s in n.outputs if s.name == k and s.type == "RGBA")
    nt.links.new(ramp_z.outputs["Color"], rgba_in_w(mix_col, "A"))
    nt.links.new(ramp_x.outputs["Color"], rgba_in_w(mix_col, "B"))
    nt.links.new(rgba_out_w(mix_col, "Result"), bg_refl.inputs["Color"])

    nt.links.new(lp.outputs["Is Camera Ray"], mix_cam.inputs["Fac"])
    nt.links.new(bg_refl.outputs["Background"], mix_cam.inputs[1])
    nt.links.new(bg_cam.outputs["Background"], mix_cam.inputs[2])
    nt.links.new(mix_cam.outputs["Shader"], out.inputs["Surface"])


def load_image(path: str, colorspace: str) -> bpy.types.Image | None:
    if not os.path.exists(path):
        return None
    img = bpy.data.images.load(path, check_existing=True)
    img.colorspace_settings.name = colorspace
    return img


def make_pbr_material(
    name: str,
    folder: str,
    uv_scale: tuple[float, float, float] = (2.0, 2.0, 2.0),
    tint: tuple[float, float, float, float] = (1.0, 1.0, 1.0, 1.0),
    roughness_bias: float = 0.0,
    bump_dist: float = 0.002,
    bump_strength: float = 0.45,
    ao_dist: float = 0.03,
    ao_dark: float = 0.30,
    metallic_override: float | None = None,
) -> bpy.types.Material:
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    mat.displacement_method = "BUMP"
    nt = mat.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    prefix = os.path.join(AMBIENTCG_DIR, folder, f"{folder}-JPG")
    col_img = load_image(f"{prefix}_Color.jpg", "sRGB")
    rough_img = load_image(f"{prefix}_Roughness.jpg", "Non-Color")
    metal_img = load_image(f"{prefix}_Metalness.jpg", "Non-Color")
    disp_img = load_image(f"{prefix}_Displacement.jpg", "Non-Color")

    tc = nt.nodes.new("ShaderNodeTexCoord")
    mp = nt.nodes.new("ShaderNodeMapping")
    mp.inputs["Scale"].default_value = uv_scale
    nt.links.new(tc.outputs["Object"], mp.inputs["Vector"])

    def add_tex(img: bpy.types.Image | None) -> bpy.types.Node | None:
        if img is None:
            return None
        node = nt.nodes.new("ShaderNodeTexImage")
        node.image = img
        node.projection = "BOX"
        node.projection_blend = 0.2
        nt.links.new(mp.outputs["Vector"], node.inputs["Vector"])
        return node

    def rgba_in(node: bpy.types.Node, name: str) -> bpy.types.NodeSocket:
        return next(s for s in node.inputs if s.name == name and s.type == "RGBA")

    def rgba_out(node: bpy.types.Node, name: str) -> bpy.types.NodeSocket:
        return next(s for s in node.outputs if s.name == name and s.type == "RGBA")

    col_node = add_tex(col_img)
    if col_node is not None:
        tint_mix = nt.nodes.new("ShaderNodeMix")
        tint_mix.data_type = "RGBA"
        tint_mix.blend_type = "MULTIPLY"
        tint_mix.inputs[0].default_value = 1.0
        rgba_in(tint_mix, "B").default_value = tint
        nt.links.new(col_node.outputs["Color"], rgba_in(tint_mix, "A"))

        ao = nt.nodes.new("ShaderNodeAmbientOcclusion")
        ao.samples = 8
        ao.inputs["Distance"].default_value = ao_dist
        ao_ramp = nt.nodes.new("ShaderNodeValToRGB")
        ao_ramp.color_ramp.elements[0].position = 0.15
        ao_ramp.color_ramp.elements[0].color = (1.0 - ao_dark, 1.0 - ao_dark, 1.0 - ao_dark, 1.0)
        ao_ramp.color_ramp.elements[1].position = 0.85
        ao_ramp.color_ramp.elements[1].color = (1.0, 1.0, 1.0, 1.0)
        nt.links.new(ao.outputs["AO"], ao_ramp.inputs["Fac"])

        ao_mix = nt.nodes.new("ShaderNodeMix")
        ao_mix.data_type = "RGBA"
        ao_mix.blend_type = "MULTIPLY"
        ao_mix.inputs[0].default_value = 1.0
        nt.links.new(rgba_out(tint_mix, "Result"), rgba_in(ao_mix, "A"))
        nt.links.new(ao_ramp.outputs["Color"], rgba_in(ao_mix, "B"))
        nt.links.new(rgba_out(ao_mix, "Result"), bsdf.inputs["Base Color"])
    else:
        bsdf.inputs["Base Color"].default_value = tint

    rough_node = add_tex(rough_img)
    if rough_node is not None:
        if abs(roughness_bias) > 0.001:
            math_r = nt.nodes.new("ShaderNodeMath")
            math_r.operation = "ADD"
            math_r.use_clamp = True
            math_r.inputs[1].default_value = roughness_bias
            nt.links.new(rough_node.outputs["Color"], math_r.inputs[0])
            nt.links.new(math_r.outputs["Value"], bsdf.inputs["Roughness"])
        else:
            nt.links.new(rough_node.outputs["Color"], bsdf.inputs["Roughness"])

    if metallic_override is not None:
        bsdf.inputs["Metallic"].default_value = metallic_override
    else:
        metal_node = add_tex(metal_img)
        if metal_node is not None:
            nt.links.new(metal_node.outputs["Color"], bsdf.inputs["Metallic"])

    disp_node = add_tex(disp_img)
    if disp_node is not None:
        bump = nt.nodes.new("ShaderNodeBump")
        bump.inputs["Distance"].default_value = bump_dist
        bump.inputs["Strength"].default_value = bump_strength
        nt.links.new(disp_node.outputs["Color"], bump.inputs["Height"])
        nt.links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])

    return mat


def make_brass_material(name: str = "MachinedBrass", lit: bool = False) -> bpy.types.Material:
    mat = make_pbr_material(
        name,
        "Metal049A_2K",
        uv_scale=(8.0, 8.0, 8.0),
        tint=(0.88, 0.62, 0.20, 1.0) if not lit else (1.0, 0.78, 0.30, 1.0),
        roughness_bias=-0.08,
        bump_dist=0.0012,
        bump_strength=0.22,
        ao_dist=0.015,
        ao_dark=0.32,
        metallic_override=0.96,
    )
    bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Coat Weight"].default_value = 0.20
    bsdf.inputs["Coat Roughness"].default_value = 0.06
    if lit:
        bsdf.inputs["Emission Color"].default_value = (1.0, 0.65, 0.14, 1.0)
        bsdf.inputs["Emission Strength"].default_value = 0.85
    return mat


def make_acrylic_material(name: str = "SmudgedAcrylic") -> bpy.types.Material:
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Base Color"].default_value = (0.72, 0.80, 0.88, 1.0)
    bsdf.inputs["Transmission Weight"].default_value = 0.88
    bsdf.inputs["IOR"].default_value = 1.49
    bsdf.inputs["Coat Weight"].default_value = 0.40
    bsdf.inputs["Coat Roughness"].default_value = 0.04

    tc = nt.nodes.new("ShaderNodeTexCoord")
    noise = nt.nodes.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = 38.0
    noise.inputs["Detail"].default_value = 8.0
    mr = nt.nodes.new("ShaderNodeMapRange")
    mr.inputs["From Min"].default_value = 0.35
    mr.inputs["From Max"].default_value = 0.75
    mr.inputs["To Min"].default_value = 0.05
    mr.inputs["To Max"].default_value = 0.26
    nt.links.new(tc.outputs["Object"], noise.inputs["Vector"])
    nt.links.new(noise.outputs["Fac"], mr.inputs["Value"])
    nt.links.new(mr.outputs["Result"], bsdf.inputs["Roughness"])
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat


def make_glass_marble_material(name: str, color: tuple[float, float, float]) -> bpy.types.Material:
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Base Color"].default_value = (color[0], color[1], color[2], 1.0)
    bsdf.inputs["Roughness"].default_value = 0.025
    bsdf.inputs["IOR"].default_value = 1.52
    bsdf.inputs["Transmission Weight"].default_value = 0.92
    bsdf.inputs["Coat Weight"].default_value = 0.55
    bsdf.inputs["Coat Roughness"].default_value = 0.015
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat


def make_marble_ribbon_material(name: str, color: tuple[float, float, float]) -> bpy.types.Material:
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.12
    bsdf.inputs["Emission Color"].default_value = (*color, 1.0)
    bsdf.inputs["Emission Strength"].default_value = 0.25
    return mat


def make_steel_ball_material() -> bpy.types.Material:
    mat = make_pbr_material(
        "ChromeSteelBall",
        "Metal049A_2K",
        uv_scale=(20.0, 20.0, 20.0),
        tint=(0.76, 0.80, 0.86, 1.0),
        roughness_bias=-0.20,
        bump_dist=0.0004,
        bump_strength=0.08,
        ao_dist=0.01,
        ao_dark=0.15,
        metallic_override=0.99,
    )
    bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Coat Weight"].default_value = 0.40
    bsdf.inputs["Coat Roughness"].default_value = 0.025
    return mat


def make_emissive_material(name: str, color: tuple[float, float, float], strength: float) -> bpy.types.Material:
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Emission Color"].default_value = (*color, 1.0)
    bsdf.inputs["Emission Strength"].default_value = strength
    return mat


def add_bevel(obj: bpy.types.Object, width: float = 0.0012, segments: int = 3) -> None:
    mod = obj.modifiers.new("Bevel", "BEVEL")
    mod.width = width
    mod.segments = segments
    mod.limit_method = "ANGLE"
    mod.angle_limit = math.radians(30.0)


def link_to_collection(obj: bpy.types.Object, col: bpy.types.Collection) -> None:
    for c in list(obj.users_collection):
        c.objects.unlink(obj)
    col.objects.link(obj)


def create_box(
    name: str,
    center: Vector,
    size: Vector,
    mat: bpy.types.Material,
    col: bpy.types.Collection,
    bevel: float = 0.0012,
    rot_euler: tuple[float, float, float] = (0.0, 0.0, 0.0),
) -> bpy.types.Object:
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=center, rotation=rot_euler)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    if bevel > 0.0:
        add_bevel(obj, bevel, 2)
    obj.data.materials.append(mat)
    link_to_collection(obj, col)
    return obj


def create_cyl(
    name: str,
    center: Vector,
    radius: float,
    depth: float,
    mat: bpy.types.Material,
    col: bpy.types.Collection,
    verts: int = 36,
    rot_euler: tuple[float, float, float] = (0.0, 0.0, 0.0),
    bevel: float = 0.0006,
) -> bpy.types.Object:
    bpy.ops.mesh.primitive_cylinder_add(
        vertices=verts, radius=radius, depth=depth, location=center, rotation=rot_euler
    )
    obj = bpy.context.active_object
    obj.name = name
    for poly in obj.data.polygons:
        poly.use_smooth = True
    if bevel > 0.0:
        add_bevel(obj, bevel, 2)
    obj.data.materials.append(mat)
    link_to_collection(obj, col)
    return obj


def build_lighting(scene: bpy.types.Scene) -> bpy.types.Collection:
    col = bpy.data.collections.new("Lighting")
    scene.collection.children.link(col)

    def add_area(
        name: str,
        loc: Vector,
        target: Vector,
        energy: float,
        temp: float,
        size: float,
        spread_deg: float,
        size_y: float | None = None,
    ) -> None:
        ld = bpy.data.lights.new(name, type="AREA")
        ld.energy = energy
        ld.use_temperature = True
        ld.temperature = temp
        ld.normalize = True
        ld.spread = math.radians(spread_deg)
        if size_y is not None:
            ld.shape = "RECTANGLE"
            ld.size = size
            ld.size_y = size_y
        else:
            ld.shape = "SQUARE"
            ld.size = size
        obj = bpy.data.objects.new(name, ld)
        col.objects.link(obj)
        obj.location = loc
        fwd = (target - loc).normalized()
        obj.rotation_mode = "QUATERNION"
        obj.rotation_quaternion = fwd.to_track_quat("-Z", "Y")

    # Warm 3100K amber task light from top-left front (calibrated for AgX contrast)
    add_area(
        "KeyAmberTask",
        Vector((-0.18, 0.88, 0.68)),
        Vector((0.46, 0.36, -0.01)),
        energy=6.0,
        temp=3100.0,
        size=0.48,
        spread_deg=58.0,
    )
    # Soft cool window fill from right front
    add_area(
        "FillCoolWindow",
        Vector((1.42, 0.44, 0.82)),
        Vector((0.60, 0.35, -0.01)),
        energy=4.0,
        temp=7400.0,
        size=0.86,
        spread_deg=90.0,
    )
    # Overhead raking strip for rail bevels and brushed metal glints
    add_area(
        "RimOverheadStrip",
        Vector((0.58, 0.80, 0.26)),
        Vector((0.58, 0.35, -0.01)),
        energy=4.0,
        temp=4400.0,
        size=1.05,
        size_y=0.14,
        spread_deg=78.0,
    )
    return col


def make_backdrop_brushed_rail(source: bpy.types.Material) -> bpy.types.Material:
    """Backdrop-only aluminum finish with fine directional brushing."""
    mat = source.copy()
    mat.name = "BackdropBrushedAluminum"
    nt = mat.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Metallic"].default_value = 0.90
    # Blender 5.2 Principled exposes anisotropy under a version-dependent socket.
    for socket_name in ("Anisotropic IOR Level", "Anisotropic"):
        if socket_name in bsdf.inputs:
            bsdf.inputs[socket_name].default_value = 0.28
            break
    tc = nt.nodes.new("ShaderNodeTexCoord")
    mapping = nt.nodes.new("ShaderNodeMapping")
    # Keep variation nearly constant along rail length, finely changing across
    # its narrow width to produce longitudinal brushed grain.
    mapping.inputs["Scale"].default_value = (0.20, 520.0, 1.0)
    nt.links.new(tc.outputs["Object"], mapping.inputs["Vector"])
    noise = nt.nodes.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = 1.0
    noise.inputs["Detail"].default_value = 1.0
    nt.links.new(mapping.outputs["Vector"], noise.inputs["Vector"])
    rough = nt.nodes.new("ShaderNodeMapRange")
    rough.inputs["From Min"].default_value = 0.0
    rough.inputs["From Max"].default_value = 1.0
    rough.inputs["To Min"].default_value = 0.22
    rough.inputs["To Max"].default_value = 0.42
    nt.links.new(noise.outputs["Fac"], rough.inputs["Value"])
    nt.links.new(rough.outputs["Result"], bsdf.inputs["Roughness"])
    brush = nt.nodes.new("ShaderNodeTexWave")
    brush.wave_type = "BANDS"
    brush.bands_direction = "Y"
    brush.inputs["Scale"].default_value = 1.0
    brush.inputs["Distortion"].default_value = 0.18
    nt.links.new(mapping.outputs["Vector"], brush.inputs["Vector"])
    bump = nt.nodes.new("ShaderNodeBump")
    bump.inputs["Distance"].default_value = 0.000045
    bump.inputs["Strength"].default_value = 0.22
    nt.links.new(brush.outputs["Color"], bump.inputs["Height"])
    nt.links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
    return mat


def make_backdrop_smudged_acrylic(source: bpy.types.Material) -> bpy.types.Material:
    """Backdrop-only transparent acrylic with sparse roughness smudges."""
    mat = source.copy()
    mat.name = "BackdropSmudgedAcrylic"
    nt = mat.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    tc = next(n for n in nt.nodes if n.type == "TEX_COORD")
    patch = next(n for n in nt.nodes if n.type == "TEX_NOISE")
    patch.inputs["Scale"].default_value = 6.0
    patch.inputs["Detail"].default_value = 3.0
    patch.inputs["Roughness"].default_value = 0.72
    # Sparse noise islands: clean acrylic stays glossy, broad patches catch light.
    for node in nt.nodes:
        if node.type == "MAP_RANGE":
            node.inputs["To Min"].default_value = 0.055
            node.inputs["To Max"].default_value = 0.22
    scratch_map = nt.nodes.new("ShaderNodeMapping")
    scratch_map.inputs["Scale"].default_value = (900.0, 0.05, 1.0)
    nt.links.new(tc.outputs["Object"], scratch_map.inputs["Vector"])
    scratches = nt.nodes.new("ShaderNodeTexNoise")
    scratches.inputs["Scale"].default_value = 1.0
    scratches.inputs["Detail"].default_value = 1.0
    scratches.inputs["Roughness"].default_value = 0.42
    nt.links.new(scratch_map.outputs["Vector"], scratches.inputs["Vector"])
    bump = nt.nodes.new("ShaderNodeBump")
    bump.inputs["Distance"].default_value = 0.000045
    bump.inputs["Strength"].default_value = 0.18
    nt.links.new(scratches.outputs["Fac"], bump.inputs["Height"])
    nt.links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
    return mat


def build_backdrop(scene: bpy.types.Scene, mats: dict[str, bpy.types.Material]) -> bpy.types.Collection:
    col = bpy.data.collections.new("BenchBackdrop")
    scene.collection.children.link(col)

    mat_z = -0.026
    rail_material = make_backdrop_brushed_rail(mats["alu_rail"])
    acrylic_material = make_backdrop_smudged_acrylic(mats["acrylic"])
    create_box(
        "RubberMat",
        Vector((0.60, 0.35, mat_z - 0.008)),
        Vector((1.24, 0.72, 0.016)),
        mats["rubber_mat"],
        col,
        bevel=0.0,
    )
    # Keep the playfield free of an artificial blanket grid. The baked rubber
    # texture supplies restrained wear; placement/debug guides stay in Godot.

    # Broad 42 px top measuring rail frames the playfield without changing its camera.
    rail_c = sim_to_b(600.0, 21.0, -0.008)
    create_box("MeasuringRail", rail_c, Vector((1.22, 0.042, 0.030)), rail_material, col, bevel=0.0022)
    for tx in range(20, 1200, 20):
        is_major = tx % 100 == 0
        tick_h = 0.012 if is_major else 0.006
        tick_w = 0.0018 if is_major else 0.0011
        tc = sim_to_b(float(tx), 42.0 - tick_h * 500.0, 0.0082)
        create_box(f"Tick_{tx}", tc, Vector((tick_w, tick_h, 0.0010)), mats["dark_steel"], col, bevel=0.0)
    for bx in (40.0, 320.0, 600.0, 880.0, 1160.0):
        create_cyl(
            f"RailBolt_{int(bx)}",
            sim_to_b(bx, 12.0, 0.0084),
            0.0044,
            0.0022,
            mats["chrome"],
            col,
            verts=18,
        )

    # Bottom oiled butcher-block oak bench apron + steel trim: [0, 680, 1200, 20]
    create_box(
        "OakBenchApron",
        sim_to_b(600.0, 691.5, -0.009),
        Vector((1.22, 0.018, 0.034)),
        mats["oak_bench"],
        col,
        bevel=0.0014,
    )
    create_box(
        "FloorSteelTrim",
        sim_to_b(600.0, 681.5, -0.006),
        Vector((1.20, 0.003, 0.028)),
        mats["dark_steel"],
        col,
        bevel=0.0006,
    )

    # Side walls: [-20,0,20,700] and [1190,0,20,700]
    create_box(
        "WallLeft",
        sim_to_b(-10.0, 350.0, -0.008),
        Vector((0.020, 0.700, 0.030)),
        mats["dark_steel"],
        col,
        bevel=0.0015,
    )
    create_box(
        "WallRight",
        sim_to_b(1200.0, 350.0, -0.008),
        Vector((0.020, 0.700, 0.030)),
        mats["dark_steel"],
        col,
        bevel=0.0015,
    )

    # 30 px transparent side shields stop above the fixed bell housing region.
    # Their visible edge strips frame, but do not cover, active fixture surfaces.
    for side_name, x_sim in (("AcrylicLeft", 15.0), ("AcrylicRight", 1185.0)):
        create_box(
            side_name,
            sim_to_b(x_sim, 285.0, -0.004),
            Vector((0.030, 0.550, 0.014)),
            acrylic_material,
            col,
            bevel=0.0022,
        )
        for sy in (80.0, 285.0, 490.0):
            # Recessed-looking stainless washers seat the existing standoffs.
            create_cyl(
                f"{side_name}_Washer_{int(sy)}",
                sim_to_b(x_sim, sy, 0.0042),
                0.0072,
                0.0015,
                mats["dark_steel"],
                col,
                verts=24,
            )
            create_cyl(
                f"{side_name}_Standoff_{int(sy)}",
                sim_to_b(x_sim, sy, 0.0055),
                0.0038,
                0.003,
                mats["chrome"],
                col,
                verts=24,
            )

    for bname, bx_s in (("CornerL", 6.0), ("CornerR", 1184.0)):
        create_box(
            bname,
            sim_to_b(bx_s, 28.0, 0.007),
            Vector((0.018, 0.016, 0.003)),
            mats["brass"],
            col,
            bevel=0.0005,
        )

    # Bell housing: [1150, 596, 40, 84]
    hc = sim_to_b(1170.0, 638.0, -0.005)
    create_box("BellHousing", hc, Vector((0.040, 0.084, 0.028)), mats["housing"], col, bevel=0.0018)
    create_box(
        "BellHousingFace",
        sim_to_b(1170.0, 638.0, 0.0095),
        Vector((0.032, 0.074, 0.002)),
        mats["dark_steel"],
        col,
        bevel=0.0006,
    )
    create_cyl(
        "PlungerBushing",
        sim_to_b(1150.0, 650.0, 0.0),
        0.010,
        0.006,
        mats["brass"],
        col,
        verts=24,
        rot_euler=(0.0, math.pi * 0.5, 0.0),
    )
    for bx_o in (-11.0, 11.0):
        for by_o in (-30.0, 30.0):
            create_cyl(
                f"HousingBolt_{int(bx_o)}_{int(by_o)}",
                sim_to_b(1170.0 + bx_o, 638.0 + by_o, 0.0108),
                0.0026,
                0.002,
                mats["chrome"],
                col,
                verts=14,
            )
    create_box(
        "BellMountStem",
        sim_to_b(1170.0, 593.0, -0.002),
        Vector((0.008, 0.014, 0.010)),
        mats["chrome"],
        col,
        bevel=0.0005,
    )
    return col


def build_sprite_collections(
    scene: bpy.types.Scene, mats: dict[str, bpy.types.Material]
) -> dict[str, dict]:
    specs: dict[str, dict] = {}

    def new_col(cname: str) -> bpy.types.Collection:
        c = bpy.data.collections.new(cname)
        scene.collection.children.link(c)
        return c

    # 1. Glass Marbles (r=11mm -> 64x64 sprite, pivot=(32,32)) with internal cat's-eye ribbon
    for variant, mat_key, rib_key in (
        ("marble_amber", "glass_amber", "rib_amber"),
        ("marble_teal", "glass_teal", "rib_teal"),
        ("marble_rose", "glass_rose", "rib_rose"),
        ("marble_cobalt", "glass_cobalt", "rib_cobalt"),
    ):
        c = new_col(f"Spr_{variant}")
        bpy.ops.mesh.primitive_uv_sphere_add(segments=48, ring_count=32, radius=0.011, location=(0, 0, 0))
        sph = bpy.context.active_object
        sph.name = f"{variant}_Mesh"
        for p in sph.data.polygons:
            p.use_smooth = True
        sph.data.materials.append(mats[mat_key])
        link_to_collection(sph, c)

        # Internal cat's-eye glass ribbon
        bpy.ops.mesh.primitive_uv_sphere_add(segments=24, ring_count=16, radius=0.0068, location=(0, 0, 0))
        rib = bpy.context.active_object
        rib.name = f"{variant}_Ribbon"
        rib.scale = (0.34, 1.0, 0.45)
        rib.rotation_euler = (0.2, 0.3, 0.55)
        for p in rib.data.polygons:
            p.use_smooth = True
        rib.data.materials.append(mats[rib_key])
        link_to_collection(rib, c)

        specs[variant] = {"col": c, "w": 64, "h": 64, "px": 32, "py": 32}

    # 2. Steel ball (r=13mm -> 64x64 sprite, pivot=(32,32))
    c_steel = new_col("Spr_steel_ball")
    bpy.ops.mesh.primitive_uv_sphere_add(segments=48, ring_count=32, radius=0.013, location=(0, 0, 0))
    sb = bpy.context.active_object
    sb.name = "SteelBall_Mesh"
    for p in sb.data.polygons:
        p.use_smooth = True
    sb.data.materials.append(mats["steel_ball"])
    link_to_collection(sb, c_steel)
    specs["steel_ball"] = {"col": c_steel, "w": 64, "h": 64, "px": 32, "py": 32}

    # 3. Spool (r=20mm -> 96x96 sprite, pivot=(48,48)) — cylinders face +Z!
    c_spool = new_col("Spr_spool")
    create_cyl("SpoolFlange", Vector((0, 0, 0)), 0.020, 0.012, mats["beech_wood"], c_spool, verts=48)
    create_cyl(
        "SpoolThreadRing",
        Vector((0, 0, 0.0052)),
        0.0145,
        0.0030,
        mats["thread_copper"],
        c_spool,
        verts=48,
        bevel=0.0004,
    )
    create_cyl(
        "SpoolHubRim",
        Vector((0, 0, 0.0062)),
        0.0065,
        0.0028,
        mats["brass"],
        c_spool,
        verts=32,
        bevel=0.0004,
    )
    create_cyl(
        "SpoolBoreHole",
        Vector((0, 0, 0.0069)),
        0.0034,
        0.0028,
        mats["dark_bore"],
        c_spool,
        verts=24,
        bevel=0.0,
    )
    for i in range(4):
        ang = i * math.pi * 0.5
        hx = math.cos(ang) * 0.0165
        hy = math.sin(ang) * 0.0165
        create_cyl(
            f"SpoolIndexHole_{i}",
            Vector((hx, hy, 0.0058)),
            0.0022,
            0.002,
            mats["dark_bore"],
            c_spool,
            verts=18,
            bevel=0.0,
        )
        create_box(
            f"SpoolSpoke_{i}",
            Vector((math.cos(ang) * 0.0108, math.sin(ang) * 0.0108, 0.0065)),
            Vector((0.0085, 0.0020, 0.0014)),
            mats["dark_bore"],
            c_spool,
            bevel=0.0,
            rot_euler=(0.0, 0.0, ang),
        )
    specs["spool"] = {"col": c_spool, "w": 96, "h": 96, "px": 48, "py": 48}

    # 4. Straight Ramp (220x12 mm -> 464x48 sprite, pivot=(232,24))
    c_ramp = new_col("Spr_ramp")
    create_box("RampBody", Vector((0, 0, 0)), Vector((0.220, 0.012, 0.022)), mats["alu_rail"], c_ramp, bevel=0.0014)
    create_box(
        "RampTopTrack",
        Vector((0, 0.0052, 0.002)),
        Vector((0.218, 0.0022, 0.020)),
        mats["chrome"],
        c_ramp,
        bevel=0.0004,
    )
    create_box(
        "RampGroove",
        Vector((0, -0.001, 0.0108)),
        Vector((0.184, 0.0032, 0.0014)),
        mats["dark_steel"],
        c_ramp,
        bevel=0.0,
    )
    for rx in (-0.100, 0.100):
        create_cyl(
            f"RampBolt_{int(rx*1000)}",
            Vector((rx, 0.0, 0.0108)),
            0.0026,
            0.0018,
            mats["chrome"],
            c_ramp,
            verts=16,
        )
    specs["ramp"] = {"col": c_ramp, "w": 464, "h": 48, "px": 232, "py": 24}

    # 5. Seesaw Stand (540x180, pivot=(270,20)) — bolts & pivot pin face +Z!
    c_stand = new_col("Spr_seesaw_stand")
    create_box(
        "SeesawBase",
        Vector((0.0, -0.064, 0.0)),
        Vector((0.250, 0.008, 0.026)),
        mats["dark_steel"],
        c_stand,
        bevel=0.0012,
    )
    bm_verts = [
        (0.0, 0.0, -0.010),
        (-0.025, -0.060, -0.010),
        (0.025, -0.060, -0.010),
        (0.0, 0.0, 0.010),
        (-0.025, -0.060, 0.010),
        (0.025, -0.060, 0.010),
    ]
    mesh = bpy.data.meshes.new("FulcrumMesh")
    mesh.from_pydata(bm_verts, [], [(0, 2, 1), (3, 4, 5), (0, 1, 4, 3), (1, 2, 5, 4), (2, 0, 3, 5)])
    mesh.update()
    tri_obj = bpy.data.objects.new("SeesawFulcrum", mesh)
    c_stand.objects.link(tri_obj)
    tri_obj.data.materials.append(mats["housing"])
    add_bevel(tri_obj, 0.0010, 2)

    for side in (-1.0, 1.0):
        px = side * 0.112
        create_box(
            f"StopPost_{int(side)}",
            Vector((px, -0.048, 0.0)),
            Vector((0.008, 0.024, 0.018)),
            mats["dark_steel"],
            c_stand,
            bevel=0.0008,
        )
        create_box(
            f"StopCap_{int(side)}",
            Vector((px, -0.036, 0.0)),
            Vector((0.010, 0.004, 0.020)),
            mats["red_rubber"],
            c_stand,
            bevel=0.0006,
        )
    for bx in (-0.112, -0.018, 0.018, 0.112):
        create_cyl(
            f"BaseBolt_{int(bx*1000)}",
            Vector((bx, -0.064, 0.0128)),
            0.0024,
            0.002,
            mats["chrome"],
            c_stand,
            verts=14,
        )
    create_cyl(
        "FulcrumPivotPin",
        Vector((0.0, 0.0, 0.003)),
        0.0048,
        0.020,
        mats["brass"],
        c_stand,
        verts=24,
    )
    specs["seesaw_stand"] = {"col": c_stand, "w": 540, "h": 180, "px": 270, "py": 20}

    # 6. Seesaw Plank (unflipped & flipped): 512x80, pivot=(256, 52)
    for flipped, pname in ((False, "seesaw_plank"), (True, "seesaw_plank_flipped")):
        c_pl = new_col(f"Spr_{pname}")
        create_box(
            f"{pname}_Wood",
            Vector((0.0, 0.0, 0.004)),
            Vector((0.240, 0.010, 0.018)),
            mats["beech_wood"],
            c_pl,
            bevel=0.0012,
        )
        lip_x = 0.117 if flipped else -0.117
        create_box(
            f"{pname}_Lip",
            Vector((lip_x, 0.013, 0.004)),
            Vector((0.006, 0.016, 0.018)),
            mats["brass"],
            c_pl,
            bevel=0.0008,
        )
        create_cyl(f"{pname}_Collar", Vector((0.0, 0.0, 0.013)), 0.0055, 0.004, mats["brass"], c_pl, verts=24)
        create_cyl(f"{pname}_Pin", Vector((0.0, 0.0, 0.0145)), 0.0026, 0.003, mats["chrome"], c_pl, verts=16)
        specs[pname] = {"col": c_pl, "w": 512, "h": 80, "px": 256, "py": 52}

    # 7. Bell Plunger (idle & lit): 96x112, pivot=(32, 56)
    for lit, bname in ((False, "bell_plunger_idle"), (True, "bell_plunger_lit")):
        c_bp = new_col(f"Spr_{bname}")
        create_box(
            f"{bname}_Cap",
            Vector((0.0, 0.0, 0.0)),
            Vector((0.016, 0.044, 0.022)),
            mats["brass_lit" if lit else "brass"],
            c_bp,
            bevel=0.0018,
        )
        create_box(
            f"{bname}_StrikePad",
            Vector((-0.0072, 0.0, 0.0)),
            Vector((0.0024, 0.036, 0.018)),
            mats["chrome"],
            c_bp,
            bevel=0.0005,
        )
        create_cyl(
            f"{bname}_Shaft",
            Vector((0.018, 0.0, 0.0)),
            0.0055,
            0.026,
            mats["chrome"],
            c_bp,
            verts=24,
            rot_euler=(0.0, math.pi * 0.5, 0.0),
        )
        if lit:
            create_box(
                f"{bname}_GlowRing",
                Vector((0.006, 0.0, 0.002)),
                Vector((0.004, 0.038, 0.023)),
                mats["amber_led"],
                c_bp,
                bevel=0.0006,
            )
        specs[bname] = {"col": c_bp, "w": 96, "h": 112, "px": 32, "py": 56}

    # 8. Bell Dome (idle & lit): 160x160, pivot=(80, 128)
    for lit, dname in ((False, "bell_dome_idle"), (True, "bell_dome_lit")):
        c_bd = new_col(f"Spr_{dname}")
        bpy.ops.mesh.primitive_uv_sphere_add(segments=48, ring_count=32, radius=0.022, location=(0.0, 0.024, 0.0))
        dome = bpy.context.active_object
        dome.name = f"{dname}_Dome"
        for p in dome.data.polygons:
            p.use_smooth = True
        dome.data.materials.append(mats["brass_lit" if lit else "brass"])
        link_to_collection(dome, c_bd)

        create_cyl(f"{dname}_Acorn", Vector((0.0, 0.024, 0.022)), 0.0042, 0.006, mats["chrome"], c_bd, verts=20)
        create_box(
            f"{dname}_Arm",
            Vector((-0.009, 0.008, 0.006)),
            Vector((0.0032, 0.024, 0.004)),
            mats["chrome"],
            c_bd,
            bevel=0.0004,
            rot_euler=(0.0, 0.0, math.radians(46.0)),
        )
        create_cyl(f"{dname}_Hammer", Vector((-0.018, 0.016, 0.007)), 0.0052, 0.008, mats["dark_steel"], c_bd, verts=20)
        if lit:
            create_cyl(f"{dname}_RingLED", Vector((0.0, 0.024, 0.020)), 0.0095, 0.003, mats["amber_led"], c_bd, verts=28)
        specs[dname] = {"col": c_bd, "w": 160, "h": 160, "px": 80, "py": 128}

    return specs


def make_ortho_camera(scene: bpy.types.Scene, name: str, loc: Vector, ortho_scale: float) -> bpy.types.Object:
    cam_data = bpy.data.cameras.new(name)
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = ortho_scale
    cam_data.sensor_fit = "HORIZONTAL"
    cam_data.clip_start = 0.05
    cam_data.clip_end = 10.0
    cam_obj = bpy.data.objects.new(name, cam_data)
    scene.collection.objects.link(cam_obj)
    cam_obj.location = loc
    cam_obj.rotation_euler = (0.0, 0.0, 0.0)
    return cam_obj


def set_collection_visibility(
    all_cols: list[bpy.types.Collection], visible_cols: set[bpy.types.Collection]
) -> None:
    for c in all_cols:
        hide = c not in visible_cols
        c.hide_render = hide
        c.hide_viewport = hide


def render_to_png(scene: bpy.types.Scene, cam: bpy.types.Object, w: int, h: int, path: str) -> None:
    scene.camera = cam
    scene.render.resolution_x = w
    scene.render.resolution_y = h
    scene.render.resolution_percentage = 100
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)


def main() -> None:
    ensure_dirs()
    scene = reset_scene()
    configure_cycles(scene, samples=160)
    setup_workshop_world(scene)
    setup_compositor(scene)

    mats = {
        "rubber_mat": make_pbr_material(
            "RubberMat",
            "Rubber004_2K",
            uv_scale=(3.0, 3.0, 3.0),
            tint=(0.010, 0.014, 0.018, 1.0),
            roughness_bias=0.32,
            bump_dist=0.0012,
            bump_strength=0.32,
            ao_dist=0.025,
            ao_dark=0.22,
        ),
        "mat_grid": make_pbr_material(
            "MatGrid",
            "Rubber004_2K",
            uv_scale=(3.0, 3.0, 3.0),
            tint=(0.034, 0.036, 0.033, 1.0),
            roughness_bias=0.24,
            bump_dist=0.001,
            bump_strength=0.15,
            ao_dist=0.02,
            ao_dark=0.15,
        ),
        "alu_rail": make_pbr_material(
            "AluRail",
            "Metal049A_2K",
            uv_scale=(4.0, 4.0, 4.0),
            tint=(0.74, 0.77, 0.80, 1.0),
            roughness_bias=-0.02,
            bump_dist=0.0014,
            bump_strength=0.26,
            ao_dist=0.02,
            ao_dark=0.30,
            metallic_override=0.92,
        ),
        "dark_steel": make_pbr_material(
            "DarkSteel",
            "Metal046B_2K",
            uv_scale=(5.0, 5.0, 5.0),
            tint=(0.24, 0.26, 0.29, 1.0),
            roughness_bias=0.08,
            bump_dist=0.0018,
            bump_strength=0.35,
            ao_dist=0.025,
            ao_dark=0.35,
            metallic_override=0.90,
        ),
        "housing": make_pbr_material(
            "HousingPlates",
            "MetalPlates006_2K",
            uv_scale=(6.0, 6.0, 6.0),
            tint=(0.30, 0.32, 0.36, 1.0),
            roughness_bias=0.08,
            bump_dist=0.002,
            bump_strength=0.38,
            ao_dist=0.025,
            ao_dark=0.35,
            metallic_override=0.88,
        ),
        "chrome": make_pbr_material(
            "ChromeHardware",
            "Metal049A_2K",
            uv_scale=(12.0, 12.0, 12.0),
            tint=(0.86, 0.89, 0.93, 1.0),
            roughness_bias=-0.16,
            bump_dist=0.0006,
            bump_strength=0.14,
            ao_dist=0.015,
            ao_dark=0.20,
            metallic_override=0.98,
        ),
        "oak_bench": make_pbr_material(
            "OakBench",
            "Wood049_2K",
            uv_scale=(2.5, 2.5, 2.5),
            tint=(0.46, 0.33, 0.20, 1.0),
            roughness_bias=0.06,
            bump_dist=0.0025,
            bump_strength=0.45,
            ao_dist=0.03,
            ao_dark=0.32,
        ),
        "beech_wood": make_pbr_material(
            "BeechWood",
            "Wood066_2K",
            uv_scale=(8.0, 8.0, 8.0),
            tint=(0.64, 0.48, 0.32, 1.0),
            roughness_bias=0.06,
            bump_dist=0.0015,
            bump_strength=0.34,
            ao_dist=0.015,
            ao_dark=0.28,
        ),
        "thread_copper": make_pbr_material(
            "ThreadCopper",
            "Fabric030_2K",
            uv_scale=(24.0, 24.0, 24.0),
            tint=(0.68, 0.30, 0.14, 1.0),
            roughness_bias=0.12,
            bump_dist=0.0018,
            bump_strength=0.58,
            ao_dist=0.012,
            ao_dark=0.32,
        ),
        "red_rubber": make_pbr_material(
            "RedStopRubber",
            "Rubber004_2K",
            uv_scale=(14.0, 14.0, 14.0),
            tint=(0.62, 0.14, 0.10, 1.0),
            roughness_bias=0.08,
            bump_dist=0.001,
            bump_strength=0.25,
            ao_dist=0.01,
            ao_dark=0.22,
        ),
        "brass": make_brass_material("MachinedBrass", False),
        "brass_lit": make_brass_material("MachinedBrassLit", True),
        "acrylic": make_acrylic_material("SmudgedAcrylic"),
        "glass_amber": make_glass_marble_material("GlassAmber", (0.95, 0.56, 0.14)),
        "glass_teal": make_glass_marble_material("GlassTeal", (0.16, 0.76, 0.70)),
        "glass_rose": make_glass_marble_material("GlassRose", (0.88, 0.24, 0.38)),
        "glass_cobalt": make_glass_marble_material("GlassCobalt", (0.20, 0.46, 0.92)),
        "rib_amber": make_marble_ribbon_material("RibAmber", (1.0, 0.78, 0.25)),
        "rib_teal": make_marble_ribbon_material("RibTeal", (0.35, 0.95, 0.88)),
        "rib_rose": make_marble_ribbon_material("RibRose", (1.0, 0.45, 0.58)),
        "rib_cobalt": make_marble_ribbon_material("RibCobalt", (0.45, 0.72, 1.0)),
        "steel_ball": make_steel_ball_material(),
        "amber_led": make_emissive_material("AmberLED", (1.0, 0.72, 0.16), 5.5),
        "dark_bore": make_emissive_material("DarkBore", (0.03, 0.025, 0.02), 0.0),
    }

    # Use neutral charcoal with restrained procedural micro-variation instead
    # of the scanned rubber's strongly brown albedo. Keep scanned roughness and
    # displacement connected, and derive fine non-repeating grain from mapped
    # object coordinates so the playfield reads as slate rather than clouding.
    rubber_mat = mats["rubber_mat"]
    nt = rubber_mat.node_tree
    rubber_bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    for link in list(nt.links):
        if link.to_node == rubber_bsdf and link.to_socket.name == "Base Color":
            nt.links.remove(link)
    coord = next(n for n in nt.nodes if n.type == "MAPPING")
    grain = nt.nodes.new("ShaderNodeTexNoise")
    grain.inputs["Scale"].default_value = 180.0
    grain.inputs["Detail"].default_value = 2.0
    grain.inputs["Roughness"].default_value = 0.62
    nt.links.new(coord.outputs["Vector"], grain.inputs["Vector"])
    slate = nt.nodes.new("ShaderNodeValToRGB")
    slate.color_ramp.elements[0].position = 0.18
    slate.color_ramp.elements[0].color = (0.006, 0.015, 0.034, 1.0)
    slate.color_ramp.elements[1].position = 0.82
    slate.color_ramp.elements[1].color = (0.010, 0.022, 0.045, 1.0)
    nt.links.new(grain.outputs["Fac"], slate.inputs["Fac"])
    nt.links.new(slate.outputs["Color"], rubber_bsdf.inputs["Base Color"])
    rubber_bsdf.inputs["Specular IOR Level"].default_value = 0.24

    lighting_col = build_lighting(scene)
    # Restrained warm-left/cool-right grazing light for the backdrop only.
    for light_obj in lighting_col.objects:
        if light_obj.name == "KeyAmberTask":
            light_obj.data.energy = 1.5
        elif light_obj.name == "FillCoolWindow":
            light_obj.data.energy = 5.0
        elif light_obj.name == "RimOverheadStrip":
            light_obj.data.energy = 4.0
    backdrop_col = build_backdrop(scene, mats)
    sprite_specs = build_sprite_collections(scene, mats)
    all_render_cols = [backdrop_col] + [s["col"] for s in sprite_specs.values()]

    cam_backdrop = make_ortho_camera(scene, "BackdropCamera", Vector((0.60, 0.35, 1.20)), 1.20)
    cam_sprite = make_ortho_camera(scene, "SpriteCamera", Vector((0.0, 0.0, 1.20)), 0.032)

    bpy.ops.wm.save_as_mainfile(filepath=BLEND_OUT)

    scene.render.film_transparent = False
    scene.render.use_compositing = True
    set_collection_visibility(all_render_cols, {backdrop_col})
    render_to_png(
        scene,
        cam_backdrop,
        int(SIM_W * SPRITE_SCALE),
        int(SIM_H * SPRITE_SCALE),
        os.path.join(MASTERS_DIR, "bench_backdrop.png"),
    )

    # Keep the measured low, edge-biased illumination for the background, but
    # restore the original studio key/fill ratios for isolated moving-part bakes.
    sprite_energy = {"KeyAmberTask": 36.0, "FillCoolWindow": 14.0, "RimOverheadStrip": 15.0}
    for light_obj in lighting_col.objects:
        if light_obj.name in sprite_energy:
            light_obj.data.energy = sprite_energy[light_obj.name]
    scene.render.film_transparent = True
    scene.render.use_compositing = False
    scene.cycles.samples = 160

    if "--backdrop-only" in sys.argv:
        set_collection_visibility(all_render_cols, set(all_render_cols))
        bpy.ops.wm.save_as_mainfile(filepath=BLEND_OUT)
        print("[Done] Backdrop re-rendered.")
        return

    meta_sprites: dict[str, dict] = {}
    for name, sp in sprite_specs.items():
        w = sp["w"]
        h = sp["h"]
        px = sp["px"]
        py = sp["py"]
        cam_sprite.location = Vector(((w * 0.5 - px) / PX_PER_M, (py - h * 0.5) / PX_PER_M, 1.20))
        cam_sprite.data.ortho_scale = w / PX_PER_M
        set_collection_visibility(all_render_cols, {sp["col"]})
        render_to_png(scene, cam_sprite, w, h, os.path.join(MASTERS_DIR, f"{name}.png"))
        meta_sprites[name] = {
            "file": f"res://assets/art/{name}.webp",
            "w": w,
            "h": h,
            "pivot": [px, py],
        }

    set_collection_visibility(all_render_cols, set(all_render_cols))
    bpy.ops.wm.save_as_mainfile(filepath=BLEND_OUT)

    meta = {
        "sprite_scale": SPRITE_SCALE,
        "sim_size": [int(SIM_W), int(SIM_H)],
        "backdrop": {
            "file": "res://assets/art/bench_backdrop.webp",
            "w": int(SIM_W * SPRITE_SCALE),
            "h": int(SIM_H * SPRITE_SCALE),
        },
        "sprites": meta_sprites,
    }
    with open(os.path.join(GAME_ART_DIR, "sprites_meta.json"), "w", encoding="utf-8") as f:
        json.dump(meta, f, indent=2)
    print(f"[Done] Saved {len(meta_sprites)} sprites and backdrop metadata.")


if __name__ == "__main__":
    main()
