#!/bin/sh
# 在 repo 外建立只含 art/ 的測試專案，不碰玩法端的 project.godot。
# 用法：make_test_project.sh <目的資料夾> <godot-3d 的路徑，借用中文字型與圖示>
set -e
here=$(cd "$(dirname "$0")" && pwd); mkdir -p "$1"
cp "$here/test_project.godot" "$1/project.godot"; cp "$2/assets/NotoSansTC_700Bold.ttf" "$2/assets/icon.png" "$1/"; ln -sfn "$here/.." "$1/art"
echo "完成。先執行：godot --headless --path $1 --import"
