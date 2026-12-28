# Offline Blender render from the owner's Samovar source model. The .blend is read only.
# Run in background mode from the project root with --disable-autoexec.
import bpy as b, mathutils as m, os, math
V=m.Vector
objects=b.data.objects
root=objects['Самовар • за столом']
s=b.data.scenes.new("SamovarVPN • Tube2015")
b.context.window.scene=s
for o in [root]+root.children_recursive:
 if o.type not in ('LIGHT','CAMERA') and o.name!='Glove 0' and not (o.parent and o.parent.name=='Glove 0'):
  s.collection.objects.link(o)
s.render.engine='CYCLES'
s.cycles.max_bounces=5
s.cycles.caustics_reflective=False
s.cycles.caustics_refractive=False
s.view_settings.view_transform='AgX'
s.view_settings.look='AgX - Medium High Contrast'
s.view_settings.exposure=-.06
s.world=b.data.worlds.new('SamovarVPN • Midnight')
s.world.use_nodes=True
env=s.world.node_tree.nodes.get('Background')
env.inputs[0].default_value=(.046,.113,.214,1)
env.inputs[1].default_value=.36
def area(name,xyz,focus,size,power,color):
 d=b.data.lights.new(name,'AREA')
 d.shape='RECTANGLE'
 d.size,d.size_y=size
 d.energy=power
 d.color=color
 obj=objects.new(name,d)
 s.collection.objects.link(obj)
 obj.location=xyz
 obj.rotation_euler=(V(focus)-V(xyz)).to_track_quat('-Z','Y').to_euler()
area('Key • porcelain',(-2.45,-3.5,4.22),(0,-.45,1.81),(2.5,1.72),210,(.94,.97,1))
area('Fill • gloves',(2.56,-3.42,2.67),(.85,-.47,1.23),(1.22,2.36),120,(.84,.93,1))
area('Blue edge • left',(-1.91,.15,2.39),(0,-.7,1.85),(.42,2.05),164,(.055,.56,1))
area('Ice edge • right',(2.08,.47,2.84),(.16,-.5,1.55),(.55,2.26),168,(.14,.73,1))
area('Top • strip',(-.34,-.36,4.15),(0,-.6,1.67),(2.02,.36),99,(.59,.84,1))
area('Bounce • logo',(-.13,-2.85,.16),(0,-.48,1.34),(2.2,.86),37,(.67,.81,1))
assert all(o.data.color.b>=o.data.color.g>=o.data.color.r for o in s.objects if o.type=='LIGHT')
print('Studio lights', [(o.name,tuple(o.data.color)) for o in s.objects if o.type=='LIGHT'])
smile=objects['Assembly.095']
c=objects.new('Tube2015 • Camera', b.data.cameras.new('Tube2015 • Lens'))
s.collection.objects.link(c)
s.camera=c
c.data.sensor_height=36
c.data.sensor_fit="VERTICAL"
s.render.resolution_percentage=100
s.render.resolution_x=int(os.getenv('WIDTH','560'))
s.render.resolution_y=round(s.render.resolution_x*.8)
s.render.use_border=False
s.render.image_settings.file_format='PNG'
s.render.image_settings.color_mode='RGBA'
s.render.film_transparent=True
s.render.use_compositing=False
s.render.use_sequencer=False
s.cycles.samples=int(os.getenv('SAMPLES','24'))
s.cycles.device='CPU'
s.cycles.use_denoising=True
s.render.threads_mode='FIXED'
s.render.threads=6
os.makedirs('.work/action',exist_ok=True)

s.render.image_settings.color_depth='8'
def ray(pitch,yaw,side=1):
 a,h=map(math.radians,(pitch,yaw))
 return V((side*math.cos(a)*math.cos(h),-math.sin(h),math.sin(a)*math.cos(h)))
def set_arm(side,upper,forearm,hand):
 shoulder=V((.462*side,-.30,1.025))
 sleeve=objects['Assembly.100' if side>0 else 'Assembly.098']
 sleeve.animation_data_clear()
 sleeve.location=shoulder
 sleeve.scale=(.921,.921,1.06)
 sleeve.rotation_mode='QUATERNION'
 sleeve.rotation_quaternion=upper.to_track_quat('Z','Y')
 cuff=shoulder+.342*upper
 elbow=shoulder+.71*upper
 wrist=elbow+.612*forearm
 arm=objects['Enamel blue.004' if side>0 else 'Enamel blue.003']
 arm.animation_data_clear()
 arm.data.animation_data_clear()
 arm.data.bevel_depth=.092
 path=arm.data.splines[0]
 path.resolution_u=24
 # Shared cuff axis, soft elbow and continuous forearm-to-wrist tangent.
 coords=[(cuff-.14*upper,upper,.06,.06,1.015),
         (cuff+.065*upper,upper,.06,.127,1.015),
         (elbow,(upper+forearm).normalized(),.144,.158,.99),
         (wrist+.036*hand,hand,.186,.06,1.09)]
 for bp,(pos,d,prev,nxt,radius) in zip(path.bezier_points,coords):
  bp.handle_left_type=bp.handle_right_type='FREE'
  bp.co=pos
  bp.handle_left=pos-prev*d
  bp.handle_right=pos+nxt*d
  bp.radius=radius
 if side>0:
  # Glove's palm normal is -Z, fingertips -Y, and thumb -X in model space.
  glove.scale=(1.13,)*3
  forward=hand
  n=V((0,0,1))
  n=(n-forward*n.dot(forward)).normalized()
  n=m.Matrix.Rotation(math.radians(21),3,forward)@n
  x=forward.cross(n).normalized()
  axes=m.Matrix((x,-forward,-n)).transposed()
  glove.rotation_mode='QUATERNION'
  glove.rotation_quaternion=axes.to_quaternion()
  glove.location=wrist+.176*glove.scale.y*forward
  assert (glove.location + axes@V((0,.176*glove.scale.y,0))-wrist).length < 1e-5
  assert hand.angle(forearm)<math.radians(26)
 assert ((cuff-shoulder).normalized().cross(upper)).length<1e-5

