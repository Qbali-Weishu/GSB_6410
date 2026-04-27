#!/bin/bash
# SSH X11转发检查
# 检查是否禁用X11转发

SSH_CONFIG_FILE="${SSH_CONFIG:-/etc/ssh/sshd_config}"

X11_FORWARDING=""

if [ -f "$SSH_CONFIG_FILE" ]; then
    CONFIG_LINE=$(grep -i "^[[:space:]]*X11Forwarding" "$SSH_CONFIG_FILE" 2>/dev/null | tail -1)
    if [ -n "$CONFIG_LINE" ]; then
        X11_FORWARDING=$(echo "$CONFIG_LINE" | awk '{print $2}')
    fi
fi

if [ -z "$X11_FORWARDING" ]; then
    X11_FORWARDING="no"
    echo "actual_value=SSH X11转发: 未配置 (默认禁用)"
else
    echo "actual_value=SSH X11转发: ${X11_FORWARDING} (配置: ${SSH_CONFIG_FILE})"
fi

case "$STRICTNESS" in
    "low")
        echo "expected_value=X11Forwarding = no (low严格度)"
        ;;
    "medium")
        echo "expected_value=X11Forwarding = no"
        ;;
    "high")
        echo "expected_value=X11Forwarding = no (high严格度)"
        ;;
esac

if [ "$X11_FORWARDING" = "no" ]; then
    exit 0
else
    exit 1
fi
