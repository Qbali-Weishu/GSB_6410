#!/bin/bash
# 密码最大有效期检查

case "$STRICTNESS" in
    "low")
        EXPECTED_MAX=180
        ;;
    "medium")
        EXPECTED_MAX=90
        ;;
    "high")
        EXPECTED_MAX=30
        ;;
    *)
        EXPECTED_MAX=90
        ;;
esac

PASS_MAX_DAYS=99999
FOUND_CONFIG=""

if [ -f "/etc/login.defs" ]; then
    CONFIG_LINE=$(grep -i "^PASS_MAX_DAYS" /etc/login.defs 2>/dev/null | tail -1)
    if [ -n "$CONFIG_LINE" ]; then
        PASS_MAX_DAYS=$(echo "$CONFIG_LINE" | awk '{print $2}')
        FOUND_CONFIG="/etc/login.defs (PASS_MAX_DAYS)"
    fi
fi

if [ "$PASS_MAX_DAYS" -eq 99999 ]; then
    echo "actual_value=密码最大有效期: ${PASS_MAX_DAYS}天 (永不过期) (配置: ${FOUND_CONFIG:-默认})"
else
    echo "actual_value=密码最大有效期: ${PASS_MAX_DAYS}天 (配置: ${FOUND_CONFIG})"
fi

echo "expected_value=PASS_MAX_DAYS <= ${EXPECTED_MAX}天"

if [ "$PASS_MAX_DAYS" -eq 99999 ]; then
    exit 1
fi

if [ "$PASS_MAX_DAYS" -le "$EXPECTED_MAX" ]; then
    exit 0
else
    exit 1
fi
