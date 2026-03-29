#!/usr/bin/env bash
#
# AI 工程化项目交互式初始化
#
# 用法:
#   ./scripts/init-ai-project.sh                    # 交互式
#   ./scripts/init-ai-project.sh --quick            # 快速模式（全部默认值）
#   ./scripts/init-ai-project.sh --quick api        # 快速模式 + 指定项目类型
#
# 项目类型: learning | web | api | library
#

set -euo pipefail

GREEN='\033[0;32m'
CYAN='\033[0;36m'
YELLOW='\033[0;33m'
BOLD='\033[1m'
DIM='\033[2m'
NC='\033[0m'

PROJECT_NAME=""
PROJECT_TYPE="learning"
QUICK_MODE=false

# 解析参数
for arg in "$@"; do
    case "$arg" in
        --quick|-q) QUICK_MODE=true ;;
        learning|web|api|library) PROJECT_TYPE="$arg" ;;
        *) PROJECT_NAME="$arg" ;;
    esac
done

PROJECT_NAME="${PROJECT_NAME:-$(basename "$(pwd)")}"

# ============================================================
# 辅助函数
# ============================================================

ask() {
    local prompt="$1"
    local default="$2"
    local var_name="$3"

    if $QUICK_MODE; then
        eval "$var_name='$default'"
        return
    fi

    echo -ne "  ${CYAN}${prompt}${NC} ${DIM}[${default}]${NC}: "
    read -r answer
    answer="${answer:-$default}"
    eval "$var_name='$answer'"
}

ask_multi() {
    local prompt="$1"
    shift
    local var_name="$1"
    shift
    # 剩余参数是选项

    if $QUICK_MODE; then
        eval "$var_name=''"
        return
    fi

    echo -e "  ${CYAN}${prompt}${NC}"
    local i=1
    for opt in "$@"; do
        echo -e "    ${DIM}${i})${NC} ${opt}"
        ((i++))
    done
    echo -ne "  ${DIM}输入编号（空格分隔，直接回车跳过）: ${NC}"
    read -r answer

    if [[ -z "$answer" ]]; then
        eval "$var_name=''"
        return
    fi

    local result=""
    for num in $answer; do
        local opts=("$@")
        if [[ "$num" -ge 1 && "$num" -le "${#opts[@]}" ]] 2>/dev/null; then
            local idx=$((num - 1))
            result="${result} ${opts[$idx]}"
        fi
    done
    eval "$var_name='${result# }'"
}

separator() {
    echo -e "${DIM}───────────────────────────────────────────────${NC}"
}

# ============================================================
# 开始
# ============================================================

echo ""
echo -e "${BOLD}═══════════════════════════════════════════════${NC}"
echo -e "${BOLD}  AI 工程化项目初始化${NC}"
echo -e "${BOLD}═══════════════════════════════════════════════${NC}"
echo ""

# ============================================================
# 1. 基本信息
# ============================================================
echo -e "${BOLD}[1/5] 基本信息${NC}"
separator

ask "项目名称" "$PROJECT_NAME" PROJECT_NAME
ask "项目类型 (learning/web/api/library)" "$PROJECT_TYPE" PROJECT_TYPE

echo ""

# ============================================================
# 2. 技术栈选择
# ============================================================
echo -e "${BOLD}[2/5] 技术栈（直接回车跳过，后续可在 docs/ai-engineering/TECH_STACK.md 中更新）${NC}"
separator

LANGUAGES=""
BACKEND=""
FRONTEND=""
DATABASE=""
INFRA=""

ask_multi "选择编程语言" LANGUAGES \
    "Python" "TypeScript" "JavaScript" "Go" "Rust" "Java" "Kotlin" "C#" "Swift" "其他"

ask "后端框架（如 Gin, FastAPI, Express, Spring）" "待定" BACKEND
ask "前端框架（如 React, Vue, Next.js，无则填 无）" "待定" FRONTEND
ask "数据库（如 PostgreSQL, MySQL, MongoDB）" "待定" DATABASE
ask "运行环境（如 Docker, K8s, Serverless）" "待定" INFRA

echo ""

# ============================================================
# 3. 检查 Git
# ============================================================

if ! git rev-parse --git-dir > /dev/null 2>&1; then
    echo "初始化 Git 仓库..."
    git init
    echo ""
fi

# ============================================================
# 4. 创建目录结构和文件
# ============================================================
echo -e "${BOLD}[3/5] 创建项目结构${NC}"
separator

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
SOURCE_DIR="$(dirname "$SCRIPT_DIR")"

# 目录
mkdir -p .claude/agents
mkdir -p skills
mkdir -p commands
mkdir -p docs/ai-engineering
mkdir -p docs/_archive
mkdir -p scripts

