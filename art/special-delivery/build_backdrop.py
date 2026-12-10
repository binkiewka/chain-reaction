"""Render a clean Special Delivery backdrop from the current Doorbell bench scene."""
import bpy
import os

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
source = os.path.join(ROOT, "art", "blender", "workbench_scene.blend")
outdir = os.path.join(ROOT, "art", "special-delivery", "masters")
os.makedirs(outdir, exist_ok=True)
bpy.ops.wm.open_mainfile(filepath=source)
scene = bpy.context.scene
scene.camera = bpy.data.objects["BackdropCamera"]

# Keep the accepted Doorbell bench materials and lighting, but render the same
# composited, opaque 2x backdrop pipeline rather than the sprite-export state
# saved in workbench_scene.blend.
scene.render.resolution_x = 2400
scene.render.resolution_y = 1400
scene.render.resolution_percentage = 100
scene.render.film_transparent = False
scene.render.use_compositing = True
scene.cycles.samples = 64
scene.cycles.use_denoising = True
for name, energy in (("KeyAmberTask", 1.5), ("FillCoolWindow", 5.0), ("RimOverheadStrip", 4.0)):
    light = bpy.data.objects.get(name)
    if light is not None and light.type == "LIGHT":
        light.data.energy = energy

backdrop = bpy.data.collections.get("BenchBackdrop")
if backdrop is None:
    raise RuntimeError("Current source scene has no BenchBackdrop collection")
for collection in bpy.data.collections:
    if collection.name != "Lighting" and collection != backdrop:
        collection.hide_render = True
# These are the complete fixed Doorbell-only assembly; retain general bench
# corner caps, rail, acrylic, fasteners and timber framing.
for name in ("BellHousing", "BellHousingFace", "BellMountStem", "PlungerBushing"):
    obj = bpy.data.objects.get(name)
    if obj is not None:
        obj.hide_render = True
for obj in bpy.data.objects:
    if obj.name.startswith("HousingBolt_"):
        obj.hide_render = True

scene.render.image_settings.file_format = "PNG"
scene.render.image_settings.color_mode = "RGBA"
scene.render.image_settings.color_depth = "8"
scene.render.filepath = os.path.join(outdir, "special_delivery_backdrop.png")
blend_out = os.path.join(ROOT, "art", "special-delivery", "special_delivery_backdrop.blend")
bpy.ops.wm.save_as_mainfile(filepath=blend_out)
bpy.ops.render.render(write_still=True)
print("Rendered Special Delivery backdrop from current accepted Doorbell bench; hid sprites and bell-only assembly")
