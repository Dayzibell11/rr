"""แปลง blender/school.glb -> blender/school.blend  (pip install bpy  แล้ว  python tools/make_blend.py)
หรือใน Blender: blender -b -P tools/make_blend.py"""
import bpy, json, math, os, struct, tempfile, time
from mathutils import Matrix, Quaternion, Vector
here = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); t0 = time.time()
# ตัวนำเข้า glTF ของ Blender ช้ามากเมื่อมีหลายหมื่นชิ้น จึงนำเข้าเฉพาะ mesh แบบละหนึ่งชิ้น แล้ววางสำเนา (ใช้ mesh ร่วมกัน) เอง
glb = open(os.path.join(here, "blender", "school.glb"), "rb").read(); n = struct.unpack("<I", glb[12:16])[0]; g = json.loads(glb[20:20 + n]); body = glb[20 + n:]
small = dict(g, nodes=[{"name": f"M{i}", "mesh": i} for i in range(len(g["meshes"]))], scenes=[{"nodes": list(range(len(g["meshes"])))}])
js = json.dumps(small).encode(); js += b" " * (-len(js) % 4); tmp = os.path.join(tempfile.mkdtemp(), "m.glb")
open(tmp, "wb").write(struct.pack("<4sIIII", b"glTF", 2, 20 + len(js) + len(body), len(js), 0x4E4F534A) + js + body)
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=tmp, merge_vertices=False)
print("นำเข้า mesh", len(bpy.data.meshes), round(time.time() - t0, 1), "s", flush=True)
me = {int(o.name[1:]): o.data for o in bpy.data.objects if o.name[0] == "M" and o.name[1:].isdigit()}; assert len(me) == len(g["meshes"])
for i, d in me.items(): d.name = g["meshes"][i]["name"]
for o in list(bpy.data.objects): bpy.data.objects.remove(o)
for c in list(bpy.data.collections): bpy.data.collections.remove(c)
sc = bpy.context.scene; flip = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1))); inv = flip.inverted()
def local(n): # แกน Y ขึ้น -> แกน Z ขึ้น
    q = n.get("rotation", [0, 0, 0, 1]); return flip @ Matrix.LocRotScale(Vector(n.get("translation", (0, 0, 0))), Quaternion((q[3], *q[:3])), Vector(n.get("scale", (1, 1, 1)))) @ inv
def coll(name, parent):
    c = bpy.data.collections.new(name); parent.children.link(c); return c
# คอลเลกชันตามอาคาร / ชั้น เพื่อเปิด-ปิดดูทีละชั้นได้ ; ห้องละหนึ่ง empty เป็นแม่ของของในห้อง
def build(i, parent, pm, c, depth):
    n = g["nodes"][i]; m = pm @ local(n); kids = n.get("children", [])
    if depth == 1: c = coll(n["name"], c)
    elif depth == 2 and kids: c = coll(c.name + " " + n["name"], c)
    o = None
    if "mesh" in n or (depth >= 3 and kids and n["name"] != "Detail"):
        o = bpy.data.objects.new(n["name"], me[n["mesh"]] if "mesh" in n else None); c.objects.link(o)
        if "mesh" not in n: o.empty_display_size = .3
        if parent: o.parent = parent[0]; o.matrix_local = parent[1].inverted() @ m
        else: o.matrix_basis = m
    for k in kids: build(k, (o, m) if o else parent, m, c, depth + 1)
build(0, None, Matrix(), sc.collection, 0)
print("วางของ", len(bpy.data.objects), round(time.time() - t0, 1), "s", flush=True)
# ไฟเพดานให้สว่างพอส่องห้อง และใบไม้ให้แสงลอดผ่าน
def bsdf(m): return next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
bsdf(bpy.data.materials["lamp"]).inputs["Emission Strength"].default_value = 14
for name in ("leaves", "frond"):
    t = bpy.data.materials[name].node_tree; p = bsdf(bpy.data.materials[name]); dst = p.outputs[0].links[0].to_socket; tr = t.nodes.new("ShaderNodeBsdfTranslucent"); mix = t.nodes.new("ShaderNodeMixShader"); tr.location = (p.location.x, p.location.y + 180); mix.location = (p.location.x + 200, p.location.y + 180)
    al = p.inputs["Alpha"]; col = p.inputs["Base Color"]
    if col.is_linked: t.links.new(col.links[0].from_socket, tr.inputs["Color"])
    tp = t.nodes.new("ShaderNodeBsdfTransparent"); cut = t.nodes.new("ShaderNodeMixShader"); t.links.new(p.outputs[0], mix.inputs[1]); t.links.new(tr.outputs[0], mix.inputs[2]); mix.inputs[0].default_value = .45
    if col.is_linked: # ใบสว่างขึ้นให้ใกล้เคียงใน Godot
        g = t.nodes.new("ShaderNodeHueSaturation"); g.inputs["Saturation"].default_value = 1.1; g.inputs["Value"].default_value = 2.2; s = col.links[0].from_socket; t.links.new(s, g.inputs["Color"]); t.links.new(g.outputs[0], col); t.links.new(g.outputs[0], tr.inputs["Color"])
    if al.is_linked:
        src = al.links[0].from_socket; t.links.remove(al.links[0]); al.default_value = 1; t.links.new(src, cut.inputs[0]); t.links.new(tp.outputs[0], cut.inputs[1]); t.links.new(mix.outputs[0], cut.inputs[2]); t.links.new(cut.outputs[0], dst)
    else: t.links.new(mix.outputs[0], dst)
# แดด (ทิศเดียวกับใน main.tscn) ท้องฟ้า กล้อง
sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN")); sun.data.energy = 5.5; sun.data.angle = .01; sun.data.color = (1, .95, .86); sun.rotation_euler = (math.pi / 2 - .74, 0, .8); sc.collection.objects.link(sun)
w = bpy.data.worlds.new("Sky"); sc.world = w; w.use_nodes = True; bg = next(n for n in w.node_tree.nodes if n.type == "BACKGROUND"); bg.inputs[0].default_value = (.45, .65, .95, 1); bg.inputs[1].default_value = .7
for name, loc, rot, lens in [("Cam_front", (0, -100, 5), (88, 0, 0), 24), ("Cam_drone", (-95, -190, 125), (58, 0, -33), 26), ("Cam_class", None, None, 18)]:
    cam = bpy.data.objects.new(name, bpy.data.cameras.new(name)); cam.data.lens = lens; cam.data.clip_end = 2000; cam.data.clip_start = .05; sc.collection.objects.link(cam)
    if loc: cam.location = loc; cam.rotation_euler = [math.radians(a) for a in rot]
    else:
        r = next(x for x in json.load(open(os.path.join(here, "map", "rooms.json"))) if x["id"] == "1204"); cam.location = (r["p"][0], -r["p"][2], r["p"][1] + 1.5); cam.rotation_euler = (math.radians(86), 0, r["y"])
sc.camera = bpy.data.objects["Cam_drone"]; sc.view_settings.view_transform = "AgX"; sc.view_settings.look = "AgX - Medium High Contrast"; sc.view_settings.exposure = .55; sc.render.resolution_x = 1280; sc.render.resolution_y = 720
bpy.ops.file.pack_all(); p = os.path.join(here, "blender", "school.blend"); bpy.ops.wm.save_as_mainfile(filepath=p, compress=True)
print("บันทึก", p, round(os.path.getsize(p) / 1e6, 1), "MB", round(time.time() - t0, 1), "s")
