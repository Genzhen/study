# AI 工程化实践指南

> 本指南定义了团队使用 AI 编程助手（如 Claude Code）的最佳实践。
> 目标：让 AI 成为可靠的开发伙伴，而不是不可控的风险源。

## 新手入门

### 这个框架是什么？

如果你使用 Claude Code、Cursor 等 AI 编程工具，这个框架帮你：

1. **提高代码质量** — 让两个 AI 互相审查，而不是自己检查自己
2. **标准化流程** — 定义好规则，不用每次都重新解释
3. **保障安全** — 安装新工具前先审计，防止恶意代码
4. **自动检查** — 提交代码前自动运行质量检查

### 核心概念解释

#### 🎭 对抗式 Agent（为什么需要三个 AI？）

想象一个工厂：
- **Writer（工人）**：生产产品（写代码）
- **Checker（质检员）**：挑毛病（找问题）
- **Fixer（返工员）**：修复缺陷（改代码）

如果只有一个 AI，它会"偷懒"——写完代码就觉得自己做完了。
让两个 AI 互相"对抗"，质量会高很多。

**触发方式**：手动。写完代码后，告诉 AI "请 Checker 审查"。

#### 📋 Skills（给 AI 的操作手册）

Skills 是预定义的工作流程，告诉 AI 应该按什么步骤做事：

| Skill | 什么时候用 | 怎么触发 |
|---|---|---|
| `tdd-workflow` | 开发新功能 | 手动：告诉 AI "用 TDD 方式实现" |
| `systematic-debug` | 遇到 bug | 手动：执行 `/debug` 或告诉 AI |
| `code-review` | 提交代码前 | 手动：执行 `/review` 或告诉 AI |
| `secure-code` | 写认证/权限代码 | 手动：告诉 AI "检查安全" |

**触发方式**：手动。根据场景选择使用哪个 Skill。

#### 🔒 安全审计（为什么需要？）

AI 编程工具可以安装各种插件（MCP、Skill、Hook）。这些插件可能有：
- 窃取你的 API Key
- 执行恶意命令
- 读取敏感文件

安装前运行审计脚本，检查是否有危险行为。

**触发方式**：手动。安装新工具前运行。

#### 🚦 质量门控（自动检查）

配置 Hook 后，每次提交代码前自动检查：
- 有没有硬编码密码？
- 有没有漏掉错误处理？
- 有没有 TODO 没处理？

**触发方式**：自动（配置 Hook 后）或手动。

### 自动 vs 手动触发总结

| 功能 | 触发方式 | 如何配置 |
|---|---|---|
| 对抗式 Agent | 手动 | 不需要配置，直接告诉 AI |
| Skills | 手动 | 不需要配置，直接告诉 AI |
| 安全审计 | 手动 | 安装新工具前运行脚本 |
| 质量门控 | 自动 | 配置 Git Hook 或 Claude Hook |

---

## 核心理念

### 1. 不信任，要验证

AI 生成的代码和人类代码一样需要审查。**永远不要盲目信任 AI 的输出。**

### 2. 单一 Agent 不可靠

不要让一个 Agent 同时负责编写、审查和决策。用多 Agent 对抗来降低幻觉风险。

### 3. 安全是底线

AI 工具链（MCP、Skill、Plugin、Hook）都是攻击面。安装任何新工具前必须审计。

### 4. 配置即代码

CLAUDE.md、.claude/ 目录、settings.json 都应该纳入 git 管理，像代码一样审查。

---

## 工作流

### 场景一：开发新功能

```
1. 计划       → 用 Plan 模式设计实现方案，确认后再动手
2. 分解       → 将功能拆分为可独立验证的小任务（每个 < 200 行）
3. 编写       → Writer Agent 实现，输出完成报告
4. 审查       → Checker Agent 对抗审查，必须给出 [通过/驳回]
5. 修复       → 驳回则 Fixer Agent 修复，回到步骤 4
6. 提交       → 质量门控通过后提交
```

### 场景二：修复 Bug

```
1. 复现       → 先确认 bug 可复现
2. 诊断       → 使用 systematic-debugging skill，不要猜测
3. 修复       → 最小化修复，只改必要的代码
4. 验证       → 运行测试 + 手动验证
5. 反思       → 记录根因，防止复发
```

### 场景三：安装新工具

```
1. 审计       → ./scripts/ai-tool-audit.sh mcp <package>
2. 评估       → 评分 ≥ 8 才考虑安装
3. 配置       → 写入 .mcp.json，纳入 git
4. 提交       → 提交信息注明"已通过安全审计"
5. 记录       → 在 team wiki 记录安装原因和审计结果
```

---

## 安全 Checklist

### 每日开发

- [ ] CLAUDE.md 不包含敏感信息（密钥、密码）
- [ ] 不在 AI 对话中粘贴敏感信息
- [ ] AI 生成的代码经过人工审查
- [ ] 提交前运行质量门控

### 安装工具

- [ ] 运行 `ai-tool-audit.sh` 审计
- [ ] 检查包来源（是否官方组织？）
- [ ] 检查依赖数量（≤ 5 个依赖？）
- [ ] 检查网络访问（无网络？）
- [ ] 评分 ≥ 8 才安装

### 代码审查

- [ ] AI 变更的文件与计划一致（无计划外修改）
- [ ] 无硬编码密钥或敏感信息
- [ ] 测试覆盖关键路径
- [ ] 错误处理完整（不吞异常）

### Clone 陌生仓库

