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

PAM_FILES=(
    "/etc/pam.d/system-auth"
    "/etc/pam.d/common-auth"
    "/etc/pam.d/passwd"
    "/etc/pam.d/sshd"
)

LOCKOUT_THRESHOLD=0
FOUND_CONFIG=""

for PAM_FILE in "${PAM_FILES[@]}"; do
    if [ -f "$PAM_FILE" ]; then
        if grep -q "pam_faillock.so" "$PAM_FILE" 2>/dev/null; then
            CONFIG_LINE=$(grep "pam_faillock.so" "$PAM_FILE" | grep "deny=" 2>/dev/null | tail -1)
            if [ -n "$CONFIG_LINE" ]; then
                LOCKOUT_THRESHOLD=$(echo "$CONFIG_LINE" | sed 's/.*deny=\([0-9]*\).*/\1/')
            fi
            FOUND_CONFIG="$PAM_FILE (pam_faillock)"
            break
        elif grep -q "pam_tally2.so" "$PAM_FILE" 2>/dev/null; then
            CONFIG_LINE=$(grep "pam_tally2.so" "$PAM_FILE" | grep "deny=" 2>/dev/null | tail -1)
            if [ -n "$CONFIG_LINE" ]; then
                LOCKOUT_THRESHOLD=$(echo "$CONFIG_LINE" | sed 's/.*deny=\([0-9]*\).*/\1/')
            fi
            FOUND_CONFIG="$PAM_FILE (pam_tally2)"
            break
        elif grep -q "pam_tally.so" "$PAM_FILE" 2>/dev/null; then
            CONFIG_LINE=$(grep "pam_tally.so" "$PAM_FILE" | grep "deny=" 2>/dev/null | tail -1)
            if [ -n "$CONFIG_LINE" ]; then
                LOCKOUT_THRESHOLD=$(echo "$CONFIG_LINE" | sed 's/.*deny=\([0-9]*\).*/\1/')
            fi
            FOUND_CONFIG="$PAM_FILE (pam_tally)"
            break
        fi
    fi
done

if [ -z "$LOCKOUT_THRESHOLD" ] || [ "$LOCKOUT_THRESHOLD" -eq 0 ]; then
    if [ -f "/etc/security/faillock.conf" ]; then
        CONFIG_LINE=$(grep -i "^deny" /etc/security/faillock.conf 2>/dev/null | tail -1)
        if [ -n "$CONFIG_LINE" ]; then
            LOCKOUT_THRESHOLD=$(echo "$CONFIG_LINE" | sed 's/.*deny[[:space:]]*=[[:space:]]*\([0-9]*\).*/\1/')
            FOUND_CONFIG="/etc/security/faillock.conf"
        fi
    fi
fi

if [ -z "$LOCKOUT_THRESHOLD" ] || [ "$LOCKOUT_THRESHOLD" -eq 0 ]; then
    LOCKOUT_THRESHOLD=999
    echo "actual_value=账户锁定阈值: 未配置 (不锁定) (配置: 无)"
else
    echo "actual_value=账户锁定阈值: ${LOCKOUT_THRESHOLD}次 (配置: ${FOUND_CONFIG})"
fi

echo "expected_value=deny <= ${EXPECTED_THRESHOLD}次"

if [ "$LOCKOUT_THRESHOLD" -le "$EXPECTED_THRESHOLD" ]; then
    exit 0
else
    exit 1
fi
