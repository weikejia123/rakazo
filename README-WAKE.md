# rakazo — 开源 Grok Bot 替代品

## 项目定位

- **上游**：elie222/rakazo
- **本地**：projects/coder-agent/rakazo/
- **分支**：main（纯净）| wkj-dev（开发）

## 功能

开源的 Grok Bot 替代品，Electron + React + Hono + oRPC + Postgres + Pi runtime，支持 Web/Electron/Expo 移动端。

## 技术栈

- TypeScript + React 19 + Vite + Tailwind
- Electron（桌面客户端）
- Expo（移动端）
- Hono + oRPC（API 层）
- Postgres + Prisma + Graphile Worker
- Pi（Agent runtime，支持 Docker/E2B 沙箱）
- Composio（插件集成）

## 本地开发

```bash
cp .env.example .env
# 编辑 .env：设置 BETTER_AUTH_SECRET、ENCRYPTION_KEY、OPENROUTER_API_KEY
docker compose --env-file .env -f infra/compose/docker-compose.yml up postgres -d
pnpm install
pnpm db:generate
pnpm db:migrate
pnpm sandbox:build
pnpm dev
```

详见 `my-docs/01-分析报告/` 对比分析报告。
