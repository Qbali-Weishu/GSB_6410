#!/bin/bash
# SSH允许用户列表检查
# 检查是否配置了允许的SSH用户列表

SSH_CONFIG="/etc/ssh/sshd_config"

ALLOW_USERS=""
ALLOW_GROUPS=""
FOUND_CONFIG=""

if [ -f "$SSH_CONFIG" ]; then
    CONFIG_LINE=$(grep -i "^[[:space:]]*AllowUsers" "$SSH_CONFIG" 2>/dev/null | tail -1)
    if [ -n "$CONFIG_LINE" ]; then
        ALLOW_USERS=$(echo "$CONFIG_LINE" | sed 's/^[[:space:]]*AllowUsers[[:space:]]*//i')
        FOUND_CONFIG="$SSH_CONFIG (AllowUsers)"
    fi
    
    if [ -z "$ALLOW_USERS" ]; then
        CONFIG_LINE=$(grep -i "^[[:space:]]*AllowGroups" "$SSH_CONFIG" 2>/dev/null | tail -1)
        if [ -n "$CONFIG_LINE" ]; then
            ALLOW_GROUPS=$(echo "$CONFIG_LINE" | sed 's/^[[:space:]]*AllowGroups[[:space:]]*//i')
            FOUND_CONFIG="$SSH_CONFIG (AllowGroups)"
        fi
    fi
    
    if [ -z "$ALLOW_USERS" ] && [ -z "$ALLOW_GROUPS" ]; then
        if grep -i "^[[:space:]]*DenyUsers" "$SSH_CONFIG" 2>/dev/null; then
            FOUND_CONFIG="$SSH_CONFIG (DenyUsers)"
        elif grep -i "^[[:space:]]*DenyGroups" "$SSH_CONFIG" 2>/dev/null; then
            FOUND_CONFIG="$SSH_CONFIG (DenyGroups)"
        fi
    fi
fi

if [ -n "$ALLOW_USERS" ]; then
    echo "actual_value=SSH允许用户列表: 已配置 AllowUsers = ${ALLOW_USERS} (配置: ${FOUND_CONFIG})"
    echo "expected_value=已配置 AllowUsers 或 AllowGroups"
    exit 0
elif [ -n "$ALLOW_GROUPS" ]; then
    echo "actual_value=SSH允许用户列表: 已配置 AllowGroups = ${ALLOW_GROUPS} (配置: ${FOUND_CONFIG})"
    echo "expected_value=已配置 AllowUsers 或 AllowGroups"
    exit 0
elif [ -n "$FOUND_CONFIG" ]; then
    echo "actual_value=SSH允许用户列表: 已配置 ${FOUND_CONFIG} (使用黑名单模式)"
    echo "expected_value=已配置 AllowUsers 或 AllowGroups (推荐白名单模式)"
    case "$STRICTNESS" in
        "high")
            exit 1
            ;;
        *)
            exit 0
            ;;
    esac
else
    echo "actual_value=SSH允许用户列表: 未配置 (允许所有用户登录)"
    echo "expected_value=已配置 AllowUsers 或 AllowGroups"
    exit 1
fi
