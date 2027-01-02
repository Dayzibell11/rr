#!/bin/bash
# สร้างเวอร์ชันเว็บใน export/web (ต้องมี Web export template ของ Godot 4.4.1)   GODOT=godot tools/web/build.sh
# ทำในสำเนาแยก: ย่อลายนูนและลายที่เห็นแต่ไกลเหลือ 512 เพื่อให้โหลดเร็วบนมือถือ ไม่แตะไฟล์ต้นฉบับ
set -e; cd "$(dirname "$0")/../.."; G=${GODOT:-godot}; X=export/web; T=export/stage
mkdir -p $X $T; touch export/.gdignore
for d in map props materials tex fonts scripts; do mkdir -p $T/$d; cp -ru $d/. $T/$d/; done; cp main.tscn project.godot export_presets.cfg $T/
for f in tex/{*_n,rooforange,roofnavy,metalroof,bark,palmbark,solar,hedge,leaves}.webp.import; do sed 's/^process\/size_limit=0/process\/size_limit=512/' $f > $T/$f; done
for f in light minimap atlas; do sed 's/^compress\/mode=0/compress\/mode=1/; s/^compress\/lossy_quality=.*/compress\/lossy_quality=0.92/' tex/$f.webp.import > $T/tex/$f.webp.import; done
$G --headless --path $T --import > $T/import.log 2>&1 || true
# สองชุดตามชนิดเทคเจอร์ที่การ์ดจอรองรับ: etc2 = มือถือ, s3tc = คอม
for p in "etc2:Web มือถือ" "s3tc:Web คอม"; do mkdir -p $T/out/${p%%:*}; $G --headless --path $T --export-release "${p#*:}" out/${p%%:*}/index.html > $T/export.log 2>&1; gzip -9 -c $T/out/${p%%:*}/index.pck > $X/game-${p%%:*}.bin & done; wait
gzip -9 -c $T/out/etc2/index.wasm > $X/engine.bin; cp $T/out/etc2/index.js $X/engine.js; cp $T/out/etc2/index.audio*.js $X/
n() { stat -c %s $X/$1.bin; }
sed "s|0/\*ENGINE\*/|$(n engine)|; s|0/\*ETC2\*/|$(n game-etc2)|; s|0/\*S3TC\*/|$(n game-s3tc)|" tools/web/index.html > $X/index.html; cp docs/previews/prerender/06_bridge.jpg $X/cover.jpg; ls -la $X
