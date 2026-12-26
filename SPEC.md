# dsh SPEC

## 目标

构建运行于 Android 本机、可使用 Root 权限的通用 AI Agent，单 APK 安装，无外部运行环境。以个人设备管理和自动化为首要用途，最小化功能、依赖和自有代码量。

## 架构

- 新建独立 Flutter 应用，首版仅支持 Android。
- 直接依赖 [Factory Agent](https://github.com/IstiN/flutter_agent_harness) 核心库，固定依赖版本；仅在需要修改 Harness 时独立维护 Fork。
- 复用上游 Agent、Provider、ToolRegistry、Session、上下文压缩、Skills 和 MCP，不迁移其完整 Flutter App，不重复实现已有能力。
- Harness 在应用进程内运行。以薄层 `AgentController` 连接上游事件、会话与 UI，优先使用 Flutter 原生状态管理；不增加独立服务、协议或通用架构层。
- Android Shell 优先使用 Dart 原生进程接口，必要时使用 Kotlin / Platform Channel。

## UI

- 优先选择性复用 [dsh Go](https://github.com/ccch1mneyyy/dsh-Go) 的 Flutter 组件，包括主题、布局、消息气泡、输入框、Markdown、流式输出和工具卡片。
- 保留聊天页、会话列表及设置页；裁剪组件依赖，不导入完整 dsh Go App、DSH 客户端、协议或运行时。难以解耦的非核心组件优先复用 `fa_ui` 或 Flutter 原生组件。
- 遵守复用源码的许可证及版权声明。

## 核心功能

- 默认 DeepSeek API；支持配置 API Key、Base URL 和模型。
- 创建、切换、恢复、删除会话；流式响应、工具执行展示和取消。采用上游会话存储及上下文压缩机制，确保历史与压缩记录可恢复。
- 提供 `shell` 和 `root_shell` 工具，返回 stdout、stderr、退出码，支持超时和取消。通过上游 `Shell`/`ExecutionEnv` 适配 Android 环境。
- Root 通过系统 `su` 获取，授权交由设备现有 Root 管理器。首版不实现应用内权限管理、工具审批、命令白名单或逐次确认，不启用 Harness 的审批流程；工具直接执行，失败返回错误。
- 复用 AGENTS.md、Skills 和 MCP 配置；不新增独立管理界面或外部运行时。
- 会话和配置存于应用私有目录；API Key 使用系统安全存储，不写入会话日志。

## 项目组织

项目及 GitHub 仓库名为 `dsh`。单一应用仓库，`lib/` 按 `agent/`、`platform/`、`settings/`、`ui/` 组织，UI 复用组件集中维护。上游 Harness 作为依赖单独维护，不复制其源码，不预先拆分子 Package。

## 范围约束

- 不依赖 Termux、Ubuntu、PRoot、容器、Node.js、SSH 或外部 Agent CLI。
- 首版不实现内置终端、专用 GUI 自动化、多 Agent 编排、长期记忆、定时任务、远程控制或常驻后台服务。

## 构建与验收

- Taskfile 管理构建、检查和测试；提交依赖锁文件，不提交构建产物。
- 真机验收：DeepSeek 对话、流式工具调用、普通及系统授权的 Root 命令执行、取消/超时、会话恢复。
- SPEC.md 为唯一权威设计规范；设计变更先经用户授权并更新规范，未约束的实现细节由 Agent 自主决定。
