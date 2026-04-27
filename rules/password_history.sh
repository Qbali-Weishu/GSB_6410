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

PAM_FILES=(
    "/etc/pam.d/system-auth"
    "/etc/pam.d/common-password"
    "/etc/pam.d/passwd"
)

HISTORY_COUNT=0
FOUND_CONFIG=""

for PAM_FILE in "${PAM_FILES[@]}"; do
    if [ -f "$PAM_FILE" ]; then
        if grep -q "pam_pwhistory.so" "$PAM_FILE" 2>/dev/null; then
            HISTORY_LINE=$(grep "pam_pwhistory.so" "$PAM_FILE" | tail -1)
            HISTORY_COUNT=$(echo "$HISTORY_LINE" | sed 's/.*remember=\([0-9]*\).*/\1/' 2>/dev/null)
            if [ -n "$HISTORY_COUNT" ] && [ "$HISTORY_COUNT" -gt 0 ]; then
                FOUND_CONFIG="$PAM_FILE (pam_pwhistory)"
                break
            fi
        elif grep -q "pam_unix.so" "$PAM_FILE" 2>/dev/null; then
            HISTORY_LINE=$(grep "pam_unix.so" "$PAM_FILE" | grep "remember=" 2>/dev/null | tail -1)
            if [ -n "$HISTORY_LINE" ]; then
                HISTORY_COUNT=$(echo "$HISTORY_LINE" | sed 's/.*remember=\([0-9]*\).*/\1/' 2>/dev/null)
                if [ -n "$HISTORY_COUNT" ] && [ "$HISTORY_COUNT" -gt 0 ]; then
                    FOUND_CONFIG="$PAM_FILE (pam_unix)"
                    break
                fi
            fi
        fi
    fi
done

if [ -z "$HISTORY_COUNT" ] || [ "$HISTORY_COUNT" -eq 0 ]; then
    HISTORY_COUNT=0
    echo "actual_value=密码历史记录: 未配置 (允许重复使用)"
    echo "expected_value=remember >= ${EXPECTED_HISTORY}"
    exit 1
fi

echo "actual_value=密码历史记录: ${HISTORY_COUNT}次 (配置: ${FOUND_CONFIG})"
echo "expected_value=remember >= ${EXPECTED_HISTORY}"

if [ "$HISTORY_COUNT" -ge "$EXPECTED_HISTORY" ]; then
    exit 0
else
    exit 1
fi
