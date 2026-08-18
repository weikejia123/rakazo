# Grok Build vs Rakazo 功能对比 + 二开规划报告

> 分析日期：2026-08-18
> 分析者：资深开发者视角
> 版本：V1

---

## 一、项目定位对比

| 维度 | grok-build | rakazo |
|------|-----------|--------|
| **语言** | Rust | TypeScript |
| **形态** | CLI/TUI + ACP 协议 | Web/Electron/Expo 多端 + Bot 架构 |
| **定位** | 终端编码工具（对标 Claude Code） | 自主 AI teammates（对标 CrewAI/Autogen） |
| **许可证** | Apache 2.0（SpaceXAI 官方） | 未明确（社区开源 elie222） |
| **发布方式** | 官方安装脚本（curl/sh） | 源码自建 |
| **核心用户** | 开发者（终端内工作） | 团队（多 Bot 协作） |
| **目标场景** | 单人编程辅助、CI 集成 | 多 Agent 协作、多端同步 |

---

## 二、核心架构对比

### 2.1 Agent Runtime

**grok-build**：自研 Rust 原生 Agent 运行时
- `xai-grok-shell`：主循环（提示词构建 → LLM → 工具执行 → 状态更新）
- `xai-grok-agent`：Agent 核心逻辑
- `xai-grok-sampler`：采样/采样策略
- 60+ 个 crates，职责分离清晰

**rakazo**：Pi Runtime（外部依赖）
- Pi 是独立的 Agent Runtime（上游 elie222/pi，memory 中已有记录）
- Rakazo 只是 Pi 的前端界面 + Bot 管理层
- `AGENT_RUNTIME=pi`（可切换为 `scripted` 测试用）
- 沙箱层：Docker（默认）/ E2B / 本地 Mac

### 2.2 工具系统

**grok-build**：
- `xai-grok-tools`：Rust 原生工具实现（文件编辑、搜索、终端等）
- MCP 支持（`xai-grok-mcp` crate）
- Skills：用户自定义技能系统
- Hooks/Plugins：扩展点体系完整
- 沙箱：企业级进程隔离（文档提及 sandboxing）

**rakazo**：
- Pi Runtime 自带工具集（浏览器控制、终端命令、文件系统）
- Composio 插件集成（100+ 第三方应用集成）
- Bot spawning：可创建子 Bot 作为 subagent
- **无 Skills/Hooks 扩展体系**（当前 beta 阶段）

### 2.3 上下文管理

**grok-build**：
- 跨会话记忆子系统（`xai-grok-memory`）
- 自动压缩与上下文管理（已分析过）
- Rewind 撤销机制 + 前缀缓存（已分析过）

**rakazo**：
- 每个 Bot 有独立 memory、routines、history
- Bot 可以 spawn 更多 bot（每个有独立 thread + computer）
- 短生命周期 subagent（当前 turn 内）

### 2.4 模型支持

**grok-build**：
- 主要 xAI Grok（官方优化）
- OpenAI 兼容 API（通过 `async-openai`）
- 自定义 Provider 配置待确认

**rakazo**：
- Pi Catalog：OpenRouter 生态（含 DeepSeek-v4-flash 等）
- 支持 OAuth 登录（ChatGPT/Copilot/SuperGrok）
- 设备码 OAuth（Pi 提供：`openai-codex`、`github-copilot`、`xai`）
- Claude Pro **暂不支持**（localhost callback 不适用于 Web）

### 2.5 多端支持

**grok-build**：
- TUI（交互式终端界面）
- Headless（CI/脚本）
- ACP 协议（接入编辑器）

**rakazo**：
- Web（Vite + React）
- Electron（桌面，含 this Mac 沙箱选项）
- Expo（iOS/Android 移动端）
- **this Mac 模式**：Bot 直接在宿主 Mac 上运行，权限归用户

---

## 三、差异化能力矩阵

| 能力 | grok-build | rakazo | 说明 |
|------|:---------:|:------:|------|
| TUI 交互 | ✅ | ❌ | grok 有专业终端 UI |
| ACP/编辑器协议 | ✅ | ❌ | grok 可接入 VSCode/Cursor |
| Headless/CI | ✅ | ⚠️ | grok 原生支持，rakazo 需配置 |
| 多 Bot 协作 | ❌ | ✅ | rakazo 核心差异化 |
| 自主 Agent（后台运行） | ❌ | ✅ | rakazo Bot 持续运行 |
| 移动端 | ❌ | ✅ | Expo 移动端 |
| 桌面实时控制 | ⚠️ | ✅ | rakazo 有 live desktop view |
| 沙箱隔离 | 企业级 | Docker/E2B/Mac | 各有优势 |
| Skills 扩展 | ✅ | ❌ | grok 有完整体系 |
| Hooks/Plugins | ✅ | ❌ | grok 有成熟扩展点 |
| MCP Server | ✅ | ✅ | 两者均支持 |
| 前端/可视化 | ❌ | ✅ | rakazo 有 Web UI |
| Composio 集成 | ❌ | ✅ | rakazo 支持 |
| 上下文压缩 | ✅ | ✅ | 两者均有 |
| 持久记忆 | ✅ | ✅ | 两者均有 |

