#!/usr/bin/env bash
#
# AI 编码质量 Linter
# 检查 AI 生成代码的常见反模式
#
# 用法: ./scripts/ai-lint.sh [文件或目录]
# 示例: ./scripts/ai-lint.sh src/
#       ./scripts/ai-lint.sh src/main.py
#       git diff --name-only | xargs ./scripts/ai-lint.sh
#
# 检查项:
#   P0 — 硬编码密钥/凭据
#   P1 — 无错误处理、吞异常、全局变量滥用
#   P2 — 过长函数、魔法数字、缺少类型标注
#   P3 — TODO/FIXME 标记、注释不足
#

set -euo pipefail

RED='\033[0;31m'
YELLOW='\033[1;33m'
GREEN='\033[0;32m'
CYAN='\033[0;36m'
NC='\033[0m'

TARGET="${1:-.}"
ERRORS=0
WARNINGS=0
TOTAL_FILES=0

# ============================================================
# P0: 安全 — 硬编码凭据
# ============================================================
check_secrets() {
    local file="$1"

    # 检测硬编码密钥
    if grep -nE '(password\s*=\s*["\x27][^"\x27]{3,}|api_key\s*=\s*["\x27][^"\x27]{3,}|secret\s*=\s*["\x27][^"\x27]{3,}|token\s*=\s*["\x27][^"\x27]{3,}|AWS_SECRET_ACCESS_KEY\s*=\s*["\x27][^"\x27]+)' "$file" 2>/dev/null | grep -vE '(example|placeholder|xxx|test|mock|dummy|your_)' | head -5; then
        echo -e "  ${RED}P0: 发现硬编码凭据${NC}"
        ERRORS=$((ERRORS + 1))
    fi

    # 检测私钥
    if grep -nE '-----BEGIN (RSA |EC |DSA )?PRIVATE KEY-----' "$file" 2>/dev/null | head -3; then
        echo -e "  ${RED}P0: 发现硬编码私钥${NC}"
        ERRORS=$((ERRORS + 1))
    fi
}

# ============================================================
# P1: 正确性 — 错误处理
# ============================================================
check_error_handling() {
    local file="$1"
    local ext="${file##*.}"

    case "$ext" in
        py)
            # 空 except
            if grep -nE 'except\s*:' "$file" 2>/dev/null | grep -vE '(Exception|Error|BaseException|#\s*noqa)' | head -3; then
                echo -e "  ${YELLOW}P1: 空 except 子句 — 可能吞掉异常${NC}"
                WARNINGS=$((WARNINGS + 1))
            fi
            # pass in except
            if grep -A1 -nE 'except\s+\w+' "$file" 2>/dev/null | grep 'pass' | head -3; then
                echo -e "  ${YELLOW}P1: except 块中只有 pass — 异常被静默忽略${NC}"
                WARNINGS=$((WARNINGS + 1))
            fi
            ;;
        ts|js|tsx|jsx)
            # 空 catch
            if grep -A2 -nE 'catch\s*\(' "$file" 2>/dev/null | grep -E '^\s*\}' | head -3; then
                echo -e "  ${YELLOW}P1: 空 catch 块 — 异常被静默忽略${NC}"
                WARNINGS=$((WARNINGS + 1))
            fi
            # catch without error logging
            if grep -A3 -nE 'catch\s*\(\w+\)' "$file" 2>/dev/null | grep -vE '(console\.(log|error|warn)|logger|throw|log\.|notify)' | grep -c 'catch' 2>/dev/null | grep -q '[1-9]'; then
                echo -e "  ${YELLOW}P1: catch 块可能未记录错误${NC}"
                WARNINGS=$((WARNINGS + 1))
            fi
            ;;
        go)
            # 忽略 error 返回值
            if grep -nE '^\s*\w+\.\w+\(' "$file" 2>/dev/null | grep -vE '(\bif\b|\berr\b|:=|fmt\.Print|log\.|return)' | head -3; then
                echo -e "  ${YELLOW}P1: 可能忽略了 error 返回值${NC}"
                WARNINGS=$((WARNINGS + 1))
            fi
            ;;
        rs)
            # unwrap() 无上下文
            if grep -nE '\.unwrap\(\)' "$file" 2>/dev/null | grep -vE '(test|spec|#\[cfg\(test\)\])' | head -5; then
                echo -e "  ${YELLOW}P1: 使用 unwrap() — 应使用 expect() 或 ? 操作符${NC}"
                WARNINGS=$((WARNINGS + 1))
            fi
            ;;
    esac
}

