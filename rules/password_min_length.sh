#!/bin/bash
# 密码最小长度检查
# 检查密码策略中的最小长度配置

# 根据严格程度设置期望值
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

# 检查不同的PAM配置文件
PAM_FILES=(
    "/etc/pam.d/system-auth"
    "/etc/pam.d/common-password"
    "/etc/pam.d/passwd"
)

MIN_LENGTH=0
FOUND_CONFIG=""

for PAM_FILE in "${PAM_FILES[@]}"; do
    if [ -f "$PAM_FILE" ]; then
        # 检查pam_cracklib或pam_pwquality配置
        if grep -q "pam_pwquality.so" "$PAM_FILE" 2>/dev/null; then
            MIN_LENGTH=$(grep "pam_pwquality.so" "$PAM_FILE" | grep -oP 'minlen=\K\d+' 2>/dev/null || echo "0")
            FOUND_CONFIG="$PAM_FILE (pam_pwquality)"
            break
        elif grep -q "pam_cracklib.so" "$PAM_FILE" 2>/dev/null; then
            MIN_LENGTH=$(grep "pam_cracklib.so" "$PAM_FILE" | grep -oP 'minlen=\K\d+' 2>/dev/null || echo "0")
            FOUND_CONFIG="$PAM_FILE (pam_cracklib)"
            break
        fi
    fi
done

# 如果未找到PAM配置，检查login.defs
if [ "$MIN_LENGTH" -eq 0 ] && [ -f "/etc/login.defs" ]; then
    MIN_LENGTH=$(grep -i "^PASS_MIN_LEN" /etc/login.defs 2>/dev/null | awk '{print $2}' || echo "0")
    if [ -n "$MIN_LENGTH" ]; then
        FOUND_CONFIG="/etc/login.defs (PASS_MIN_LEN)"
    fi
fi

# 输出实际值
if [ -n "$FOUND_CONFIG" ]; then
    echo "最小密码长度: ${MIN_LENGTH} (配置: ${FOUND_CONFIG})"
else
    echo "最小密码长度: 未配置 (默认值可能为5或更少)"
    MIN_LENGTH=0
fi

# 检查是否符合要求
if [ "$MIN_LENGTH" -ge "$EXPECTED_MIN" ]; then
    exit 0
else
    exit 1
fi
