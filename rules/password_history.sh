#!/bin/bash
# 密码历史记录检查
# 检查是否限制密码重复使用次数

case "$STRICTNESS" in
    "low")
        EXPECTED_HISTORY=5
        ;;
    "medium")
        EXPECTED_HISTORY=10
        ;;
    "high")
        EXPECTED_HISTORY=24
        ;;
    *)
        EXPECTED_HISTORY=10
        ;;
esac

if [ -n "$PAM_FILES" ]; then
    IFS=':' read -r -a PAM_FILES_ARRAY <<< "$PAM_FILES"
else
    PAM_FILES_ARRAY=(
        "/etc/pam.d/system-auth"
        "/etc/pam.d/common-password"
        "/etc/pam.d/passwd"
    )
fi

HISTORY_COUNT=0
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
        if grep -q "pam_pwhistory.so" "$PAM_FILE" 2>/dev/null; then
            CONFIG_LINE=$(grep "pam_pwhistory.so" "$PAM_FILE" | tail -1)
            HISTORY_COUNT=$(extract_param "$CONFIG_LINE" "remember")
            FOUND_CONFIG="$PAM_FILE (pam_pwhistory)"
            if [ -n "$HISTORY_COUNT" ] && [ "$HISTORY_COUNT" -gt 0 ]; then
                break
            fi
        elif grep -q "pam_unix.so" "$PAM_FILE" 2>/dev/null; then
            CONFIG_LINES=$(grep "pam_unix.so" "$PAM_FILE" | grep "remember=" 2>/dev/null)
            if [ -n "$CONFIG_LINES" ]; then
                CONFIG_LINE=$(echo "$CONFIG_LINES" | tail -1)
                HISTORY_COUNT=$(extract_param "$CONFIG_LINE" "remember")
                FOUND_CONFIG="$PAM_FILE (pam_unix)"
                if [ -n "$HISTORY_COUNT" ] && [ "$HISTORY_COUNT" -gt 0 ]; then
                    break
                fi
            fi
        fi
    fi
done

if [ -z "$HISTORY_COUNT" ] || [ "$HISTORY_COUNT" -eq 0 ]; then
    echo "actual_value=密码历史记录: 未配置 (允许重复使用)"
else
    echo "actual_value=密码历史记录: ${HISTORY_COUNT}次 (配置: ${FOUND_CONFIG})"
fi

case "$STRICTNESS" in
    "low")
        echo "expected_value=remember >= ${EXPECTED_HISTORY} (low严格度)"
        ;;
    "medium")
        echo "expected_value=remember >= ${EXPECTED_HISTORY}"
        ;;
    "high")
        echo "expected_value=remember >= ${EXPECTED_HISTORY} (high严格度)"
        ;;
esac

if [ -z "$HISTORY_COUNT" ] || [ "$HISTORY_COUNT" -eq 0 ]; then
    exit 1
fi

if [ "$HISTORY_COUNT" -ge "$EXPECTED_HISTORY" ]; then
    exit 0
else
    exit 1
fi
