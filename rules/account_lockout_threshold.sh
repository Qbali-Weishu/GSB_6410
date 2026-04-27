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
        # 检查pam_faillock配置
        if grep -q "pam_faillock.so" "$PAM_FILE" 2>/dev/null; then
            THRESHOLD=$(grep "pam_faillock.so" "$PAM_FILE" | grep -oP 'deny=\K\d+' 2>/dev/null || echo "0")
            if [ "$THRESHOLD" -gt 0 ]; then
                LOCKOUT_THRESHOLD=$THRESHOLD
                FOUND_CONFIG="$PAM_FILE (pam_faillock)"
                break
            fi
        # 检查pam_tally2配置
        elif grep -q "pam_tally2.so" "$PAM_FILE" 2>/dev/null; then
            THRESHOLD=$(grep "pam_tally2.so" "$PAM_FILE" | grep -oP 'deny=\K\d+' 2>/dev/null || echo "0")
            if [ "$THRESHOLD" -gt 0 ]; then
                LOCKOUT_THRESHOLD=$THRESHOLD
                FOUND_CONFIG="$PAM_FILE (pam_tally2)"
                break
            fi
        # 检查pam_tally配置 (旧版本)
        elif grep -q "pam_tally.so" "$PAM_FILE" 2>/dev/null; then
            THRESHOLD=$(grep "pam_tally.so" "$PAM_FILE" | grep -oP 'deny=\K\d+' 2>/dev/null || echo "0")
            if [ "$THRESHOLD" -gt 0 ]; then
                LOCKOUT_THRESHOLD=$THRESHOLD
                FOUND_CONFIG="$PAM_FILE (pam_tally)"
                break
            fi
        fi
    fi
done

# 检查/etc/security/faillock.conf
if [ "$LOCKOUT_THRESHOLD" -eq 0 ] && [ -f "/etc/security/faillock.conf" ]; then
    THRESHOLD=$(grep -i "^deny" /etc/security/faillock.conf 2>/dev/null | grep -oP '=\s*\K\d+' || echo "0")
    if [ "$THRESHOLD" -gt 0 ]; then
        LOCKOUT_THRESHOLD=$THRESHOLD
        FOUND_CONFIG="/etc/security/faillock.conf"
    fi
fi

if [ "$LOCKOUT_THRESHOLD" -gt 0 ]; then
    echo "账户锁定阈值: ${LOCKOUT_THRESHOLD}次 (配置: ${FOUND_CONFIG})"
else
    echo "账户锁定阈值: 未配置 (不锁定)"
    LOCKOUT_THRESHOLD=999
fi

if [ "$LOCKOUT_THRESHOLD" -le "$EXPECTED_THRESHOLD" ]; then
    exit 0
else
    exit 1
fi
