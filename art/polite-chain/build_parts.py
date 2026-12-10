"""Build original transparent Polite Chain sprites with Blender 5.2.4 Cycles."""
import bpy, math, os
from mathutils import Vector
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..'))
MASTER = os.path.join(ROOT, 'art', 'polite-chain', 'masters')
os.makedirs(MASTER, exist_ok=True)

def clear():
    bpy.ops.object.select_all(action='SELECT'); bpy.ops.object.delete(use_global=False)
    for d in bpy.data.materials: bpy.data.materials.remove(d)

def mat(name, color, metallic=0.0, rough=.38):
    m=bpy.data.materials.new(name); m.diffuse_color=(*color,1); m.use_nodes=True
    p=m.node_tree.nodes.get('Principled BSDF'); p.inputs['Base Color'].default_value=(*color,1)
    p.inputs['Metallic'].default_value=metallic; p.inputs['Roughness'].default_value=rough
    return m

def cube(name, loc, dims, material, bevel=.8):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc); o=bpy.context.object; o.name=name; o.dimensions=dims
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True); o.data.materials.append(material)
    if bevel:
        mod=o.modifiers.new('Soft manufactured edges','BEVEL'); mod.width=bevel; mod.segments=3
        o.modifiers.new('Weighted corner normals','WEIGHTED_NORMAL')
    return o

def cyl(name, loc, radius, depth, material, axis='Z', vertices=32):
    bpy.ops.mesh.primitive_cylinder_add(vertices=vertices, radius=radius, depth=depth, location=loc)
    o=bpy.context.object; o.name=name
    if axis=='Y': o.rotation_euler[0]=math.pi/2
    o.data.materials.append(material); o.modifiers.new('Weighted normals','WEIGHTED_NORMAL'); return o

def setup(resx,resy,ortho,path):
    s=bpy.context.scene; s.render.engine='CYCLES'; s.cycles.samples=96; s.cycles.use_denoising=True
    s.render.resolution_x=resx; s.render.resolution_y=resy; s.render.resolution_percentage=100
    s.render.image_settings.file_format='PNG'; s.render.film_transparent=True
    cam_data=bpy.data.cameras.new('SpriteCamera'); cam=bpy.data.objects.new('SpriteCamera',cam_data); s.collection.objects.link(cam); s.camera=cam
    cam.data.type='ORTHO'; cam.data.ortho_scale=ortho
    s.camera.location=(0,0,450); s.camera.rotation_euler=(0,0,0)
    s.world.color=(.15,.15,.15)
    for o in list(s.objects):
        if o.type=='LIGHT': bpy.data.objects.remove(o,do_unlink=True)
    for loc,power,size,col in [((-60,90,160),1800,100,(1.0,.78,.52)),((80,-20,120),1000,90,(.65,.82,1.0))]:
        ld=bpy.data.lights.new('Large softbox','AREA'); lo=bpy.data.objects.new('Softbox',ld); s.collection.objects.link(lo); lo.location=loc; lo.data.energy=power; lo.data.shape='DISK'; lo.data.size=size; lo.data.color=col
        lo.rotation_euler=(Vector((0,0,0))-lo.location).to_track_quat('-Z','Y').to_euler()
    s.render.filepath=path
    try:
        prefs=bpy.context.preferences.addons['cycles'].preferences
        prefs.get_devices()
        for dev in prefs.devices:
            if dev.type=='OPTIX': dev.use=True; s.cycles.device='GPU'; break
    except Exception: pass
    if s.cycles.device!='GPU': s.cycles.device='CPU'

# Domino, two-piece warm stained maple body with brass/dark pips
clear(); wood=mat('Honey maple lacquer',(0.38,.16,.065),.08,.27); inset=mat('Recessed dark pip',(0.035,.023,.015),.15,.3); brass=mat('Small brass pin',(0.68,.42,.12),.72,.22)
cube('Domino body',(0,0,0),(12,50,4),wood,1.8)
cube('Domino inset face',(0,0,2.05),(9.4,45,0.35),mat('Face amber',(0.57,.29,.12),.1,.32),1.2)
for yy in [-16,-8,0,8,16]:
    cyl('Pip',(0,yy,2.35),1.2,.6,inset,vertices=24)
for yy in [-21,21]: cyl('Edge pin',(0,yy,2.4),.55,.5,brass,vertices=20)
setup(48,200,24,os.path.join(MASTER,'domino.png')); bpy.ops.render.render(write_still=True)
# Motor belt, compact cast alloy frame, dark loop, detailed rollers/tread
clear(); frame=mat('Cast graphite frame',(.065,.08,.082),.78,.28); steel=mat('Roller steel',(.43,.50,.52),.9,.21); rubber=mat('Belt rubber',(.035,.05,.05),.05,.58); stripe=mat('Tread rubber edge',(.16,.20,.19),.25,.42); amber=mat('Drive cap',(.73,.43,.13),.76,.22)
cube('Extruded drive frame',(0,0,0),(88,11,5),frame,2.4)
cube('Continuous belt',(0,0,2.8),(82,8.2,1.8),rubber,3.9)
for x in [-41,41]:
    cyl('Roller',(x,0,2.9),4.6,9.0,steel,axis='Y',vertices=48)
    cyl('Drive cap',(x,-5.0,2.9),1.5,.8,amber,axis='Y',vertices=32)
for x in range(-36,37,6): cube('Fine belt tread',(x,0,3.78),(1.2,7.2,.25),stripe,.25)
for x in [-31,31]:
    cyl('Frame bolt',(x,-5.7,-.3),1.2,.7,steel,axis='Y',vertices=24)
setup(352,44,176,os.path.join(MASTER,'motor_belt.png')); bpy.ops.render.render(write_still=True)
print('[Done] Wrote domino and motor belt transparent masters.')
