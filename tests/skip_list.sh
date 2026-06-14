#!/usr/bin/env bash
# skip_list.sh — 不可测目录的 SKIP 原因映射
# 这些目录需要 root、网络、外部服务或纯文档，无法在自检框架中安全测试

declare -A SKIP_REASONS=(
    ["0x07-networking_basics"]="需要网络接口和 sudo"
    ["0x08-networking_basics_2"]="修改 /etc/hosts，需要 root"
    ["0x09-web_infrastructure_design"]="纯设计文档，无可执行脚本"
    ["0x0A-ssh"]="需要 SSH 密钥和远程服务器"
    ["0x0B-web_server"]="安装/配置 Nginx，需要 root"
    ["0x0C-web_stack_debugging_0"]="需要 Apache 服务和 root"
    ["0x0D-configuration_management"]="需要 Puppet 环境"
    ["0x0E-web_stack_debugging_1"]="修改 Nginx 配置，需要 root"
    ["0x0F-load_balancer"]="安装 HAProxy，需要 root + 多服务器"
    ["0x10-https_ssl"]="SSL 证书 + HAProxy，需要 root"
    ["0x12-web_stack_debugging_2"]="修改系统服务配置，需要 root"
    ["0x13-firewall"]="启用 UFW 防火墙，需要 root，可能锁定 SSH"
    ["0x14-mysql"]="需要 MySQL 服务和凭据"
    ["0x15-api"]="需要 Python requests 模块和外部 API 访问"
    ["0x16-api_advanced"]="需要 Python requests 模块和 Reddit API 访问"
    ["0x17-web_stack_debugging_3"]="需要 Puppet + strace 环境"
    ["0x18-webstack_monitoring"]="需要 Datadog 等外部监控服务"
    ["0x19-postmortem"]="纯文档，无可执行脚本"
    ["0x1A-application_server"]="Nginx + Flask + Gunicorn 配置，需要 root"
    ["0x1B-web_stack_debugging_4"]="Puppet + Nginx，需要 root"
    ["command_line_for_the_win"]="纯截图/文档"
)

# 检查某个目录是否在 SKIP 列表中
# 用法: is_skipped <dir_name>
# 返回: 0=在列表中 1=不在
is_skipped() {
    local dir_name="$1"
    [[ -n "${SKIP_REASONS[$dir_name]:-}" ]]
}

# 获取 SKIP 原因
get_skip_reason() {
    local dir_name="$1"
    echo "${SKIP_REASONS[$dir_name]:-}"
}
