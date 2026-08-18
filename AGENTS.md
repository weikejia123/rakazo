# rakazo — 项目管理文档

> Fork 项目，存储在 `projects/coder-agent/rakazo/`。
> 本文件由 Hermes 自动加载。

## 基本信息

| 项目 | 值 |
|------|-----|
| 上游 | elie222/rakazo |
| Fork | weikejia123/rakazo |
| 本地 | projects/coder-agent/rakazo/ |
| 主分支（纯净） | main |
| 二开分支 | wkj-dev |

## 三远程配置

```
upstream  https://github.com/elie222/rakazo.git  (上游官方)
origin    https://github.com/weikejia123/rakazo.git (GitHub fork)
gitea     https://github.com/weikejia123/rakazo.git (同 origin)
```

## 分支策略

- `main`：严格跟踪 `upstream/main`，禁止直接提交
- `wkj-dev`：主开发分支，所有本地修改和文档提交在此
- Fork policy：**Add-only**

## 功能概述

Rakazo 是一个开源的 Grok Bot 替代品，支持 Web/Electron/移动端。接入了 Pi runtime + 任意模型 + 任意沙箱（已测试 Docker/E2B）。

## 与 grok-build 的关系

两个项目都是 Grok Build 的开源实现，定位不同：
- **grok-build**：Rust 原生，SpaceXAI 官方 CLI，APACHE 2.0
- **rakazo**：TypeScript/React/Electron，社区开源，Electron 桌面 + Web + 移动端

详见 `my-docs/01-分析报告/` 下的对比分析报告。