s.render.use_persistent_data=True
s.render.use_border=True
s.render.use_crop_to_border=True
s.render.border_min_y=.185
s.render.border_max_y=1
s.render.border_min_x=0
s.render.border_max_x=1
s.render.resolution_y=round(s.render.resolution_x*.625)
c.location=(.12,-7.2,1.86)
target=V((.43,-.65,1.56))
c.data.lens=85
c.rotation_euler=(target-c.location).to_track_quat('-Z','Y').to_euler()
glove=objects['Glove 1']
for obj in [glove]+glove.children_recursive: obj.hide_render=False
glove.scale=(1.32,)*3
head=objects['Assembly.094']
eyes=[objects['Assembly.096'],objects['Assembly.097']]
for obj in [smile,head,glove,*eyes,root]: obj.animation_data_clear()
smile.rotation_euler.y=math.pi
sleeve=objects['Assembly.100']
def keys(f,points):
 for i,(k,v) in enumerate(points):
  if f>k:continue
  if not i:return v
  a,h=points[i-1]; t=(f-a)/(k-a)
  return h+(v-h)*t*t*(3-2*t)
 return points[-1][1]
# One continuous 2.4 second take. The renderer samples the 3D pose at each
# display tick, including the anticipation and follow-through of the throw.
s.render.fps=60
frames=range(144)
if os.getenv('FRAMES'): frames=map(int,os.environ['FRAMES'].split(','))
for f in frames:
 t=f/60
 k=lambda *pts:keys(t,pts)
 # Ballistic rise. Follow with a soft landing and a smaller reaction on release.
 z=.083-2.36*(1-t/.48)**2 if t<.48 else k((.48,.083),(.66,-.095),(.82,.021),(1.07,0),(1.32,-.071),(1.61,.056),(1.84,0),(2.15,-.02),(2.38,0))
 root.location.z=z
 root.location.x=k((0,-.24),(.55,.015),(.81,-.033),(1.03,.016),(1.32,-.075),(1.63,.095),(1.92,.045),(2.38,0))
 # Looks at the viewer, glances at the copy and follows the plane to the CTA.
 blink=k((0,1),(.584,1),(.646,.07),(.716,1),(2.02,1),(2.077,.1),(2.16,1))
 for eye in eyes: eye.scale.z=blink
 head.rotation_euler=(
  k((0,-.22),(.48,.078),(.682,-.107),(.822,.018),(1.12,.067),(1.36,-.09),(1.7,.097),(1.95,.01),(2.11,-.093),(2.32,.027),(2.38,.018)),
  k((0,.22),(.5,-.112),(.76,-.035),(1.11,.045),(1.33,-.082),(1.66,.113),(1.97,.038),(2.31,-.071),(2.38,-.056)),
  k((0,-.165),(.5,.04),(.71,.015),(1.025,.34),(1.36,.204),(1.76,.457),(1.94,.41),(2.33,.079),(2.38,.09)))
 smile.scale.z=-k((0,.78),(.49,1.17),(.7,.94),(1.06,1.13),(1.34,.86),(1.74,1.22),(2.13,.99),(2.38,1.075))
 # The shoulder leads, then the forearm opens, then the wrist follows.
 up=k((0,-65),(.42,-49),(.65,-58),(.97,-21),(1.155,-26),(1.35,-28),(1.601,4),(1.83,-2),(2.38,-10))
 fore=k((0,-58),(.38,-49),(.614,-53),(1.032,55),(1.199,52),(1.368,40),(1.56,39),(1.746,20),(2.19,30),(2.38,26))
 yaw=k((0,16),(.78,21),(1.04,15),(1.35,39),(1.64,9),(1.97,13),(2.38,15))
 curl=k((0,0),(.683,2),(1.022,-9),(1.363,-16),(1.595,1),(1.785,-14),(2.38,-9))
 counter=k((0,-77),(.42,-51),(.66,-67),(1.12,-60),(1.36,-67),(1.68,-46),(2.38,-61))
 set_arm(-1,ray(counter,14,-1),ray(-81,18,-1),ray(-82,18,-1))
 set_arm(1,ray(up,yaw),ray(fore,yaw*.81),ray(fore+curl,yaw*.62))
 s.render.filepath=os.path.abspath('.work/action/%03d.png'%f)
 b.ops.render.render(write_still=True,scene=s.name)
