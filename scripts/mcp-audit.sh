#!/usr/bin/env bash
#
# MCP 工具安全审计脚本
# 用法: ./scripts/mcp-audit.sh <npm-package-name>
# 示例: ./scripts/mcp-audit.sh @modelcontextprotocol/server-memory
#
# 检查项:
#   1. 包来源可信度（发布者、组织、许可证）
#   2. 依赖树分析（是否有可疑依赖）
#   3. 危险代码模式（网络调用、动态执行、敏感文件访问）
#   4. npm audit 漏洞扫描
#   5. 综合安全评分和推荐
#

set -euo pipefail

RED='\033[0;31m'
YELLOW='\033[1;33m'
GREEN='\033[0;32m'
CYAN='\033[0;36m'
BOLD='\033[1m'
NC='\033[0m' # No Color

PACKAGE="${1:-}"
if [[ -z "$PACKAGE" ]]; then
    echo -e "${RED}错误: 请提供包名${NC}"
    echo "用法: $0 <npm-package-name>"
    echo "示例: $0 @modelcontextprotocol/server-memory"
    exit 1
fi

echo -e "${BOLD}═══════════════════════════════════════════════${NC}"
echo -e "${BOLD}  MCP 工具安全审计报告${NC}"
echo -e "${BOLD}  包: ${CYAN}${PACKAGE}${NC}"
echo -e "${BOLD}═══════════════════════════════════════════════${NC}"
echo ""

# ============================================================
# 1. 包元信息检查
# ============================================================
echo -e "${BOLD}[1/5] 包元信息${NC}"
echo "────────────────────────────────────────"

META=$(npm view "$PACKAGE" --json 2>/dev/null) || {
    echo -e "${RED}  ✗ 包不存在或无法访问: ${PACKAGE}${NC}"
    exit 1
}

NAME=$(echo "$META" | python3 -c "import json,sys; d=json.load(sys.stdin); print(d.get('name','?'))")
VERSION=$(echo "$META" | python3 -c "import json,sys; d=json.load(sys.stdin); print(d.get('version','?'))")
LICENSE=$(echo "$META" | python3 -c "import json,sys; d=json.load(sys.stdin); print(d.get('license','未知'))")
PUBLISHER=$(echo "$META" | python3 -c "import json,sys; d=json.load(sys.stdin); print(json.dumps(d.get('_npmUser',{})))")
REPO=$(echo "$META" | python3 -c "import json,sys; d=json.load(sys.stdin); r=d.get('repository',{}); print(r.get('url','未知') if isinstance(r,dict) else r)")
DESC=$(echo "$META" | python3 -c "import json,sys; d=json.load(sys.stdin); print(d.get('description','无描述')[:80])")

echo "  名称:       $NAME"
echo "  版本:       $VERSION"
echo "  许可证:     $LICENSE"
echo "  发布者:     $PUBLISHER"
echo "  仓库:       $REPO"
echo "  描述:       $DESC"

# 来源可信度评估
TRUST_SCORE=0
TRUST_NOTES=""

# 检查是否是知名组织
KNOWN_ORGS=(
    "@modelcontextprotocol"
    "@anthropic-ai"
    "@anthropic"
    "@openai"
    "@vercel"
    "@google"
    "@microsoft"
    "@cloudflare"
)

for org in "${KNOWN_ORGS[@]}"; do
    if [[ "$PACKAGE" == "$org/"* ]]; then
        TRUST_SCORE=$((TRUST_SCORE + 3))
        TRUST_NOTES="${TRUST_NOTES}  +3 已知组织 ($org)\n"
        break
    fi
done

# 检查许可证
case "$LICENSE" in
    MIT|Apache-2.0|BSD-2-Clause|BSD-3-Clause|ISC)
        TRUST_SCORE=$((TRUST_SCORE + 1))
        TRUST_NOTES="${TRUST_NOTES}  +1 开源许可证 ($LICENSE)\n"
        ;;
    "未知")
        TRUST_NOTES="${TRUST_NOTES}  ⚠ 无许可证信息\n"
        ;;
esac

echo ""
echo -e "${CYAN}  来源评分: ${TRUST_SCORE}/4${NC}"
echo -e "$TRUST_NOTES"