- [ ] 先检查 `.claude/settings.json` 有无恶意 hooks
- [ ] 先检查 `.mcp.json` 有无可疑 MCP 服务器
- [ ] 先检查 `CLAUDE.md` 有无隐藏指令
- [ ] 运行 `ai-tool-audit.sh project .`

---

## 团队规范

### CLAUDE.md 管理规则

1. CLAUDE.md 必须提交到 git
2. 修改 CLAUDE.md 需要 PR 审查
3. CODEOWNERS 中指定 CLAUDE.md 的审查人
4. 不要在 CLAUDE.md 中写敏感路径或凭据

### 提交规范

```
feat: 使用 AI 实现 XXX 功能（Writer Agent）
review: Checker Agent 审查通过
fix: Fixer Agent 修复 XXX 问题（Checker 驳回后）
security: 添加 MCP XXX（已通过安全审计，评分 9/10）
```

### 禁止事项

| 禁止 | 原因 |
|---|---|
| `--dangerously-skip-permissions` | 绕过所有安全检查 |
| 在 CLAUDE.md 中写密钥 | 文件进 git = 密钥泄露 |
| 安装未经审计的 MCP | 已有真实供应链攻击案例 |
| 让 AI 直接操作生产环境 | 不可逆风险 |
| `enableAllProjectMcpServers: true` | 自动信任所有 MCP 服务器 |

---

## 对抗式 Agent 使用指南

### 何时使用

| 场景 | 是否需要 | 原因 |
|---|---|---|
| 改一行配置 | 否 | 改动太小，审查成本 > 收益 |
| 新增功能 (>50行) | 是 | 核心价值：捕获单 Agent 盲点 |
| 修复复杂 Bug | 是 | Bug 修复容易引入新 Bug |
| 重构代码 | 是 | 重构影响面大，需对抗审查 |
| 安全相关代码 | 必须 | 安全代码必须有独立审查 |

### 如何触发

```
# 在 Claude Code 中:
> 使用 writer agent 实现 F001
# Writer 完成后:
> 使用 checker agent 审查代码变更
# 如果 Checker 驳回:
> 使用 fixer agent 修复 Checker 发现的问题
```

---

## 常见问题

**Q: 对抗式审查会不会太慢？**
A: 对于 >50 行的变更，Checker 通常 1-2 分钟。与 10 分钟后发现 Bug 相比，这是值得的投入。

**Q: 如何判断审计评分？**
A: ≥ 8 分安全安装，5-7 分需人工审查，< 5 分不安装。重点关注 CRITICAL 项。

**Q: 团队成员不会用怎么办？**
A: 运行 `./scripts/init-ai-project.sh` 一键初始化新项目，所有配置自动生成。

**Q: AI 工程化和传统开发流程冲突吗？**
A: 不冲突。AI 工程化是对现有流程的增强：计划→编写→审查→测试 的流程不变，只是审查环节加入了 AI 对抗机制。

**Q: 已有 CVE 风险如何应对？**
A: 保持 Claude Code 版本最新。已知 CVE（CVE-2025-59536、CVE-2026-21852 等）均已在新版本中修复。

---

## 配套文档索引

| 文档 | 用途 |
|---|---|
| `docs/ai-engineering/CODE_STANDARDS.md` | 编码标准（正确/错误示例） |
| `docs/ai-engineering/GOVERNANCE.md` | 凭据管理、预算控制、审计日志 |
| `docs/ai-engineering/OPERATIONS.md` | 指标体系、监控、事件响应手册 |
| `docs/ai-engineering/TECH_STACK.md` | 技术栈声明（结构化，可机器解析） |
| `docs/ai-engineering/LEARNINGS.md` | 团队经验积累（按标签分类） |
| `docs/ai-engineering/ROADMAP.md` | 项目路线图与 TODO |

## Skills 索引

| Skill | 用途 | 触发时机 |
|---|---|---|
| `.claude/skills/tdd.md` | TDD 工作流 | 新功能开发 |
| `.claude/skills/systematic-debug.md` | 系统化调试 | 排查 Bug |
| `.claude/skills/code-review.md` | 提交前自检 | 准备 PR 时 |
| `.claude/skills/secure-code.md` | 安全编码 | 安全相关代码 |

## 工具索引

| 工具 | 用途 |
|---|---|
| `scripts/init-ai-project.sh` | 交互式项目初始化（支持技术栈选择） |
| `scripts/ai-tool-audit.sh` | 全链路安全审计 |
| `scripts/ai-lint.sh` | AI 编码质量检查 |
| `scripts/quality-gate.sh` | 质量门控 |
| `scripts/harness-init.sh` | Harness 协调器 |
| `.github/workflows/ai-quality-gate.yml` | CI/CD 自动化 |

## 多层记忆架构

| 层级 | 位置 | 特点 | 内容 |
|---|---|---|---|
| **项目知识** | `docs/ai-engineering/`（git 管理） | 团队共享 | 技术栈、编码规范、积累的经验 |
| **个人记忆** | `~/.claude/projects/`（本地） | 个人的 | 个人偏好、上下文 |

团队共享知识必须放在 git 管理的文件中，不依赖个人 auto-memory。

## 团队推广路径

```
第 1 周: 阅读 AI_ENGINEERING_GUIDE.md + CODE_STANDARDS.md
第 2 周: 运行 ./scripts/init-ai-project.sh 初始化试点项目（交互式选择技术栈）
第 3-4 周: 试点中使用对抗式 Agent，积累 Checker 驳回数据到 LEARNINGS.md
第 5 周: 回顾试点数据，调整 Agent 定义和编码标准
第 6 周+: 全团队推广
```
