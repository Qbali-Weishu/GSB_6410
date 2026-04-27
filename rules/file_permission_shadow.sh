#!/bin/bash
# /etc/shadow文件权限检查
# 检查/etc/shadow文件权限是否为000或400

FILE="/etc/shadow"

if [ ! -f "$FILE" ]; then
    echo "/etc/shadow文件: 不存在"
    exit 1
fi

PERMISSION=$(stat -c "%a" "$FILE" 2>/dev/null || stat -f "%Lp" "$FILE" 2>/dev/null)

echo "/etc/shadow文件权限: ${PERMISSION}"

# 根据严格程度检查
# low: <= 400
# medium/high: 000
case "$STRICTNESS" in
    "low")
        if [ "$PERMISSION" -le 400 ]; then
            exit 0
        else
            exit 1
        fi
        ;;
    *)
        # medium 和 high 要求 000
        if [ "$PERMISSION" = "000" ] || [ "$PERMISSION" = "0" ] || [ "$PERMISSION" = "400" ]; then
            exit 0
        else
            exit 1
        fi
        ;;
esac
