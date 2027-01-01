"""วิดีโอพาชมแบบ prerender ด้วย Blender Cycles (ยิงรังสีเต็มรูปแบบ) ใช้เส้นทางกล้องเดียวกับ tools/preview_video.gd
   godot --headless --path . -s tools/preview_video.gd -- cams.json cams
   python tools/prerender.py cams.json โฟลเดอร์ ช็อต[,ช็อต] [ทุกกี่เฟรม] [ตัวอย่างต่อพิกเซล] [ความกว้าง] [GPU]
   python tools/prerender.py cams.json โฟลเดอร์ geom      (ส่งรูปทรงให้ตัวเติมเฟรม)
   ข้ามเฟรมที่มีไฟล์อยู่แล้ว จึงหยุดแล้วทำต่อได้"""
import bpy, json, math, os, sys, time
from mathutils import Matrix
here = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
cams, out, shots = sys.argv[1:4]; step = int(sys.argv[4]) if len(sys.argv) > 4 else 1; spp = int(sys.argv[5]) if len(sys.argv) > 5 else 32; width = int(sys.argv[6]) if len(sys.argv) > 6 else 1280
EXPO = {0: .3, 1: .25, 10: .25, 11: .3, 2: 1.5, 3: 1.35, 4: 1.35, 5: .65, 6: 1.35, 7: 1.5, 8: 1.35, 9: 1.7}   # ในอาคารเปิดรับแสงมากขึ้นเหมือนกล้องจริง
bpy.ops.wm.open_mainfile(filepath=os.path.join(here, "blender", "school.blend")); sc = bpy.context.scene; J = json.load(open(cams)); os.makedirs(out, exist_ok=True)
C = Matrix.Rotation(math.pi / 2, 4, "X")   # แกน Godot (Y ขึ้น) -> Blender (Z ขึ้น)
# เปิดประตูตามทาง
bpy.context.view_layer.update(); D = [o for o in bpy.data.objects if o.name.startswith("Door") and o.type == "MESH"]; n = 0
for x, y, z, a in J["doors"]:
    o = min(D, key=lambda q: (q.matrix_world.translation - C @ Matrix.Translation((x, y, z)).translation).length)
    if (o.matrix_world.translation - C @ Matrix.Translation((x, y, z)).translation).length < .05: m = o.matrix_world.copy(); t = m.translation.copy(); m.translation = (0, 0, 0); m = Matrix.Translation(t) @ Matrix.Rotation(a, 4, "Z") @ m; o.matrix_world = m; n += 1
print("เปิดประตู", n, "/", len(J["doors"]), flush=True)
if shots == "geom":   # ส่งรูปทรงและกล้องให้ tools/prerender_fill.cpp เติมเฟรมระหว่างเฟรมหลัก
    import numpy as np, struct
    bpy.context.view_layer.update(); f = open(os.path.join(out, "geom.bin"), "wb"); w = lambda *v: f.write(struct.pack("<%di" % len(v), *v)); flag = {"glass": 1, "glassgreen": 1, "blob": 1, "leaves": 2, "frond": 3}; ids = {}; inst = []
    for k in ("leaves", "frond"):
        im = next(q.image for q in bpy.data.materials[k].node_tree.nodes if q.type == "TEX_IMAGE"); a = np.empty(im.size[0] * im.size[1] * im.channels, "f4"); im.pixels.foreach_get(a); w(im.size[0], im.size[1]); f.write((a.reshape(-1, im.channels)[:, 3] * 255).astype("u1").tobytes())
    for o in bpy.data.objects:
        if o.type == "MESH" and len(o.data.polygons) and not o.hide_render: inst.append((ids.setdefault(o.data.name, len(ids)), np.array(o.matrix_world, "f4")[:3, :].T))
    w(len(ids))
    for n in ids:
        m = bpy.data.meshes[n]; m.calc_loop_triangles(); T = len(m.loop_triangles); v = np.empty(len(m.vertices) * 3, "f4"); m.vertices.foreach_get("co", v); vi = np.empty(T * 3, "i4"); m.loop_triangles.foreach_get("vertices", vi); li = np.empty(T * 3, "i4"); m.loop_triangles.foreach_get("loops", li); mi = np.empty(T, "i4"); m.loop_triangles.foreach_get("material_index", mi)
        uv = np.zeros(len(m.loops) * 2, "f4")
        if m.uv_layers: m.uv_layers[0].uv.foreach_get("vector", uv)
        fl = np.array([flag.get(q.name, 0) if q else 0 for q in m.materials] or [0], "i4")[mi]; w(T); f.write(v.reshape(-1, 3)[vi].tobytes()); f.write(uv.reshape(-1, 2)[li].tobytes()); f.write(fl.tobytes())
    w(len(inst))
    for k, q in inst: w(k); f.write(q.tobytes())
    w(len(J["shots"])); f.write(struct.pack("<f", math.radians(J["fov"])))
    for q in J["shots"]:
        w(len(q["frames"]))
        for a in q["frames"]: f.write(np.array((C @ Matrix(((a[0], a[3], a[6], a[9]), (a[1], a[4], a[7], a[10]), (a[2], a[5], a[8], a[11]), (0, 0, 0, 1)))).transposed(), "f4")[:, :3].tobytes())
    f.close(); print("geom", len(ids), "mesh", len(inst), "ชิ้น"); sys.exit()
