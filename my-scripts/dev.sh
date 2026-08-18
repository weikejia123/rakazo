#!/bin/bash
#========================================
# rakazo dev.sh — 一键启动开发环境（端口 36900-36909）
#
# 启动顺序：
#   1. pnpm install
#   2. 修改 docker-compose.yml 的 postgres 端口映射（5433 → 36903）
#   3. docker compose 启动 postgres + supervisor
#   4. DB migrate
#   5. 通过环境变量覆盖端口，启动 dev 服务：
#      WEB_PORT=36900, API_PORT=36901, SUPERVISOR_PORT=36902, POSTGRES_HOST_PORT=36903
#
# 端口映射：
#   36900 — Web (Vite dev server, WEB_PORT)
#   36901 — API server (API_PORT)
#   36902 — Sandbox supervisor (SUPERVISOR_PORT)
#   36903 — Postgres（容器端口映射硬编码，需 sed 改 compose）
#========================================
set -e

#--------- 端口分配 ----------
WEB_PORT=36900
API_PORT=36901
SUPERVISOR_PORT=36902
POSTGRES_HOST_PORT=36903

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
    exit 1
fi

#--------- 修改 .env 中的 URL 端口 ----------
echo "[rakazo-dev] 应用端口映射到 .env..."
python3 - <<'PYEOF'
import re

ports = {
    'WEB_PORT':          '36900',
    'API_PORT':          '36901',
    'SUPERVISOR_PORT':   '36902',
    'POSTGRES_PORT':     '36903',
}

with open('.env', 'r') as f:
    content = f.read()

replacements = [
    (r'http://127\.0\.0\.1:5173',  f'http://127.0.0.1:{ports["WEB_PORT"]}'),
    (r'http://127\.0\.0\.1:3100',  f'http://127.0.0.1:{ports["API_PORT"]}'),
    (r'http://127\.0\.0\.1:7091',  f'http://127.0.0.1:{ports["SUPERVISOR_PORT"]}'),
    (r'127\.0\.0\.1:5433',          f'127.0.0.1:{ports["POSTGRES_PORT"]}'),
]
for old, new in replacements:
    content = re.sub(old, new, content)
with open('.env', 'w') as f:
    f.write(content)
PYEOF

#--------- 修改 docker-compose.yml 的 postgres 端口映射 ----------
echo "[rakazo-dev] 修改 docker-compose.yml 端口映射..."
COMPOSE_FILE="infra/compose/docker-compose.yml"
sed -i '' "s|127\.0\.0\.1:5433:5432|127.0.0.1:$POSTGRES_HOST_PORT:5432|g" "$COMPOSE_FILE"

#--------- 安装依赖 ----------
echo "[rakazo-dev] [1/4] 安装依赖..."
COREPACK_ENABLE_DOWNLOAD_PROMPT=0 pnpm install

#--------- 启动 postgres + supervisor ----------
echo "[rakazo-dev] [2/4] 启动 postgres + supervisor..."
docker compose -f "$COMPOSE_FILE" up postgres supervisor -d

#--------- 等待 postgres ----------
echo "[rakazo-dev] [3/4] 等待 postgres 就绪..."
for i in $(seq 1 30); do
    if docker compose -f "$COMPOSE_FILE" exec -T postgres pg_isready -U rakazo &>/dev/null; then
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

#--------- 还原 compose 文件 ----------
sed -i '' "s|127\.0\.0\.1:$POSTGRES_HOST_PORT:5432|127.0.0.1:5433:5432|g" "$COMPOSE_FILE"

#--------- pnpm dev（通过环境变量覆盖端口）----------
echo ""
echo "========================================"
echo " rakazo 开发环境已启动（端口 36900-36903）"
echo "========================================"
echo " Web UI:     http://127.0.0.1:$WEB_PORT"
echo " API:        http://127.0.0.1:$API_PORT"
echo " Supervisor: http://127.0.0.1:$SUPERVISOR_PORT"
echo " Postgres:   127.0.0.1:$POSTGRES_HOST_PORT"
echo ""
echo " 停止：$SCRIPT_DIR/stop.sh"
echo "========================================"
echo ""

WEB_PORT=$WEB_PORT \
    API_PORT=$API_PORT \
    SUPERVISOR_PORT=$SUPERVISOR_PORT \
    pnpm dev
