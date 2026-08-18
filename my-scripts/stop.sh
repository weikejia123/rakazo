#!/bin/bash
#========================================
# rakazo stop.sh — 停止开发环境
#========================================
set -e
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
cd "$PROJECT_DIR"
echo "[rakazo-dev] 停止 docker compose..."
docker compose --env-file .env -f infra/compose/docker-compose.yml down -v 2>/dev/null || true
# 如果 .env 有变化，恢复 .env.bak
if [ -f .env.bak ]; then
    mv .env .env.portmapped
    mv .env.bak .env
    echo "[rakazo-dev] .env 已恢复原始端口配置"
fi
echo "[rakazo-dev] 已停止"
