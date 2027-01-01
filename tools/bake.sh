#!/bin/bash
# อบแสงใหม่หลังแก้แผนที่: ส่งออกฉาก -> ยิงรังสี -> tex/light.webp + tools/build/light_inst.bin -> สร้างแผนที่
# ต้องมี: godot (มีจอ/GPU), g++, libembree-dev (4.x), libtbb-dev, python3 + numpy + pillow     ใช้: tools/bake.sh [จำนวนรังสี]
set -e; cd "$(dirname "$0")/.."; G=${GODOT:-godot}; T=$(mktemp -d)
$G --path . -s tools/build/build_map.gd -- dump
g++ -O3 -march=native -ffast-math -std=c++17 tools/bake_light.cpp -o "$T/bake" -lembree4 -ltbb -lpthread
"$T/bake" tools/build/bake.bin "$T/light.raw" "$T/inst.raw" "${1:-48}"
python3 tools/bake_tone.py "$T/light.raw" "$T/inst.raw"; rm -rf "$T" tools/build/bake.bin
$G --headless --path . --import
$G --path . -s tools/build/build_map.gd
