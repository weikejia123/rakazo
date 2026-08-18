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

# 恢复原始 .env
if [ -f .env.bak ]; then
    mv .env .env.portmapped
    mv .env.bak .env
    echo "[rakazo-dev] .env 已恢复原始端口配置"
fi

# kill pnpm dev 子进程
pkill -f "turbo dev" 2>/dev/null || true
pkill -f "tsx watch" 2>/dev/null || true
echo "[rakazo-dev] 已停止"
