# 项目路线图与 TODO

> 统一管理项目待办事项和改进计划。

## 状态说明

- `[ ]` 待做
- `[~]` 进行中
- `[x]` 已完成

---

## AI 工程化体系

- [x] 对抗式 Agent（Writer/Checker/Fixer）
- [x] 安全审计工具链
- [x] Harness 协调器
- [x] 质量门控
- [x] CI/CD 自动化
- [x] 治理与成本控制
- [x] 运营指标体系
- [x] 编码标准
- [x] 文档目录结构
- [x] .claudeignore
- [x] 初始 Skills
- [x] 交互式项目初始化
- [x] 技术栈动态管理
- [x] Skills 目录结构修复（skills/*/SKILL.md）
- [x] Commands（/ai-optimize, /audit, /harness, /quality）
- [x] 多平台支持（Claude Code/Cursor/Codex/OpenCode）
- [x] npm CLI 工具发布（create-ai-engineering）
- [ ] GitHub Template Repo 设置
- [ ] 团队试点（第 2-4 周）

## 待改进

- [ ] ai-lint.sh 支持更多语言
- [ ] Checker Agent 的驳回维度可配置
- [ ] Harness 支持 Web UI 查看进度
- [ ] 质量门控结果可持久化到文件

## 已知限制

| 限制 | 影响 | 计划 |
|---|---|---|
| init 脚本需要 bash 5+ | macOS 默认 bash 3.x 可能有问题 | 考虑用 npx CLI |
| Skills 需要手动触发 | 团队成员可能忘记使用 | 考虑添加 Hook 自动提醒 |
| CODE_STANDARDS 按语言分区需要维护 | 技术栈多时规则膨胀 | 按需生成，不预置 |
