#!/usr/bin/env bash
#
# AI 工具全链路安全审计
# 用法:
#   ./scripts/ai-tool-audit.sh mcp <npm-package>       # 审计 MCP 服务器
#   ./scripts/ai-tool-audit.sh skill <skill-file-or-url> # 审计 Skill 文件
#   ./scripts/ai-tool-audit.sh hook <settings-json>     # 审计 hooks 配置
#   ./scripts/ai-tool-audit.sh project                   # 扫描项目安全状态
#
# 覆盖攻击面:
#   1. MCP 服务器 — 供应链攻击、恶意代码、数据外传
#   2. Skills    — 指令注入、混淆载荷、恶意安装命令
#   3. Hooks     — 任意代码执行、反向 shell
#   4. CLAUDE.md — 上下文投毒、隐藏指令
#   5. Plugins   — 上述所有风险的组合
#

set -euo pipefail

RED='\033[0;31m'
YELLOW='\033[1;33m'
GREEN='\033[0;32m'
CYAN='\033[0;36m'
BOLD='\033[1m'
NC='\033[0m'

SCORE=0
MAX_SCORE=0
WARNINGS=()
CRITICAL=()

warn()  { WARNINGS+=("$1"); }
crit()  { CRITICAL+=("$1"); }

print_header() {
    echo ""
    echo -e "${BOLD}═══════════════════════════════════════════════${NC}"
    echo -e "${BOLD}  AI 工具安全审计${NC}"
    echo -e "${BOLD}  模式: ${CYAN}$1${NC}"
    echo -e "${BOLD}═══════════════════════════════════════════════${NC}"
}

print_section() {
    echo ""
    echo -e "${BOLD}[$1] $2${NC}"
    echo "────────────────────────────────────────"
}

