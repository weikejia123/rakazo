#!/bin/bash
#========================================
# rakazo dev.sh — 一键启动开发环境
# 端口规划：36900-36909
#
# 启动顺序：
#   1. docker compose 启动 postgres + sandbox supervisor
#   2. DB migrate（pnpm db:generate + db:migrate）
#   3. pnpm dev 启动 api + worker + web + sandbox-supervisor（覆盖端口）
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

#--------- .env 检查（仅检查存在性， secrets 在 dev 模式下用占位符自动兜底） ----------
if [ ! -f .env ]; then
    cp .env.example .env
    echo "[rakazo-dev] .env 已从 .env.example 复制"
fi

#--------- 备份 + 修改 .env ----------
echo "[rakazo-dev] 应用端口映射到 .env..."
cp .env .env.bak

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

#--------- 启动 postgres + supervisor ----------
echo "[rakazo-dev] [1/3] 启动 postgres + supervisor..."
docker compose --env-file .env -f infra/compose/docker-compose.yml \
    up postgres supervisor -d

#--------- 等待 postgres ----------
echo "[rakazo-dev] [2/3] 等待 postgres 就绪..."
for i in $(seq 1 30); do
    if docker compose --env-file .env -f infra/compose/docker-compose.yml \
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
echo "[rakazo-dev] [3/3] DB migrate..."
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
echo " 注意："
echo "   - OPENROUTER_API_KEY 可不填（Pi runtime 可用自己的账号）"
echo "   - NODE_ENV=development 时，BETTER_AUTH_SECRET /"
echo "     ENCRYPTION_KEY 自动使用开发占位符"
echo ""
echo " 停止：$SCRIPT_DIR/stop.sh"
echo "========================================"
echo ""

# 用环境变量直接覆盖（不依赖 .env 改动）
WEB_ORIGIN="http://127.0.0.1:$WEB_PORT" \
    API_URL="http://127.0.0.1:$API_PORT" \
    BETTER_AUTH_URL="http://127.0.0.1:$WEB_PORT" \
    pnpm dev
