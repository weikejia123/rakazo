#!/bin/bash
#========================================
# rakazo dev.sh — 一键启动开发环境
# 端口规划：36900-36909
#========================================
set -e

#--------- 端口分配 ----------
WEB_PORT=36900
API_PORT=36901
SUPERVISOR_PORT=36902
POSTGRES_HOST_PORT=36903

#--------- 路径 ----------
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
cd "$PROJECT_DIR"

#--------- .env 检查 ----------
if [ ! -f .env ]; then
    echo "[rakazo-dev] .env 不存在，从 .env.example 复制..."
    cp .env.example .env
    echo ""
    echo "[rakazo-dev] 请先编辑 .env 填写以下必填项："
    echo "  BETTER_AUTH_SECRET   （32+字符随机字符串）"
    echo "  ENCRYPTION_KEY       （64字符随机字符串）"
    echo "  OPENROUTER_API_KEY  （API key）"
    echo ""
    echo "编辑完成后重新运行本脚本"
    exit 1
fi

#--------- 启动 postgres + sandbox supervisor ----------
echo "[rakazo-dev] [1/4] 启动 postgres + sandbox supervisor..."
docker compose \
    --env-file .env \
    -f infra/compose/docker-compose.yml \
    up postgres sandbox-image -d

#--------- 等待 postgres 就绪 ----------
echo "[rakazo-dev] [2/4] 等待 postgres 就绪..."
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
echo "[rakazo-dev] [3/4] 数据库初始化（db:generate + migrate）..."
pnpm db:generate
pnpm db:migrate

#--------- 端口映射到 .env ----------
echo "[rakazo-dev] [4/4] 应用端口映射到 .env..."
cp .env .env.bak
python3 - <<'PYEOF'
import re, os

port_map = {
    'WEB_PORT':         os.environ.get('WEB_PORT', '36900'),
    'API_PORT':        os.environ.get('API_PORT', '36901'),
    'SUPERVISOR_PORT': os.environ.get('SUPERVISOR_PORT', '36902'),
    'POSTGRES_PORT':   os.environ.get('POSTGRES_PORT', '36903'),
}

with open('.env', 'r') as f:
    content = f.read()

replacements = [
    (r'http://127\.0\.0\.1:5173',  f'http://127.0.0.1:{port_map["WEB_PORT"]}'),
    (r'http://127\.0\.0\.1:3100',  f'http://127.0.0.1:{port_map["API_PORT"]}'),
    (r'http://127\.0\.0\.1:7091',  f'http://127.0.0.1:{port_map["SUPERVISOR_PORT"]}'),
    (r'127\.0\.0\.1:5433',         f'127.0.0.1:{port_map["POSTGRES_PORT"]}'),
    (r':5173:5173',                f':{port_map["WEB_PORT"]}:{port_map["WEB_PORT"]}'),
    (r':3100:3100',                f':{port_map["API_PORT"]}:{port_map["API_PORT"]}'),
]
for old, new in replacements:
    content = re.sub(old, new, content)
with open('.env', 'w') as f:
    f.write(content)
print("done")
PYEOF

#--------- 启动开发服务 ----------
echo ""
echo "========================================"
echo " rakazo 开发环境已启动"
echo "========================================"
echo " Web UI:     http://127.0.0.1:$WEB_PORT"
echo " API:        http://127.0.0.1:$API_PORT"
echo " Supervisor: http://127.0.0.1:$SUPERVISOR_PORT"
echo " Postgres:   127.0.0.1:$POSTGRES_PORT"
echo ""
echo " 停止：$SCRIPT_DIR/stop.sh"
echo "========================================"
echo ""
pnpm dev