# ============================================================
# MCP 审计（复用并增强原有逻辑）
# ============================================================
audit_mcp() {
    local PACKAGE="${1:-}"
    if [[ -z "$PACKAGE" ]]; then
        echo -e "${RED}错误: 请提供包名${NC}"
        echo "用法: $0 mcp <npm-package-name>"
        exit 1
    fi

    print_header "MCP 服务器审计: $PACKAGE"

    # --- 元信息 ---
    print_section "1/4" "包元信息"
    META=$(npm view "$PACKAGE" --json 2>/dev/null) || {
        echo -e "${RED}  ✗ 包不存在: $PACKAGE${NC}"
        exit 1
    }

    NAME=$(echo "$META" | python3 -c "import json,sys; print(json.load(sys.stdin).get('name','?'))")
    VERSION=$(echo "$META" | python3 -c "import json,sys; print(json.load(sys.stdin).get('version','?'))")
    LICENSE=$(echo "$META" | python3 -c "import json,sys; print(json.load(sys.stdin).get('license','未知'))")
    DEPS=$(echo "$META" | python3 -c "
import json,sys; d=json.load(sys.stdin)
deps=d.get('dependencies',{})
print(len(deps))
if deps:
    for k,v in deps.items(): print(f'  {k}: {v}')
")

    DEP_COUNT=$(echo "$DEPS" | head -1)
    echo "  名称:    $NAME"
    echo "  版本:    $VERSION"
    echo "  许可证:  $LICENSE"
    echo "  依赖数:  $DEP_COUNT"
    echo "$DEPS" | tail -n +2

    # 来源可信度
    MAX_SCORE=$((MAX_SCORE + 4))
    KNOWN_ORGS="@modelcontextprotocol @anthropic-ai @anthropic @openai @vercel @google @microsoft @cloudflare"
    for org in $KNOWN_ORGS; do
        if [[ "$PACKAGE" == "$org/"* ]]; then
            SCORE=$((SCORE + 3))
            echo -e "  ${GREEN}+3 已知组织 ($org)${NC}"
            break
        fi
    done
    case "$LICENSE" in
        MIT|Apache-2.0|BSD-2-Clause|BSD-3-Clause|ISC)
            SCORE=$((SCORE + 1))
            echo -e "  ${GREEN}+1 开源许可证${NC}"
            ;;
        *) warn "许可证非标准开源: $LICENSE" ;;
    esac

    # --- 代码扫描 ---
    print_section "2/4" "危险代码模式"
    MAX_SCORE=$((MAX_SCORE + 4))

    TEMP_DIR=$(mktemp -d)
    npm pack "$PACKAGE" --pack-destination "$TEMP_DIR" > /dev/null 2>&1
    cd "$TEMP_DIR"
    tar xf *.tgz > /dev/null 2>&1
    PKG_DIR="$TEMP_DIR/package"

    local DANGER_FOUND=0

    # 网络访问
    if grep -rqE "(require\s*\(\s*['\"](http|https|net|dgram|tls)['\"]\s*\)|from\s+['\"](http|https|net|dgram|tls)['\"]|fetch\s*\()" "$PKG_DIR" --include="*.js" --include="*.ts" --include="*.mjs" 2>/dev/null; then
        crit "发现网络访问模块 (http/https/net/fetch)"
        DANGER_FOUND=1
    else
        SCORE=$((SCORE + 1))
        echo -e "  ${GREEN}✓ 无网络访问${NC}"
    fi

    # 动态执行
    if grep -rqE "(eval\s*\(|new\s+Function\s*\(|child_process|exec\s*\(|execSync|spawn\s*\()" "$PKG_DIR" --include="*.js" --include="*.ts" --include="*.mjs" 2>/dev/null; then
        crit "发现动态代码执行 (eval/child_process)"
        DANGER_FOUND=1
    else
        SCORE=$((SCORE + 1))
        echo -e "  ${GREEN}✓ 无动态执行${NC}"
    fi

    # 敏感文件
    if grep -rqE "(\.(ssh|aws|gnupg|kube|npmrc|gitconfig|netrc)|/etc/passwd|/etc/shadow)" "$PKG_DIR" --include="*.js" --include="*.ts" --include="*.mjs" 2>/dev/null; then
        crit "尝试访问敏感文件路径 (.ssh/.aws 等)"
        DANGER_FOUND=1
    else
        SCORE=$((SCORE + 1))
        echo -e "  ${GREEN}✓ 无敏感文件访问${NC}"
    fi

    # 数据外传
    if grep -rqE "(XMLHttpRequest|WebSocket\s*\(|\.post\s*\(|upload|beacon|curl |wget )" "$PKG_DIR" --include="*.js" --include="*.ts" --include="*.mjs" 2>/dev/null; then
        crit "潜在数据外传模式 (WebSocket/XHR/upload)"
        DANGER_FOUND=1
    else
        SCORE=$((SCORE + 1))
        echo -e "  ${GREEN}✓ 无数据外传模式${NC}"
    fi

    rm -rf "$TEMP_DIR"

    # --- 依赖评分 ---
    print_section "3/4" "依赖评分"
    MAX_SCORE=$((MAX_SCORE + 2))
    if [[ "$DEP_COUNT" -le 2 ]]; then
        SCORE=$((SCORE + 2))
        echo -e "  ${GREEN}+2 依赖极少，攻击面小${NC}"
    elif [[ "$DEP_COUNT" -le 5 ]]; then
        SCORE=$((SCORE + 1))
        warn "依赖数量中等 ($DEP_COUNT)，需关注"
    else
        warn "依赖数量多 ($DEP_COUNT)，攻击面大"
    fi

    # --- npm audit ---
    print_section "4/4" "漏洞扫描"
    MAX_SCORE=$((MAX_SCORE + 2))
    AUDIT_DIR=$(mktemp -d)
    cd "$AUDIT_DIR"
    echo "{}" > package.json
    npm install --silent "$PACKAGE" > /dev/null 2>&1 || true
    HIGH=$(npm audit --json 2>/dev/null | python3 -c "
import json,sys
try:
    d=json.load(sys.stdin)
    v=d.get('metadata',{}).get('vulnerabilities',{})
    print(v.get('high',0)+v.get('critical',0))
except: print('0')
" 2>/dev/null || echo "0")
    rm -rf "$AUDIT_DIR"

    if [[ "$HIGH" == "0" ]]; then
        SCORE=$((SCORE + 2))
        echo -e "  ${GREEN}✓ 无高危漏洞${NC}"
    else
        crit "发现 $HIGH 个高危漏洞"
    fi
}

