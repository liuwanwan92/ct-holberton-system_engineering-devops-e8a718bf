#!/usr/bin/env bash
# sandbox.sh — 隔离沙箱管理
# 每次测试在独立临时目录运行，杜绝脚本间互相污染
# 依赖: config.sh, crlf.sh

# 创建新沙箱
# 用法: sandbox_create [name]
# 设置: _SANDBOX_DIR, _SANDBOX_PREV_DIR
sandbox_create() {
    local name="${1:-test}"
    _SANDBOX_PREV_DIR="$(pwd)"
    _SANDBOX_DIR="$(mktemp -d "${TMPDIR:-/tmp}/${SANDBOX_PREFIX}_${name}_XXXXXX")"
    _SANDBOX_REGISTRY+=("$_SANDBOX_DIR")
    cd "$_SANDBOX_DIR" || return 1
    if [[ "$VERBOSE" -eq 1 ]]; then
        diag "  沙箱: $_SANDBOX_DIR"
    fi
}

# 进入当前沙箱（cd）
sandbox_enter() {
    if [[ -z "$_SANDBOX_DIR" ]]; then
        echo "sandbox_enter: 无活跃沙箱" >&2
        return 1
    fi
    cd "$_SANDBOX_DIR" || return 1
}

# 从仓库拷贝单个文件到沙箱（自动 CRLF 剥离）
# 用法: sandbox_stage <repo_relative_path> [dest_name]
sandbox_stage() {
    local repo_path="$1"
    local dest="${2:-$(basename "$repo_path")}"

    if [[ -z "$_SANDBOX_DIR" ]]; then
        echo "sandbox_stage: 无活跃沙箱" >&2
        return 1
    fi

    local full_path
    # 支持绝对路径和相对路径
    if [[ "$repo_path" == /* ]]; then
        full_path="$repo_path"
    else
        full_path="$REPO_ROOT/$repo_path"
    fi

    if [[ ! -f "$full_path" ]]; then
        echo "sandbox_stage: 文件不存在: $full_path" >&2
        return 1
    fi

    crlf_prepare "$full_path" "$_SANDBOX_DIR/$dest"
}

# 从仓库拷贝整个目录到沙箱
# 用法: sandbox_stage_dir <repo_relative_dir> [dest_dir]
sandbox_stage_dir() {
    local repo_dir="$1"
    local dest="${2:-$(basename "$repo_dir")}"

    if [[ -z "$_SANDBOX_DIR" ]]; then
        echo "sandbox_stage_dir: 无活跃沙箱" >&2
        return 1
    fi

    local full_dir
    if [[ "$repo_dir" == /* ]]; then
        full_dir="$repo_dir"
    else
        full_dir="$REPO_ROOT/$repo_dir"
    fi

    if [[ ! -d "$full_dir" ]]; then
        echo "sandbox_stage_dir: 目录不存在: $full_dir" >&2
        return 1
    fi

    mkdir -p "$_SANDBOX_DIR/$dest"

    # 逐文件拷贝，跳过非文本文件
    while IFS= read -r -d '' src_file; do
        local rel="${src_file#$full_dir/}"
        local dst_file="$_SANDBOX_DIR/$dest/$rel"
        mkdir -p "$(dirname "$dst_file")"

        # 跳过 README、.gitignore 等非脚本文件
        local base
        base="$(basename "$src_file")"
        if [[ "$base" == "README.md" ]] || [[ "$base" == ".gitignore" ]]; then
            continue
        fi

        if file "$src_file" | grep -q "text\|script\|ASCII\|empty"; then
            crlf_prepare "$src_file" "$dst_file"
        else
            cp "$src_file" "$dst_file"
        fi
    done < <(find "$full_dir" -type f -print0 2>/dev/null)
}

# 对沙箱做文件系统快照（用于检测副作用）
# 输出到 stdout：find . | sort
sandbox_snapshot() {
    if [[ -z "$_SANDBOX_DIR" ]]; then
        echo "sandbox_snapshot: 无活跃沙箱" >&2
        return 1
    fi
    (cd "$_SANDBOX_DIR" && find . -not -path './.sandbox_*' | LC_ALL=C sort)
}

# 清理当前沙箱
sandbox_cleanup() {
    if [[ -n "$_SANDBOX_DIR" ]] && [[ -d "$_SANDBOX_DIR" ]]; then
        rm -rf "$_SANDBOX_DIR"
    fi
    _SANDBOX_DIR=""
    if [[ -n "$_SANDBOX_PREV_DIR" ]]; then
        cd "$_SANDBOX_PREV_DIR" 2>/dev/null || true
        _SANDBOX_PREV_DIR=""
    fi
}

# 清理所有注册过的沙箱（trap EXIT 使用）
sandbox_cleanup_all() {
    for dir in "${_SANDBOX_REGISTRY[@]}"; do
        if [[ -d "$dir" ]]; then
            rm -rf "$dir"
        fi
    done
    _SANDBOX_REGISTRY=()
    _SANDBOX_DIR=""
    if [[ -n "$_SANDBOX_PREV_DIR" ]]; then
        cd "$_SANDBOX_PREV_DIR" 2>/dev/null || true
        _SANDBOX_PREV_DIR=""
    fi
}

# 获取沙箱路径
sandbox_path() {
    echo "$_SANDBOX_DIR"
}
