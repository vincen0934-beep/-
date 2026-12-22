# 플레이어의 몸: Human_Tripo.blend -> models/player.glb, 걷기 동작은 Walker_White.blend 에서 -> models/player_walk.json
# blender -b --factory-startup --disable-autoexec Human_Tripo.blend --python tools/export_player.py -- <Walker_White.blend> models
import bpy, sys, json
from mathutils import Matrix

walker, out = sys.argv[sys.argv.index("--") + 1:][:2]
EYE = 1.693                 # 팔을 벌린 키 0.99 를 눈높이 1.62 m 인 사람 크기로
FACES = 120000
# 새 뼈 이름 <- 합칠 원래 뼈 (첫째가 남는다)
BONES = {"Hips": ["Hip", "Root", "Pelvis"], "Waist": ["Waist"], "Spine": ["Spine01"], "Chest": ["Spine02"],
         "Neck": ["NeckTwist01", "NeckTwist02"], "Head": ["Head"]}
PARENT = {"Hips": None, "Waist": "Hips", "Spine": "Waist", "Chest": "Spine", "Neck": "Chest", "Head": "Neck"}
for s in "LR":
    BONES.update({"Clav" + s: [s + "_Clavicle"], "Arm" + s: [s + "_Upperarm", s + "_UpperarmTwist01", s + "_UpperarmTwist02"],
                  "Fore" + s: [s + "_Forearm", s + "_ForearmTwist01"], "Twist" + s: [s + "_ForearmTwist02"], "Hand" + s: [s + "_Hand"],
                  "Thigh" + s: [s + "_Thigh", s + "_ThighTwist01", s + "_ThighTwist02"],
                  "Shin" + s: [s + "_Calf", s + "_CalfTwist01", s + "_CalfTwist02"], "Foot" + s: [s + "_Foot"]})
    PARENT.update({"Clav" + s: "Chest", "Arm" + s: "Clav" + s, "Fore" + s: "Arm" + s, "Twist" + s: "Fore" + s, "Hand" + s: "Fore" + s,
                   "Thigh" + s: "Hips", "Shin" + s: "Thigh" + s, "Foot" + s: "Shin" + s})

arm = next(o for o in bpy.data.objects if o.type == 'ARMATURE')
body = next(o for o in bpy.data.objects if o.type == 'MESH')

# --- 정점 그룹 합치기
new = {old: k for k, l in BONES.items() for old in l}
names = [g.name for g in body.vertex_groups]
w = [{} for _ in body.data.vertices]
for v in body.data.vertices:
    for g in v.groups:
        k = new[names[g.group]]
        w[v.index][k] = w[v.index].get(k, 0) + g.weight
body.vertex_groups.clear()
vg = {k: body.vertex_groups.new(name=k) for k in BONES}
hands = body.vertex_groups.new(name="thin")          # 여기는 많이 줄인다 (손과 얼굴은 덜)
for i, d in enumerate(w):
    for k, x in d.items():
        vg[k].add([i], x, 'REPLACE')
    keep = min(1, d.get("HandL", 0) + d.get("HandR", 0) + d.get("Head", 0) + .5 * (d.get("TwistL", 0) + d.get("TwistR", 0)))
    hands.add([i], 1 - .92 * keep, 'REPLACE')

# --- 줄이기
bpy.context.view_layer.objects.active = body
body.select_set(True)
before = len(body.data.polygons)
m = body.modifiers.new("dec", 'DECIMATE')
m.ratio = FACES / before
m.vertex_group = "thin"
bpy.ops.object.modifier_move_to_index(modifier="dec", index=0)
bpy.ops.object.modifier_apply(modifier="dec")
body.vertex_groups.remove(body.vertex_groups["thin"])
for p in body.data.polygons:
    p.use_smooth = True
body.name = "PlayerBody"
body.data.materials[0].name = "Player"

# --- 뼈대 정리
bpy.context.view_layer.objects.active = arm
bpy.ops.object.mode_set(mode='EDIT')
eb = arm.data.edit_bones
for b in eb:
    b.use_connect = False
hand_dir = {}
for k, l in BONES.items():
    eb[l[0]].name = k
for b in list(eb):
    if b.name not in BONES:
        eb.remove(b)
for k, p in PARENT.items():
    eb[k].parent = eb[p] if p else None
for s in "LR":
    d = (eb["Hand" + s].tail - eb["Hand" + s].head).normalized()
    hand_dir[s] = [d.x, d.z, -d.y]
bpy.ops.object.mode_set(mode='OBJECT')

# --- 크기
for o in (arm, body):
    o.data.transform(Matrix.Scale(EYE, 4))
print("PLAYER", before, "->", len(body.data.polygons), "verts", len(body.data.vertices),
      "hands", sum(1 for v in body.data.vertices if any(g.weight > .5 and body.vertex_groups[g.group].name.startswith("Hand") for g in v.groups)))
bpy.ops.object.select_all(action='DESELECT')
arm.select_set(True)
body.select_set(True)
bpy.ops.export_scene.gltf(filepath=out + "/player.glb", export_format='GLB', use_selection=True, export_yup=True, export_animations=False,
                          export_image_format='JPEG', export_jpeg_quality=92, export_colors=False, export_cameras=False, export_lights=False)

# --- 걷기: 처음 자세에서 각 뼈가 얼마나 돌았는지만 뽑는다 (몸 기준, Godot 축)
bpy.ops.wm.open_mainfile(filepath=walker, use_scripts=False)
arm = bpy.data.objects["Walker"]
s = bpy.context.scene
C = Matrix(((1, 0, 0), (0, 0, 1), (0, -1, 0)))
walk = {b.name: [] for b in arm.data.bones}
hips = []
for f in range(1, 25):
    s.frame_set(f)
    for b in arm.pose.bones:
        d = (C @ (b.matrix.to_3x3() @ b.bone.matrix_local.to_3x3().inverted()) @ C.transposed()).to_quaternion()
        walk[b.name].append([round(x, 5) for x in (d.x, d.y, d.z, d.w)])
    hips.append([round(x, 5) for x in C @ (arm.pose.bones["Hips"].head - arm.data.bones["Hips"].head_local)])
with open(out + "/player_walk.json", "w") as fh:
    json.dump({"rot": walk, "hips": hips, "hand": hand_dir}, fh)
print("WALK", {k: v[6] for k, v in walk.items() if k in ("ThighL", "ArmL", "Spine")}, hips[6])
