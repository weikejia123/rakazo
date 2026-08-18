# rakazo 一键启动 dev.sh 实战记录（2026-08-18）

## 目标

实现 `projects/coder-agent/rakazo/my-scripts/dev.sh` 一键启动开发环境，端口规划：

| 端口 | 服务 |
|------|------|
| 36900 | Web (Vite dev server) |
| 36901 | API server |
| 36902 | Sandbox supervisor |
| 36903 | Postgres |

## 调试过程（4 次迭代）

### 1. 第一次：要求填 BETTER_AUTH_SECRET / ENCRYPTION_KEY（误判）

**问题**：脚本强制要求用户填写 `.env` 中的密钥，否则启动失败。

**根因**：没看代码就猜，假设生产环境必须配置密钥。

**源码核实**（`packages/core/src/secrets-guard.ts`）：

```typescript
export function isDevSecretAllowed(env: NodeJS.ProcessEnv = process.env): boolean {
  if (env.RAKAZO_ALLOW_DEV_SECRETS === "1") return true;
  if (env.VITEST) return true;
  const nodeEnv = env.NODE_ENV;
  return nodeEnv === "development" || nodeEnv === "test";
}
```

**结论**：dev / test 模式下占位符自动生效，不必手填。

### 2. 第二次：缺少 pnpm install（node_modules 缺失）

**问题**：用户首次执行后报 `prisma: command not found`。

**根因**：dev.sh 启动前没装依赖，直接 `pnpm db:generate` 找不到 prisma。

**修复**：步骤 [1/4] 加 `COREPACK_ENABLE_DOWNLOAD_PROMPT=0 pnpm install`，避免 corepack 下载提示。

### 3. 第三次：postgres 端口映射不生效

**问题**：pg_isready 通过，但 prisma migrate 报 `P1001: Can't reach database server at 127.0.0.1:36903`。

**根因**：

- docker-compose.yml 里 postgres 端口硬编码 `127.0.0.1:5433:5432`，不读 `.env`
- 我之前只改了 `.env` 的 `DATABASE_URL=...36903` 和 vite.config（web）
- 容器端口还是 5433，prisma 用更新后的 DATABASE_URL（36903）连不上

**修复**：`sed -i '' "s|127.0.0.1:5433:5432|127.0.0.1:36903:5432|g" infra/compose/docker-compose.yml`

### 4. 第四次：端口改不了，应用层是硬编码吗？（误判）

**问题**：用户发现 vite 实际跑在 5173、API 跑在 3100，没有按 .env 走 36900/36901；Better Auth 报 `Invalid origin: http://127.0.0.1:5173`。

**初次判断**：以为应用层硬编码端口，无法重映射。

**源码核实**（实际上**支持**环境变量）：

- `apps/web/vite.config.ts:15` — `const webPort = Number(process.env.WEB_PORT ?? 5173)` ✅
- `apps/api/src/env.ts:56` — `port: Number(source.API_PORT ?? 3100)` ✅
- `infra/sandboxes/supervisor/src/index.ts:424` — `Number(process.env.SUPERVISOR_PORT ?? 7091)` ✅
- `infra/compose/docker-compose.yml:9` — 硬编码 `127.0.0.1:5433:5432`，只能 sed ❌

**结论**：前端/API/supervisor 都支持环境变量覆盖，**只需在 pnpm dev 前注入 WEB_PORT / API_PORT / SUPERVISOR_PORT**，不需要改源码。

**修复**：dev.sh 最终通过 `WEB_PORT=36900 API_PORT=36901 SUPERVISOR_PORT=36902 pnpm dev` 启动，turbo 把这些环境变量透传给子进程。

## 最终启动顺序

```
1. 检查/创建 .env
2. sed 修改 .env URL 端口 + docker-compose.yml postgres 端口映射
3. pnpm install
4. docker compose up postgres supervisor -d
5. 等 pg_isready
6. pnpm db:generate + db:migrate
7. sed 还原 docker-compose.yml（postgres 端口）
8. WEB_PORT=36900 API_PORT=36901 SUPERVISOR_PORT=36902 pnpm dev
```

## 教训

1. **不查源码就猜机制** → 错误判断为「应用硬编码」浪费一轮
2. **docker-compose 的 ports 不读 .env**，必须 sed 或 .env 替换语法（compose v2 不支持 `127.0.0.1:${PORT:-5433}:5432` 在 ports 段）
3. **Better Auth 的 trustOrigins 默认包含 WEB_ORIGIN 和 BETTER_AUTH_URL**，但访问时浏览器实际地址（vite 5173）必须匹配这两个 env 的端口 → .env 端口和实际启动端口必须一致

## 二开方向

- 改 vite.config.ts / env.ts 加显式 PORT 校验（防止忘记导出 env）
- 提供 .env.example 注释每个变量的实际用途
