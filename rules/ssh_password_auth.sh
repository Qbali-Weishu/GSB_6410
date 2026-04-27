#!/bin/bash
# SSH密码认证检查
# 检查是否启用密码认证（等保通常要求禁用，使用密钥认证）

SSH_CONFIG="/etc/ssh/sshd_config"

PASSWORD_AUTH=""

if [ -f "$SSH_CONFIG" ]; then
    PASSWORD_AUTH=$(grep -i "^[[:space:]]*PasswordAuthentication" "$SSH_CONFIG" 2>/dev/null | awk '{print $2}' | tail -1)
fi

if [ -z "$PASSWORD_AUTH" ]; then
    echo "SSH密码认证: 未配置 (默认启用)"
    PASSWORD_AUTH="yes"
else
    echo "SSH密码认证: ${PASSWORD_AUTH}"
fi

# 安全配置应为no（禁用密码认证）
if [ "$PASSWORD_AUTH" = "no" ]; then
    exit 0
else
    exit 1
fi
