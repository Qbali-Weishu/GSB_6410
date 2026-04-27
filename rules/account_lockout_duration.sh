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

LOCKOUT_DURATION=0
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
            CONFIG_LINE=$(grep "pam_faillock.so" "$PAM_FILE" | grep "unlock_time=" 2>/dev/null | tail -1)
            if [ -z "$CONFIG_LINE" ]; then
                CONFIG_LINE=$(grep "pam_faillock.so" "$PAM_FILE" | tail -1)
            fi
            LOCKOUT_DURATION=$(extract_param "$CONFIG_LINE" "unlock_time")
            FOUND_CONFIG="$PAM_FILE (pam_faillock)"
            if [ -n "$LOCKOUT_DURATION" ] && [ "$LOCKOUT_DURATION" -gt 0 ]; then
                break
            fi
        elif grep -q "pam_tally2.so" "$PAM_FILE" 2>/dev/null; then
            CONFIG_LINE=$(grep "pam_tally2.so" "$PAM_FILE" | grep "unlock_time=" 2>/dev/null | tail -1)
            if [ -z "$CONFIG_LINE" ]; then
                CONFIG_LINE=$(grep "pam_tally2.so" "$PAM_FILE" | tail -1)
            fi
            LOCKOUT_DURATION=$(extract_param "$CONFIG_LINE" "unlock_time")
            FOUND_CONFIG="$PAM_FILE (pam_tally2)"
            if [ -n "$LOCKOUT_DURATION" ] && [ "$LOCKOUT_DURATION" -gt 0 ]; then
                break
            fi
        fi
    fi
done

if [ -z "$LOCKOUT_DURATION" ] || [ "$LOCKOUT_DURATION" -eq 0 ]; then
    if [ -f "/etc/security/faillock.conf" ]; then
        CONFIG_LINE=$(grep -i "^[[:space:]]*unlock_time" /etc/security/faillock.conf 2>/dev/null | tail -1)
        if [ -n "$CONFIG_LINE" ]; then
            LOCKOUT_DURATION=$(extract_param "$CONFIG_LINE" "unlock_time")
            FOUND_CONFIG="/etc/security/faillock.conf"
        fi
    fi
fi

if [ -z "$LOCKOUT_DURATION" ] || [ "$LOCKOUT_DURATION" -eq 0 ]; then
    LOCKOUT_DURATION=999999
    echo "actual_value=账户锁定时长: 未配置或永久锁定"
else
    DURATION_MIN=$(expr $LOCKOUT_DURATION / 60 2>/dev/null || echo "$LOCKOUT_DURATION")
    echo "actual_value=账户锁定时长: ${LOCKOUT_DURATION}秒 (${DURATION_MIN}分钟) (配置: ${FOUND_CONFIG})"
fi

EXPECTED_MIN=$(expr $EXPECTED_DURATION / 60 2>/dev/null || echo "$EXPECTED_DURATION")

case "$STRICTNESS" in
    "low")
        echo "expected_value=unlock_time <= ${EXPECTED_DURATION}秒 (${EXPECTED_MIN}分钟, low严格度)"
        ;;
    "medium")
        echo "expected_value=unlock_time <= ${EXPECTED_DURATION}秒 (${EXPECTED_MIN}分钟)"
        ;;
    "high")
        echo "expected_value=unlock_time <= ${EXPECTED_DURATION}秒 (${EXPECTED_MIN}分钟, high严格度)"
        ;;
esac

if [ "$LOCKOUT_DURATION" -le "$EXPECTED_DURATION" ]; then
    exit 0
else
    exit 1
fi
