#!/bin/bash
# SSH密码认证检查
# 检查是否启用密码认证（等保通常要求禁用，使用密钥认证）

SSH_CONFIG="/etc/ssh/sshd_config"

PASSWORD_AUTH=""

if [ -f "$SSH_CONFIG" ]; then
    CONFIG_LINE=$(grep -i "^[[:space:]]*PasswordAuthentication" "$SSH_CONFIG" 2>/dev/null | tail -1)
    if [ -n "$CONFIG_LINE" ]; then
        PASSWORD_AUTH=$(echo "$CONFIG_LINE" | awk '{print $2}')
    fi
fi

if [ -z "$PASSWORD_AUTH" ]; then
    PASSWORD_AUTH="yes"
    echo "actual_value=SSH密码认证: 未配置 (默认启用) (配置: ${SSH_CONFIG})"
else
    echo "actual_value=SSH密码认证: ${PASSWORD_AUTH} (配置: ${SSH_CONFIG})"
fi

case "$STRICTNESS" in
    "low")
        echo "expected_value=PasswordAuthentication = no (推荐)"
        ;;
    "medium")
        echo "expected_value=PasswordAuthentication = no"
        ;;
    "high")
        echo "expected_value=PasswordAuthentication = no"
        ;;
    *)
        echo "expected_value=PasswordAuthentication = no"
        ;;
esac

if [ "$PASSWORD_AUTH" = "no" ]; then
    exit 0
else
    exit 1
fi
