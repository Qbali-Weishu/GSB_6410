#!/bin/bash
# 防火墙开放端口检查
# 检查开放的端口是否符合安全基线

case "$STRICTNESS" in
    "low")
        ALLOWED_PORTS="22,80,443"
        MAX_OPEN_PORTS=20
        ;;
    "medium")
        ALLOWED_PORTS="22,80,443"
        MAX_OPEN_PORTS=10
        ;;
    "high")
        ALLOWED_PORTS="22"
        MAX_OPEN_PORTS=5
        ;;
    *)
        ALLOWED_PORTS="22,80,443"
        MAX_OPEN_PORTS=10
        ;;
esac

OPEN_PORTS=""
OPEN_PORTS_COUNT=0
UNAUTHORIZED_PORTS=""
FIREWALL_TYPE=""

# 检查firewalld开放端口
if command -v firewall-cmd >/dev/null 2>&1 && firewall-cmd --state >/dev/null 2>&1; then
    FIREWALL_TYPE="firewalld"
    ZONE=$(firewall-cmd --get-default-zone 2>/dev/null)
    SERVICES=$(firewall-cmd --zone="$ZONE" --list-services 2>/dev/null)
    PORTS=$(firewall-cmd --zone="$ZONE" --list-ports 2>/dev/null)
    
    OPEN_PORTS="Services: $SERVICES; Ports: $PORTS"
    OPEN_PORTS_COUNT=$(echo "$PORTS" | tr ' ' '\n' | grep -v '^$' | wc -l)
    OPEN_PORTS_COUNT=$(expr $OPEN_PORTS_COUNT + $(echo "$SERVICES" | tr ' ' '\n' | grep -v '^$' | wc -l))

# 检查iptables开放端口
elif command -v iptables >/dev/null 2>&1; then
    FIREWALL_TYPE="iptables"
    # 获取ACCEPT规则中的端口
    ACCEPT_RULES=$(iptables -L INPUT -n -v 2>/dev/null | grep "ACCEPT" | grep -E "dpt:|spt:")
    if [ -n "$ACCEPT_RULES" ]; then
        OPEN_PORTS="$ACCEPT_RULES"
        OPEN_PORTS_COUNT=$(echo "$ACCEPT_RULES" | wc -l)
    else
        OPEN_PORTS="未检测到明确的端口开放规则"
        OPEN_PORTS_COUNT=0
    fi

# 检查ufw开放端口
elif command -v ufw >/dev/null 2>&1; then
    FIREWALL_TYPE="ufw"
    UFW_STATUS=$(ufw status numbered 2>/dev/null)
    if echo "$UFW_STATUS" | grep -q "Status: active"; then
        OPEN_PORTS="$UFW_STATUS"
        OPEN_PORTS_COUNT=$(echo "$UFW_STATUS" | grep -E "^ *[0-9]+" | wc -l)
    else
        OPEN_PORTS="UFW未启用"
        OPEN_PORTS_COUNT=0
    fi
else
    FIREWALL_TYPE="未检测到"
    OPEN_PORTS="未检测到防火墙配置"
    OPEN_PORTS_COUNT=999
fi

# 构建输出
echo "actual_value=防火墙开放端口: ${FIREWALL_TYPE} - 开放${OPEN_PORTS_COUNT}个服务/端口 (${OPEN_PORTS})"

case "$STRICTNESS" in
    "low")
        echo "expected_value=开放端口数 <= ${MAX_OPEN_PORTS} (允许: ${ALLOWED_PORTS})"
        ;;
    "medium")
        echo "expected_value=开放端口数 <= ${MAX_OPEN_PORTS} (仅限必需: ${ALLOWED_PORTS})"
        ;;
    "high")
        echo "expected_value=开放端口数 <= ${MAX_OPEN_PORTS} (高度限制: ${ALLOWED_PORTS})"
        ;;
esac

# 判断
if [ "$OPEN_PORTS_COUNT" -le "$MAX_OPEN_PORTS" ]; then
    exit 0
else
    exit 1
fi
