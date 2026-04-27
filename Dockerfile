FROM centos:7

LABEL description="故意不安全的系统配置 - 用于安全检查工具测试"
LABEL maintainer="Security Checker Test"

ENV container docker

# 安装必要的包
RUN yum -y update && \
    yum -y install openssh-server openssh-clients iptables-services passwd && \
    yum clean all

# ===== 故意创建不安全配置 =====

# ============================================
# 1. 密码策略配置 - 不安全 (4项检查)
# ============================================

# 密码最小长度设置为5（不安全，medium严格度要求>=8）
RUN sed -i 's/^PASS_MIN_LEN.*/PASS_MIN_LEN   5/' /etc/login.defs 2>/dev/null || echo "PASS_MIN_LEN   5" >> /etc/login.defs

# 密码永不过期（不安全，应<=90天）
RUN sed -i 's/^PASS_MAX_DAYS.*/PASS_MAX_DAYS   99999/' /etc/login.defs 2>/dev/null || echo "PASS_MAX_DAYS   99999" >> /etc/login.defs

# 密码警告天数设为0
RUN sed -i 's/^PASS_WARN_AGE.*/PASS_WARN_AGE   0/' /etc/login.defs 2>/dev/null || echo "PASS_WARN_AGE   0" >> /etc/login.defs

# 不配置密码复杂度要求
RUN if [ -f /etc/pam.d/system-auth ]; then \
        # 移除或注释掉复杂的pam_pwquality配置
        sed -i 's/\(.*pam_pwquality.so.*minlen=[0-9]*.*\)/#\1/' /etc/pam.d/system-auth 2>/dev/null; \
        # 确保没有minclass/dcredit等复杂度配置
        sed -i 's/\(.*pam_pwquality.so.*minclass=[0-9]*.*\)/#\1/' /etc/pam.d/system-auth 2>/dev/null; \
        sed -i 's/\(.*pam_pwquality.so.*dcredit=[0-9-]*.*\)/#\1/' /etc/pam.d/system-auth 2>/dev/null; \
        sed -i 's/\(.*pam_pwquality.so.*ucredit=[0-9-]*.*\)/#\1/' /etc/pam.d/system-auth 2>/dev/null; \
        sed -i 's/\(.*pam_pwquality.so.*lcredit=[0-9-]*.*\)/#\1/' /etc/pam.d/system-auth 2>/dev/null; \
        sed -i 's/\(.*pam_pwquality.so.*ocredit=[0-9-]*.*\)/#\1/' /etc/pam.d/system-auth 2>/dev/null; \
    fi

# 不配置密码历史记录
RUN if [ -f /etc/pam.d/system-auth ]; then \
        # 移除pam_pwhistory配置
        sed -i '/pam_pwhistory.so/d' /etc/pam.d/system-auth 2>/dev/null; \
    fi

# ============================================
# 2. 账户锁定配置 - 不安全 (3项检查)
# ============================================

# 不配置账户锁定策略（允许无限次登录尝试）
RUN if [ -f /etc/pam.d/system-auth ]; then \
        # 移除pam_faillock/pam_tally2配置
        sed -i '/pam_faillock.so/d' /etc/pam.d/system-auth 2>/dev/null; \
        sed -i '/pam_tally2.so/d' /etc/pam.d/system-auth 2>/dev/null; \
        sed -i '/pam_tally.so/d' /etc/pam.d/system-auth 2>/dev/null; \
    fi

# ============================================
# 3. SSH配置 - 不安全 (5项检查)
# ============================================

RUN mkdir -p /var/run/sshd && \
    ssh-keygen -A 2>/dev/null || true

