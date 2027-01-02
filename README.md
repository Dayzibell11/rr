# แผนที่โรงเรียนไทย (Godot 4)

โรงเรียนมัธยมไทยขนาดใหญ่ 13 หลัง 369 ห้อง **เดินเข้าได้ทุกห้อง** ทั้งห้องเรียน ห้องแล็บ ห้องสมุด โรงอาหาร ห้องน้ำ และโรงยิม
ผังวางตามภาพอ้างอิง: อาคาร 4 หลังล้อมลานวงกลม สนามฟุตบอล-ลู่วิ่ง สระว่ายน้ำ คอร์ตกีฬา และโรงยิมอยู่ฝั่งขวา (ชื่อโรงเรียนเป็นชื่อสมมุติ)

| | |
|---|---|
| ![มุมสูง](docs/aerial.jpg) | ![ห้องเรียน](docs/class.jpg) |
| ![โรงยิม](docs/gym.jpg) | ![ห้องแล็บ](docs/lab.jpg) |
| ![บนสะพานเชื่อม](docs/bridge.jpg) | ![สะพานเชื่อม](docs/bridge_out.jpg) |

**สะพานเชื่อมหลังคากระจก 6 เส้นที่ชั้น 2** เดินถึงกันได้โดยไม่ต้องลงพื้น: หอประชุม ↔ วิทยาศาสตร์ / หอสมุด ↔ อำนวยการ ↔ อาคาร 3 / อาคาร 4

**[วิดีโอพรีเรนเดอร์ด้วย Blender Cycles](docs/previews/prerender.mp4)** (52 วินาที แสงเงายิงรังสีเต็มรูปแบบ) และ **[วิดีโอภาพจริงในเกม](docs/previews/preview.mp4)** ใช้เส้นทางกล้องเดียวกัน ภาพตัวอย่างในเกมอยู่ใน `docs/previews/` ภาพพรีเรนเดอร์อยู่ใน `docs/previews/prerender/`

![ภาพพรีเรนเดอร์](docs/previews/prerender/all.jpg)

## เปิดใน Godot
1. ใช้ **Godot 4.4 ขึ้นไป** กด Import แล้วเลือก `project.godot` (ครั้งแรกรอนำเข้าเทคเจอร์สักครู่)
2. กด Play (F5)

เอาไปใส่โปรเจกต์ตัวเอง: คัดลอกโฟลเดอร์ `map/ props/ materials/ tex/ fonts/ scripts/` ไปไว้ที่ราก `res://` แล้วลาก `map/school.tscn` เข้าฉาก มีคอลลิชันมาพร้อม
ถ้าต้องการประตูอัตโนมัติและระบบซ่อนของในห้องไกล ๆ ให้เพิ่มโหนด `Doors` และ `RoomCulling` แบบใน `main.tscn`

| ปุ่ม | ทำอะไร |
|---|---|
| WASD / ลูกศร, เมาส์ | เดิน, หันมอง |
| Shift, Space | วิ่ง, กระโดด |
| F | โดรน (E/Space ขึ้น, Q/Ctrl ลง) |
| Esc | ปล่อยเมาส์ |
| จอสัมผัส | ซ้ายลากเพื่อเดิน ขวาลากเพื่อหัน มีปุ่มวิ่ง/กระโดด |
| ปุ่มมุมขวาบน | ไปที่ห้อง (ค้นหาและวาร์ป), แผนที่, โดรน, คุณภาพภาพ |

## เดินในเบราว์เซอร์ (มือถือและคอม)
```sh
tools/web/build.sh                                   # ได้ export/web (ต้องติดตั้ง Web export template ของ Godot 4.4.1 ก่อน)
python3 -m http.server -d export/web 8000            # แล้วเปิด http://localhost:8000
```
เอาทั้งโฟลเดอร์ `export/web` ไปวางบนเว็บโฮสต์ใดก็ได้ ผู้เล่นโหลดราว 37 MB เครื่องช้าจะลดคุณภาพภาพให้เอง
ในเกมปกติเลือกจุดเริ่มได้ด้วย `godot --path . -- start=1204` (เลขห้อง)

## เปิดใน Blender
- `blender/school.blend` สำหรับ **Blender 5.x** (สร้างและทดสอบด้วย 5.3) แยกคอลเลกชันตามอาคารและชั้น มีกล้อง 3 ตัว เทคเจอร์ฝังในไฟล์
- `blender/school.glb` สำหรับรุ่นเก่ากว่าหรือโปรแกรมอื่น (ต้องรองรับเทคเจอร์ WebP) มีกว่า 34,000 ชิ้น Blender นำเข้าตรง ๆ ใช้เวลานานหลายนาที ใช้ `.blend` เร็วกว่ามาก

