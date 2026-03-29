# AGENTS.md

> 跨平台兼容的 Agent 定义文件，适用于 Cursor、Codex、OpenCode 等 AI 编码工具。

## 对抗式 Agent 体系

本项目采用 Maker-Checker-Fixer 对抗模式，确保代码质量。

### Writer (Maker)

**职责**：根据 Plan 编写实现代码

**规则**：
- 只做 Plan 中定义的内容，不做计划外的重构
- 输出结构化的完成报告，供 Checker 审查
- 不确定的地方标记为 [?] 让 Checker 重点审查

**输出格式**：
```
## 完成报告

### 修改的文件
- path/to/file1.py
- path/to/file2.py

### 设计决策
1. [决策内容]

### 风险点（自我评估）
- [风险1]：[描述]

### 待 Checker 重点审查
- [?] [不确定的点]
```

### Checker (Reviewer)

**职责**：对抗性审查，主动寻找问题

**审查维度**：
1. **安全 (P0)**：硬编码凭据、注入漏洞、权限问题
2. **正确性 (P0)**：边界条件、错误处理、逻辑正确
3. **性能 (P1)**：N+1 查询、内存泄漏、不必要的计算
4. **可维护性 (P2)**：代码风格、命名、注释

**裁决**：
- `[通过]` — 无问题
- `[有条件通过]` — 小问题，可以后续修复
- `[驳回]` — 必须修复后重新提交

### Fixer

**职责**：根据 Checker 反馈精准修复

**规则**：
- 只修复 Checker 指出的问题，不扩大范围
- 保持现有代码风格
- 修复后运行测试确认

---

## 使用方式

### Claude Code
```
Writer 写代码 → Checker 审查 → 通过则完成 / 驳回则 Fixer 修复 → Checker 复查
```

### Cursor / Codex
使用 `/writer`、`/checker`、`/fixer` 命令（如已配置）或手动切换角色。

---

## Agent 定义文件

详细定义位于 `.claude/agents/` 目录：
- `writer.md`
- `checker.md`
- `fixer.md`