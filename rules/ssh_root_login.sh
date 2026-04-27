#!/bin/bash
# SSH根用户登录检查
# 检查是否允许root用户直接SSH登录

SSH_CONFIG="/etc/ssh/sshd_config"

PERMIT_ROOT_LOGIN=""

if [ -f "$SSH_CONFIG" ]; then
    CONFIG_LINE=$(grep -i "^[[:space:]]*PermitRootLogin" "$SSH_CONFIG" 2>/dev/null | tail -1)
    if [ -n "$CONFIG_LINE" ]; then
        PERMIT_ROOT_LOGIN=$(echo "$CONFIG_LINE" | awk '{print $2}')
    fi
fi

if [ -z "$PERMIT_ROOT_LOGIN" ]; then
    PERMIT_ROOT_LOGIN="yes"
    echo "actual_value=SSH根用户登录: 未配置 (默认允许) (配置: ${SSH_CONFIG})"
else
    echo "actual_value=SSH根用户登录: ${PERMIT_ROOT_LOGIN} (配置: ${SSH_CONFIG})"
fi

case "$STRICTNESS" in
    "low")
        echo "expected_value=PermitRootLogin = no 或 prohibit-password"
        ;;
    "medium")
        echo "expected_value=PermitRootLogin = no"
        ;;
    "high")
        echo "expected_value=PermitRootLogin = no"
        ;;
    *)
        echo "expected_value=PermitRootLogin = no"
        ;;
esac

case "$PERMIT_ROOT_LOGIN" in
    "no")
        exit 0
        ;;
    "prohibit-password"|"without-password"|"forced-commands-only")
        if [ "$STRICTNESS" = "low" ]; then
            exit 0
        else
            exit 1
        fi
        ;;
    *)
        exit 1
        ;;
esac
