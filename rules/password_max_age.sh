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

LOGIN_DEFS_FILE="${LOGIN_DEFS:-/etc/login.defs}"

PASS_MAX_DAYS=99999

if [ -f "$LOGIN_DEFS_FILE" ]; then
    CONFIG_LINE=$(grep -i "^[[:space:]]*PASS_MAX_DAYS" "$LOGIN_DEFS_FILE" 2>/dev/null | tail -1)
    if [ -n "$CONFIG_LINE" ]; then
        PASS_MAX_DAYS=$(echo "$CONFIG_LINE" | awk '{print $2}')
    fi
fi

if [ "$PASS_MAX_DAYS" -eq 99999 ]; then
    echo "actual_value=密码最大有效期: ${PASS_MAX_DAYS}天 (永不过期)"
else
    echo "actual_value=密码最大有效期: ${PASS_MAX_DAYS}天"
fi

case "$STRICTNESS" in
    "low")
        echo "expected_value=PASS_MAX_DAYS <= ${EXPECTED_MAX}天 (low严格度)"
        ;;
    "medium")
        echo "expected_value=PASS_MAX_DAYS <= ${EXPECTED_MAX}天"
        ;;
    "high")
        echo "expected_value=PASS_MAX_DAYS <= ${EXPECTED_MAX}天 (high严格度)"
        ;;
esac

if [ "$PASS_MAX_DAYS" -eq 99999 ]; then
    exit 1
fi

if [ "$PASS_MAX_DAYS" -le "$EXPECTED_MAX" ]; then
    exit 0
else
    exit 1
fi
