#!/bin/bash
# 防火墙状态检查
# 检查防火墙是否启用并运行

FIREWALL_ENABLED=0
FIREWALL_NAME=""

if command -v systemctl >/dev/null 2>&1; then
    if systemctl is-active --quiet firewalld 2>/dev/null; then
        FIREWALL_ENABLED=1
        FIREWALL_NAME="firewalld"
    fi
elif command -v service >/dev/null 2>&1; then
    if service firewalld status >/dev/null 2>&1; then
        FIREWALL_ENABLED=1
        FIREWALL_NAME="firewalld"
    fi
fi

if [ $FIREWALL_ENABLED -eq 0 ]; then
    if command -v iptables >/dev/null 2>&1; then
        if iptables -L -n 2>/dev/null | grep -vE '^Chain|^$|^target' | grep -q .; then
            FIREWALL_ENABLED=1
            FIREWALL_NAME="iptables (有规则)"
        fi
    fi
fi

if [ $FIREWALL_ENABLED -eq 0 ] && command -v ufw >/dev/null 2>&1; then
    UFW_STATUS=$(ufw status 2>/dev/null)
    if echo "$UFW_STATUS" | grep -q "Status: active"; then
        FIREWALL_ENABLED=1
        FIREWALL_NAME="ufw"
    fi
fi

if [ $FIREWALL_ENABLED -eq 1 ]; then
    echo "actual_value=防火墙状态: 已运行 (${FIREWALL_NAME})"
    echo "expected_value=防火墙已启用并运行"
    exit 0
else
    echo "actual_value=防火墙状态: 未运行或未安装"
    echo "expected_value=防火墙已启用并运行"
    exit 1
fi
