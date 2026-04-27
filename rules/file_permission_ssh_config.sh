#!/bin/bash
# SSH配置文件权限检查
# 检查sshd_config文件权限是否为600

FILE="/etc/ssh/sshd_config"
EXPECTED_PERM="600"

if [ ! -f "$FILE" ]; then
    echo "actual_value=SSH配置文件: 不存在"
    echo "expected_value=文件存在，权限为${EXPECTED_PERM}"
    exit 1
fi

PERMISSION=$(stat -c "%a" "$FILE" 2>/dev/null || stat -f "%Lp" "$FILE" 2>/dev/null)

echo "actual_value=SSH配置文件权限: ${PERMISSION}"
echo "expected_value=权限 = ${EXPECTED_PERM}"

if [ "$PERMISSION" = "$EXPECTED_PERM" ]; then
    exit 0
else
    exit 1
fi
