#!/bin/bash
# 构建并重新启动 EnvSight（开发调试用，会先结束已在运行的 EnvSight 实例）
set -euo pipefail
cd "$(dirname "$0")"

./build.sh

# 先退出旧的 EnvSight 实例，再启动新的
pkill -x EnvSight 2>/dev/null || true
sleep 0.3

open "build/EnvSight.app"
echo "==> EnvSight 已启动"
