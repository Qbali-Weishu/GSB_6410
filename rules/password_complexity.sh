#!/bin/bash
# 密码复杂度检查
# 检查是否启用了密码复杂度要求

PAM_FILES=(
    "/etc/pam.d/system-auth"
    "/etc/pam.d/common-password"
    "/etc/pam.d/passwd"
)

COMPLEXITY_ENABLED=0
FOUND_CONFIG=""

for PAM_FILE in "${PAM_FILES[@]}"; do
    if [ -f "$PAM_FILE" ]; then
        # 检查pam_pwquality配置
        if grep -q "pam_pwquality.so" "$PAM_FILE" 2>/dev/null; then
            # 检查是否有复杂度要求
            CONFIG_LINE=$(grep "pam_pwquality.so" "$PAM_FILE" | head -1)
            # 检查是否包含dcredit, ucredit, lcredit, ocredit等参数
            if echo "$CONFIG_LINE" | grep -qE "(dcredit|ucredit|lcredit|ocredit|minclass)"; then
                COMPLEXITY_ENABLED=1
                FOUND_CONFIG="$PAM_FILE (pam_pwquality)"
                break
            fi
        # 检查pam_cracklib配置
        elif grep -q "pam_cracklib.so" "$PAM_FILE" 2>/dev/null; then
            CONFIG_LINE=$(grep "pam_cracklib.so" "$PAM_FILE" | head -1)
            if echo "$CONFIG_LINE" | grep -qE "(dcredit|ucredit|lcredit|ocredit|minclass)"; then
                COMPLEXITY_ENABLED=1
                FOUND_CONFIG="$PAM_FILE (pam_cracklib)"
                break
            fi
        fi
    fi
done

# 检查RHEL/CentOS的pwquality.conf
if [ $COMPLEXITY_ENABLED -eq 0 ] && [ -f "/etc/security/pwquality.conf" ]; then
    if grep -qE "^[[:space:]]*(dcredit|ucredit|lcredit|ocredit|minclass)" /etc/security/pwquality.conf 2>/dev/null; then
        COMPLEXITY_ENABLED=1
        FOUND_CONFIG="/etc/security/pwquality.conf"
    fi
fi

if [ $COMPLEXITY_ENABLED -eq 1 ]; then
    echo "密码复杂度: 已启用 (配置: ${FOUND_CONFIG})"
    exit 0
else
    echo "密码复杂度: 未启用或配置不完整"
    exit 1
fi
