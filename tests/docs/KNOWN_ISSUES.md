# 已发现脚本问题清单

本文档记录自检框架发现的练习脚本问题，按严重度分类。

---

## 严重 (CRITICAL)

### 1. 递归 chown 可能破坏整个仓库
- **文件**: `0x01-shell_permissions/14-change_owner_and_group`
- **问题**: `chown -R betty:holberton ./` 递归修改当前目录下**所有文件**（包括 `.git/`）
- **风险**: 如果在仓库根目录运行，会修改所有文件属主，破坏 git 仓库
- **建议**: 改为 `chown -R betty:holberton /tmp/test_dir` 或限定目标路径

### 2. 危险 alias: ls="rm *"
- **文件**: `0x03-shell_variables_expansions/0-alias`
- **问题**: `alias ls="rm *"` 将 `ls` 映射为 `rm *`
- **风险**: 如果被 source 到父 shell，执行 `ls` 会删除当前目录所有文件
- **建议**: 使用无害的 alias，如 `alias ls="echo hello"`

### 3. 修改 /etc/hosts
- **文件**: `0x08-networking_basics_2/2-change_your_home_IP`
- **问题**: `cp -f hosts_tmp /etc/hosts` 覆盖系统 hosts 文件
- **风险**: 破坏 DNS 解析

---

## 高 (HIGH)

### 4. 非幂等 mkdir（无 -p）
- **文件**: `0x00-shell_basics/6-firstdirectory`
- **问题**: `mkdir /tmp/holberton` — 目录已存在时报错
- **建议**: 改为 `mkdir -p /tmp/holberton`

### 5. 非幂等 ln -s（无 -f）
- **文件**: `0x00-shell_basics/13-symbolic_link`
- **问题**: `ln -s /bin/ls __ls__` — 符号链接已存在时报错
- **建议**: 改为 `ln -sf /bin/ls __ls__`

### 6. 非幂等 mkdir -m（无 -p）
- **文件**: `0x01-shell_permissions/12-directory_permissions`
- **问题**: `mkdir -m 751 dir_holberton` — 目录已存在时报错
- **建议**: 改为 `mkdir -p -m 751 dir_holberton`

### 7. 文件自我追加（无限增长）
- **文件**: `0x02-shell_redirections/9-duplicate_last_line`
- **问题**: `tail -1 iacta >> iacta` — 每次运行文件增长一行
- **建议**: 如需幂等性，应先备份或使用临时文件

### 8. 通配符权限修改
- **文件**: `0x01-shell_permissions/11-directories_permissions`
- **问题**: `chmod a+X *` — 对 CWD 中所有条目修改权限
- **风险**: 如果在错误目录运行，影响范围不可控

### 9. 无限追加无大小限制
- **文件**: `0x05-processes_and_signals/manage_my_process`
- **问题**: `echo "I am alive!" >> /tmp/my_process` 每 2 秒追加，无日志轮转
- **风险**: 长时间运行会填满磁盘

### 10. sed -i 重复插入配置文件
- **文件**: `0x0B-web_server/4-not_found_page_404`, `0x0F-load_balancer/0-custom_http_response-header`
- **问题**: 使用行号 `sed -i` 插入配置，每次运行重复插入
- **风险**: 配置文件逐渐损坏

---

## 中 (MEDIUM)

### 11. 非幂等 mv（源文件消失）
- **文件**: `0x00-shell_basics/7-movethatfile`
- **问题**: `mv /tmp/betty /tmp/holberton` — 第一次运行后源文件消失，二次运行失败
- **建议**: 添加前置检查 `[[ -f /tmp/betty ]] && mv ...`

### 12. 非幂等 rm（文件已删除）
- **文件**: `0x00-shell_basics/8-firstdelete`
- **问题**: `rm /tmp/holberton/betty` — 文件已删除后运行失败
- **建议**: 改为 `rm -f /tmp/holberton/betty`

