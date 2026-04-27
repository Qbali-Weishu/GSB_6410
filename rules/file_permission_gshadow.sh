#!/bin/bash
# /etc/gshadow文件权限检查
# 检查/etc/gshadow文件权限是否为000或400

FILE="/etc/gshadow"

if [ ! -f "$FILE" ]; then
    echo "actual_value=/etc/gshadow文件: 不存在"
    echo "expected_value=文件存在"
    exit 1
fi

PERMISSION=$(stat -c "%a" "$FILE" 2>/dev/null || stat -f "%Lp" "$FILE" 2>/dev/null)

case "$STRICTNESS" in
    "low")
        echo "actual_value=/etc/gshadow文件权限: ${PERMISSION}"
        echo "expected_value=权限 <= 400"
        if [ "$PERMISSION" -le 400 ] 2>/dev/null; then
            exit 0
        else
            exit 1
        fi
        ;;
    "medium"|"high"|*)
        echo "actual_value=/etc/gshadow文件权限: ${PERMISSION}"
        echo "expected_value=权限 = 000 或 400"
        if [ "$PERMISSION" = "000" ] || [ "$PERMISSION" = "0" ] || [ "$PERMISSION" = "400" ]; then
            exit 0
        else
            exit 1
        fi
        ;;
esac