# ============================================================
# P2: 可维护性 — 代码复杂度
# ============================================================
check_complexity() {
    local file="$1"
    local ext="${file##*.}"

    # 过长函数（超过 80 行的函数）
    local func_lines
    case "$ext" in
        py)
            func_lines=$(awk '/^def |^async def /{start=NR} /^def |^async def |^class / && NR!=start{if(start>0 && NR-start>80) print start": 函数过长 ("NR-start" 行)"; start=NR}' "$file" 2>/dev/null)
            ;;
        ts|js|tsx|jsx)
            func_lines=$(awk '/function |=>\s*\{|const \w+ = \(/{start=NR} /(function |=>\s*\{|const \w+ = \()/ && NR!=start{if(start>0 && NR-start>80) print start": 函数过长"; start=NR}' "$file" 2>/dev/null)
            ;;
        *)
            func_lines=""
            ;;
    esac

    if [[ -n "$func_lines" ]]; then
        echo "$func_lines" | head -3
        echo -e "  ${YELLOW}P2: 存在过长函数（>80行），建议拆分${NC}"
        WARNINGS=$((WARNINGS + 1))
    fi

    # 魔法数字
    if grep -nE '[^0-9a-zA-Z_][0-9]{3,}[^0-9a-zA-Z_]' "$file" 2>/dev/null | grep -vE '(0x|#|import|require|const|let|var|= \d{4}|port|sleep|timeout|statusCode|http)' | head -3; then
        echo -e "  ${YELLOW}P2: 发现魔法数字 — 建议提取为常量${NC}"
        WARNINGS=$((WARNINGS + 1))
    fi

    # 全局变量（JS/TS）
    if [[ "$ext" == "ts" || "$ext" == "js" ]]; then
        if grep -nE '^\s*var\s+' "$file" 2>/dev/null | head -3; then
            echo -e "  ${YELLOW}P2: 使用 var 声明 — 建议使用 const/let${NC}"
            WARNINGS=$((WARNINGS + 1))
        fi
    fi
}

# ============================================================
# P3: 规范 — 标记和注释
# ============================================================
check_conventions() {
    local file="$1"

    # TODO/FIXME/HACK
    local todos
    todos=$(grep -cnE '\b(TODO|FIXME|HACK|XXX)\b' "$file" 2>/dev/null || echo "0")
    if [[ "$todos" -gt 3 ]]; then
        echo -e "  ${YELLOW}P3: $todos 个 TODO/FIXME 标记 — 建议清理${NC}"
        WARNINGS=$((WARNINGS + 1))
    fi

    # console.log 在非测试文件
    local ext="${file##*.}"
    if [[ "$ext" == "ts" || "$ext" == "js" ]]; then
        if echo "$file" | grep -qvE '(test|spec|mock)'; then
            if grep -cE 'console\.log\(' "$file" 2>/dev/null | grep -q '[1-9]'; then
                echo -e "  ${YELLOW}P3: 生产代码中有 console.log — 建议使用 logger${NC}"
                WARNINGS=$((WARNINGS + 1))
            fi
        fi
    fi
}

# ============================================================
# 主逻辑
# ============================================================
echo -e "${CYAN}═══════════════════════════════════════════════${NC}"
echo -e "${CYAN}  AI 编码质量 Linter${NC}"
echo -e "${CYAN}═══════════════════════════════════════════════${NC}"
echo ""

# 收集目标文件
FILES=()
if [[ -f "$TARGET" ]]; then
    FILES=("$TARGET")
elif [[ -d "$TARGET" ]]; then
    while IFS= read -r f; do
        FILES+=("$f")
    done < <(find "$TARGET" -type f \( -name "*.py" -o -name "*.js" -o -name "*.ts" -o -name "*.tsx" -o -name "*.jsx" -o -name "*.go" -o -name "*.rs" -o -name "*.java" \) \
        -not -path "*/node_modules/*" -not -path "*/vendor/*" -not -path "*/__pycache__/*" -not -path "*/dist/*" -not -path "*/build/*" -not -path "*/target/*" 2>/dev/null)
else
    echo -e "${RED}目标不存在: $TARGET${NC}"
    exit 1
fi

if [[ ${#FILES[@]} -eq 0 ]]; then
    echo "未找到可检查的源代码文件"
    exit 0
fi

for file in "${FILES[@]}"; do
    TOTAL_FILES=$((TOTAL_FILES + 1))
    echo -e "${CYAN}检查: ${file}${NC}"

    check_secrets "$file"
    check_error_handling "$file"
    check_complexity "$file"
    check_conventions "$file"
    echo ""
done

# ============================================================
# 报告
# ============================================================
echo -e "${CYAN}═══════════════════════════════════════════════${NC}"
echo -e "  文件数: ${TOTAL_FILES}"
echo -e "  错误:   ${RED}${ERRORS}${NC}"
echo -e "  警告:   ${YELLOW}${WARNINGS}${NC}"
echo -e "${CYAN}═══════════════════════════════════════════════${NC}"

if [[ $ERRORS -gt 0 ]]; then
    echo -e "${RED}✗ 发现 ${ERRORS} 个严重问题，必须修复${NC}"
    exit 1
elif [[ $WARNINGS -gt 0 ]]; then
    echo -e "${YELLOW}⚠ 发现 ${WARNINGS} 个警告，建议修复${NC}"
    exit 0
else
    echo -e "${GREEN}✓ 所有检查通过${NC}"
    exit 0
fi