### 13. 非幂等 rmdir（目录已删除）
- **文件**: `0x00-shell_basics/9-firstdirdeletion`
- **问题**: `rmdir /tmp/holberton` — 目录已删除后运行失败
- **建议**: 改为 `rmdir /tmp/holberton 2>/dev/null || true`

### 14. 环境变量无验证
- **文件**: `0x03-shell_variables_expansions/8-true_knowledge` 等 8 个脚本
- **问题**: 使用 `$TRUEKNOWLEDGE`、`$DIVIDE` 等变量但不检查是否已设置
- **风险**: `$DIVIDE=0` 导致除零错误；未设置变量导致空字符串参与运算
- **建议**: 添加 `${VAR:?error message}` 或 `${VAR:-default}`

### 15. 密码暴露在进程列表中
- **文件**: `0x14-mysql/1-mysql_backup`
- **问题**: `mysqldump -u root -p"$1"` — 密码通过命令行参数传递，`ps` 可见
- **建议**: 使用 `MYSQL_PWD` 环境变量或 `.my.cnf` 配置

### 16. pkill 模式匹配可能误杀
- **文件**: `0x05-processes_and_signals/6-kill_me_now_made_easy`, `8-beheaded_process`
- **问题**: `pkill -f "4-to_infinity_and_beyond"` — 模式可能匹配不相关的进程
- **风险**: 如果其他进程的命令行恰好包含相同字符串，会被误杀

### 17. 竞态条件（restart 操作）
- **文件**: `0x05-processes_and_signals/101-manage_my_process`
- **问题**: restart 时先 kill 再立即 start，旧进程可能尚未完全退出
- **建议**: kill 后添加 `sleep 1` 或检查进程确实退出

---

## 低 (LOW)

### 18. CRLF 行尾
- **范围**: 仓库中**所有**文件
- **问题**: Windows CRLF 行尾导致 Linux 下 `#!/bin/bash^M: bad interpreter`
- **建议**: 添加 `.gitattributes` 文件：`* text=auto`

### 19. 硬编码 IP 地址
- **文件**: `0x0A-ssh/0-use_a_private_key`, `0x0F-load_balancer/1-install_load_balancer`
- **问题**: 硬编码 `35.229.54.225` 等已失效的 IP 地址
- **建议**: 使用环境变量或配置文件

### 20. while (true) 不必要的子 shell
- **文件**: `0x05-processes_and_signals/100-process_and_pid_file`, `manage_my_process`
- **问题**: `while (true)` — `true` 被包裹在子 shell 中，每次循环创建新进程
- **建议**: 改为 `while true`

### 21. 文件命名错误
- **文件**: `0x03-shell_variables_expansions/11-binary_to_decimalk`
- **问题**: 文件名末尾多余的 `k`，疑似误提交
- **建议**: 删除此文件

---

## 幂等性问题汇总

| 脚本 | 问题 | 修复建议 |
|------|------|---------|
| `6-firstdirectory` | `mkdir` 无 `-p` | `mkdir -p` |
| `7-movethatfile` | `mv` 源文件消失 | 前置检查 |
| `8-firstdelete` | `rm` 文件已删 | `rm -f` |
| `9-firstdirdeletion` | `rmdir` 目录已删 | `rmdir \|\| true` |
| `13-symbolic_link` | `ln -s` 无 `-f` | `ln -sf` |
| `12-directory_permissions` | `mkdir -m` 无 `-p` | `mkdir -p -m` |
| `9-duplicate_last_line` | `tail >>` 文件增长 | 使用临时文件 |
| `2-path` | PATH 重复追加 | 检查后再添加 |

## 安全性问题汇总

| 脚本 | 问题 | 风险等级 |
|------|------|---------|
| `14-change_owner_and_group` | 递归 chown ./ | CRITICAL |
| `0-alias` | alias ls="rm *" | CRITICAL |
| `1-mysql_backup` | 密码暴露 | HIGH |
| `6-kill_me_now_made_easy` | pkill 误杀 | MEDIUM |
