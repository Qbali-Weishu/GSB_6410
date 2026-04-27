#!/bin/bash
# SSH允许用户列表检查
# 检查是否配置了允许的SSH用户列表

SSH_CONFIG_FILE="${SSH_CONFIG:-/etc/ssh/sshd_config}"

ALLOW_USERS=""
ALLOW_GROUPS=""
FOUND_CONFIG=""

if [ -f "$SSH_CONFIG_FILE" ]; then
    CONFIG_LINE=$(grep -i "^[[:space:]]*AllowUsers" "$SSH_CONFIG_FILE" 2>/dev/null | tail -1)
    if [ -n "$CONFIG_LINE" ]; then
        ALLOW_USERS=$(echo "$CONFIG_LINE" | sed 's/^[[:space:]]*AllowUsers[[:space:]]*//i')
        FOUND_CONFIG="$SSH_CONFIG_FILE (AllowUsers)"
    fi
    
    if [ -z "$ALLOW_USERS" ]; then
        CONFIG_LINE=$(grep -i "^[[:space:]]*AllowGroups" "$SSH_CONFIG_FILE" 2>/dev/null | tail -1)
        if [ -n "$CONFIG_LINE" ]; then
            ALLOW_GROUPS=$(echo "$CONFIG_LINE" | sed 's/^[[:space:]]*AllowGroups[[:space:]]*//i')
            FOUND_CONFIG="$SSH_CONFIG_FILE (AllowGroups)"
        fi
    fi
    
    if [ -z "$ALLOW_USERS" ] && [ -z "$ALLOW_GROUPS" ]; then
        if grep -i "^[[:space:]]*DenyUsers" "$SSH_CONFIG_FILE" 2>/dev/null; then
            FOUND_CONFIG="$SSH_CONFIG_FILE (DenyUsers - 黑名单模式)"
        elif grep -i "^[[:space:]]*DenyGroups" "$SSH_CONFIG_FILE" 2>/dev/null; then
            FOUND_CONFIG="$SSH_CONFIG_FILE (DenyGroups - 黑名单模式)"
        fi
    fi
fi

if [ -n "$ALLOW_USERS" ]; then
    echo "actual_value=SSH允许用户列表: 已配置 AllowUsers = ${ALLOW_USERS} (配置: ${FOUND_CONFIG})"
    case "$STRICTNESS" in
        "low")
            echo "expected_value=已配置AllowUsers或AllowGroups (推荐, low严格度)"
            ;;
        "medium")
            echo "expected_value=已配置AllowUsers或AllowGroups (白名单模式)"
            ;;
        "high")
            echo "expected_value=已配置AllowUsers (严格白名单模式, high严格度)"
            ;;
    esac
    exit 0
elif [ -n "$ALLOW_GROUPS" ]; then
    echo "actual_value=SSH允许用户列表: 已配置 AllowGroups = ${ALLOW_GROUPS} (配置: ${FOUND_CONFIG})"
    case "$STRICTNESS" in
        "low")
            echo "expected_value=已配置AllowUsers或AllowGroups (推荐, low严格度)"
            ;;
        "medium")
            echo "expected_value=已配置AllowUsers或AllowGroups (白名单模式)"
            ;;
        "high")
            echo "expected_value=已配置AllowUsers (high严格度要求用户白名单，而非组白名单)"
            ;;
    esac
    if [ "$STRICTNESS" = "high" ]; then
        exit 1
    else
        exit 0
    fi
elif [ -n "$FOUND_CONFIG" ]; then
    echo "actual_value=SSH允许用户列表: 已配置 ${FOUND_CONFIG} (使用黑名单模式)"
    case "$STRICTNESS" in
        "low")
            echo "expected_value=已配置AllowUsers或AllowGroups (推荐白名单模式, low严格度允许黑名单)"
            ;;
        "medium")
            echo "expected_value=已配置AllowUsers或AllowGroups (白名单模式，medium严格度不推荐黑名单)"
            ;;
        "high")
            echo "expected_value=已配置AllowUsers (high严格度要求白名单模式)"
            ;;
    esac
    case "$STRICTNESS" in
        "high"|"medium")
            exit 1
            ;;
        *)
            exit 0
            ;;
    esac
else
    echo "actual_value=SSH允许用户列表: 未配置 (允许所有用户登录)"
    case "$STRICTNESS" in
        "low")
            echo "expected_value=建议配置AllowUsers或AllowGroups (low严格度)"
            ;;
        "medium")
            echo "expected_value=需配置AllowUsers或AllowGroups (白名单模式)"
            ;;
        "high")
            echo "expected_value=需配置AllowUsers (严格白名单模式, high严格度)"
            ;;
    esac
    exit 1
fi
