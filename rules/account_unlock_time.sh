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

HAS_UNLOCK_TIME=0
FOUND_CONFIG=""
UNLOCK_TIME=0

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
            if [ -n "$CONFIG_LINE" ]; then
                UNLOCK_TIME=$(extract_param "$CONFIG_LINE" "unlock_time")
                if [ -n "$UNLOCK_TIME" ] && [ "$UNLOCK_TIME" -gt 0 ]; then
                    HAS_UNLOCK_TIME=1
                fi
            fi
            FOUND_CONFIG="$PAM_FILE (pam_faillock)"
            break
        elif grep -q "pam_tally2.so" "$PAM_FILE" 2>/dev/null; then
            CONFIG_LINE=$(grep "pam_tally2.so" "$PAM_FILE" | grep "unlock_time=" 2>/dev/null | tail -1)
            if [ -n "$CONFIG_LINE" ]; then
                UNLOCK_TIME=$(extract_param "$CONFIG_LINE" "unlock_time")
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
    case "$STRICTNESS" in
        "low")
            echo "expected_value=建议配置账户锁定 (low严格度)"
            ;;
        "medium")
            echo "expected_value=需配置账户锁定并禁止自动解锁"
            ;;
        "high")
            echo "expected_value=需配置账户锁定并禁止自动解锁 (high严格度)"
            ;;
    esac
    exit 1
fi

if [ $HAS_UNLOCK_TIME -eq 1 ]; then
    UNLOCK_MIN=$(expr $UNLOCK_TIME / 60 2>/dev/null || echo "$UNLOCK_TIME")
    echo "actual_value=账户解锁策略: 配置了自动解锁时间 (${UNLOCK_TIME}秒/${UNLOCK_MIN}分钟) (配置: ${FOUND_CONFIG})"
    case "$STRICTNESS" in
        "low")
            echo "expected_value=允许自动解锁 (low严格度)"
            if [ "$ALLOW_AUTO_UNLOCK" -eq 1 ]; then
                exit 0
            else
                exit 1
            fi
            ;;
        "medium")
            echo "expected_value=禁止自动解锁，需管理员手动解锁"
            if [ "$ALLOW_AUTO_UNLOCK" -eq 1 ]; then
                exit 0
            else
                exit 1
            fi
            ;;
        "high")
            echo "expected_value=禁止自动解锁，需管理员手动解锁 (high严格度)"
            if [ "$ALLOW_AUTO_UNLOCK" -eq 1 ]; then
                exit 0
            else
                exit 1
            fi
            ;;
    esac
else
    echo "actual_value=账户解锁策略: 未配置自动解锁，需管理员手动解锁 (配置: ${FOUND_CONFIG})"
    case "$STRICTNESS" in
        "low")
            echo "expected_value=允许自动解锁 (low严格度) - 当前状态更安全"
            if [ "$ALLOW_AUTO_UNLOCK" -eq 1 ]; then
                exit 1
            else
                exit 0
            fi
            ;;
        "medium")
            echo "expected_value=禁止自动解锁，需管理员手动解锁"
            if [ "$ALLOW_AUTO_UNLOCK" -eq 1 ]; then
                exit 1
            else
                exit 0
            fi
            ;;
        "high")
            echo "expected_value=禁止自动解锁，需管理员手动解锁 (high严格度)"
            if [ "$ALLOW_AUTO_UNLOCK" -eq 1 ]; then
                exit 1
            else
                exit 0
            fi
            ;;
    esac
fi
