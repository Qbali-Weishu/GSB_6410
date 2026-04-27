#!/bin/bash
# /etc/passwd文件权限检查
# 检查/etc/passwd文件权限是否为644

FILE="/etc/passwd"

if [ ! -f "$FILE" ]; then
    echo "/etc/passwd文件: 不存在"
    exit 1
fi

# 获取文件权限
PERMISSION=$(stat -c "%a" "$FILE" 2>/dev/null || stat -f "%Lp" "$FILE" 2>/dev/null)

echo "/etc/passwd文件权限: ${PERMISSION}"

# 检查权限是否为644 (rw-r--r--)
if [ "$PERMISSION" = "644" ]; then
    exit 0
else
    exit 1
fi
