#!/bin/bash
# 防火墙默认策略检查
# 检查防火墙默认策略是否为拒绝

SECURE_POLICY=0
POLICY_INFO=""

# 检查firewalld默认策略
if command -v firewall-cmd >/dev/null 2>&1 && firewall-cmd --state >/dev/null 2>&1; then
    # 获取默认区域
    DEFAULT_ZONE=$(firewall-cmd --get-default-zone 2>/dev/null)
    # 检查默认区域的目标
    ZONE_TARGET=$(firewall-cmd --zone="$DEFAULT_ZONE" --list-all 2>/dev/null | grep "target:" | awk '{print $2}')
    
    if [ "$ZONE_TARGET" = "DROP" ] || [ "$ZONE_TARGET" = "REJECT" ]; then
        SECURE_POLICY=1
        POLICY_INFO="firewalld zone=${DEFAULT_ZONE} target=${ZONE_TARGET}"
    else
        POLICY_INFO="firewalld zone=${DEFAULT_ZONE} target=${ZONE_TARGET:-default}"
    fi
fi

# 检查iptables默认策略
if [ $SECURE_POLICY -eq 0 ] && command -v iptables >/dev/null 2>&1; then
    INPUT_POLICY=$(iptables -L INPUT -n 2>/dev/null | head -1 | grep -oP 'POLICY \K[A-Z]+')
    
    if [ "$INPUT_POLICY" = "DROP" ] || [ "$INPUT_POLICY" = "REJECT" ]; then
        SECURE_POLICY=1
        POLICY_INFO="iptables INPUT POLICY ${INPUT_POLICY}"
    elif [ -n "$INPUT_POLICY" ]; then
        POLICY_INFO="iptables INPUT POLICY ${INPUT_POLICY}"
    fi
fi

# 检查ufw默认策略
if [ $SECURE_POLICY -eq 0 ] && command -v ufw >/dev/null 2>&1; then
    UFW_STATUS=$(ufw status verbose 2>/dev/null)
    if echo "$UFW_STATUS" | grep -qE "Default:.*(deny|reject).*incoming"; then
        SECURE_POLICY=1
        POLICY_INFO="ufw 默认入站策略为拒绝"
    else
        POLICY_INFO="ufw 策略未配置为拒绝"
    fi
fi

if [ -z "$POLICY_INFO" ]; then
    echo "防火墙默认策略: 未检测到防火墙配置"
    exit 1
fi

echo "防火墙默认策略: ${POLICY_INFO}"

if [ $SECURE_POLICY -eq 1 ]; then
    exit 0
else
    exit 1
fi
