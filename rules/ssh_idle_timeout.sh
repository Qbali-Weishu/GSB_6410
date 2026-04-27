#!/bin/bash
# SSH空闲超时检查
# 检查SSH空闲超时设置

case "$STRICTNESS" in
    "low")
        EXPECTED_TIMEOUT=1800
        ;;
    "medium")
        EXPECTED_TIMEOUT=900
        ;;
    "high")
        EXPECTED_TIMEOUT=300
        ;;
    *)
        EXPECTED_TIMEOUT=900
        ;;
esac

SSH_CONFIG="/etc/ssh/sshd_config"

CLIENT_ALIVE_INTERVAL=0
CLIENT_ALIVE_COUNT_MAX=3
FOUND_CONFIG=""

if [ -f "$SSH_CONFIG" ]; then
    CONFIG_LINE=$(grep -i "^[[:space:]]*ClientAliveInterval" "$SSH_CONFIG" 2>/dev/null | tail -1)
    if [ -n "$CONFIG_LINE" ]; then
        CLIENT_ALIVE_INTERVAL=$(echo "$CONFIG_LINE" | awk '{print $2}')
        FOUND_CONFIG="$SSH_CONFIG"
    fi
    
    CONFIG_LINE=$(grep -i "^[[:space:]]*ClientAliveCountMax" "$SSH_CONFIG" 2>/dev/null | tail -1)
    if [ -n "$CONFIG_LINE" ]; then
        CLIENT_ALIVE_COUNT_MAX=$(echo "$CONFIG_LINE" | awk '{print $2}')
    fi
fi

TOTAL_TIMEOUT=$(expr $CLIENT_ALIVE_INTERVAL \* $CLIENT_ALIVE_COUNT_MAX 2>/dev/null)

if [ -z "$TOTAL_TIMEOUT" ] || [ "$TOTAL_TIMEOUT" -eq 0 ]; then
    TOTAL_TIMEOUT=0
    echo "actual_value=SSH空闲超时: 未配置 (无超时)"
    echo "expected_value=总超时 <= ${EXPECTED_TIMEOUT}秒"
    exit 1
fi

EXPECTED_MIN=$(expr $EXPECTED_TIMEOUT / 60 2>/dev/null || echo "$EXPECTED_TIMEOUT")
TOTAL_MIN=$(expr $TOTAL_TIMEOUT / 60 2>/dev/null || echo "$TOTAL_TIMEOUT")

echo "actual_value=SSH空闲超时: ClientAliveInterval=${CLIENT_ALIVE_INTERVAL}秒, ClientAliveCountMax=${CLIENT_ALIVE_COUNT_MAX}, 总超时=${TOTAL_TIMEOUT}秒 (${TOTAL_MIN}分钟) (配置: ${FOUND_CONFIG})"
echo "expected_value=总超时 <= ${EXPECTED_TIMEOUT}秒 (${EXPECTED_MIN}分钟)"

if [ "$TOTAL_TIMEOUT" -le "$EXPECTED_TIMEOUT" ]; then
    exit 0
else
    exit 1
fi
