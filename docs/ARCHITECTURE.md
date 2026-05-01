# PRTS 架构设计文档

## 一、核心架构（客户端—服务器）

PRTS 采用 **客户端—服务器** 架构：Rust 服务器部署在家中（连接 IoT 设备），
用户通过本地 TUI、Web 仪表盘或手机 App 远程连接。

```
                          ┌──────────────────────────┐
                          │   Android App (Flutter)  │
                          │   Dashboard / Chat /     │
                          │   通知 / 快捷控制         │
                          └────────────┬─────────────┘
                                       │ WSS (TLS WebSocket)
                          ┌────────────┴─────────────┐
                          │   Web Dashboard          │
                          │   TypeScript (React)     │
                          └────────────┬─────────────┘
                                       │ WSS
    ═══════════════════════════════════╪══════════════════════
    >>> 家庭网络 (HOME)               │
                          ┌────────────┴─────────────┐
                          │   prts-server (axum)     │
                          │   REST API │ WS Gateway  │
                          │   Auth (JWT) │ TLS       │
                          └────────────┬─────────────┘
                                       │ EventBus
    ┌──────────────────────────────────▼──────────────────────────────┐
    │                     prts-daemon (tokio)                          │
    │  ┌──────────┐ ┌──────────┐ ┌──────────┐ ┌───────────────┐     │
    │  │Calendar  │ │ Weather  │ │  Habits  │ │   IoT Bridge  │     │
    │  │ Plugin   │ │ Plugin   │ │  Plugin  │ │   Plugin      │     │
    │  ├──────────┤ ├──────────┤ ├──────────┤ ├───────────────┤     │
    │  │ Chat     │ │ Rules    │ │ Risks    │ │ ┌─────┐┌─────┐│     │
    │  │ Plugin   │ │ Engine   │ │ Monitor  │ │ │ HA  ││MQTT ││     │
    │  └──────────┘ └──────────┘ └──────────┘ │ │ WS  ││     ││     │
    │                                          │ └─────┘└─────┘│     │
    │                                          └───────────────┘     │
    │  ┌──────────────────────────────────────────────────────────┐  │
    │  │              EventBus (tokio::broadcast)                  │  │
    │  └──────────────────────────────────────────────────────────┘  │
    │  ┌──────────────┐  ┌────────────────┐                         │
    │  │   Storage    │  │  Rule Engine   │                         │
    │  │  (SQLite)    │  │  (条件→动作)   │                         │
    │  └──────────────┘  └────────────────┘                         │
    └────────────────────────────┬────────────────────────────────────┘
                                 │ FFI (cxx)
    ┌────────────────────────────▼────────────────────────────────────┐
    │                    prts-ffi (Rust ↔ C++)                         │
    │  ┌───────────────────────────────────────────────────────────┐  │
    │  │          C++ Inference Engine (ONNX Runtime)               │  │
    │  │  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐    │  │
    │  │  │  Embedding   │  │  Generation  │  │   Vision     │    │  │
    │  │  │  (BGE-M3)    │  │  (Qwen etc)  │  │  (Camera)    │    │  │
    │  │  └──────────────┘  └──────────────┘  └──────────────┘    │  │
    │  └───────────────────────────────────────────────────────────┘  │
    └──────────────────────────────────────────────────────────────────┘
```

---

## 二、语言分工详解

### C++ — 推理引擎

**为什么是 C++：**
- ONNX Runtime 原生 C API，零开销
- 模型推理是纯计算密集，C++ 编译优化最极致
- 音频/视频处理（后续）天然 C++ 主场

**负责模块：**
- `InferenceEngine`: 加载 .onnx 模型，文字嵌入、token 生成
- `Embedder`: 多语言文本向量化 (BGE-M3 等)
- `AudioProcessor`: 语音识别 / 合成 (whisper.cpp, piper)