# ท้องฟ้าไล่สี + เมฆ
t = sc.world.node_tree; N = t.nodes; L = t.links; bg = next(q for q in N if q.type == "BACKGROUND")
def node(k, **kw):
    q = N.new("ShaderNode" + k)
    for a, v in kw.items(): setattr(q, a, v)
    return q
def math_(op, a, b=None):
    q = node("Math", operation=op)
    for i, v in enumerate((a, b)):
        if v is None: continue
        if isinstance(v, (int, float)): q.inputs[i].default_value = v
        else: L.new(v, q.inputs[i])
    return q.outputs[0]
g = node("TexCoord"); s = node("SeparateXYZ"); L.new(g.outputs["Generated"], s.inputs[0]); z = math_("MAXIMUM", s.outputs[2], 0)
r = node("ValToRGB"); L.new(z, r.inputs[0]); e = r.color_ramp.elements; e[0].color = (.52, .68, .86, 1); e[1].position = .6; e[1].color = (.07, .2, .52, 1); q = e.new(.16); q.color = (.24, .44, .76, 1)
d = math_("ADD", z, .12); cv = node("CombineXYZ"); L.new(math_("MULTIPLY", math_("DIVIDE", s.outputs[0], d), .16), cv.inputs[0]); L.new(math_("MULTIPLY", math_("DIVIDE", s.outputs[1], d), .16), cv.inputs[1])
im = node("TexImage", image=bpy.data.images.load(os.path.join(here, "tex", "clouds.webp"))); L.new(cv.outputs[0], im.inputs[0]); mx = node("Mix", data_type="RGBA"); L.new(math_("MULTIPLY", im.outputs[1], math_("MINIMUM", math_("MULTIPLY", z, 6), .95)), mx.inputs[0]); L.new(r.outputs[0], mx.inputs[6]); L.new(im.outputs[0], mx.inputs[7]); L.new(mx.outputs[2], bg.inputs[0]); bg.inputs[1].default_value = .95
sun = bpy.data.objects["Sun"].data; sun.energy = 8; sun.angle = .012; sun.color = (1, .9, .76)
# ผิวพื้นเงาสะท้อนนุ่ม ๆ
for k, v in {"terrazzo": .22, "granito": .16, "maple": .2, "woodfloor": .3, "laminate": .35, "glass": .02, "glassgreen": .03, "glassfar": .06, "water": .03}.items():
    m = bpy.data.materials.get(k); p = next((q for q in m.node_tree.nodes if q.type == "BSDF_PRINCIPLED"), None) if m else None
    if p and not p.inputs["Roughness"].is_linked: p.inputs["Roughness"].default_value = v
if "GPU" in sys.argv:   # เลือกการ์ดจอชนิดแรกที่มี
    bpy.ops.preferences.addon_enable(module="cycles"); P = bpy.context.preferences.addons["cycles"].preferences
    for k in ("OPTIX", "CUDA", "HIP", "METAL", "ONEAPI"):
        try: P.compute_device_type = k; P.refresh_devices()
        except Exception: continue
        if any(q.type == k for q in P.devices):
            for q in P.devices: q.use = q.type == k
            print("ใช้", k); break
    else: print("ไม่พบการ์ดจอ ใช้ CPU แทน"); sys.argv.remove("GPU")
sc.render.engine = "CYCLES"; c = sc.cycles; c.device = "GPU" if "GPU" in sys.argv else "CPU"; c.samples = spp; c.use_adaptive_sampling = True; c.adaptive_threshold = .03; c.adaptive_min_samples = 8; c.use_denoising = True; c.denoiser = "OPENIMAGEDENOISE"; c.denoising_prefilter = "FAST"
c.max_bounces = 4; c.diffuse_bounces = 2; c.glossy_bounces = 2; c.transmission_bounces = 4; c.transparent_max_bounces = 24; c.sample_clamp_indirect = 4; c.blur_glossy = 1; c.caustics_reflective = c.caustics_refractive = False; c.use_light_tree = True; c.seed = 0
R = sc.render; R.use_persistent_data = True; R.resolution_x = width; R.resolution_y = width * 9 // 16; R.resolution_percentage = 100; R.image_settings.file_format = "JPEG"; R.image_settings.quality = 97
cam = bpy.data.objects.new("Pre", bpy.data.cameras.new("Pre")); sc.collection.objects.link(cam); sc.camera = cam; cam.data.sensor_fit = "VERTICAL"; cam.data.angle = math.radians(J["fov"]); cam.data.clip_start = .05; cam.data.clip_end = 2500
for si in map(int, shots.split(",")):
    F = J["shots"][si]["frames"]
    for f in sorted(set(range(0, len(F), step)) | {len(F) - 1}):
        p = os.path.join(out, "s%02d_%04d.jpg" % (si, f))
        if os.path.exists(p): continue
        a = F[f]; t0 = time.time(); cam.matrix_world = C @ Matrix(((a[0], a[3], a[6], a[9]), (a[1], a[4], a[7], a[10]), (a[2], a[5], a[8], a[11]), (0, 0, 0, 1)))
        k = min(max((a[11] + 46.5) / 6, 0), 1); sc.view_settings.exposure = 1.0 + (EXPO[5] - 1.0) * k * k * (3 - 2 * k) if si == 5 else EXPO.get(si, 0)   # เดินจากโถงออกสู่แดด: ปรับรับแสงตาม
        tmp = "%s.%d.part.jpg" % (p, os.getpid()); R.filepath = tmp; bpy.ops.render.render(write_still=True); os.replace(tmp, p); print("ช็อต", si, "เฟรม", f, round(time.time() - t0, 1), "s", flush=True)
