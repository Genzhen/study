#!/usr/bin/env bash
#
# Harness 协调器 — 初始化和管理 AI 工程化项目
#
# 用法:
#   ./scripts/harness-init.sh init <project-name>          初始化项目
#   ./scripts/harness-init.sh add-feature <feature-desc>   添加功能项
#   ./scripts/harness-init.sh start <feature-id>           开始实现功能
#   ./scripts/harness-init.sh complete <feature-id>        标记功能完成
#   ./scripts/harness-init.sh fail <feature-id> <reason>   标记功能失败
#   ./scripts/harness-init.sh status                        查看项目状态
#   ./scripts/harness-init.sh run-cycle                    执行一轮 Maker-Checker-Fixer
#
# 设计理念: 参考 Anthropic "Effective Harnesses" 模式
# - 功能清单驱动，每个功能有明确状态
# - 跨会话状态持久化 (git + progress file)
# - Maker-Checker-Fixer 对抗循环
#

set -euo pipefail

PROGRESS_FILE=".claude/harness-progress.json"
AGENTS_DIR=".claude/agents"

# 颜色
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
BOLD='\033[1m'
NC='\033[0m'

# ============================================================
# 初始化项目
# ============================================================
cmd_init() {
    local PROJECT_NAME="${1:-unnamed-project}"

    if [[ -f "$PROGRESS_FILE" ]]; then
        echo -e "${YELLOW}项目已存在: $PROGRESS_FILE${NC}"
        echo -e "使用 status 查看当前状态，或删除文件重新初始化"
        exit 0
    fi

    mkdir -p .claude

    cat > "$PROGRESS_FILE" << EOF
{
  "project": "$PROJECT_NAME",
  "created_at": "$(date -u +%Y-%m-%dT%H:%M:%SZ)",
  "updated_at": "$(date -u +%Y-%m-%dT%H:%M:%SZ)",
  "features": [],
  "cycles": [],
  "agent_config": {
    "writer": "$AGENTS_DIR/writer.md",
    "checker": "$AGENTS_DIR/checker.md",
    "fixer": "$AGENTS_DIR/fixer.md"
  }
}
EOF

    echo -e "${GREEN}✓ 项目初始化完成${NC}"
    echo "  进度文件: $PROGRESS_FILE"
    echo "  Agent 配置:"
    echo "    - Writer:  $AGENTS_DIR/writer.md"
    echo "    - Checker: $AGENTS_DIR/checker.md"
    echo "    - Fixer:   $AGENTS_DIR/fixer.md"
    echo ""
    echo "下一步:"
    echo "  1. 添加功能: $0 add-feature \"功能描述\""
    echo "  2. 查看状态: $0 status"
}

