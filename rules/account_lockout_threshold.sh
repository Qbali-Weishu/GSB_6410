#!/bin/bash
# 账户锁定阈值检查
# 检查登录失败多少次后锁定账户

case "$STRICTNESS" in
    "low")
        EXPECTED_THRESHOLD=10
        ;;
    "medium")
        EXPECTED_THRESHOLD=5
        ;;
    "high")
        EXPECTED_THRESHOLD=3
        ;;
    *)
        EXPECTED_THRESHOLD=5
        ;;
esac

if [ -n "$PAM_FILES" ]; then
    IFS=':' read -r -a PAM_FILES_ARRAY <<< "$PAM_FILES"
else
    PAM_FILES_ARRAY=(
        "/etc/pam.d/system-auth"
        "/etc/pam.d/common-auth"
        "/etc/pam.d/passwd"
        "/etc/pam.d/sshd"
    )
fi

LOCKOUT_THRESHOLD=0
FOUND_CONFIG=""

extract_param() {
    local line="$1"
    local param="$2"
    local value=$(echo "$line" | sed -n "s/.*[[:space:]]\{1,\}${param}[[:space:]]*=[[:space:]]*\([0-9]*\).*/\1/p")
    if [ -z "$value" ]; then
        value=$(echo "$line" | sed -n "s/.*${param}=\([0-9]*\).*/\1/p")
    fi
    if [ -z "$value" ]; then
        value=$(echo "$line" | grep -oE "${param}=[0-9]+" | sed "s/${param}=//")
    fi
    echo "$value"
}

for PAM_FILE in "${PAM_FILES_ARRAY[@]}"; do
    if [ -f "$PAM_FILE" ]; then
        if grep -q "pam_faillock.so" "$PAM_FILE" 2>/dev/null; then
            CONFIG_LINE=$(grep "pam_faillock.so" "$PAM_FILE" | grep "deny=" 2>/dev/null | tail -1)
            if [ -z "$CONFIG_LINE" ]; then
                CONFIG_LINE=$(grep "pam_faillock.so" "$PAM_FILE" | tail -1)
            fi
            LOCKOUT_THRESHOLD=$(extract_param "$CONFIG_LINE" "deny")
            FOUND_CONFIG="$PAM_FILE (pam_faillock)"
            if [ -n "$LOCKOUT_THRESHOLD" ] && [ "$LOCKOUT_THRESHOLD" -gt 0 ]; then
                break
            fi
        elif grep -q "pam_tally2.so" "$PAM_FILE" 2>/dev/null; then
            CONFIG_LINE=$(grep "pam_tally2.so" "$PAM_FILE" | grep "deny=" 2>/dev/null | tail -1)
            if [ -z "$CONFIG_LINE" ]; then
                CONFIG_LINE=$(grep "pam_tally2.so" "$PAM_FILE" | tail -1)
            fi
            LOCKOUT_THRESHOLD=$(extract_param "$CONFIG_LINE" "deny")
            FOUND_CONFIG="$PAM_FILE (pam_tally2)"
            if [ -n "$LOCKOUT_THRESHOLD" ] && [ "$LOCKOUT_THRESHOLD" -gt 0 ]; then
                break
            fi
        elif grep -q "pam_tally.so" "$PAM_FILE" 2>/dev/null; then
            CONFIG_LINE=$(grep "pam_tally.so" "$PAM_FILE" | grep "deny=" 2>/dev/null | tail -1)
            if [ -z "$CONFIG_LINE" ]; then
                CONFIG_LINE=$(grep "pam_tally.so" "$PAM_FILE" | tail -1)
            fi
            LOCKOUT_THRESHOLD=$(extract_param "$CONFIG_LINE" "deny")
            FOUND_CONFIG="$PAM_FILE (pam_tally)"
            if [ -n "$LOCKOUT_THRESHOLD" ] && [ "$LOCKOUT_THRESHOLD" -gt 0 ]; then
                break
            fi
        fi
    fi
done

if [ -z "$LOCKOUT_THRESHOLD" ] || [ "$LOCKOUT_THRESHOLD" -eq 0 ]; then
    if [ -f "/etc/security/faillock.conf" ]; then
        CONFIG_LINE=$(grep -i "^[[:space:]]*deny" /etc/security/faillock.conf 2>/dev/null | tail -1)
        if [ -n "$CONFIG_LINE" ]; then
            LOCKOUT_THRESHOLD=$(extract_param "$CONFIG_LINE" "deny")
            FOUND_CONFIG="/etc/security/faillock.conf"
        fi
    fi
fi

if [ -z "$LOCKOUT_THRESHOLD" ] || [ "$LOCKOUT_THRESHOLD" -eq 0 ]; then
    LOCKOUT_THRESHOLD=999
    echo "actual_value=账户锁定阈值: 未配置 (不锁定)"
else
    echo "actual_value=账户锁定阈值: ${LOCKOUT_THRESHOLD}次 (配置: ${FOUND_CONFIG})"
fi

case "$STRICTNESS" in
    "low")
        echo "expected_value=deny <= ${EXPECTED_THRESHOLD}次 (low严格度)"
        ;;
    "medium")
        echo "expected_value=deny <= ${EXPECTED_THRESHOLD}次"
        ;;
    "high")
        echo "expected_value=deny <= ${EXPECTED_THRESHOLD}次 (high严格度)"
        ;;
esac

if [ "$LOCKOUT_THRESHOLD" -le "$EXPECTED_THRESHOLD" ]; then
    exit 0
else
    exit 1
fi
