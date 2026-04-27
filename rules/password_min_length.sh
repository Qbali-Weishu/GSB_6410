#!/bin/bash
# 密码最小长度检查
# 检查密码策略中的最小长度配置

case "$STRICTNESS" in
    "low")
        EXPECTED_MIN=6
        ;;
    "medium")
        EXPECTED_MIN=8
        ;;
    "high")
        EXPECTED_MIN=12
        ;;
    *)
        EXPECTED_MIN=8
        ;;
esac

PAM_FILES=(
    "/etc/pam.d/system-auth"
    "/etc/pam.d/common-password"
    "/etc/pam.d/passwd"
)

MIN_LENGTH=0
FOUND_CONFIG=""

for PAM_FILE in "${PAM_FILES[@]}"; do
    if [ -f "$PAM_FILE" ]; then
        if grep -q "pam_pwquality.so" "$PAM_FILE" 2>/dev/null; then
            CONFIG_LINE=$(grep "pam_pwquality.so" "$PAM_FILE" | grep "minlen=" 2>/dev/null | tail -1)
            if [ -n "$CONFIG_LINE" ]; then
                MIN_LENGTH=$(echo "$CONFIG_LINE" | sed 's/.*minlen=\([0-9]*\).*/\1/')
            fi
            FOUND_CONFIG="$PAM_FILE (pam_pwquality)"
            break
        elif grep -q "pam_cracklib.so" "$PAM_FILE" 2>/dev/null; then
            CONFIG_LINE=$(grep "pam_cracklib.so" "$PAM_FILE" | grep "minlen=" 2>/dev/null | tail -1)
            if [ -n "$CONFIG_LINE" ]; then
                MIN_LENGTH=$(echo "$CONFIG_LINE" | sed 's/.*minlen=\([0-9]*\).*/\1/')
            fi
            FOUND_CONFIG="$PAM_FILE (pam_cracklib)"
            break
        fi
    fi
done

if [ "$MIN_LENGTH" -eq 0 ] && [ -f "/etc/login.defs" ]; then
    CONFIG_LINE=$(grep -i "^PASS_MIN_LEN" /etc/login.defs 2>/dev/null | tail -1)
    if [ -n "$CONFIG_LINE" ]; then
        MIN_LENGTH=$(echo "$CONFIG_LINE" | awk '{print $2}')
        FOUND_CONFIG="/etc/login.defs (PASS_MIN_LEN)"
    fi
fi

if [ -z "$MIN_LENGTH" ] || [ "$MIN_LENGTH" -eq 0 ]; then
    MIN_LENGTH=5
    echo "actual_value=密码最小长度: ${MIN_LENGTH} (未配置，使用默认值)"
else
    echo "actual_value=密码最小长度: ${MIN_LENGTH} (配置: ${FOUND_CONFIG})"
fi

echo "expected_value=minlen >= ${EXPECTED_MIN}"

if [ "$MIN_LENGTH" -ge "$EXPECTED_MIN" ]; then
    exit 0
else
    exit 1
fi
