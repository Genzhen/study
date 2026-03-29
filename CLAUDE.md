# 项目说明

这是一个技术学习仓库，通过不同的 Git 分支来隔离不同技术的学习内容。

## 项目结构

- `main` 分支：存放项目公共配置和说明文件
- `learn/<technology>-<topic>` 分支：每个技术主题一个分支

## 工作流

1. 学习新技术时，从 `main` 创建分支 `learn/<technology>-<topic>`
2. 在对应分支中完成学习和练习代码
3. 学习完成后可合并回 `main` 或保留独立分支

## 分支命名规范

```
learn/<技术名>-<主题>
```

示例：
- `learn/rust-basics`
- `learn/go-concurrency`
- `learn/react-hooks`
- `learn/python-asyncio`

## 提交规范

使用简洁的中文描述：

```
学习 Rust 所有权机制
```

```
完成 Go 并发模式练习
```

## AI 辅助工作方式

- 在学习分支中，请根据对应技术的最佳实践给出建议
- 优先解释概念和原理，再给出代码示例
- 练习代码需要包含必要的注释说明
- 如有错误，请解释错误原因和正确做法

## AI 工程化体系

### 多层记忆架构

| 层级 | 位置 | 特点 | 内容 |
|---|---|---|---|
| **项目知识** | `docs/ai-engineering/`（git 管理） | 团队共享 | 技术栈、编码规范、积累的经验 |
| **个人记忆** | `~/.claude/projects/`（本地） | 个人的 | 个人偏好、上下文 |

团队共享知识**必须放在 git 管理的文件中**，不依赖个人 auto-memory。

### 对抗式 Agent

本项目采用 Maker-Checker-Fixer 对抗模式，不让单一 Agent 独立完成关键任务：

1. **Writer** (`.claude/agents/writer.md`) — 编写代码，输出完成报告
2. **Checker** (`.claude/agents/checker.md`) — 对抗性审查，从安全/正确性/性能三维度挑毛病
3. **Fixer** (`.claude/agents/fixer.md`) — 根据 Checker 反馈精准修复

使用方式：
```
Writer 写代码 → Checker 审查 → 通过则完成 / 驳回则 Fixer 修复 → Checker 复查
```

### 可用 Skills

| Skill | 用途 | 触发时机 |
|---|---|---|
| `tdd-workflow` | TDD 工作流 | 新功能开发 |
| `systematic-debug` | 系统化调试 | 排查 Bug |
| `code-review` | 提交前自检 | 准备 PR 时 |
| `secure-code` | 安全编码 | 处理输入/认证/权限时 |

Skills 位于 `skills/<skill-name>/SKILL.md` 目录结构。

### 可用 Commands

| Command | 用途 | 触发时机 |
|---|---|---|
| `/ai-optimize` | AI 工程化自动优化 | 初始化后补充完整内容 |
| `/audit` | 安全审计 | 安装工具或提交前 |
| `/harness` | Harness 协调 | 管理功能开发流程 |
| `/quality` | 质量门控 | 提交前/完成前检查 |

Commands 位于 `commands/<command-name>.md`。

### Harness 协调器

使用 `scripts/harness-init.sh` 管理功能清单和跨会话状态：

```bash
./scripts/harness-init.sh init "项目名"          # 初始化
./scripts/harness-init.sh add-feature "功能描述"  # 添加功能
./scripts/harness-init.sh start F001             # 开始实现
./scripts/harness-init.sh run-cycle              # 执行一轮对抗循环
./scripts/harness-init.sh status                 # 查看进度
```

### 安全审计

安装任何 AI 工具前必须先审计：

```bash
./scripts/ai-tool-audit.sh mcp <package>     # MCP 包审计
./scripts/ai-tool-audit.sh skill <file>      # Skill 审计
./scripts/ai-tool-audit.sh hook <json>       # Hook 审计
./scripts/ai-tool-audit.sh project .         # 项目全面扫描
```

### 质量门控

```bash
./scripts/quality-gate.sh pre-commit    # 提交前快速检查
./scripts/quality-gate.sh pre-complete  # 完成功能前完整检查
./scripts/quality-gate.sh security      # 安全专项扫描
```

### 技术栈动态管理

技术栈在 `docs/ai-engineering/TECH_STACK.md` 中用结构化格式声明（`[x]` 已确定 / `[ ]` 待确定）。
Plan 模式后如果技术栈变更，需同步更新：
1. `CLAUDE.md` — 添加技术栈信息
2. `docs/ai-engineering/CODE_STANDARDS.md` — 添加对应语言的编码规则
3. `.claudeignore` — 添加对应技术栈的忽略规则

### 文档索引

| 文档 | 位置 |
|---|---|
| 团队实践指南 | `docs/ai-engineering/AI_ENGINEERING_GUIDE.md` |
| 编码标准 | `docs/ai-engineering/CODE_STANDARDS.md` |
| 治理与成本 | `docs/ai-engineering/GOVERNANCE.md` |
| 运营纪律 | `docs/ai-engineering/OPERATIONS.md` |
| 技术栈声明 | `docs/ai-engineering/TECH_STACK.md` |
| 团队经验 | `docs/ai-engineering/LEARNINGS.md` |
| 项目路线图 | `docs/ai-engineering/ROADMAP.md` |