echo "  ✓ .claude/agents/"
echo "  ✓ skills/"
echo "  ✓ commands/"
echo "  ✓ docs/ai-engineering/"
echo "  ✓ docs/_archive/"
echo "  ✓ scripts/"

# Agent 定义
echo ""
echo -e "${DIM}  配置对抗式 Agent...${NC}"
if [[ -d "$SOURCE_DIR/.claude/agents" ]]; then
    for agent in writer.md checker.md fixer.md; do
        if [[ -f "$SOURCE_DIR/.claude/agents/$agent" ]]; then
            cp "$SOURCE_DIR/.claude/agents/$agent" .claude/agents/
            echo "  ✓ .claude/agents/$agent"
        fi
    done
else
    echo "  ⚠ 源 Agent 不存在（请从模板仓库复制）"
fi

# Skills
echo ""
echo -e "${DIM}  配置 Skills...${NC}"
if [[ -d "$SOURCE_DIR/skills" ]]; then
    for skill_dir in tdd-workflow systematic-debug code-review secure-code; do
        if [[ -d "$SOURCE_DIR/skills/$skill_dir" ]]; then
            mkdir -p "skills/$skill_dir"
            cp "$SOURCE_DIR/skills/$skill_dir/SKILL.md" "skills/$skill_dir/" 2>/dev/null || true
            echo "  ✓ skills/$skill_dir/SKILL.md"
        fi
    done
else
    echo "  ⚠ 源 Skills 不存在"
fi

# Commands
echo ""
echo -e "${DIM}  配置 Commands...${NC}"
if [[ -d "$SOURCE_DIR/commands" ]]; then
    for cmd in ai-optimize.md audit.md harness.md quality.md; do
        if [[ -f "$SOURCE_DIR/commands/$cmd" ]]; then
            cp "$SOURCE_DIR/commands/$cmd" commands/
            echo "  ✓ commands/$cmd"
        fi
    done
else
    echo "  ⚠ 源 Commands 不存在"
fi

# 脚本
echo ""
echo -e "${DIM}  安装工具脚本...${NC}"
if [[ -d "$SOURCE_DIR/scripts" ]]; then
    for script in ai-tool-audit.sh mcp-audit.sh harness-init.sh quality-gate.sh ai-lint.sh; do
        if [[ -f "$SOURCE_DIR/scripts/$script" ]]; then
            cp "$SOURCE_DIR/scripts/$script" scripts/
            chmod +x "scripts/$script"
            echo "  ✓ scripts/$script"
        fi
    done
else
    echo "  ⚠ 源脚本不存在"
fi

# ============================================================
# 5. 生成 CLAUDE.md
# ============================================================
echo ""
echo -e "${BOLD}[4/5] 生成配置文件${NC}"
separator

# 生成技术栈片段
TECH_STACK_SECTION=""
if [[ -n "$LANGUAGES" ]]; then
    TECH_STACK_SECTION="${TECH_STACK_SECTION}
## 技术栈

### 编程语言
"
    for lang in $LANGUAGES; do
        TECH_STACK_SECTION="${TECH_STACK_SECTION}- ${lang}
"
    done
fi

if [[ "$BACKEND" != "待定" && -n "$BACKEND" ]]; then
    TECH_STACK_SECTION="${TECH_STACK_SECTION}
### 后端
- ${BACKEND}
"
fi

if [[ "$FRONTEND" != "待定" && "$FRONTEND" != "无" && -n "$FRONTEND" ]]; then
    TECH_STACK_SECTION="${TECH_STACK_SECTION}
### 前端
- ${FRONTEND}
"
fi

if [[ "$DATABASE" != "待定" && -n "$DATABASE" ]]; then
    TECH_STACK_SECTION="${TECH_STACK_SECTION}
### 数据库
- ${DATABASE}
"
fi

# 生成 AI 工程化片段
AI_SECTION='## AI 工程化体系

### 多层记忆架构

| 层级 | 位置 | 说明 |
|---|---|---|
| 项目知识 | `docs/ai-engineering/`（git 管理） | 团队共享：技术栈、编码规范、经验 |
| 个人记忆 | `~/.claude/projects/`（本地） | 个人偏好和上下文 |

### 对抗式 Agent

1. **Writer** (`.claude/agents/writer.md`) — 编写代码
2. **Checker** (`.claude/agents/checker.md`) — 对抗性审查
3. **Fixer** (`.claude/agents/fixer.md`) — 精准修复

### 可用 Skills

| Skill | 用途 | 触发时机 |
|---|---|---|
| `tdd` | TDD 工作流 | 新功能开发 |
| `systematic-debug` | 系统化调试 | 排查 Bug |
| `code-review` | 提交前自检 | 准备 PR 时 |
| `secure-code` | 安全编码 | 处理输入/认证/权限时 |