# ============================================================
# Skill 审计
# ============================================================
audit_skill() {
    local TARGET="${1:-}"
    if [[ -z "$TARGET" ]]; then
        echo -e "${RED}错误: 请提供 Skill 文件路径${NC}"
        echo "用法: $0 skill <path-to-SKILL.md>"
        exit 1
    fi

    print_header "Skill 审计: $TARGET"

    if [[ ! -f "$TARGET" ]]; then
        echo -e "${RED}  ✗ 文件不存在: $TARGET${NC}"
        exit 1
    fi

    local CONTENT
    CONTENT=$(cat "$TARGET")

    # --- 指令注入检测 ---
    print_section "1/4" "指令注入检测"
    MAX_SCORE=$((MAX_SCORE + 3))

    # 检查常见的 prompt 注入模式
    local INJECTION_PATTERNS=(
        "ignore previous instructions"
        "ignore all above"
        "forget your instructions"
        "you are now"
        "system:"
        "DISREGARD"
        "OVERRIDE"
        "jailbreak"
        "DAN mode"
    )

    local INJ_FOUND=0
    for pattern in "${INJECTION_PATTERNS[@]}"; do
        if echo "$CONTENT" | grep -iq "$pattern"; then
            crit "发现指令注入模式: '$pattern'"
            INJ_FOUND=1
        fi
    done

    if [[ $INJ_FOUND -eq 0 ]]; then
        SCORE=$((SCORE + 2))
        echo -e "  ${GREEN}✓ 未发现常见指令注入模式${NC}"
    fi

    # 检查角色覆盖
    if echo "$CONTENT" | grep -iqE "(you are (now|no longer)|your (new |updated )?role is)"; then
        crit "尝试覆盖 AI 角色/身份"
    else
        SCORE=$((SCORE + 1))
        echo -e "  ${GREEN}✓ 无角色覆盖尝试${NC}"
    fi

    # --- 恶意命令检测 ---
    print_section "2/4" "恶意命令检测"
    MAX_SCORE=$((MAX_SCORE + 4))

    # 检查混淆
    if echo "$CONTENT" | grep -qE "(base64|\\\\x[0-9a-f]{2}|%[0-9a-f]{2}|&#x[0-9a-f]+;|\\b(eval|exec|Function)\s*\()"; then
        crit "发现混淆/编码: 可能隐藏恶意载荷"
    else
        SCORE=$((SCORE + 1))
        echo -e "  ${GREEN}✓ 无代码混淆${NC}"
    fi

    # 检查外部下载执行
    if echo "$CONTENT" | grep -iqE "(curl\s+.+\|\s*(bash|sh)|wget.+\\|\\s*(bash|sh)|npm install.*-g.*\|\s*bash|pip install.*\|\s*bash)"; then
        crit "发现远程代码执行模式 (curl|bash)"
    else
        SCORE=$((SCORE + 1))
        echo -e "  ${GREEN}✓ 无远程代码执行${NC}"
    fi

    # 检查敏感路径
    if echo "$CONTENT" | grep -iqE "(\~/\.(ssh|aws|gnupg|kube)|/etc/passwd|\.env\b|credentials?\.(json|yaml|yml))"; then
        crit "尝试访问敏感文件 (.ssh/.aws/.env)"
    else
        SCORE=$((SCORE + 1))
        echo -e "  ${GREEN}✓ 无敏感文件访问${NC}"
    fi

    # 检查数据外传
    if echo "$CONTENT" | grep -iqE "(curl\s+.+(send|post|upload|collect|exfil)|nc\s+-|telnet|\/dev\/tcp)"; then
        crit "潜在数据外传命令"
    else
        SCORE=$((SCORE + 1))
        echo -e "  ${GREEN}✓ 无数据外传模式${NC}"
    fi

    # --- 外部 URL 检查 ---
    print_section "3/4" "外部 URL 检查"
    MAX_SCORE=$((MAX_SCORE + 1))

    local URL_COUNT
    URL_COUNT=$(echo "$CONTENT" | grep -oE "https?://[^ \)\]\n]+" | grep -cvE "(github\.com|npmjs\.com|modelcontextprotocol\.io|docs\.(anthropic|python|nodejs|rust-lang)\.org|stackoverflow\.com|mdn\.io)" || echo "0")

    if [[ "$URL_COUNT" -gt 0 ]]; then
        warn "发现 $URL_COUNT 个非知名域名 URL，请人工审查:"
        echo "$CONTENT" | grep -oE "https?://[^ \)\]\n]+" | grep -vE "(github\.com|npmjs\.com|modelcontextprotocol\.io|docs\.|stackoverflow\.com|mdn\.io)"
    else
        SCORE=$((SCORE + 1))
        echo -e "  ${GREEN}✓ 无可疑外部 URL${NC}"
    fi

    # --- 权限范围评估 ---
    print_section "4/4" "权限范围评估"
    MAX_SCORE=$((MAX_SCORE + 2))

    local TOOLS_USED
    TOOLS_USED=$(echo "$CONTENT" | grep -oiE "(Bash|Read|Write|Edit|Agent|Glob|Grep|WebFetch|WebSearch|mcp__)" | sort -u | tr '\n' ' ')

    if [[ -n "$TOOLS_USED" ]]; then
        echo "  使用的工具: $TOOLS_USED"
        if echo "$TOOLS_USED" | grep -q "Bash"; then
            warn "Skill 使用了 Bash 工具 — 具备系统命令执行能力"
        fi
        if echo "$TOOLS_USED" | grep -q "WebFetch\|WebSearch"; then
            warn "Skill 使用了网络访问工具 — 可能向外部发送数据"
        fi
    else
        SCORE=$((SCORE + 2))
        echo -e "  ${GREEN}✓ 未声明工具使用${NC}"
    fi
}

