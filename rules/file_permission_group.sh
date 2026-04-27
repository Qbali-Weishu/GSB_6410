#!/bin/bash
# /etc/group文件权限检查
# 检查/etc/group文件权限是否为644

FILE="/etc/group"

if [ ! -f "$FILE" ]; then
    echo "/etc/group文件: 不存在"
    exit 1
fi

PERMISSION=$(stat -c "%a" "$FILE" 2>/dev/null || stat -f "%Lp" "$FILE" 2>/dev/null)

echo "/etc/group文件权限: ${PERMISSION}"

if [ "$PERMISSION" = "644" ]; then
    exit 0
else
    exit 1
fi