---

## 四、二开规划分析

### 4.1 如果我来继续二开 rakazo

**核心判断**：rakazo 当前是 beta（0.1.0-beta，2026-08-13），大量功能尚未定型。二开方向应聚焦在：

#### 阶段一：补齐企业级特性（0~2个月）

**目标**：让 rakazo 具备生产级可用性

| 任务 | 说明 | 价值 |
|------|------|------|
| 添加 Skills 系统 | Pi 支持 skill 定义，rakazo 需要 UI 管理和触发机制 | 高 |
| 添加 Hooks 体系 | 事件钩子（pre/post tool call、pre/post LLM call） | 高 |
| 完善 ACP 协议支持 | 让 rakazo Bot 能被 Claude Code/pi 等外部 Agent 调用 | 高 |
| 添加 Headless 模式 | 非交互式运行，支持 CI/CD | 中 |
| 完善认证体系 | 当前设备码 OAuth 有限制，补全 OAuth2/自托管 | 中 |

#### 阶段二：增强 Agent 自治能力（2~4个月）

**目标**：让 Bot 真正成为"自主工作的 AI teammate"

| 任务 | 说明 | 价值 |
|------|------|------|
| 自主任务队列 | Bot 能接收外部事件触发，自动执行 routine | 高 |
| 长期记忆压缩 | 类似 grok 的上下文压缩，防止记忆溢出 | 高 |
| 工具注册动态化 | 运行时注册新工具，不用重启 | 中 |
| 多 Bot 协作协议 | 定义 Bot 间通信协议，实现 crew 工作流 | 中 |
| 日志与可观测性 | 结构化日志、trace、metrics | 中 |

#### 阶段三：多端深化（4~6个月）

**目标**：让 rakazo 成为真正的多端 AI teammate 平台

| 任务 | 说明 | 价值 |
|------|------|------|
| 移动端推送通知 | Bot 任务完成时推送到手机 | 中 |
| 桌面端深度集成 | OS 级别操作（文件、快捷键） | 低 |
| this Mac 模式安全加固 | 沙箱权限细粒度控制 | 高 |

### 4.2 自动化达到 99% 的路径

**前提**：明确"99% 自动化"指的是什么场景

假设场景：**个人开发工作流自动化**（日常编码、代码审查、自动化测试）

| 阶段 | 达到状态 | 所需条件 |
|------|---------|---------|
| **当前（~60%）** | 能跑起来，能完成简单任务 | grok-build 基础可用 |
| **阶段一（~75%）** | 能处理中等复杂任务，自动记忆上下文 | Skills + Hooks + 记忆压缩 |
| **阶段二（~88%）** | 能处理复杂多步骤任务，主动规划和纠错 | Agent 自规划 + 长期记忆 |
| **阶段三（~95%）** | 端到端自动化大部分编码任务 | ACP 协议 + 多工具集成 + 主动学习 |
| **趋于 99%** | 真正自主的 coding agent | 核心模型能力跃升 + 工具生态完善 |

**关键瓶颈（非技术）**：
1. **模型可靠性**：当前 LLM 在复杂推理上仍有失败率
2. **上下文窗口经济性**：长上下文成本高，压缩策略决定上限
3. **工具调用可靠性**：终端命令执行的成功率影响 agent 信任度

**达到 99% 还需要什么**：
- 模型原生支持 function calling + planning（o1/o3 级别的推理）
- 工具调用成功率 > 99%（需要更好的错误恢复）
- 自我验证机制（agent 能主动检测自己的错误）

---

## 五、grok-build vs rakazo 的使用选择

| 场景 | 推荐工具 | 理由 |
|------|---------|------|
| 日常编码辅助（终端重度用户） | **grok-build** | TUI 体验好，ACP 接入编辑器 |
| 需要多 Bot 协作/团队场景 | **rakazo** | Bot 架构天然支持多 Agent |
| 需要移动端访问 | **rakazo** | Expo 移动端支持 |
| 深度定制/二次开发 | **grok-build** | Rust 架构清晰，扩展点完整 |
| CI/CD 集成 | **grok-build** | Headless 模式成熟 |
| 需要接入 Composio 生态 | **rakazo** | 内置 Composio 集成 |
| 桌面实时可见操作 | **rakazo** | live desktop view |
| 企业级沙箱安全 | **grok-build** | Rust 进程隔离更成熟 |

---

## 六、结论

**grok-build** 和 **rakazo** 是同一目标（开源 Grok Build 实现）的两条不同技术路径：

- **grok-build** = Rust 企业级 CLI，覆盖 TUI/Headless/ACP，代表"专业工具"路线
- **rakazo** = TypeScript 多端 Bot 平台，覆盖 Web/Desktop/Mobile，代表"自主 Agent"路线

两者目前都不适合作为**完全自主运行的 99% 自动化 coding agent**。grok-build 在工具生态和扩展性上更成熟；rakazo 在多 Agent 协作和多端接入上有差异化优势。

二开的优先建议：**如需深度定制选 grok-build，如需多 Bot 协作选 rakazo**。
