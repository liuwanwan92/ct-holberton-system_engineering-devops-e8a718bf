#!/usr/bin/env bash
# crlf.sh — CRLF 透明处理（检测 + 剥离 + 审计）
# 策略：永不修改仓库原文件，仅在拷贝到沙箱时透明剥离
# 依赖: config.sh

# 检测文件是否包含 CRLF 行尾
# 返回: 0=包含CRLF 1=不含
crlf_detect() {
    local file="$1"
    if [[ ! -f "$file" ]]; then
        return 1
    fi
    # 使用 grep 检测 \r\n
    if grep -qP '\r\n' "$file" 2>/dev/null; then
        return 0
    fi
    # 备用方案：检测 \r 字符
    if grep -cq $'\r' "$file" 2>/dev/null; then
        return 0
    fi
    return 1
}

# 输出文件去 CR 后的内容（不修改原文件）
# 用法: crlf_strip <file> 输出到 stdout
crlf_strip() {
    local file="$1"
    if [[ ! -f "$file" ]]; then
        return 1
    fi
    # tr 删除 \r 字符
    tr -d '\r' < "$file"
}

# 拷贝文件到目标路径，自动剥离 CR
# 用法: crlf_prepare <src> <dst>
crlf_prepare() {
    local src="$1"
    local dst="$2"

    if [[ ! -f "$src" ]]; then
        return 1
    fi

    case "$CRLF_MODE" in
        strip)
            crlf_strip "$src" > "$dst"
            ;;
        check)
            # 仅检测，不修改
            cp "$src" "$dst"
            if crlf_detect "$src"; then
                echo "  CRLF detected: $src" >&2
            fi
            ;;
        off)
            cp "$src" "$dst"
            ;;
    esac

    # 保留原文件的可执行权限
    if [[ -x "$src" ]]; then
        chmod +x "$dst"
    fi

    return 0
}

# 扫描整个仓库，报告含 CRLF 的文件
# 返回: 0=有CRLF文件 1=无CRLF文件
crlf_audit() {
    local count=0
    local files=()

    diag "CRLF 审计: 扫描 $REPO_ROOT ..."

    while IFS= read -r -d '' file; do
        # 跳过 .git 目录
        if [[ "$file" == */.git/* ]]; then
            continue
        fi
        # 仅检查文本文件
        if file "$file" | grep -q "text\|script\|ASCII"; then
            if crlf_detect "$file"; then
                files+=("$file")
                count=$(( count + 1 ))
                if [[ "$VERBOSE" -eq 1 ]]; then
                    diag "  CRLF: ${file#$REPO_ROOT/}"
                fi
            fi
        fi
    done < <(find "$REPO_ROOT" -type f -print0 2>/dev/null)

    if [[ "$count" -gt 0 ]]; then
        diag "发现 $count 个文件包含 CRLF 行尾"
        if [[ "$VERBOSE" -ne 1 ]]; then
            diag "  使用 -v 查看详细列表"
        fi
        return 0
    else
        diag "未发现 CRLF 问题"
        return 1
    fi
}