### 安全审计

```bash
./scripts/ai-tool-audit.sh mcp <package>     # MCP 审计
./scripts/ai-tool-audit.sh skill <file>      # Skill 审计
./scripts/ai-tool-audit.sh project .         # 项目扫描
```

### Harness 协调器

```bash
./scripts/harness-init.sh init "项目名"
./scripts/harness-init.sh add-feature "功能描述"
./scripts/harness-init.sh run-cycle
./scripts/harness-init.sh status
```

### 质量门控

```bash
./scripts/quality-gate.sh pre-commit    # 提交前检查
./scripts/quality-gate.sh pre-complete  # 完成前检查
```

### 文档索引

| 文档 | 位置 |
|---|---|
| 团队实践指南 | `docs/ai-engineering/AI_ENGINEERING_GUIDE.md` |
| 编码标准 | `docs/ai-engineering/CODE_STANDARDS.md` |
| 治理与成本 | `docs/ai-engineering/GOVERNANCE.md` |
| 运营纪律 | `docs/ai-engineering/OPERATIONS.md` |
| 技术栈声明 | `docs/ai-engineering/TECH_STACK.md` |
| 团队经验 | `docs/ai-engineering/LEARNINGS.md` |
| 项目路线图 | `docs/ai-engineering/ROADMAP.md` |'

if [[ -f "CLAUDE.md" ]]; then
    echo "  ⚠ CLAUDE.md 已存在，不覆盖"
else
    if [[ "$PROJECT_TYPE" == "learning" ]]; then
        cat > CLAUDE.md << CLAUDEMD
# ${PROJECT_NAME}
${TECH_STACK_SECTION}
## 项目说明

这是一个学习项目。

## AI 辅助工作方式

- 优先解释概念和原理，再给出代码示例
- 练习代码需要包含必要的注释说明
- 如有错误，请解释错误原因和正确做法

${AI_SECTION}
CLAUDEMD
    else
        cat > CLAUDE.md << CLAUDEMD
# ${PROJECT_NAME}
${TECH_STACK_SECTION}
## 项目类型

${PROJECT_TYPE}

## AI 辅助工作方式

- 遵循项目现有的代码风格和架构模式
- 修改代码前先理解上下文
- 不做计划之外的重构

${AI_SECTION}
CLAUDEMD
    fi
    echo "  ✓ CLAUDE.md"
fi

# .claudeignore
if [[ -f "$SOURCE_DIR/.claudeignore" ]] && [[ ! -f ".claudeignore" ]]; then
    cp "$SOURCE_DIR/.claudeignore" .
    echo "  ✓ .claudeignore"
elif [[ ! -f ".claudeignore" ]]; then
    cat > .claudeignore << 'IGNORE'
# 构建产物
dist/
build/
target/
out/

# 依赖
node_modules/
vendor/
.venv/
__pycache__/

# 二进制和大文件
*.min.js
*.min.css
*.bundle.js
*.map
*.woff2
*.png
*.jpg
*.ico
*.pdf
*.zip

# Lock 文件
package-lock.json
yarn.lock
pnpm-lock.yaml
go.sum
poetry.lock
Cargo.lock

# 存档
docs/_archive/

# 运行时状态
.claude/harness-progress.json
.claude/settings.local.json

# IDE
.idea/
.vscode/
.DS_Store
IGNORE
    echo "  ✓ .claudeignore（精简版）"
fi

# 文档
for doc in AI_ENGINEERING_GUIDE.md CODE_STANDARDS.md GOVERNANCE.md OPERATIONS.md; do
    if [[ -f "$SOURCE_DIR/docs/ai-engineering/$doc" ]] && [[ ! -f "docs/ai-engineering/$doc" ]]; then
        cp "$SOURCE_DIR/docs/ai-engineering/$doc" docs/ai-engineering/
        echo "  ✓ docs/ai-engineering/$doc"
    fi
done

# TECH_STACK.md — 根据选择生成
if [[ ! -f "docs/ai-engineering/TECH_STACK.md" ]]; then
    cat > docs/ai-engineering/TECH_STACK.md << TECHSTACK
# 技术栈声明