# 修改sshd_config为不安全配置
RUN if [ -f /etc/ssh/sshd_config ]; then \
        # 允许root直接登录（不安全，应禁止）
        sed -i 's/^#PermitRootLogin.*/PermitRootLogin yes/' /etc/ssh/sshd_config; \
        sed -i 's/^PermitRootLogin.*/PermitRootLogin yes/' /etc/ssh/sshd_config; \
        # 启用密码认证（不安全，应禁用密钥）
        sed -i 's/^#PasswordAuthentication.*/PasswordAuthentication yes/' /etc/ssh/sshd_config; \
        sed -i 's/^PasswordAuthentication.*/PasswordAuthentication yes/' /etc/ssh/sshd_config; \
        # 启用X11转发（不安全，应禁用）
        sed -i 's/^#X11Forwarding.*/X11Forwarding yes/' /etc/ssh/sshd_config; \
        sed -i 's/^X11Forwarding.*/X11Forwarding yes/' /etc/ssh/sshd_config; \
        # 不配置空闲超时（不安全，应设置）
        sed -i 's/^#ClientAliveInterval.*/#ClientAliveInterval 0/' /etc/ssh/sshd_config 2>/dev/null; \
        sed -i 's/^ClientAliveInterval.*/#ClientAliveInterval 0/' /etc/ssh/sshd_config 2>/dev/null; \
        # 不配置AllowUsers（不安全，应配置白名单）
        sed -i '/^AllowUsers/d' /etc/ssh/sshd_config 2>/dev/null; \
        sed -i '/^AllowGroups/d' /etc/ssh/sshd_config 2>/dev/null; \
        sed -i '/^DenyUsers/d' /etc/ssh/sshd_config 2>/dev/null; \
        sed -i '/^DenyGroups/d' /etc/ssh/sshd_config 2>/dev/null; \
    fi

# ============================================
# 4. 文件权限 - 不安全 (5项检查)
# ============================================

# /etc/passwd - 通常是644，保持不变（合规）
# /etc/shadow 设置为644（非常危险，应000）
RUN chmod 644 /etc/shadow && \
    # /etc/group - 通常是644，保持不变（合规）
    # /etc/gshadow 设置为644（非常危险，应000）
    chmod 644 /etc/gshadow && \
    # sshd_config权限过于宽松（应600）
    chmod 644 /etc/ssh/sshd_config 2>/dev/null || true

# ============================================
# 5. 防火墙配置 - 不安全 (3项检查)
# ============================================

# 禁用firewalld
RUN systemctl mask firewalld 2>/dev/null || true

# 清空iptables规则并设置默认策略为ACCEPT
RUN iptables -F 2>/dev/null || true && \
    iptables -X 2>/dev/null || true && \
    iptables -P INPUT ACCEPT 2>/dev/null || true && \
    iptables -P FORWARD ACCEPT 2>/dev/null || true && \
    iptables -P OUTPUT ACCEPT 2>/dev/null || true

# 模拟开放过多端口（不安全）
RUN iptables -A INPUT -p tcp --dport 22 -j ACCEPT 2>/dev/null || true && \
    iptables -A INPUT -p tcp --dport 80 -j ACCEPT 2>/dev/null || true && \
    iptables -A INPUT -p tcp --dport 443 -j ACCEPT 2>/dev/null || true && \
    iptables -A INPUT -p tcp --dport 3306 -j ACCEPT 2>/dev/null || true && \
    iptables -A INPUT -p tcp --dport 6379 -j ACCEPT 2>/dev/null || true && \
    iptables -A INPUT -p tcp --dport 27017 -j ACCEPT 2>/dev/null || true && \
    iptables -A INPUT -p tcp --dport 21 -j ACCEPT 2>/dev/null || true && \
    iptables -A INPUT -p tcp --dport 23 -j ACCEPT 2>/dev/null || true

# ============================================
# 6. 创建测试用户
# ============================================

RUN useradd -m testuser 2>/dev/null || true && \
    echo "testuser:weakpass123" | chpasswd 2>/dev/null || true

# 设置root弱密码（仅用于测试）
RUN echo "root:Test123!" | chpasswd 2>/dev/null || true

# ============================================
# 7. 复制工具到容器
# ============================================

WORKDIR /opt/security_checker
COPY security_checker.py .
COPY checklist.json .
COPY rules/ ./rules/

