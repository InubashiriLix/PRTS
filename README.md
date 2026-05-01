# PRTS — Proactive Reasoning Terminal System

> 罗德岛个人终端系统 | 灵感源于《明日方舟》PRTS

PRTS 是一个**个人 AI 管家**，集成 IoT、本地 LLM、HomeAssistant，
为你的生活提供**引导**、**辅助**和**自主决策**。

---

## 设计理念

| 方舟 PRTS            | 现实 PRTS              |
| -------------------- | ---------------------- |
| 为罗德岛提供战术支援 | 为你的生活提供智能引导 |
| 调度干员、分配任务   | 管理日程、追踪习惯     |
| 风险预警与事件响应   | 安全监控 + 自动化决策  |
| 终端界面简洁高效     | CLI/TUI + Web 仪表盘   |

---

## 技术栈

| 端             | 语言               | 职责                                                       |
| -------------- | ------------------ | ---------------------------------------------------------- |
| **推理引擎**   | C++                | ONNX Runtime 本地模型推理、嵌入生成、音视频处理            |
| **家庭服务器** | Rust               | 事件总线、规则引擎、HA/MQTT 桥接、存储、插件编排、API 网关 |
| **TUI / CLI**  | Rust (ratatui)     | 本地终端界面                                               |
| **Web 仪表盘** | TypeScript (React) | 浏览器管理界面                                             |
| **移动端 App** | Dart (Flutter)     | Android / iOS 远程客户端                                   |

---

## 项目结构

```
prts/
├── crates/              # Rust 工作区 (家庭服务器)
│   ├── prts-core/       # 核心抽象：EventBus, Plugin, Config, Storage
│   ├── prts-daemon/     # 后台守护进程 (prtsd)
│   ├── prts-server/     # HTTP + WebSocket API 网关
│   ├── prts-tui/        # 终端界面 (prts)
│   └── prts-ffi/        # C++ 推理引擎 FFI 绑定
├── cpp/                 # C++ 推理引擎 (ONNX Runtime)
│   ├── include/prts/    # 头文件
│   ├── src/             # 实现
│   └── CMakeLists.txt
├── client/              # Flutter 移动端客户端
│   └── lib/
│       ├── screens/     # 简报 / 对话 / 设置
│       └── services/    # WebSocket 服务
├── web/                 # TypeScript Web 前端
│   └── src/
├── justfile             # 开发任务
└── docs/                # 文档
```

---

## 快速开始

```bash
# 安装开发依赖
just dev-setup

# 编译
just build

# 运行
just run-daemon    # 后台服务
just run-tui       # 终端界面
```

详见 [ARCHITECTURE.md](docs/ARCHITECTURE.md)

---

## 功能路线图

### Phase 1: 核心骨架

- [ ] 项目结构 + 构建系统
- [ ] EventBus + Plugin 系统
- [ ] 配置管理 + SQLite 存储

### Phase 2: 基础能力

- [ ] LLM 对话 (Ollama)
- [ ] 日历 + 天气插件
- [ ] 习惯追踪

### Phase 3: IoT 集成

- [ ] HomeAssistant 桥接 (REST + WebSocket)
- [ ] MQTT 传感器接入
- [ ] 自动化规则引擎

### Phase 4: 自主决策

- [ ] 风险监控与事件响应
- [ ] 习惯学习与预测
- [ ] ONNX 本地推理

### Phase 5: 多端

- [ ] Web 仪表盘
- [ ] 移动端消息推送
