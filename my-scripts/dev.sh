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

#--------- .env 检查 ----------
if [ ! -f .env ]; then
    cp .env.example .env
    echo ""
    echo "[rakazo-dev] .env 已从 .env.example 复制，请先填写必填项："
    echo "  BETTER_AUTH_SECRET   （32+字符随机字符串）"
    echo "  ENCRYPTION_KEY       （64字符随机字符串）"
    echo "  OPENROUTER_API_KEY  （API key）"
    echo ""
    echo "填写完成后重新运行本脚本"
    exit 1
fi

# 简单检查必填项（排除空值和占位符）
if grep -qE '^BETTER_AUTH_SECRET=replace-with' .env || \
   grep -qE '^ENCRYPTION_KEY=replace-with' .env || \
   ! grep -q '^BETTER_AUTH_SECRET=[^ ]' .env || \
   ! grep -q '^ENCRYPTION_KEY=[^ ]' .env; then
    echo "[rakazo-dev] .env 中 BETTER_AUTH_SECRET 或 ENCRYPTION_KEY 仍是占位符，请先填写真实值"
    exit 1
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
# supervisor 服务名是 compose 文件中的实际 service name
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

#--------- pnpm dev（覆盖端口）----------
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

# 用环境变量直接覆盖（不依赖 .env 改动）
WEB_ORIGIN="http://127.0.0.1:$WEB_PORT" \
    API_URL="http://127.0.0.1:$API_PORT" \
    BETTER_AUTH_URL="http://127.0.0.1:$WEB_PORT" \
    pnpm dev
