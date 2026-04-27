#!/bin/bash
# 账户自动解锁时间检查
# 检查账户登录失败后是否需要管理员解锁

case "$STRICTNESS" in
    "low")
        ALLOW_AUTO_UNLOCK=1
        ;;
    "medium")
        ALLOW_AUTO_UNLOCK=0
        ;;
    "high")
        ALLOW_AUTO_UNLOCK=0
        ;;
    *)
        ALLOW_AUTO_UNLOCK=0
        ;;
esac

PAM_FILES=(
    "/etc/pam.d/system-auth"
    "/etc/pam.d/common-auth"
    "/etc/pam.d/passwd"
    "/etc/pam.d/sshd"
)

HAS_UNLOCK_TIME=0
FOUND_CONFIG=""

for PAM_FILE in "${PAM_FILES[@]}"; do
    if [ -f "$PAM_FILE" ]; then
        if grep -q "pam_faillock.so" "$PAM_FILE" 2>/dev/null; then
            if grep "pam_faillock.so" "$PAM_FILE" | grep -q "unlock_time=" 2>/dev/null; then
                UNLOCK_TIME=$(grep "pam_faillock.so" "$PAM_FILE" | grep "unlock_time=" 2>/dev/null | sed 's/.*unlock_time=\([0-9]*\).*/\1/' | tail -1)
                if [ -n "$UNLOCK_TIME" ] && [ "$UNLOCK_TIME" -gt 0 ]; then
                    HAS_UNLOCK_TIME=1
                fi
            fi
            FOUND_CONFIG="$PAM_FILE (pam_faillock)"
            break
        elif grep -q "pam_tally2.so" "$PAM_FILE" 2>/dev/null; then
            if grep "pam_tally2.so" "$PAM_FILE" | grep -q "unlock_time=" 2>/dev/null; then
                UNLOCK_TIME=$(grep "pam_tally2.so" "$PAM_FILE" | grep "unlock_time=" 2>/dev/null | sed 's/.*unlock_time=\([0-9]*\).*/\1/' | tail -1)
                if [ -n "$UNLOCK_TIME" ] && [ "$UNLOCK_TIME" -gt 0 ]; then
                    HAS_UNLOCK_TIME=1
                fi
            fi
            FOUND_CONFIG="$PAM_FILE (pam_tally2)"
            break
        fi
    fi
done

if [ -z "$FOUND_CONFIG" ]; then
    echo "actual_value=账户解锁策略: 未配置账户锁定"
    echo "expected_value=管理员手动解锁 (无unlock_time)"
    exit 1
fi

if [ $HAS_UNLOCK_TIME -eq 1 ]; then
    echo "actual_value=账户解锁策略: 配置了自动解锁时间 (${UNLOCK_TIME}秒) (配置: ${FOUND_CONFIG})"
    if [ "$ALLOW_AUTO_UNLOCK" -eq 1 ]; then
        echo "expected_value=允许自动解锁 (low严格度)"
        exit 0
    else
        echo "expected_value=禁止自动解锁，需管理员手动解锁"
        exit 1
    fi
else
    echo "actual_value=账户解锁策略: 未配置自动解锁，需管理员手动解锁 (配置: ${FOUND_CONFIG})"
    if [ "$ALLOW_AUTO_UNLOCK" -eq 1 ]; then
        echo "expected_value=允许自动解锁 (low严格度)"
        exit 1
    else
        echo "expected_value=禁止自动解锁，需管理员手动解锁"
        exit 0
    fi
fi