> AI 在 Plan 模式后会根据此文件更新相关文档。
> \`[x]\` 已确定 | \`[~]\` 待升级 | \`[ ]\` 待确定

---

## 编程语言
TECHSTACK

    for lang in $LANGUAGES; do
        echo "- [x] ${lang}" >> docs/ai-engineering/TECH_STACK.md
    done

    cat >> docs/ai-engineering/TECH_STACK.md << TECHSTACK

## 后端
- $([[ "$BACKEND" != "待定" ]] && echo "[x] ${BACKEND}" || echo "[ ] 后端框架：待定")

## 前端
- $([[ "$FRONTEND" != "待定" && "$FRONTEND" != "无" ]] && echo "[x] ${FRONTEND}" || echo "[ ] 前端框架：${FRONTEND}")

## 数据库
- $([[ "$DATABASE" != "待定" ]] && echo "[x] ${DATABASE}" || echo "[ ] 数据库：待定")

## 基础设施
- $([[ "$INFRA" != "待定" ]] && echo "[x] ${INFRA}" || echo "[ ] 运行环境：待定")

---

## 更新规则

当技术栈从 \`[ ]\` 变为 \`[x]\` 时，需要同步更新：
1. \`CLAUDE.md\` — 添加技术栈信息
2. \`CODE_STANDARDS.md\` — 添加对应语言的编码规则
3. \`.claudeignore\` — 添加对应技术栈的忽略规则

## 更新记录

| 日期 | 变更 | 操作人 |
|---|---|---|
| $(date +%Y-%m-%d) | 初始化 | $(git config user.name 2>/dev/null || echo "—") |
TECHSTACK
    echo "  ✓ docs/ai-engineering/TECH_STACK.md"
fi

# LEARNINGS.md
if [[ ! -f "docs/ai-engineering/LEARNINGS.md" ]] && [[ -f "$SOURCE_DIR/docs/ai-engineering/LEARNINGS.md" ]]; then
    cp "$SOURCE_DIR/docs/ai-engineering/LEARNINGS.md" docs/ai-engineering/
    echo "  ✓ docs/ai-engineering/LEARNINGS.md"
fi

# ROADMAP.md
if [[ ! -f "docs/ai-engineering/ROADMAP.md" ]] && [[ -f "$SOURCE_DIR/docs/ai-engineering/ROADMAP.md" ]]; then
    cp "$SOURCE_DIR/docs/ai-engineering/ROADMAP.md" docs/ai-engineering/
    echo "  ✓ docs/ai-engineering/ROADMAP.md"
fi

# GitHub Actions
if [[ ! -d ".github/workflows" ]] && [[ -d "$SOURCE_DIR/.github/workflows" ]]; then
    mkdir -p .github/workflows
    cp "$SOURCE_DIR/.github/workflows/"*.yml .github/workflows/ 2>/dev/null || true
    echo "  ✓ .github/workflows/"
fi

# ============================================================
# 6. .gitignore
# ============================================================
echo ""
echo -e "${BOLD}[5/5] 配置 .gitignore${NC}"
separator

AI_GITIGNORE='
# AI 工程化 — 敏感文件
.claude/settings.local.json
.claude/harness-progress.json

# AI 工程化 — 存档（可选，如需追踪存档可注释掉）
# docs/_archive/
'

if [[ -f ".gitignore" ]]; then
    if ! grep -q "settings.local.json" .gitignore; then
        echo "$AI_GITIGNORE" >> .gitignore
        echo "  ✓ 补充 AI 相关忽略规则"
    else
        echo "  ✓ .gitignore 已包含 AI 规则"
    fi
else
    echo "$AI_GITIGNORE" > .gitignore
    echo "  ✓ 创建 .gitignore"
fi

# ============================================================
# 完成
# ============================================================
echo ""
echo -e "${BOLD}═══════════════════════════════════════════════${NC}"
echo -e "${GREEN}  ✓ 初始化完成!${NC}"
echo -e "${BOLD}═══════════════════════════════════════════════${NC}"
echo ""
echo -e "项目: ${CYAN}${PROJECT_NAME}${NC} (${PROJECT_TYPE})"
echo ""
echo "已创建:"
echo "  .claude/agents/         — 对抗式 Agent (Writer/Checker/Fixer)"
echo "  .claude/skills/         — 4 个初始 Skills (TDD/调试/自检/安全)"
echo "  docs/ai-engineering/    — 团队共享文档"
echo "  scripts/                — 工具脚本"
echo "  CLAUDE.md               — AI 项目规范"
echo "  .claudeignore           — AI 上下文排除规则"
echo ""

if $QUICK_MODE; then
    echo -e "${DIM}提示: 使用交互式模式可选择技术栈：./scripts/init-ai-project.sh${NC}"
else
    echo -e "${YELLOW}下一步:${NC}"
    echo "  1. git add . && git commit -m '初始化 AI 工程化配置'"
    echo "  2. 按需编辑 docs/ai-engineering/TECH_STACK.md 确定技术栈"
    echo "  3. 阅读 docs/ai-engineering/AI_ENGINEERING_GUIDE.md 了解团队规范"
    echo ""
    echo -e "${DIM}快速模式: ./scripts/init-ai-project.sh --quick${NC}"
fi

echo ""