**接口：**
- 编译为静态库 `libprts_inference.a`
- Rust 通过 `prts-ffi` crate 调用（cxx 安全绑定）

---

### Rust — 核心守护进程

**为什么是 Rust：**
- 内存安全 + 零成本抽象，长时间运行不崩
- tokio 异步生态生产级成熟
- 单二进制部署，无运行时依赖

**负责 crate：**

| Crate | 职责 | 关键依赖 |
|-------|------|---------|
| `prts-core` | EventBus、Plugin trait、Config、Storage 抽象 | tokio, serde, rusqlite |
| `prts-daemon` | 进程生命周期、信号处理、插件编排 | prts-core |
| `prts-server` | HTTP REST + WebSocket 网关 | axum, tokio-tungstenite |
| `prts-tui` | 终端界面 (Dashboard / Chat / Logs) | ratatui, crossterm |
| `prts-ffi` | C++ 推理引擎绑定 | ort, cxx |

**插件生命周期：**
```rust
trait Plugin {
    fn id(&self) -> &'static str;
    fn name(&self) -> &'static str;
    async fn setup(&self, ctx: &PrtsContext) -> Result<()>;
    async fn start(&self, ctx: &PrtsContext) -> Result<()>;
    async fn stop(&self) -> Result<()>;
}
```

**事件总线设计：**
```rust
// 所有组件通过 EventBus 通信，松耦合
struct EventBus {
    tx: broadcast::Sender<Event>,
}

// 事件类型示例
enum Event {
    // IoT
    SensorUpdate { entity_id: String, state: serde_json::Value },
    DoorOpened { entity_id: String },

    // 用户
    UserInput { text: String, source: Source },

    // 系统
    PluginLoaded { id: String },
    ConfigChanged { key: String },

    // 风险
    RiskDetected { level: RiskLevel, description: String, source: String },

    // LLM
    LlmStreamStart { session_id: Uuid },
    LlmStreamDelta { session_id: Uuid, delta: String },
    LlmStreamEnd   { session_id: Uuid },
}
```

---

### TypeScript — Web 仪表盘

**为什么是 TypeScript：**
- 前端唯一现实选择
- React 生态丰富，组件库成熟
- WebSocket 天然适合实时仪表盘

**负责页面：**
- 总览仪表盘（天气、日历、待办、设备状态）
- 对话页面（PRTS Chat）
- 设置页面（插件管理、自动化配置）
- 日志 / 事件流

---

### Dart/Flutter — 移动端客户端

**为什么是 Flutter：**
- 一套代码 Android + iOS
- 性能接近原生，UI 表现力强
- 成熟的状态管理 (Riverpod) 和网络库 (dio, web_socket_channel)
- Material Design 3 暗色主题天然契合 PRTS 风格

**负责页面：**
- 今日简报 (DashboardScreen) — 天气、日程、设备状态一览
- 对话 (ChatScreen) — 远程与 PRTS 对话、下达指令
- 设置 (SettingsScreen) — 服务器地址、认证 Token、通知偏好

**与服务器的通信：**
```
Flutter App ◄── WSS (TLS WebSocket) ──► prts-server
                                          │
  { type: "agent",                        │ Auth: JWT Token
    payload: { text: "开空调" }}           │
```

**离线场景：**
- App 本地缓存最近一次简报数据
- 重连后自动同步
- 网络不可用时显示离线提示

---

### 客户端—服务器通信协议

```
Flutter / Web / TUI ◄── JSON Frame (WebSocket) ──► prts-server

帧格式:
{
  "type": "agent" | "event" | "auth" | "ping",
  "id": "<uuid>",
  "payload": { ... }
}
```

**认证流程：**
```
Client → Server:  { type: "auth", payload: { token: "<JWT>" } }
Server → Client:  { type: "auth_ok", payload: { session_id: "..." } }
                或 { type: "auth_error", payload: { reason: "..." } }

认证后所有消息自动携带 session，无需重复传 token。
```