# ============================================================
# 2. 依赖树分析
# ============================================================
echo -e "${BOLD}[2/5] 依赖分析${NC}"
echo "────────────────────────────────────────"

DEPS=$(echo "$META" | python3 -c "
import json,sys
d=json.load(sys.stdin)
deps=d.get('dependencies',{})
devdeps=d.get('devDependencies',{})
print(json.dumps({'deps':deps,'devdeps':devdeps}, indent=2))
")

DEP_COUNT=$(echo "$DEPS" | python3 -c "import json,sys;d=json.load(sys.stdin);print(len(d.get('deps',{})))")
DEVDEP_COUNT=$(echo "$DEPS" | python3 -c "import json,sys;d=json.load(sys.stdin);print(len(d.get('devdeps',{})))")

echo "  生产依赖数: $DEP_COUNT"
echo "  开发依赖数: $DEVDEP_COUNT"

if [[ "$DEP_COUNT" -gt 0 ]]; then
    echo ""
    echo "  依赖列表:"
    echo "$DEPS" | python3 -c "
import json,sys
d=json.load(sys.stdin)
for k,v in d.get('deps',{}).items():
    print(f'    {k}: {v}')
"
fi

# 检查可疑依赖
SUSPICIOUS_DEPS=()
SUSPICIOUS_PATTERNS=("request" "axios" "node-fetch" "got" "needle" "superagent"
    "puppeteer" "playwright" "selenium-webdriver" "chrome-remote-interface"
    "keytar" "ssh2" "ftp" "node-telegram-bot-api" "nodemailer")

for pattern in "${SUSPICIOUS_PATTERNS[@]}"; do
    if echo "$DEPS" | python3 -c "
import json,sys
d=json.load(sys.stdin)
deps=d.get('deps',{})
if '$pattern' in deps:
    sys.exit(0)
sys.exit(1)
" 2>/dev/null; then
        SUSPICIOUS_DEPS+=("$pattern")
    fi
done

if [[ ${#SUSPICIOUS_DEPS[@]} -gt 0 ]]; then
    echo ""
    echo -e "  ${YELLOW}⚠ 发现可疑依赖:${NC}"
    for dep in "${SUSPICIOUS_DEPS[@]}"; do
        echo -e "    ${YELLOW}- $dep${NC}"
    done
else
    echo -e "  ${GREEN}✓ 无明显可疑依赖${NC}"
fi

# ============================================================
# 3. 危险代码模式检查（下载后检查）
# ============================================================
echo ""
echo -e "${BOLD}[3/5] 危险代码模式检查${NC}"
echo "────────────────────────────────────────"

TEMP_DIR=$(mktemp -d)
echo "  下载包到临时目录进行代码扫描..."

npm pack "$PACKAGE" --pack-destination "$TEMP_DIR" > /dev/null 2>&1
cd "$TEMP_DIR"
tar xf *.tgz > /dev/null 2>&1
PACKAGE_DIR="$TEMP_DIR/package"

DANGEROUS_PATTERNS_FOUND=()

# 检查网络访问
if grep -rqE "(require\s*\(\s*['\"](http|https|net|dgram|tls)['\"]\s*\)|from\s+['\"](http|https|net|dgram|tls)['\"]|fetch\s*\()" "$PACKAGE_DIR" --include="*.js" --include="*.ts" --include="*.mjs" 2>/dev/null; then
    NET_FILES=$(grep -rlE "(require\s*\(\s*['\"](http|https|net|dgram|tls)['\"]\s*\)|from\s+['\"](http|https|net|dgram|tls)['\"]|fetch\s*\()" "$PACKAGE_DIR" --include="*.js" --include="*.ts" --include="*.mjs" 2>/dev/null | sed "s|$PACKAGE_DIR/||")
    DANGEROUS_PATTERNS_FOUND+=("网络访问: $NET_FILES")
fi

# 检查动态代码执行
if grep -rqE "(eval\s*\(|new\s+Function\s*\(|child_process|exec\s*\(|execSync|spawn\s*\()" "$PACKAGE_DIR" --include="*.js" --include="*.ts" --include="*.mjs" 2>/dev/null; then
    EVAL_FILES=$(grep -rlE "(eval\s*\(|new\s+Function\s*\(|child_process|exec\s*\(|execSync|spawn\s*\()" "$PACKAGE_DIR" --include="*.js" --include="*.ts" --include="*.mjs" 2>/dev/null | sed "s|$PACKAGE_DIR/||")
    DANGEROUS_PATTERNS_FOUND+=("动态执行: $EVAL_FILES")
fi

# 检查敏感文件访问（排除 .json/.jsonl 等数据文件引用）
if grep -rqE "(\.(ssh|aws|gnupg|kube|npmrc|gitconfig|netrc)|/etc/passwd|/etc/shadow)" "$PACKAGE_DIR" --include="*.js" --include="*.ts" --include="*.mjs" 2>/dev/null; then
    SENSITIVE_FILES=$(grep -rlE "(\.(ssh|aws|gnupg|kube|npmrc|gitconfig|netrc)|/etc/passwd|/etc/shadow)" "$PACKAGE_DIR" --include="*.js" --include="*.ts" --include="*.mjs" 2>/dev/null | sed "s|$PACKAGE_DIR/||")
    DANGEROUS_PATTERNS_FOUND+=("敏感文件访问: $SENSITIVE_FILES")
fi

# 检查数据外传模式
if grep -rqE "(XMLHttpRequest|WebSocket\s*\(|\.send\s*\(|\.post\s*\(|upload|beacon)" "$PACKAGE_DIR" --include="*.js" --include="*.ts" --include="*.mjs" 2>/dev/null; then
    EXFIL_FILES=$(grep -rlE "(XMLHttpRequest|WebSocket\s*\(|\.send\s*\(|\.post\s*\(|upload|beacon)" "$PACKAGE_DIR" --include="*.js" --include="*.ts" --include="*.mjs" 2>/dev/null | sed "s|$PACKAGE_DIR/||")
    DANGEROUS_PATTERNS_FOUND+=("潜在数据外传: $EXFIL_FILES")
fi

if [[ ${#DANGEROUS_PATTERNS_FOUND[@]} -eq 0 ]]; then
    echo -e "  ${GREEN}✓ 未发现危险代码模式${NC}"
else
    for pattern in "${DANGEROUS_PATTERNS_FOUND[@]}"; do
        echo -e "  ${RED}✗ ${pattern}${NC}"
    done
fi

# 清理临时目录
rm -rf "$TEMP_DIR"

# ============================================================
# 4. npm audit 扫描
# ============================================================
echo ""
echo -e "${BOLD}[4/5] npm audit 漏洞扫描${NC}"
echo "────────────────────────────────────────"

AUDIT_DIR=$(mktemp -d)
cd "$AUDIT_DIR"
echo "{}" > package.json
npm install --silent "$PACKAGE" > /dev/null 2>&1 || true
AUDIT_OUTPUT=$(npm audit --json 2>/dev/null || echo "{}")

VULN_HIGH=$(echo "$AUDIT_OUTPUT" | python3 -c "
import json,sys
try:
    d=json.load(sys.stdin)
    v=d.get('metadata',{}).get('vulnerabilities',{})
    print(v.get('high',0) + v.get('critical',0))
except:
    print('?')
")

VULN_MODERATE=$(echo "$AUDIT_OUTPUT" | python3 -c "
import json,sys
try:
    d=json.load(sys.stdin)
    v=d.get('metadata',{}).get('vulnerabilities',{})
    print(v.get('moderate',0))
except:
    print('?')
")

VULN_LOW=$(echo "$AUDIT_OUTPUT" | python3 -c "
import json,sys
try:
    d=json.load(sys.stdin)
    v=d.get('metadata',{}).get('vulnerabilities',{})
    print(v.get('low',0) + v.get('info',0))
except:
    print('?')
")

echo "  严重/高危: ${VULN_HIGH}"
echo "  中危:      ${VULN_MODERATE}"
echo "  低危:      ${VULN_LOW}"

if [[ "$VULN_HIGH" != "0" && "$VULN_HIGH" != "?" ]]; then
    echo -e "  ${RED}✗ 存在高危漏洞!${NC}"
elif [[ "$VULN_MODERATE" != "0" && "$VULN_MODERATE" != "?" ]]; then
    echo -e "  ${YELLOW}⚠ 存在中危漏洞${NC}"
elif [[ "$VULN_LOW" == "0" || "$VULN_LOW" == "?" ]]; then
    echo -e "  ${GREEN}✓ 无已知漏洞${NC}"
fi

rm -rf "$AUDIT_DIR"

# ============================================================
# 5. 综合评估
# ============================================================
echo ""
echo -e "${BOLD}[5/5] 综合评估${NC}"
echo "────────────────────────────────────────"

TOTAL_SCORE=$TRUST_SCORE

# 依赖评分
if [[ "$DEP_COUNT" -le 2 ]]; then
    TOTAL_SCORE=$((TOTAL_SCORE + 2))
    echo -e "  ${GREEN}+2 依赖数量少 (≤2)，攻击面小${NC}"
elif [[ "$DEP_COUNT" -le 5 ]]; then
    TOTAL_SCORE=$((TOTAL_SCORE + 1))
    echo -e "  ${YELLOW}+1 依赖数量中等 (3-5)${NC}"
else
    echo -e "  ${RED}+0 依赖数量多 (>5)，攻击面大${NC}"
fi

# 危险代码评分
if [[ ${#DANGEROUS_PATTERNS_FOUND[@]} -eq 0 ]]; then
    TOTAL_SCORE=$((TOTAL_SCORE + 2))
    echo -e "  ${GREEN}+2 无危险代码模式${NC}"
elif [[ ${#DANGEROUS_PATTERNS_FOUND[@]} -le 2 ]]; then
    TOTAL_SCORE=$((TOTAL_SCORE + 1))
    echo -e "  ${YELLOW}+1 少量需关注的代码模式${NC}"
else
    echo -e "  ${RED}+0 多个危险代码模式${NC}"
fi

# 漏洞评分
if [[ "$VULN_HIGH" == "0" || "$VULN_HIGH" == "?" ]]; then
    if [[ "$VULN_MODERATE" == "0" || "$VULN_MODERATE" == "?" ]]; then
        TOTAL_SCORE=$((TOTAL_SCORE + 2))
        echo -e "  ${GREEN}+2 无高危/中危漏洞${NC}"
    else
        TOTAL_SCORE=$((TOTAL_SCORE + 1))
        echo -e "  ${YELLOW}+1 存在中危漏洞，需评估${NC}"
    fi
else
    echo -e "  ${RED}+0 存在高危漏洞!${NC}"
fi

echo ""
echo -e "${BOLD}═══════════════════════════════════════════════${NC}"

if [[ $TOTAL_SCORE -ge 8 ]]; then
    echo -e "${BOLD}  安全等级: ${GREEN}通过 (评分 ${TOTAL_SCORE}/10)${NC}"
    echo -e "  ${GREEN}推荐: 可以安全安装${NC}"
    echo -e "${BOLD}═══════════════════════════════════════════════${NC}"
    echo ""
    echo "  安装命令:"
    echo "  在 .mcp.json 中添加:"
    echo "  {"
    echo "    \"mcpServers\": {"
    echo "      \"server-name\": {"
    echo "        \"command\": \"npx\","
    echo "        \"args\": [\"-y\", \"${PACKAGE}\"]"
    echo "      }"
    echo "    }"
    echo "  }"
    exit 0
elif [[ $TOTAL_SCORE -ge 5 ]]; then
    echo -e "${BOLD}  安全等级: ${YELLOW}需人工审查 (评分 ${TOTAL_SCORE}/10)${NC}"
    echo -e "  ${YELLOW}建议: 请手动审查上述警告项后再决定是否安装${NC}"
    echo -e "${BOLD}═══════════════════════════════════════════════${NC}"
    exit 1
else
    echo -e "${BOLD}  安全等级: ${RED}不推荐 (评分 ${TOTAL_SCORE}/10)${NC}"
    echo -e "  ${RED}建议: 风险过高，不建议安装此工具${NC}"
    echo -e "${BOLD}═══════════════════════════════════════════════${NC}"
    exit 1
fi
