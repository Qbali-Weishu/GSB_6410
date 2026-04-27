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

# 检查login.defs中的PASS_MAX_DAYS
PASS_MAX_DAYS=99999
if [ -f "/etc/login.defs" ]; then
    PASS_MAX_DAYS=$(grep -i "^PASS_MAX_DAYS" /etc/login.defs 2>/dev/null | awk '{print $2}' || echo "99999")
fi

# 检查是否使用了默认值(99999表示永不过期)
if [ "$PASS_MAX_DAYS" -eq 99999 ]; then
    echo "密码最大有效期: 永不过期 (99999天)"
    exit 1
fi

echo "密码最大有效期: ${PASS_MAX_DAYS}天"

if [ "$PASS_MAX_DAYS" -le "$EXPECTED_MAX" ]; then
    exit 0
else
    exit 1
fi
