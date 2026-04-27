#!/bin/bash
# /etc/gshadow文件权限检查
# 检查/etc/gshadow文件权限是否为000或400

FILE="/etc/gshadow"

if [ ! -f "$FILE" ]; then
    echo "/etc/gshadow文件: 不存在"
    exit 1
fi

PERMISSION=$(stat -c "%a" "$FILE" 2>/dev/null || stat -f "%Lp" "$FILE" 2>/dev/null)

echo "/etc/gshadow文件权限: ${PERMISSION}"

case "$STRICTNESS" in
    "low")
        if [ "$PERMISSION" -le 400 ]; then
            exit 0
        else
            exit 1
        fi
        ;;
    *)
        if [ "$PERMISSION" = "000" ] || [ "$PERMISSION" = "0" ] || [ "$PERMISSION" = "400" ]; then
            exit 0
        else
            exit 1
        fi
        ;;
esac
