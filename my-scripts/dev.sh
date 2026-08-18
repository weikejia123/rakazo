#!/bin/bash
#========================================
# rakazo dev.sh — 一键启动开发环境
# 端口规划：36900-36909
#
# 启动顺序：
#   1. pnpm install（安装依赖）
#   2. 修改 docker-compose.yml 端口映射
#   3. docker compose 启动 postgres + sandbox supervisor
#   4. DB migrate
#   5. pnpm dev（覆盖 API/Web 端口）
#
# 端口映射：
#   36900 — Web (Vite dev server)
#   36901 — API server
#   36902 — Sandbox supervisor
#   36903 — Postgres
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

#--------- 修改 .env ----------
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

#--------- 修改 docker-compose.yml 端口映射 ----------
echo "[rakazo-dev] 修改 docker-compose.yml 端口映射..."
COMPOSE_FILE="infra/compose/docker-compose.yml"

# 直接 sed 替换 compose 文件中的硬编码端口
# postgres: 5433:5432 → 36903:5432
# api: 3100:3100 → 36901:3100
# web: 5173:5173 → 36900:5173
sed -i '' \
    -e "s|127\.0\.0\.1:5433:5432|127.0.0.1:$POSTGRES_HOST_PORT:5432|g" \
    -e "s|:3100:3100|:$API_PORT:3100|g" \
    -e "s|:5173:5173|:$WEB_PORT:5173|g" \
    "$COMPOSE_FILE"

#--------- 安装依赖 ----------
echo "[rakazo-dev] [1/5] 安装依赖（pnpm install）..."
COREPACK_ENABLE_DOWNLOAD_PROMPT=0 pnpm install

#--------- 启动 postgres + supervisor ----------
echo "[rakazo-dev] [2/5] 启动 postgres + supervisor..."
docker compose -f "$COMPOSE_FILE" up postgres supervisor -d

#--------- 等待 postgres ----------
echo "[rakazo-dev] [3/5] 等待 postgres 就绪..."
for i in $(seq 1 30); do
    if docker compose -f "$COMPOSE_FILE" \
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
echo "[rakazo-dev] [4/5] DB migrate..."
pnpm db:generate
pnpm db:migrate

#--------- pnpm dev ----------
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

# 还原 compose 文件（不影响下次启动）
sed -i '' \
    -e "s|127\.0\.0\.1:$POSTGRES_HOST_PORT:5432|127.0.0.1:5433:5432|g" \
    -e "s|:$API_PORT:3100|:3100:3100|g" \
    -e "s|:$WEB_PORT:5173|:5173:5173|g" \
    "$COMPOSE_FILE"

WEB_ORIGIN="http://127.0.0.1:$WEB_PORT" \
    API_URL="http://127.0.0.1:$API_PORT" \
    BETTER_AUTH_URL="http://127.0.0.1:$WEB_PORT" \
    pnpm dev
