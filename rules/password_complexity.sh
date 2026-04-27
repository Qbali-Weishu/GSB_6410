#!/bin/bash
# 密码复杂度检查
# 检查是否启用了密码复杂度要求

case "$STRICTNESS" in
    "low")
        REQUIRE_COMPLEXITY=0
        MIN_CLASSES=1
        ;;
    "medium")
        REQUIRE_COMPLEXITY=1
        MIN_CLASSES=2
        ;;
    "high")
        REQUIRE_COMPLEXITY=1
        MIN_CLASSES=3
        ;;
    *)
        REQUIRE_COMPLEXITY=1
        MIN_CLASSES=2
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

COMPLEXITY_ENABLED=0
FOUND_CONFIG=""
CLASSES_COUNT=0

extract_param() {
    local line="$1"
    local param="$2"
    local value=$(echo "$line" | sed -n "s/.*[[:space:]]\{1,\}${param}[[:space:]]*=[[:space:]]*\([0-9-]*\).*/\1/p")
    if [ -z "$value" ]; then
        value=$(echo "$line" | sed -n "s/.*${param}=\([0-9-]*\).*/\1/p")
    fi
    if [ -z "$value" ]; then
        value=$(echo "$line" | grep -oE "${param}=[0-9-]+" | sed "s/${param}=//")
    fi
    echo "$value"
}

for PAM_FILE in "${PAM_FILES_ARRAY[@]}"; do
    if [ -f "$PAM_FILE" ]; then
        if grep -q "pam_pwquality.so" "$PAM_FILE" 2>/dev/null; then
            CONFIG_LINE=$(grep "pam_pwquality.so" "$PAM_FILE" | tail -1)
            FOUND_CONFIG="$PAM_FILE (pam_pwquality)"
            
            if echo "$CONFIG_LINE" | grep -q "minclass="; then
                CLASSES_COUNT=$(extract_param "$CONFIG_LINE" "minclass")
                COMPLEXITY_ENABLED=1
            elif echo "$CONFIG_LINE" | grep -qE "(dcredit=|ucredit=|lcredit=|ocredit=)"; then
                COMPLEXITY_ENABLED=1
                if echo "$CONFIG_LINE" | grep -q "dcredit="; then
                    CLASSES_COUNT=$(expr $CLASSES_COUNT + 1 2>/dev/null || echo "$CLASSES_COUNT")
                fi
                if echo "$CONFIG_LINE" | grep -q "ucredit="; then
                    CLASSES_COUNT=$(expr $CLASSES_COUNT + 1 2>/dev/null || echo "$CLASSES_COUNT")
                fi
                if echo "$CONFIG_LINE" | grep -q "lcredit="; then
                    CLASSES_COUNT=$(expr $CLASSES_COUNT + 1 2>/dev/null || echo "$CLASSES_COUNT")
                fi
                if echo "$CONFIG_LINE" | grep -q "ocredit="; then
                    CLASSES_COUNT=$(expr $CLASSES_COUNT + 1 2>/dev/null || echo "$CLASSES_COUNT")
                fi
            fi
            break
        elif grep -q "pam_cracklib.so" "$PAM_FILE" 2>/dev/null; then
            CONFIG_LINE=$(grep "pam_cracklib.so" "$PAM_FILE" | tail -1)
            FOUND_CONFIG="$PAM_FILE (pam_cracklib)"
            
            if echo "$CONFIG_LINE" | grep -qE "(dcredit=|ucredit=|lcredit=|ocredit=|minclass=)"; then
                COMPLEXITY_ENABLED=1
                if echo "$CONFIG_LINE" | grep -q "minclass="; then
                    CLASSES_COUNT=$(extract_param "$CONFIG_LINE" "minclass")
                fi
            fi
            break
        fi
    fi
done

if [ $COMPLEXITY_ENABLED -eq 0 ] && [ -f "/etc/security/pwquality.conf" ]; then
    if grep -qE "^[[:space:]]*minclass=" /etc/security/pwquality.conf 2>/dev/null; then
        CONFIG_LINE=$(grep -E "^[[:space:]]*minclass=" /etc/security/pwquality.conf 2>/dev/null | tail -1)
        CLASSES_COUNT=$(extract_param "$CONFIG_LINE" "minclass")
        COMPLEXITY_ENABLED=1
        FOUND_CONFIG="/etc/security/pwquality.conf"
    elif grep -qE "^[[:space:]]*(dcredit|ucredit|lcredit|ocredit)=" /etc/security/pwquality.conf 2>/dev/null; then
        COMPLEXITY_ENABLED=1
        FOUND_CONFIG="/etc/security/pwquality.conf"
    fi
fi

if [ "$REQUIRE_COMPLEXITY" -eq 0 ]; then
    echo "actual_value=密码复杂度: low严格度不强制要求复杂度"
    echo "expected_value=low严格度不检查复杂度"
    exit 0
fi

if [ $COMPLEXITY_ENABLED -eq 1 ]; then
    if [ "$CLASSES_COUNT" -gt 0 ]; then
        echo "actual_value=密码复杂度: 已启用 (minclass=${CLASSES_COUNT}) (配置: ${FOUND_CONFIG})"
    else
        echo "actual_value=密码复杂度: 已启用 (配置: ${FOUND_CONFIG})"
    fi
else
    echo "actual_value=密码复杂度: 未启用"
fi

case "$STRICTNESS" in
    "low")
        echo "expected_value=low严格度不强制要求复杂度"
        ;;
    "medium")
        echo "expected_value=已启用密码复杂度 (minclass >= ${MIN_CLASSES})"
        ;;
    "high")
        echo "expected_value=已启用密码复杂度 (minclass >= ${MIN_CLASSES}, high严格度)"
        ;;
esac

if [ $COMPLEXITY_ENABLED -eq 0 ]; then
    exit 1
fi

if [ "$CLASSES_COUNT" -gt 0 ] && [ "$CLASSES_COUNT" -lt "$MIN_CLASSES" ]; then
    exit 1
fi

exit 0
