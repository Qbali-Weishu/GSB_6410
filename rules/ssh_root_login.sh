#!/bin/bash
# SSH根用户登录检查
# 检查是否允许root用户直接SSH登录

SSH_CONFIG="/etc/ssh/sshd_config"

PERMIT_ROOT_LOGIN=""

if [ -f "$SSH_CONFIG" ]; then
    # 读取配置，忽略注释行
    PERMIT_ROOT_LOGIN=$(grep -i "^[[:space:]]*PermitRootLogin" "$SSH_CONFIG" 2>/dev/null | awk '{print $2}' | tail -1)
fi

if [ -z "$PERMIT_ROOT_LOGIN" ]; then
    echo "SSH根用户登录: 未配置 (默认允许)"
    PERMIT_ROOT_LOGIN="yes"
else
    echo "SSH根用户登录: ${PERMIT_ROOT_LOGIN}"
fi

# 检查是否安全
# 安全值: no 或 prohibit-password
case "$PERMIT_ROOT_LOGIN" in
    "no")
        exit 0
        ;;
    "prohibit-password"|"without-password"|"forced-commands-only")
        # 根据严格程度判断
        if [ "$STRICTNESS" = "high" ]; then
            # 高严格度要求完全禁止
            exit 1
        else
            exit 0
        fi
        ;;
    *)
        exit 1
        ;;
esac
