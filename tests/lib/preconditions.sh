#!/usr/bin/env bash
# preconditions.sh — 通用前置条件工厂
# 在沙箱中创建练习脚本所需的测试数据
# 依赖: sandbox.sh

# 创建 hello 文件（权限题标配前置）
make_hello_file() {
    local dir="${1:-.}"
    touch "$dir/hello"
}

# 创建 olleh 文件（权限参考对）
make_olleh_file() {
    local dir="${1:-.}"
    touch "$dir/olleh"
}

# 创建 hello + olleh 参考对（用于 mirror_permissions 等）
make_olleh_and_hello() {
    local dir="${1:-.}"
    touch "$dir/hello"
    touch "$dir/olleh"
}

# 创建 symlink _hello → hello
make_hello_symlink() {
    local dir="${1:-.}"
    touch "$dir/hello"
    ln -sf hello "$dir/_hello"
}

# 创建 iacta 文件（重定向题用）
make_iacta_file() {
    local dir="${1:-.}"
    cat > "$dir/iacta" << 'IACTA_EOF'
Holberton School is cool
Second line for testing
Third line of the file
Fourth line here
Fifth and last line
IACTA_EOF
}

# 创建 HTML 文件（copy_html 题用）
make_html_files() {
    local dir="${1:-.}"
    touch "$dir/index.html"
    touch "$dir/about.html"
    touch "$dir/contact.html"
    touch "$dir/not_html.txt"
}

# 创建 emacs 备份文件（clean_emacs 题用）
make_emacs_backups() {
    local dir="${1:-.}"
    touch "$dir/file1.txt~"
    touch "$dir/file2.sh~"
    touch "$dir/important.c~"
    touch "$dir/normal.txt"
}

# 创建大写开头的文件（lets_move 题用）
make_uppercase_files() {
    local dir="${1:-.}"
    touch "$dir/Hello"
    touch "$dir/World"
    touch "$dir/lowercase"
}

# 创建 .js 文件（no_more_js 题用）
make_js_files() {
    local dir="${1:-.}"
    touch "$dir/app.js"
    touch "$dir/lib.js"
    mkdir -p "$dir/sub"
    touch "$dir/sub/deep.js"
    touch "$dir/keep.txt"
}

# 创建 /tmp/holberton 相关前置（movethatfile / firstdelete 题用）
make_tmp_betty() {
    touch /tmp/betty
    mkdir -p /tmp/holberton
}

# 创建 passwd 格式的测试桩文件
make_passwd_stub() {
    local dir="${1:-.}"
    cat > "$dir/passwd_stub" << 'PASSWD_EOF'
root:x:0:0:root:/root:/bin/bash
daemon:x:1:1:daemon:/usr/sbin:/usr/sbin/nologin
betty:x:1000:1000:Betty Holberton:/home/betty:/bin/bash
nobody:x:65534:65534:nobody:/nonexistent:/usr/sbin/nologin
PASSWD_EOF
}

# 创建 Apache 日志格式的测试桩文件
make_apache_log_stub() {
    local dir="${1:-.}"
    cat > "$dir/apache-access.log" << 'APACHE_EOF'
IP1 - - [01/Jan/2020:00:00:01] "GET /index.html HTTP/1.1" 200 1234
IP2 - - [01/Jan/2020:00:00:02] "GET /about.html HTTP/1.1" 404 567
IP1 - - [01/Jan/2020:00:00:03] "POST /api HTTP/1.1" 200 890
IP3 - - [01/Jan/2020:00:00:04] "GET /index.html HTTP/1.1" 200 1234
IP1 - - [01/Jan/2020:00:00:05] "GET /about.html HTTP/1.1" 200 567
IP2 - - [01/Jan/2020:00:00:06] "GET /index.html HTTP/1.1" 301 0
APACHE_EOF
}

# 创建 holbertonschool 文件（to_file_or_not_to_file 题用）
make_holbertonschool_file() {
    local dir="${1:-.}"
    echo "Holberton School is cool!" > "$dir/holbertonschool"
}

# 创建空的 holbertonschool 文件
make_empty_holbertonschool() {
    local dir="${1:-.}"
    touch "$dir/holbertonschool"
}

# 创建带数字前缀的文件（for_ls 题用）
make_numbered_files() {
    local dir="${1:-.}"
    touch "$dir/0-hello"
    touch "$dir/1-world"
    touch "$dir/2-test"
    touch "$dir/3-foo"
}
