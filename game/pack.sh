#!/bin/bash
# Exportiert Linux + Windows (gemeinsame .pck) und packt InquisitorRacing.tar.gz.  Aufruf: GODOT=/pfad/godot ./pack.sh ziel.tar.gz
set -e; cd "$(dirname "$0")"; G=${GODOT:-godot}; rm -rf build; mkdir -p build/InquisitorRacing; touch build/.gdignore; D=build/InquisitorRacing
$G --headless --path . --import >/dev/null 2>&1 || true
$G --headless --path . --export-release Linux $D/InquisitorRacing.x86_64 2>&1 | grep -i error || true
$G --headless --path . --export-release Windows $D/InquisitorRacing.exe 2>&1 | grep -i error || true
cp LIESMICH.txt $D/; chmod +x $D/InquisitorRacing.x86_64; tar czf "$1" -C build InquisitorRacing; ls -la $D "$1"
