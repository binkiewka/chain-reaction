"""Editable Cycles source for the Special Delivery spring, parcel marble and catch cup."""
import bpy, math, os
from mathutils import Vector
ROOT=os.path.abspath(os.path.join(os.path.dirname(__file__), '..','..'))
OUT=os.path.join(ROOT,'art','special-delivery','masters')
os.makedirs(OUT,exist_ok=True)
scene=bpy.context.scene
scene.render.engine='CYCLES'; scene.cycles.samples=160; scene.cycles.use_denoising=True
scene.render.film_transparent=True
scene.view_settings.view_transform='AgX'

def clear():
    bpy.ops.object.select_all(action='SELECT'); bpy.ops.object.delete(use_global=False)
    for d in bpy.data.materials: bpy.data.materials.remove(d)
def mat(name,color,metal=0,rough=.3,trans=0):
    m=bpy.data.materials.new(name);m.diffuse_color=(*color,1);m.use_nodes=True
    bs=m.node_tree.nodes.get('Principled BSDF');bs.inputs['Base Color'].default_value=(*color,1);bs.inputs['Metallic'].default_value=metal;bs.inputs['Roughness'].default_value=rough
    if 'Transmission Weight' in bs.inputs:bs.inputs['Transmission Weight'].default_value=trans
    return m
def cube(name,loc,scale,material,bevel=.05):
    bpy.ops.mesh.primitive_cube_add(size=1,location=loc);o=bpy.context.object;o.name=name;o.dimensions=scale;bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    o.data.materials.append(material)
    if bevel:
        mod=o.modifiers.new('Machined radii','BEVEL');mod.width=bevel;mod.segments=3
        o.modifiers.new('Weighted corner normals','WEIGHTED_NORMAL')
    return o
def area(loc,power,color,size):
    bpy.ops.object.light_add(type='AREA',location=loc);o=bpy.context.object;o.data.energy=power;o.data.color=color;o.data.shape='DISK';o.data.size=size;o.rotation_euler=(0,0,0);o.rotation_euler[0]=math.radians(0)
    # Aim toward origin
    o.rotation_euler=(Vector((0,0,0))-o.location).to_track_quat('-Z','Y').to_euler()
def camera(width,height,ortho,path):
    bpy.ops.object.camera_add(location=(0,0,8));c=bpy.context.object;c.data.type='ORTHO';c.data.ortho_scale=ortho;scene.camera=c
    scene.render.resolution_x=width;scene.render.resolution_y=height;scene.render.resolution_percentage=100
    scene.render.image_settings.file_format='PNG';scene.render.image_settings.color_mode='RGBA';scene.render.filepath=path
    scene.cycles.device='GPU'
    bpy.ops.render.render(write_still=True)
    bpy.data.objects.remove(c,do_unlink=True)

def setup():
    scene.world.color=(.10,.10,.10)
    area((-3,-3,5),550,(1,.78,.52),4);area((3,2,4),900,(.58,.76,1),3)

# spring pad: amber raised contact face, machined alloy base and visible compression stack
clear();setup()
alu=mat('Spring pad bead-blasted aluminium',(.42,.48,.50),.86,.25)
steel=mat('Spring blackened steel',(.10,.14,.16),.8,.28)
amber=mat('Amber high-visibility elastomer',(.92,.39,.07),.05,.3)
chrome=mat('Coil nickel',(.72,.78,.79),.92,.2)
cube('Aluminium cassette',(0,0,0),(3.7,.7,.42),alu,.12)
cube('Contact face',(0,.30,.25),(3.2,.16,.12),amber,.05)
cube('Front steel lip',(0,-.28,.23),(3.45,.08,.11),steel,.025)
for x in [-1.25,-.75,-.25,.25,.75,1.25]:
    cube('Face groove',(x,.30,.315),(.045,.08,.015),chrome,.008)
    # coil strokes between cap and body
    bpy.ops.mesh.primitive_torus_add(major_radius=.18,minor_radius=.035,major_segments=24,minor_segments=8,location=(x,-.02,.25),rotation=(math.pi/2,0,0));bpy.context.object.data.materials.append(chrome)
for x in [-1.6,1.6]:
    bpy.ops.mesh.primitive_cylinder_add(vertices=32,radius=.07,depth=.08,location=(x,-.20,.25));bpy.context.object.data.materials.append(chrome)
camera(600,150,4.3,os.path.join(OUT,'spring_pad.png'))

# open receiver cup with thick rounded sidewalls and an inset dark well
clear();setup();alu=mat('Cup brushed stainless',(.54,.61,.63),.9,.23);dark=mat('Receiver enamel interior',(.11,.16,.17),.45,.32);brass=mat('Receiver rim brass',(.72,.48,.18),.78,.23)
cube('Receiver floor',(0,-.78,0),(2.55,.30,.34),alu,.10)
cube('Receiver left cheek',(-1.19,-.18,0),(.26,1.55,.34),alu,.08)
cube('Receiver right cheek',(1.19,-.18,0),(.26,1.55,.34),alu,.08)
cube('Inset catch well',(0,-.58,.18),(2.10,.12,.025),dark,.04)
for x in [-1.18,1.18]: cube('Brass rim',(x,.59,.10),(.34,.09,.09),brass,.03)
for x in [-1.19,1.19]:
    bpy.ops.mesh.primitive_uv_sphere_add(segments=20,ring_count=10,radius=.09,location=(x,.47,.22));bpy.context.object.data.materials.append(brass)
camera(360,276,3.1,os.path.join(OUT,'delivery_cup.png'))

# parcel glass marble and gold stamped parcel mark
clear();setup();glass=mat('Parcel amber glass',(.34,.65,.67),.12,.11,.48);gold=mat('Parcel foil mark',(.95,.65,.12),.72,.21);ink=mat('Mark engraving',(.10,.12,.12),.2,.32)
bpy.ops.mesh.primitive_uv_sphere_add(segments=64,ring_count=32,radius=.92,location=(0,0,0));bpy.context.object.name='Marked target glass marble';bpy.context.object.data.materials.append(glass)
# camera-facing stamped medallion on the front hemisphere
bpy.ops.mesh.primitive_uv_sphere_add(segments=32,ring_count=16,radius=.34,location=(.42,-.36,.72));bpy.context.object.name='Gold parcel seal';bpy.context.object.data.materials.append(gold)
cube('Parcel cross horizontal',(.42,-.36,1.01),(.36,.045,.025),ink,.01);cube('Parcel cross vertical',(.42,-.36,1.01),(.045,.36,.025),ink,.01)
camera(128,128,2.2,os.path.join(OUT,'target_marble.png'))

# save a reproducible editable source with final parcel scene and nodes
scene.render.filepath=os.path.join(OUT,'target_marble.png')
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(ROOT,'art','special-delivery','special_delivery_assets.blend'))
print('Special Delivery masters rendered')
