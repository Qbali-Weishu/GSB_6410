#!/bin/bash
# SSH X11转发检查
# 检查是否禁用X11转发

SSH_CONFIG="/etc/ssh/sshd_config"

X11_FORWARDING=""

if [ -f "$SSH_CONFIG" ]; then
    X11_FORWARDING=$(grep -i "^[[:space:]]*X11Forwarding" "$SSH_CONFIG" 2>/dev/null | awk '{print $2}' | tail -1)
fi

if [ -z "$X11_FORWARDING" ]; then
    echo "SSH X11转发: 未配置 (默认禁用)"
    X11_FORWARDING="no"
else
    echo "SSH X11转发: ${X11_FORWARDING}"
fi

# 安全配置应为no（禁用X11转发）
if [ "$X11_FORWARDING" = "no" ]; then
    exit 0
else
    exit 1
fi