# ============================================================
# 添加功能
# ============================================================
cmd_add_feature() {
    require_progress
    local DESC="${1:-}"
    if [[ -z "$DESC" ]]; then
        echo -e "${RED}错误: 请提供功能描述${NC}"
        echo "用法: $0 add-feature \"功能描述\""
        exit 1
    fi

    python3 -c "
import json
with open('$PROGRESS_FILE') as f:
    data = json.load(f)

features = data.get('features', [])
feat_id = 'F' + str(len(features) + 1).zfill(3)

features.append({
    'id': feat_id,
    'description': '''$DESC''',
    'status': 'pending',
    'created_at': '$(date -u +%Y-%m-%dT%H:%M:%SZ)',
    'attempts': 0,
    'notes': []
})

data['features'] = features
data['updated_at'] = '$(date -u +%Y-%m-%dT%H:%M:%SZ)'

with open('$PROGRESS_FILE', 'w') as f:
    json.dump(data, f, indent=2, ensure_ascii=False)

print(feat_id)
"
    local FEAT_ID
    FEAT_ID=$(python3 -c "
import json
with open('$PROGRESS_FILE') as f:
    data = json.load(f)
print(data['features'][-1]['id'])
")

    echo -e "${GREEN}✓ 添加功能: ${CYAN}${FEAT_ID}${NC}"
    echo "  描述: $DESC"
}

# ============================================================
# 更新功能状态
# ============================================================
cmd_start() {
    require_progress
    local FEAT_ID="${1:-}"
    [[ -z "$FEAT_ID" ]] && { echo -e "${RED}错误: 请提供功能 ID${NC}"; exit 1; }

    update_feature "$FEAT_ID" "in_progress" "开始实现"
    echo -e "${CYAN}→ ${FEAT_ID} 开始实现${NC}"
    echo ""
    echo "建议执行:"
    echo "  Claude Code> 使用 writer agent 实现功能 $FEAT_ID"
}

cmd_complete() {
    require_progress
    local FEAT_ID="${1:-}"
    [[ -z "$FEAT_ID" ]] && { echo -e "${RED}错误: 请提供功能 ID${NC}"; exit 1; }

    update_feature "$FEAT_ID" "completed" "实现完成，Checker 通过"
    echo -e "${GREEN}✓ ${FEAT_ID} 已完成${NC}"
}

cmd_fail() {
    require_progress
    local FEAT_ID="${1:-}"
    local REASON="${2:-未指定原因}"
    [[ -z "$FEAT_ID" ]] && { echo -e "${RED}错误: 请提供功能 ID${NC}"; exit 1; }

    update_feature "$FEAT_ID" "failed" "失败: $REASON"
    echo -e "${RED}✗ ${FEAT_ID} 失败: $REASON${NC}"
}

# ============================================================
# 查看状态
# ============================================================
cmd_status() {
    require_progress

    echo -e "${BOLD}═══════════════════════════════════════════════${NC}"
    echo -e "${BOLD}  Harness 项目状态${NC}"
    echo -e "${BOLD}═══════════════════════════════════════════════${NC}"
    echo ""

    python3 -c "
import json

with open('$PROGRESS_FILE') as f:
    data = json.load(f)

print(f'  项目: {data[\"project\"]}')
print(f'  创建: {data[\"created_at\"]}')
print(f'  更新: {data[\"updated_at\"]}')
print()

features = data.get('features', [])
if not features:
    print('  无功能项。使用 add-feature 添加。')
else:
    status_icons = {
        'pending': '⏳',
        'in_progress': '🔄',
        'completed': '✅',
        'failed': '❌',
        'reviewing': '🔍',
        'fixing': '🔧'
    }
    completed = sum(1 for f in features if f['status'] == 'completed')
    total = len(features)

    print(f'  进度: {completed}/{total} 完成')
    print()
    for feat in features:
        icon = status_icons.get(feat['status'], '?')
        attempts = feat.get('attempts', 0)
        print(f'  {icon} {feat[\"id\"]}: {feat[\"description\"][:60]}')
        print(f'     状态: {feat[\"status\"]}  |  尝试: {attempts}')

cycles = data.get('cycles', [])
if cycles:
    print()
    print(f'  审查周期: {len(cycles)} 轮')
    for cycle in cycles[-3:]:
        print(f'    {cycle.get(\"feature_id\", \"?\")} - {cycle.get(\"result\", \"?\")} ({cycle.get(\"timestamp\", \"?\")[:16]})')
"

    echo ""
    echo -e "${BOLD}═══════════════════════════════════════════════${NC}"
}

# ============================================================
# 执行 Maker-Checker-Fixer 周期
# ============================================================
cmd_run_cycle() {
    require_progress

    # 找到第一个 in_progress 的功能
    local FEAT_ID
    FEAT_ID=$(python3 -c "
import json
with open('$PROGRESS_FILE') as f:
    data = json.load(f)
for feat in data.get('features', []):
    if feat['status'] in ('in_progress',):
        print(feat['id'])
        break
else:
    print('')
" 2>/dev/null)

    if [[ -z "$FEAT_ID" ]]; then
        echo -e "${YELLOW}没有进行中的功能。先用 start 命令开始一个功能。${NC}"
        exit 0
    fi

    echo -e "${BOLD}═══════════════════════════════════════════════${NC}"
    echo -e "${BOLD}  Maker-Checker-Fixer 循环${NC}"
    echo -e "${BOLD}  功能: ${CYAN}${FEAT_ID}${NC}"
    echo -e "${BOLD}═══════════════════════════════════════════════${NC}"
    echo ""
    echo "在 Claude Code 中按以下步骤执行："
    echo ""
    echo -e "  ${CYAN}Step 1 — Writer 编写代码:${NC}"
    echo "    > 使用 writer agent 实现功能 $FEAT_ID"
    echo ""
    echo -e "  ${CYAN}Step 2 — Checker 对抗审查:${NC}"
    echo "    > 使用 checker agent 审查 $FEAT_ID 的代码变更"
    echo ""
    echo -e "  ${CYAN}Step 3 — 根据结果:${NC}"
    echo "    如果 Checker 判定 [通过]:"
    echo "      > $0 complete $FEAT_ID"
    echo "    如果 Checker 判定 [驳回]:"
    echo "      > 使用 fixer agent 修复 Checker 发现的问题"
    echo "      > 再次使用 checker agent 复查"
    echo ""
    echo -e "  ${CYAN}Step 4 — 更新进度${NC}"
    echo "    > $0 status"
    echo ""
    echo -e "${BOLD}═══════════════════════════════════════════════${NC}"

    # 记录周期
    python3 -c "
import json
with open('$PROGRESS_FILE') as f:
    data = json.load(f)

cycles = data.get('cycles', [])
cycles.append({
    'feature_id': '$FEAT_ID',
    'result': 'started',
    'timestamp': '$(date -u +%Y-%m-%dT%H:%M:%SZ)'
})

# 增加尝试次数
for feat in data.get('features', []):
    if feat['id'] == '$FEAT_ID':
        feat['attempts'] = feat.get('attempts', 0) + 1
        break

data['cycles'] = cycles
data['updated_at'] = '$(date -u +%Y-%m-%dT%H:%M:%SZ)'

with open('$PROGRESS_FILE', 'w') as f:
    json.dump(data, f, indent=2, ensure_ascii=False)
"
}

# ============================================================
# 辅助函数
# ============================================================
require_progress() {
    if [[ ! -f "$PROGRESS_FILE" ]]; then
        echo -e "${RED}错误: 项目未初始化${NC}"
        echo "运行: $0 init <project-name>"
        exit 1
    fi
}

update_feature() {
    local FEAT_ID="$1"
    local STATUS="$2"
    local NOTE="$3"

    python3 -c "
import json
with open('$PROGRESS_FILE') as f:
    data = json.load(f)

for feat in data.get('features', []):
    if feat['id'] == '$FEAT_ID':
        feat['status'] = '$STATUS'
        feat['notes'] = feat.get('notes', [])
        feat['notes'].append({'status': '$STATUS', 'note': '''$NOTE''', 'at': '$(date -u +%Y-%m-%dT%H:%M:%SZ)'})
        break

data['updated_at'] = '$(date -u +%Y-%m-%dT%H:%M:%SZ)'

with open('$PROGRESS_FILE', 'w') as f:
    json.dump(data, f, indent=2, ensure_ascii=False)
"
}

# ============================================================
# 主入口
# ============================================================
CMD="${1:-help}"
shift || true

case "$CMD" in
    init)        cmd_init "$@" ;;
    add-feature) cmd_add_feature "$@" ;;
    start)       cmd_start "$@" ;;
    complete)    cmd_complete "$@" ;;
    fail)        cmd_fail "$@" ;;
    status)      cmd_status ;;
    run-cycle)   cmd_run_cycle ;;
    help|--help|-h)
        echo -e "${BOLD}Harness 协调器 — AI 工程化项目管理${NC}"
        echo ""
        echo "用法:"
        echo "  $0 init <name>                  初始化项目"
        echo "  $0 add-feature \"描述\"           添加功能项"
        echo "  $0 start <id>                   开始实现功能"
        echo "  $0 complete <id>                标记功能完成"
        echo "  $0 fail <id> <reason>           标记功能失败"
        echo "  $0 status                        查看项目状态"
        echo "  $0 run-cycle                    执行 Maker-Checker-Fixer 循环"
        ;;
    *)
        echo -e "${RED}未知命令: $CMD${NC}"
        exit 1
        ;;
esac
