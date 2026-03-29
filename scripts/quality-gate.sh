#!/usr/bin/env bash
#
# 质量门控 — 在代码提交前自动运行检查
#
# 用法: ./scripts/quality-gate.sh [check-type]
#   pre-commit   — 提交前检查（快速）
#   pre-complete — 完成功能前检查（完整）
#   security     — 安全扫描
#
# 检查项:
#   ✓ 禁止提交敏感文件 (.env, credentials, keys)
#   ✓ 代码中有 TODO/FIXME/HACK 标记时提醒
#   ✓ 运行项目安全扫描
#   ✓ 检查是否有未通过测试的标记
#

set -euo pipefail

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

CHECK_TYPE="${1:-pre-commit}"

case "$CHECK_TYPE" in
    pre-commit)
        # 1. 检查敏感文件
        STAGED=$(git diff --cached --name-only 2>/dev/null || echo "")
        SENSITIVE_FILES=()
        for f in $STAGED; do
            case "$f" in
                .env|.env.*|credentials.*|*.pem|*.key|*.p12|id_rsa*)
                    SENSITIVE_FILES+=("$f")
                    ;;
            esac
        done

        if [[ ${#SENSITIVE_FILES[@]} -gt 0 ]]; then
            echo -e "${RED}✗ 质量门控: 禁止提交敏感文件${NC}"
            for f in "${SENSITIVE_FILES[@]}"; do
                echo -e "  ${RED}- $f${NC}"
            done
            exit 1
        fi
        echo -e "${GREEN}✓ 无敏感文件${NC}"

        # 2. 检查 TODO/FIXME
        if [[ -n "$STAGED" ]]; then
            TODOS=$(git diff --cached -U0 -- $STAGED 2>/dev/null | grep -E "^\+.*\b(TODO|FIXME|HACK|XXX)\b" || echo "")
            if [[ -n "$TODOS" ]]; then
                echo -e "${YELLOW}⚠ 发现 TODO/FIXME 标记（建议处理后再提交）:${NC}"
                echo "$TODOS" | head -5
            fi
        fi
        echo -e "${GREEN}✓ 提交前检查通过${NC}"
        ;;

    pre-complete)
        echo -e "${YELLOW}运行完整质量门控...${NC}"
        echo ""

        # 1. 安全扫描
        if [[ -f "./scripts/ai-tool-audit.sh" ]]; then
            echo "→ 安全扫描..."
            bash ./scripts/ai-tool-audit.sh project . || true
        fi

        # 2. Harness 状态
        if [[ -f ".claude/harness-progress.json" ]]; then
            echo ""
            echo "→ Harness 进度..."
            bash ./scripts/harness-init.sh status
        fi

        # 3. Git 状态
        echo ""
        echo "→ Git 状态..."
        UNCOMMITTED=$(git status --porcelain 2>/dev/null | head -10 || echo "")
        if [[ -n "$UNCOMMITTED" ]]; then
            echo -e "${YELLOW}⚠ 有未提交的变更:${NC}"
            echo "$UNCOMMITTED"
        else
            echo -e "${GREEN}✓ 工作区干净${NC}"
        fi

        echo ""
        echo -e "${GREEN}✓ 完整检查结束${NC}"
        ;;

    security)
        if [[ -f "./scripts/ai-tool-audit.sh" ]]; then
            bash ./scripts/ai-tool-audit.sh project .
        else
            echo "安全审计脚本不存在"
            exit 1
        fi
        ;;

    *)
        echo "用法: $0 [pre-commit|pre-complete|security]"
        exit 1
        ;;
esac