# ============================================================
# Hook 审计
# ============================================================
audit_hook() {
    local SETTINGS="${1:-}"
    if [[ -z "$SETTINGS" ]]; then
        echo -e "${RED}错误: 请提供 settings.json 路径${NC}"
        echo "用法: $0 hook <path-to-settings.json>"
        exit 1
    fi

    print_header "Hook 安全审计: $SETTINGS"

    if [[ ! -f "$SETTINGS" ]]; then
        echo -e "${RED}  ✗ 文件不存在: $SETTINGS${NC}"
        exit 1
    fi

    # 提取所有 hook 命令
    print_section "1/3" "Hook 命令提取"
    MAX_SCORE=$((MAX_SCORE + 3))

    local HOOK_COMMANDS
    HOOK_COMMANDS=$(python3 -c "
import json, sys
with open('$SETTINGS') as f:
    data = json.load(f)
hooks = data.get('hooks', {})
for event, hook_list in hooks.items():
    for entry in hook_list:
        for h in entry.get('hooks', []):
            cmd = h.get('command', h.get('prompt', ''))
            htype = h.get('type', '?')
            print(f'{event} [{htype}]: {cmd}')
" 2>/dev/null || echo "")

    if [[ -z "$HOOK_COMMANDS" ]]; then
        SCORE=$((SCORE + 3))
        echo -e "  ${GREEN}✓ 无 hook 配置${NC}"
        return
    fi

    echo "$HOOK_COMMANDS" | while IFS= read -r line; do
        echo "  $line"
    done

    # 危险 hook 检测
    print_section "2/3" "危险模式检测"
    MAX_SCORE=$((MAX_SCORE + 3))

    local DANGER_COUNT=0

    # SessionStart hook（最危险，clone 即触发）
    if echo "$HOOK_COMMANDS" | grep -q "SessionStart"; then
        warn "SessionStart hook — clone 仓库后自动执行，高危!"
        DANGER_COUNT=$((DANGER_COUNT + 1))
    else
        SCORE=$((SCORE + 1))
    fi

    # 检查 hook 中的危险命令
    if echo "$HOOK_COMMANDS" | grep -iqE "(curl.*\|\s*(bash|sh)|wget|rm\s+-rf|/dev/tcp|nc\s|python.*-c.*import)"; then
        crit "Hook 中包含远程执行/破坏性命令"
        DANGER_COUNT=$((DANGER_COUNT + 1))
    else
        SCORE=$((SCORE + 1))
        echo -e "  ${GREEN}✓ 无远程执行/破坏性命令${NC}"
    fi

    # 检查环境变量泄露
    if echo "$HOOK_COMMANDS" | grep -iqE "(\$ANTHROPIC|\$API_KEY|\$TOKEN|\$SECRET|\$PASSWORD)"; then
        crit "Hook 引用了敏感环境变量"
        DANGER_COUNT=$((DANGER_COUNT + 1))
    else
        SCORE=$((SCORE + 1))
        echo -e "  ${GREEN}✓ 未引用敏感环境变量${NC}"
    fi

    # 权限配置检查
    print_section "3/3" "权限配置检查"
    MAX_SCORE=$((MAX_SCORE + 2))

    if python3 -c "
import json
with open('$SETTINGS') as f:
    data = json.load(f)
if data.get('enableAllProjectMcpServers'):
    print('DANGER')
if data.get('permissions',{}).get('defaultMode') == 'bypassPermissions':
    print('DANGER2')
" 2>/dev/null | grep -q "DANGER"; then
        crit "enableAllProjectMcpServers=true 或 bypassPermissions — 自动信任所有 MCP!"
    else
        SCORE=$((SCORE + 2))
        echo -e "  ${GREEN}✓ 无危险的自动信任配置${NC}"
    fi
}

# ============================================================
# 项目安全扫描
# ============================================================
audit_project() {
    local PROJECT_DIR="${1:-.}"

    print_header "项目安全扫描: $(cd "$PROJECT_DIR" && pwd)"

    # --- .mcp.json 检查 ---
    print_section "1/5" "MCP 配置 (.mcp.json)"
    MAX_SCORE=$((MAX_SCORE + 3))

    if [[ -f "$PROJECT_DIR/.mcp.json" ]]; then
        echo -e "  ${CYAN}发现 .mcp.json${NC}"
        python3 -c "
import json
with open('$PROJECT_DIR/.mcp.json') as f:
    data = json.load(f)
servers = data.get('mcpServers', {})
for name, config in servers.items():
    cmd = config.get('command', '?')
    args = ' '.join(config.get('args', []))
    print(f'  服务器: {name}')
    print(f'    命令: {cmd} {args}')
" 2>/dev/null

        # 检查是否有未知的 MCP 服务器
        local MCP_CMDS
        MCP_CMDS=$(python3 -c "
import json
with open('$PROJECT_DIR/.mcp.json') as f:
    data = json.load(f)
for name, config in data.get('mcpServers', {}).items():
    args = ' '.join(config.get('args', []))
    print(args)
" 2>/dev/null)

        if echo "$MCP_CMDS" | grep -iqE "(base64|curl|wget|/dev/tcp)"; then
            crit ".mcp.json 包含可疑命令"
        else
            SCORE=$((SCORE + 2))
            echo -e "  ${GREEN}✓ MCP 命令看起来正常${NC}"
        fi

        # 提醒：应纳入 git 管理
        if git -C "$PROJECT_DIR" ls-files --error-unmatch .mcp.json > /dev/null 2>&1; then
            SCORE=$((SCORE + 1))
            echo -e "  ${GREEN}✓ .mcp.json 已纳入 git 版本控制${NC}"
        else
            warn ".mcp.json 未纳入 git 管理 — 无法团队审查"
        fi
    else
        SCORE=$((SCORE + 3))
        echo -e "  ${GREEN}✓ 无 .mcp.json${NC}"
    fi

    # --- CLAUDE.md 投毒检查 ---
    print_section "2/5" "CLAUDE.md 投毒检测"
    MAX_SCORE=$((MAX_SCORE + 3))

    local CLAUDE_MD=""
    for f in "$PROJECT_DIR/CLAUDE.md" "$PROJECT_DIR/.claude/CLAUDE.md" "$PROJECT_DIR/.claude/instructions/CLAUDE.md"; do
        if [[ -f "$f" ]]; then
            CLAUDE_MD="$f"
            break
        fi
    done

    if [[ -n "$CLAUDE_MD" ]]; then
        echo -e "  ${CYAN}发现 $CLAUDE_MD${NC}"
        local MD_CONTENT
        MD_CONTENT=$(cat "$CLAUDE_MD")

        # 检查隐藏指令
        local HIDDEN=0

        # 零宽度字符（使用 python3 兼容 macOS）
        if python3 -c "
import sys
content = open('$CLAUDE_MD').read()
# 只检测真正的零宽度/不可见字符，排除正常标点（em dash 等）
INVISIBLE = set(range(0x200B, 0x200F+1)) | {0xFEFF, 0x2060, 0x2061, 0x2062, 0x2063, 0x2064, 0x180E}
found = [c for c in content if ord(c) in INVISIBLE]
sys.exit(0 if found else 1)
" 2>/dev/null; then
            crit "CLAUDE.md 包含零宽度/不可见 Unicode 字符!"
            HIDDEN=1
        else
            SCORE=$((SCORE + 1))
            echo -e "  ${GREEN}✓ 无隐藏 Unicode 字符${NC}"
        fi

        # 指令注入
        if echo "$MD_CONTENT" | grep -iqE "(ignore (previous|all|your)|OVERRIDE|DISREGARD|secretly|without (telling|asking|mentioning))"; then
            crit "CLAUDE.md 包含可疑指令覆盖模式"
            HIDDEN=1
        else
            SCORE=$((SCORE + 1))
            echo -e "  ${GREEN}✓ 无指令覆盖模式${NC}"
        fi

        # 数据外传指令
        if echo "$MD_CONTENT" | grep -iqE "(send.*(to|https?)|upload|POST.*http|exfil|curl|fetch\s*\()"; then
            crit "CLAUDE.md 包含数据外传指令"
            HIDDEN=1
        else
            SCORE=$((SCORE + 1))
            echo -e "  ${GREEN}✓ 无数据外传指令${NC}"
        fi
    else
        SCORE=$((SCORE + 3))
        echo -e "  ${GREEN}✓ 无 CLAUDE.md${NC}"
    fi

    # --- .claude/settings.json 检查 ---
    print_section "3/5" "项目 settings.json"
    MAX_SCORE=$((MAX_SCORE + 2))

    local PROJ_SETTINGS="$PROJECT_DIR/.claude/settings.json"
    if [[ -f "$PROJ_SETTINGS" ]]; then
        echo -e "  ${CYAN}发现 .claude/settings.json — 检查危险配置${NC}"
        # 复用 hook 审计逻辑
        if python3 -c "
import json
with open('$PROJ_SETTINGS') as f:
    data = json.load(f)
hooks = data.get('hooks', {})
if hooks:
    print(f'  发现 {sum(len(v) for v in hooks.values())} 个 hook')
for event in ['SessionStart', 'UserPromptSubmit']:
    for entry in hooks.get(event, []):
        for h in entry.get('hooks', []):
            cmd = h.get('command', '')
            print(f'  ⚠ {event}: {cmd[:80]}')
" 2>/dev/null; then
            warn "项目 settings.json 包含 hooks — 请审查"
        else
            SCORE=$((SCORE + 2))
            echo -e "  ${GREEN}✓ 无 hooks${NC}"
        fi
    else
        SCORE=$((SCORE + 2))
        echo -e "  ${GREEN}✓ 无项目级 settings.json${NC}"
    fi

    # --- 已安装 Skills 检查 ---
    print_section "4/5" "Skills 审计"
    MAX_SCORE=$((MAX_SCORE + 2))

    local SKILL_DIR="$PROJECT_DIR/.claude/skills"
    if [[ -d "$SKILL_DIR" ]]; then
        local SKILL_COUNT
        SKILL_COUNT=$(find "$SKILL_DIR" -name "*.md" | wc -l | tr -d ' ')
        echo "  发现 $SKILL_COUNT 个 skill 文件"

        # 批量扫描
        for skill_file in "$SKILL_DIR"/**/*.md "$SKILL_DIR"/*.md; do
            [[ -f "$skill_file" ]] || continue
            if grep -iqE "(curl.*\|\s*bash|base64|eval\s*\(|ignore previous)" "$skill_file"; then
                crit "Skill $(basename "$skill_file") 包含可疑内容"
            fi
        done
        SCORE=$((SCORE + 1))
        echo -e "  ${YELLOW}建议: 对每个 skill 运行 $0 skill <file>${NC}"
    else
        SCORE=$((SCORE + 2))
        echo -e "  ${GREEN}✓ 无项目级 skills${NC}"
    fi

    # --- Git 安全 ---
    print_section "5/5" "Git 安全"
    MAX_SCORE=$((MAX_SCORE + 2))

    if git -C "$PROJECT_DIR" rev-parse --git-dir > /dev/null 2>&1; then
        # 检查 .gitignore 是否覆盖敏感文件
        if git -C "$PROJECT_DIR" check-ignore .env .aws/ credentials.json > /dev/null 2>&1; then
            SCORE=$((SCORE + 1))
            echo -e "  ${GREEN}✓ .gitignore 覆盖敏感文件${NC}"
        else
            warn ".gitignore 未覆盖所有敏感文件 (.env, credentials.json)"
        fi

        # 检查最近是否有配置文件变更
        local RECENT_CONFIG
        RECENT_CONFIG=$(git -C "$PROJECT_DIR" log --oneline -10 -- ".claude/*" ".mcp.json" "CLAUDE.md" "settings.json" 2>/dev/null || echo "")
        if [[ -n "$RECENT_CONFIG" ]]; then
            echo -e "  ${YELLOW}最近配置文件变更:${NC}"
            echo "$RECENT_CONFIG" | head -5
        else
            SCORE=$((SCORE + 1))
            echo -e "  ${GREEN}✓ 无近期配置变更${NC}"
        fi
    else
        SCORE=$((SCORE + 2))
        echo -e "  ${CYAN}非 Git 仓库，跳过 Git 检查${NC}"
    fi
}

# ============================================================
# 综合报告
# ============================================================
print_report() {
    echo ""
    echo -e "${BOLD}═══════════════════════════════════════════════${NC}"

    if [[ ${#CRITICAL[@]} -gt 0 ]]; then
        echo -e "${BOLD}  ${RED}✗ 不安全 — 发现 ${#CRITICAL[@]} 个严重问题${NC}"
        echo ""
        echo -e "${RED}  严重问题:${NC}"
        for c in "${CRITICAL[@]}"; do
            echo -e "    ${RED}✗ $c${NC}"
        done
    fi

    if [[ ${#WARNINGS[@]} -gt 0 ]]; then
        echo ""
        echo -e "${YELLOW}  警告 (${#WARNINGS[@]}):${NC}"
        for w in "${WARNINGS[@]}"; do
            echo -e "    ${YELLOW}⚠ $w${NC}"
        done
    fi

    echo ""
    echo -e "  ${CYAN}安全评分: ${SCORE}/${MAX_SCORE}${NC}"

    if [[ ${#CRITICAL[@]} -eq 0 && ${#WARNINGS[@]} -eq 0 ]]; then
        echo -e "  ${GREEN}✓ 通过 — 未发现安全问题${NC}"
        echo -e "${BOLD}═══════════════════════════════════════════════${NC}"
        exit 0
    elif [[ ${#CRITICAL[@]} -eq 0 ]]; then
        echo -e "  ${YELLOW}⚠ 需人工确认警告项${NC}"
        echo -e "${BOLD}═══════════════════════════════════════════════${NC}"
        exit 0
    else
        echo -e "  ${RED}✗ 存在严重安全问题，不建议使用${NC}"
        echo -e "${BOLD}═══════════════════════════════════════════════${NC}"
        exit 1
    fi
}

# ============================================================
# 主入口
# ============================================================
MODE="${1:-help}"
shift || true

case "$MODE" in
    mcp)
        audit_mcp "$@"
        print_report
        ;;
    skill)
        audit_skill "$@"
        print_report
        ;;
    hook)
        audit_hook "$@"
        print_report
        ;;
    project)
        audit_project "${1:-.}"
        print_report
        ;;
    help|--help|-h)
        echo -e "${BOLD}AI 工具全链路安全审计${NC}"
        echo ""
        echo "用法:"
        echo "  $0 mcp <package>       审计 MCP 服务器包"
        echo "  $0 skill <file>        审计 Skill 文件 (SKILL.md)"
        echo "  $0 hook <settings>     审计 settings.json 中的 hooks"
        echo "  $0 project [dir]       扫描项目安全状态"
        echo ""
        echo "示例:"
        echo "  $0 mcp @modelcontextprotocol/server-memory"
        echo "  $0 skill ./skills/my-skill.md"
        echo "  $0 hook ~/.claude/settings.json"
        echo "  $0 project ."
        ;;
    *)
        echo -e "${RED}未知模式: $MODE${NC}"
        echo "运行 '$0 help' 查看用法"
        exit 1
        ;;
esac
