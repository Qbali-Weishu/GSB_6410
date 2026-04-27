#!/bin/bash
# 账户锁定时长检查
# 检查账户锁定后持续时间

case "$STRICTNESS" in
    "low")
        EXPECTED_DURATION=900
        ;;
    "medium")
        EXPECTED_DURATION=600
        ;;
    "high")
        EXPECTED_DURATION=300
        ;;
    *)
        EXPECTED_DURATION=600
        ;;
esac

PAM_FILES=(
    "/etc/pam.d/system-auth"
    "/etc/pam.d/common-auth"
    "/etc/pam.d/passwd"
    "/etc/pam.d/sshd"
)

LOCKOUT_DURATION=0
FOUND_CONFIG=""

for PAM_FILE in "${PAM_FILES[@]}"; do
    if [ -f "$PAM_FILE" ]; then
        if grep -q "pam_faillock.so" "$PAM_FILE" 2>/dev/null; then
            DURATION_LINE=$(grep "pam_faillock.so" "$PAM_FILE" | grep "unlock_time=" 2>/dev/null | tail -1)
            if [ -n "$DURATION_LINE" ]; then
                LOCKOUT_DURATION=$(echo "$DURATION_LINE" | sed 's/.*unlock_time=\([0-9]*\).*/\1/' 2>/dev/null)
            fi
            if [ -z "$LOCKOUT_DURATION" ] || [ "$LOCKOUT_DURATION" -eq 0 ]; then
                LOCKOUT_DURATION=604800
            fi
            FOUND_CONFIG="$PAM_FILE (pam_faillock)"
            break
        elif grep -q "pam_tally2.so" "$PAM_FILE" 2>/dev/null; then
            DURATION_LINE=$(grep "pam_tally2.so" "$PAM_FILE" | grep "unlock_time=" 2>/dev/null | tail -1)
            if [ -n "$DURATION_LINE" ]; then
                LOCKOUT_DURATION=$(echo "$DURATION_LINE" | sed 's/.*unlock_time=\([0-9]*\).*/\1/' 2>/dev/null)
            fi
            FOUND_CONFIG="$PAM_FILE (pam_tally2)"
            break
        fi
    fi
done

if [ -z "$LOCKOUT_DURATION" ] || [ "$LOCKOUT_DURATION" -eq 0 ]; then
    LOCKOUT_DURATION=999999
    echo "actual_value=账户锁定时长: 未配置或永久锁定"
    echo "expected_value=unlock_time <= ${EXPECTED_DURATION}秒"
    exit 1
fi

DURATION_MIN=$(expr $LOCKOUT_DURATION / 60 2>/dev/null || echo "$LOCKOUT_DURATION")
EXPECTED_MIN=$(expr $EXPECTED_DURATION / 60 2>/dev/null || echo "$EXPECTED_DURATION")

echo "actual_value=账户锁定时长: ${LOCKOUT_DURATION}秒 (${DURATION_MIN}分钟) (配置: ${FOUND_CONFIG})"
echo "expected_value=unlock_time <= ${EXPECTED_DURATION}秒 (${EXPECTED_MIN}分钟)"

if [ "$LOCKOUT_DURATION" -le "$EXPECTED_DURATION" ]; then
    exit 0
else
    exit 1
fi