### เรนเดอร์วิดีโอเอง
```sh
godot --path . -s tools/preview_video.gd -- /tmp/cams.json cams          # ส่งเส้นทางกล้อง 12 ช็อต
python tools/prerender.py /tmp/cams.json keys 0,1,2,3,4,5,6,7,8,9,10,11 8 24 1280   # เฟรมหลัก: ทุก 8 เฟรม, 24 แซมเปิล, กว้าง 1280
python tools/prerender.py /tmp/cams.json . geom                          # รูปทรงสำหรับเติมเฟรม
g++ -O3 -march=native -ffast-math -std=c++17 tools/prerender_fill.cpp -o prerender_fill -lembree4 -lpthread
python tools/prerender_video.py /tmp/cams.json keys geom.bin ./prerender_fill prerender.mp4
```
ต้องมี `pip install bpy pillow` กับ `ffmpeg` ถ้ามีการ์ดจอให้เติม `GPU` ท้ายคำสั่งที่สอง แล้วเพิ่มความละเอียดเป็น 1920 หรือ 3840 และแซมเปิลเป็น 128 ได้ ใส่ระยะเฟรมเป็น 1 ถ้าอยากยิงรังสีทุกเฟรมโดยไม่ต้องเติม หยุดกลางคันแล้วรันซ้ำจะทำต่อจากเดิม ช็อต 5 (สะพานกระจก) ควรใช้ระยะเฟรม 2 เพราะมีกระจกใกล้กล้อง: `python tools/prerender.py /tmp/cams.json keys 5 2 10 1280`

## แสงและเงา
- แดดเป็นเงาจริงแบบเรียลไทม์ ส่วนแสงฟ้า แดดสะท้อน และแสงหลอดไฟในทุกห้องคำนวณด้วยการยิงรังสีแล้วอบเก็บไว้ใน `tex/light.webp` จึงได้เงานุ่มบนมือถือโดยแทบไม่กินเครื่อง
- ทิศแดดผูกกับแสงที่อบไว้ ปรับสี ความแรง หรือความสว่างรวมได้ที่โหนด `Sun` และ `WorldEnvironment` ใน `main.tscn` แต่ถ้าหมุนแดดให้แก้ `SUN` ใน `tools/bake_light.cpp` แล้วรัน `tools/bake.sh`
- แก้ผังใน `tools/build/` แล้วต้องรัน `tools/bake.sh` ใหม่เช่นกัน (Linux, ใช้ `g++ libembree-dev libtbb-dev`)

## โครงสร้าง
- `map/school.tscn` รวมทุกอาคาร, `map/*.scn` อาคารละไฟล์, `map/rooms.json` รายชื่อห้องและตำแหน่ง
- `materials/*.tres` วัสดุใช้ร่วมกันทั้งโรงเรียน แก้ที่เดียวเปลี่ยนทุกที่, `props/` เฟอร์นิเจอร์และของประกอบ 111 แบบ, `tex/` เทคเจอร์
- `tools/build/` โค้ดสร้างแผนที่

```sh
tools/bake.sh                                                # อบแสงและสร้างแผนที่ใหม่
godot --path . -s tools/build/build_map.gd                  # สร้างแผนที่ใหม่ (ทับไฟล์ใน map/ props/ materials/)
godot --headless --path . -s tools/test/walk_test.gd         # ตรวจว่าเดินเข้าได้ทุกห้อง
godot --headless --fixed-fps 60 --path . -s tools/test/play_test.gd -- 1401 9201   # ผู้เล่นจริงวิ่งไปที่ห้อง
godot --headless --fixed-fps 60 --path . -s tools/test/play_test.gd -- from=5205 floor=2 3201 4201   # ตรวจสะพานเชื่อมชั้น 2
godot --path . -s tools/export_glb.gd && python tools/make_blend.py                # ส่งออกไป Blender (pip install bpy)
```
อย่าใส่ `--headless` ตอนสร้างแผนที่หรือส่งออก เพราะโหมดนั้นไม่เก็บตำแหน่งเฟอร์นิเจอร์

## ที่มา
- ผนัง หลังคา พื้นไม้ หญ้า ลู่วิ่ง ถนน อิฐ ฯลฯ 20 แบบ มาจากภาพถ่ายของ [Poly Haven](https://polyhaven.com/textures) สัญญาอนุญาต CC0 ปรับสีด้วย `tools/photo_textures.py` (ชื่อต้นฉบับอยู่ในไฟล์นั้น)
- หินขัด ฝ้า กระเบื้อง ใบไม้ และลายอื่น ๆ สร้างเองด้วย `tools/gen_textures.py` ป้ายและโปสเตอร์ภาษาไทยสร้างจาก `tools/atlas.html`
- ฟอนต์ Kanit และ Sarabun สัญญาอนุญาต OFL (`fonts/OFL-LICENSE`)
