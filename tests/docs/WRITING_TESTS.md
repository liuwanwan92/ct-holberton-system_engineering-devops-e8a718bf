# 新增测试指南

## 快速开始

添加一个新练习脚本的测试只需 4 步：

```bash
# 1. 创建沙箱
sandbox_create "my_test"

# 2. 准备前置条件
touch hello   # 或使用 make_hello_file

# 3. 运行脚本
run_script "0x01-shell_permissions/5-execute"

# 4. 验证结果
assert_exit 0 "exit code = 0"
assert_permissions "hello" "744" "owner got execute"

# 5. 清理
sandbox_cleanup
```

## 选择执行模式

### 纯输出脚本（最常见）

```bash
run_script "0x00-shell_basics/0-current_working_directory"
assert_output_eq "/some/path" "stdout matches"
```

### 需要 stdin 输入的脚本

```bash
run_script_with_stdin "0x02-shell_redirections/13-unique" "apple
banana
apple
date"
assert_output_contains "date" "date is unique"
```

### 需要环境变量的脚本

```bash
run_script_env "0x03-shell_variables/8-true_knowledge" "TRUEKNOWLEDGE=42"
assert_output_eq "170" "128 + 42 = 170"
```

### 设置变量/alias 的脚本

```bash
run_script_sourced "0x03-shell_variables/0-alias"
# RUN_STDOUT 包含 alias 和 declare 输出
```

### Ruby 脚本

```bash
run_ruby_script "0x06-regular_expressions/6-phone_number.rb" "4155049898"
assert_output_eq "4155049898" "matches 10 digits"
```

## 常用断言速查

### 输出断言

| 函数 | 用途 |
|------|------|
| `assert_output_eq "expected" "desc"` | stdout 精确匹配 |
| `assert_output_contains "sub" "desc"` | stdout 包含子串 |
| `assert_output_matches "regex" "desc"` | stdout 匹配正则 |
| `assert_exit 0 "desc"` | exit code 匹配 |
| `assert_no_stderr "desc"` | stderr 为空 |

### 文件系统断言

| 函数 | 用途 |
|------|------|
| `assert_file_exists "path" "desc"` | 文件存在 |
| `assert_file_not_exists "path" "desc"` | 文件不存在 |
| `assert_dir_exists "path" "desc"` | 目录存在 |
| `assert_file_content "path" "content" "desc"` | 文件内容匹配 |
| `assert_permissions "path" "755" "desc"` | 权限匹配 |
| `assert_symlink "path" "target" "desc"` | 符号链接正确 |
| `assert_file_empty "path" "desc"` | 文件为空 |

### 幂等性断言

```bash
# 先运行一次
run_script "0x00-shell_basics/17-tree"
# 然后检查幂等性（自动再运行一次并比较）
assert_idempotent "0x00-shell_basics/17-tree" "mkdir -p is idempotent"
```

### 跳过测试

```bash
skip "test description" "reason for skipping"
```

## 前置条件工厂

使用 `lib/preconditions.sh` 中的工厂函数快速创建测试数据：

```bash
make_hello_file           # 创建 hello 文件
make_iacta_file           # 创建 iacta 文件（5 行测试数据）
make_html_files           # 创建 HTML 文件
make_emacs_backups        # 创建 *~ 文件
make_js_files             # 创建 .js 文件
make_apache_log_stub      # 创建 apache-access.log
make_passwd_stub          # 创建 passwd 格式文件
```

## 常见陷阱

### 1. CWD 依赖
练习脚本经常使用相对路径。确保在沙箱中运行：
```bash
sandbox_create "test"    # 自动 cd 到沙箱
# ... 测试 ...
sandbox_cleanup          # 恢复原目录
```

### 2. CRLF 行尾
框架自动处理 CRLF。如果你直接 `source` 仓库脚本，用 `crlf_prepare` 先剥离。

### 3. 环境变量
脚本依赖 `$TRUEKNOWLEDGE` 等变量时，用 `run_script_env` 注入。

### 4. 危险脚本
`alias ls="rm *"` 等脚本只在 subshell 中 source，不会影响测试框架。

### 5. 平台兼容
- MSYS2/Windows 下符号链接可能不支持 → `_platform_supports_symlinks`
- MSYS2/Windows 下 chmod 可能无效 → `_platform_supports_chmod`
- 某些命令不存在 → `command -v tool &>/dev/null`

## 完整测试函数模板

```bash
test_N_script_name() {
    # 前置检查
    if ! command -v some_tool &>/dev/null; then
        skip "[$LABEL] N-script_name: some_tool 不可用"
        return
    fi

    # 创建沙箱
    sandbox_create "test_N"

    # 准备前置条件
    make_hello_file

    # 第一次运行
    run_script "$SUITE_DIR/N-script_name"
    assert_exit 0 "[$LABEL] N-script_name: exit 0"
    assert_output_eq "expected" "[$LABEL] N-script_name: correct output"

    # 验证副作用
    assert_file_exists "hello" "[$LABEL] N-script_name: file created"

    # 幂等性检查
    assert_idempotent "$SUITE_DIR/N-script_name" "[$LABEL] N-script_name: idempotent"

    # 清理
    sandbox_cleanup
}
```
