#!/bin/bash
# SSH配置文件权限检查
# 检查sshd_config文件权限是否为600

FILE="/etc/ssh/sshd_config"

if [ ! -f "$FILE" ]; then
    echo "SSH配置文件: 不存在"
    exit 1
fi

PERMISSION=$(stat -c "%a" "$FILE" 2>/dev/null || stat -f "%Lp" "$FILE" 2>/dev/null)

echo "SSH配置文件权限: ${PERMISSION}"

# 检查权限是否为600 (rw-------)
if [ "$PERMISSION" = "600" ]; then
    exit 0
else
    exit 1
fi