**远程访问方案（家庭服务器在外网可达）：**
| 方案 | 复杂度 | 安全性 | 推荐 |
|------|--------|--------|------|
| Tailscale / ZeroTier | 低 | ⭐⭐⭐⭐⭐ | ✅ 首选 |
| Cloudflare Tunnel | 中 | ⭐⭐⭐⭐ | ✅ 备选 |
| frp / ngrok | 中 | ⭐⭐⭐ | ⚠️ 需加固 |
| 直接端口映射 + TLS | 高 | ⭐⭐ | ❌ 不推荐 |

---

## 三、数据流

### LLM 对话流程
```
User Input (TUI / Web)
    │
    ▼
prts-server 接收消息
    │
    ▼
EventBus::publish(UserInput { text, source })
    │
    ├──► ChatPlugin 订阅
    │       │
    │       ├── 组装 System Prompt (加载 Skills, SOUL.md, 上下文)
    │       │
    │       ├── HTTP → Ollama (streaming)
    │       │    或者
    │       ├── FFI  → C++ ONNX 本地推理
    │       │
    │       ├── EventBus::publish(LlmStreamDelta { delta })
    │       │     │
    │       │     └──► prts-server → WS 推送 → TUI/Web 实时显示
    │       │
    │       └── 解析 tool_call → 执行 → 结果回传 LLM
    │
    ▼
Storage::save_session() → JSONL
```

### IoT 事件流程
```
HomeAssistant WebSocket (实时)
    │
    ▼
IoT Plugin: ha_ws.on_event("state_changed")
    │
    ▼
EventBus::publish(SensorUpdate { entity_id, state })
    │
    ├──► Rule Engine 评估
    │       条件: door.open == true && presence == "away"
    │       动作: EventBus::publish(RiskDetected { level: Warning })
    │              │
    │              └──► NotificationPlugin → 消息推送
    │
    ├──► TUI Dashboard 实时更新
    │
    └──► Storage::log_event() → SQLite
```

---

## 四、存储方案

| 数据类型 | 存储 | 说明 |
|---------|------|------|
| 配置 | `~/.prts/config.toml` | TOML 格式，启动时加载 |
| 结构化数据 | SQLite (`~/.prts/data/prts.db`) | 习惯记录、日程缓存、设备状态 |
| 对话记录 | JSONL (`~/.prts/data/sessions/`) | 按会话分文件，追加写入 |
| 向量嵌入 | ONNX 内存 / ChromaDB | RAG 知识库检索 |
| 插件数据 | SQLite (同库不同表) | 每个插件独立 schema |

---

## 五、安全设计

- 本地优先：所有数据默认本地存储，不上传云端
- LLM 层层降级：本地 Ollama → 本地 ONNX → 云端 API（需用户授权）
- 操作分级：
  - L0（自动）：记录日志、更新状态
  - L1（通知）：推送提醒、建议
  - L2（确认）：高风险操作前请求用户确认
- 密钥管理：通过环境变量或系统密钥环，不落明文

---

## 六、开发约定

### 代码风格
- Rust: `rustfmt` + `clippy` (默认配置)
- C++: `clang-format` (Google Style)
- TypeScript: `eslint` + `prettier`

### 分支策略
- `main`: 稳定版本
- `dev`: 开发分支
- `feat/<name>`: 功能分支

### Commit 规范
```
feat: 新功能
fix: 修复
refactor: 重构
docs: 文档
chore: 构建/工具
```

---

## 七、环境依赖

| 组件 | 版本 | 说明 |
|------|------|------|
| Rust | 1.80+ | 语言及工具链 |
| C++ Compiler | GCC 13+ / Clang 18+ | C++20 支持 |
| CMake | 3.20+ | C++ 构建 |
| ONNX Runtime | 1.18+ | 本地推理 |
| Node.js | 22+ | Web 前端开发 |
| Ollama | latest | 本地 LLM 服务 |