# 给脚本执行权限
RUN chmod +x /opt/security_checker/rules/*.sh 2>/dev/null || true

# ============================================
# 8. 暴露端口和创建启动脚本
# ============================================

# 暴露SSH端口（虽然配置不安全）
EXPOSE 22

# 创建一个启动脚本
RUN echo '#!/bin/bash' > /start.sh && \
    echo 'echo "============================================================"' >> /start.sh && \
    echo 'echo "  故意不安全的系统配置测试镜像 (CentOS 7)"' >> /start.sh && \
    echo 'echo "============================================================"' >> /start.sh && \
    echo 'echo ""' >> /start.sh && \
    echo 'echo "=== 当前不安全配置清单 (共20项检查项) ==="' >> /start.sh && \
    echo 'echo ""' >> /start.sh && \
    echo 'echo "【密码策略 - 4项】"' >> /start.sh && \
    echo 'echo "1. 密码最小长度: 5 (不安全，medium要求>=8)"' >> /start.sh && \
    echo 'echo "2. 密码最大有效期: 99999天 (永不过期，不安全，应<=90)"' >> /start.sh && \
    echo 'echo "3. 密码复杂度: 未启用 (不安全)"' >> /start.sh && \
    echo 'echo "4. 密码历史记录: 未配置 (不安全，应remember>=10)"' >> /start.sh && \
    echo 'echo ""' >> /start.sh && \
    echo 'echo "【账户锁定 - 3项】"' >> /start.sh && \
    echo 'echo "5. 账户锁定阈值: 未配置 (不锁定，不安全，应<=5)"' >> /start.sh && \
    echo 'echo "6. 账户锁定时长: 未配置 (不安全，应<=600秒)"' >> /start.sh && \
    echo 'echo "7. 账户解锁策略: 未配置 (不安全)"' >> /start.sh && \
    echo 'echo ""' >> /start.sh && \
    echo 'echo "【SSH配置 - 5项】"' >> /start.sh && \
    echo 'echo "8. SSH root登录: 允许 (不安全，应禁止)"' >> /start.sh && \
    echo 'echo "9. SSH密码认证: 启用 (不安全，应禁用密钥)"' >> /start.sh && \
    echo 'echo "10. SSH X11转发: 启用 (不安全，应禁用)"' >> /start.sh && \
    echo 'echo "11. SSH空闲超时: 未配置 (无超时，不安全，应<=900秒)"' >> /start.sh && \
    echo 'echo "12. SSH允许用户: 未配置 (无白名单，不安全)"' >> /start.sh && \
    echo 'echo ""' >> /start.sh && \
    echo 'echo "【文件权限 - 5项】"' >> /start.sh && \
    echo 'echo "13. /etc/passwd权限: 644 (通常安全)"' >> /start.sh && \
    echo 'echo "14. /etc/shadow权限: 644 (非常危险，应000)"' >> /start.sh && \
    echo 'echo "15. /etc/group权限: 644 (通常安全)"' >> /start.sh && \
    echo 'echo "16. /etc/gshadow权限: 644 (非常危险，应000)"' >> /start.sh && \
    echo 'echo "17. sshd_config权限: 644 (不安全，应600)"' >> /start.sh && \
    echo 'echo ""' >> /start.sh && \
    echo 'echo "【防火墙规则 - 3项】"' >> /start.sh && \
    echo 'echo "18. 防火墙状态: 未运行 (不安全)"' >> /start.sh && \
    echo 'echo "19. 防火墙默认策略: ACCEPT (不安全，应DROP/REJECT)"' >> /start.sh && \
    echo 'echo "20. 防火墙开放端口: 开放过多端口 (22,80,443,3306,6379,27017,21,23...)"' >> /start.sh && \
    echo 'echo ""' >> /start.sh && \
    echo 'echo "============================================================"' >> /start.sh && \
    echo 'echo "运行安全检查命令："' >> /start.sh && \
    echo 'echo "  python3 /opt/security_checker/security_checker.py --help"' >> /start.sh && \
    echo 'echo ""' >> /start.sh && \
    echo 'echo "执行检查 (medium严格度)："' >> /start.sh && \
    echo 'echo "  python3 /opt/security_checker/security_checker.py --strictness medium --output /report.html"' >> /start.sh && \
    echo 'echo ""' >> /start.sh && \
    echo 'echo "执行检查 (high严格度)："' >> /start.sh && \
    echo 'echo "  python3 /opt/security_checker/security_checker.py --strictness high --output /report.html"' >> /start.sh && \
    echo 'echo ""' >> /start.sh && \
    echo 'echo "指定操作系统类型："' >> /start.sh && \
    echo 'echo "  python3 /opt/security_checker/security_checker.py --os-type centos7 --strictness medium"' >> /start.sh && \
    echo 'echo "  python3 /opt/security_checker/security_checker.py --os-type ubuntu20 --strictness medium"' >> /start.sh && \
    echo 'echo "============================================================"' >> /start.sh && \
    echo 'exec "$@"' >> /start.sh && \
    chmod +x /start.sh

CMD ["/start.sh", "/bin/bash"]
