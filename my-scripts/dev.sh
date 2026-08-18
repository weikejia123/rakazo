#!/bin/bash
#========================================
# rakazo dev.sh — 一键启动开发环境
#
# 启动顺序：
#   1. pnpm install（安装依赖）
#   2. docker compose 启动 postgres + sandbox supervisor
#   3. DB migrate
#   4. pnpm dev 启动 api + worker + web + sandbox-supervisor
#
# 端口（上游硬编码，不可改）：
#   5173 — Web (Vite dev server)
#   3100 — API server
#   7091 — Sandbox supervisor
#   5433 — Postgres（容器内 5432）
#========================================
set -e

#--------- 配置 ----------
WEB_PORT=5173
API_PORT=3100
SUPERVISOR_PORT=7091
POSTGRES_HOST_PORT=5433

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
cd "$PROJECT_DIR"

#--------- .env 检查 ----------
if [ ! -f .env ]; then
    cp .env.example .env
    echo "[rakazo-dev] .env 已从 .env.example 复制"
fi

#--------- 验证 BETTER_AUTH_SECRET / ENCRYPTION_KEY 不是占位符 ----------
if grep -qE '^BETTER_AUTH_SECRET=replace-with' .env || \
   grep -qE '^ENCRYPTION_KEY=replace-with' .env; then
    echo "[rakazo-dev] .env 中 BETTER_AUTH_SECRET 或 ENCRYPTION_KEY 仍是占位符，请先填写"
    echo "  注意：开发模式下 dev-secret-change-me-please-32chars 等占位符会被代码自动接受"
    exit 1
fi

#--------- 安装依赖 ----------
echo "[rakazo-dev] [1/4] 安装依赖（pnpm install）..."
COREPACK_ENABLE_DOWNLOAD_PROMPT=0 pnpm install

#--------- 启动 postgres + supervisor ----------
echo "[rakazo-dev] [2/4] 启动 postgres + supervisor..."
docker compose -f infra/compose/docker-compose.yml \
    up postgres supervisor -d

#--------- 等待 postgres ----------
echo "[rakazo-dev] [3/4] 等待 postgres 就绪..."
for i in $(seq 1 30); do
    if docker compose -f infra/compose/docker-compose.yml \
        exec -T postgres pg_isready -U rakazo &>/dev/null; then
        echo "[rakazo-dev] postgres 已就绪"
        break
    fi
    if [ $i -eq 30 ]; then
        echo "[rakazo-dev] ERROR: postgres 启动超时"
        exit 1
    fi
    sleep 1
done

#--------- DB migrate ----------
echo "[rakazo-dev] [4/4] DB migrate..."
pnpm db:generate
pnpm db:migrate

echo ""
echo "========================================"
echo " rakazo 开发环境已启动"
echo "========================================"
echo " Web UI:     http://127.0.0.1:$WEB_PORT"
echo " API:        http://127.0.0.1:$API_PORT"
echo " Supervisor: http://127.0.0.1:$SUPERVISOR_PORT"
echo " Postgres:   127.0.0.1:$POSTGRES_HOST_PORT"
echo ""
echo " 停止：$SCRIPT_DIR/stop.sh"
echo "========================================"
echo ""

pnpm dev
