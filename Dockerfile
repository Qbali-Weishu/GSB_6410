FROM centos:7

LABEL description="故意不安全的系统配置 - 用于安全检查工具测试"
LABEL maintainer="Security Checker Test"

ENV container docker

# 安装必要的包
RUN yum -y update && \
    yum -y install openssh-server openssh-clients iptables-services passwd && \
    yum clean all

# ===== 故意创建不安全配置 =====

# 1. 密码策略配置 - 不安全
# 密码最小长度设置为5（不安全）
RUN echo "PASS_MIN_LEN 5" >> /etc/login.defs && \
    # 密码永不过期
    sed -i 's/^PASS_MAX_DAYS.*/PASS_MAX_DAYS   99999/' /etc/login.defs && \
    # 不限制密码历史
    sed -i 's/^PASS_WARN_AGE.*/PASS_WARN_AGE   0/' /etc/login.defs

# 2. PAM配置 - 不安全
# 禁用密码复杂度要求
RUN if [ -f /etc/pam.d/system-auth ]; then \
        # 移除或注释掉pam_pwquality模块的复杂度要求
        sed -i 's/^\(.*pam_pwquality.so.*\)/#\1/' /etc/pam.d/system-auth 2>/dev/null; \
        # 或者添加一个没有复杂度要求的配置
        echo "password    sufficient    pam_unix.so sha512 shadow nullok try_first_pass use_authtok" > /tmp/temp_pam.txt && \
        head -10 /etc/pam.d/system-auth >> /tmp/temp_pam.txt 2>/dev/null || true; \
    fi

# 3. 账户锁定配置 - 不安全
# 不配置账户锁定策略（允许无限次登录尝试）
RUN if [ -f /etc/pam.d/system-auth ]; then \
        # 移除pam_faillock/pam_tally2配置
        sed -i '/pam_faillock.so/d' /etc/pam.d/system-auth 2>/dev/null; \
        sed -i '/pam_tally2.so/d' /etc/pam.d/system-auth 2>/dev/null; \
    fi

# 4. SSH配置 - 不安全
RUN mkdir -p /var/run/sshd && \
    ssh-keygen -A 2>/dev/null || true

# 修改sshd_config为不安全配置
RUN if [ -f /etc/ssh/sshd_config ]; then \
        # 允许root直接登录
        sed -i 's/^#PermitRootLogin.*/PermitRootLogin yes/' /etc/ssh/sshd_config && \
        sed -i 's/^PermitRootLogin.*/PermitRootLogin yes/' /etc/ssh/sshd_config && \
        # 启用密码认证
        sed -i 's/^#PasswordAuthentication.*/PasswordAuthentication yes/' /etc/ssh/sshd_config && \
        sed -i 's/^PasswordAuthentication.*/PasswordAuthentication yes/' /etc/ssh/sshd_config && \
        # 启用X11转发
        sed -i 's/^#X11Forwarding.*/X11Forwarding yes/' /etc/ssh/sshd_config && \
        sed -i 's/^X11Forwarding.*/X11Forwarding yes/' /etc/ssh/sshd_config && \
        # 不配置空闲超时
        sed -i 's/^#ClientAliveInterval.*/ClientAliveInterval 0/' /etc/ssh/sshd_config 2>/dev/null; \
    fi

# 5. 文件权限 - 不安全
# /etc/shadow 设置为可读写（非常危险）
RUN chmod 644 /etc/shadow && \
    chmod 644 /etc/gshadow && \
    # sshd_config权限过于宽松
    chmod 644 /etc/ssh/sshd_config 2>/dev/null || true

# 6. 防火墙配置 - 不安全
# 禁用firewalld
RUN systemctl mask firewalld 2>/dev/null || true && \
    # 清空iptables规则并设置默认策略为ACCEPT
    iptables -F 2>/dev/null || true && \
    iptables -X 2>/dev/null || true && \
    iptables -P INPUT ACCEPT 2>/dev/null || true && \
    iptables -P FORWARD ACCEPT 2>/dev/null || true && \
    iptables -P OUTPUT ACCEPT 2>/dev/null || true

# 创建一个测试用户
RUN useradd -m testuser && \
    echo "testuser:weakpass123" | chpasswd

# 设置root弱密码（仅用于测试）
RUN echo "root:Test123!" | chpasswd

# 复制工具到容器
WORKDIR /opt/security_checker
COPY security_checker.py .
COPY checklist.json .
COPY rules/ ./rules/

# 给脚本执行权限
RUN chmod +x /opt/security_checker/rules/*.sh 2>/dev/null || true

# 暴露SSH端口（虽然配置不安全）
EXPOSE 22

# 创建一个启动脚本
RUN echo '#!/bin/bash' > /start.sh && \
    echo 'echo "=== 故意不安全的系统配置测试镜像 ==="' >> /start.sh && \
    echo 'echo ""' >> /start.sh && \
    echo 'echo "当前不安全配置清单："' >> /start.sh && \
    echo 'echo "1. 密码最小长度: 5 (不安全，应>=8)"' >> /start.sh && \
    echo 'echo "2. 密码有效期: 99999天 (不安全，应<=90)"' >> /start.sh && \
    echo 'echo "3. 密码复杂度: 未配置 (不安全)"' >> /start.sh && \
    echo 'echo "4. 账户锁定: 未配置 (不安全)"' >> /start.sh && \
    echo 'echo "5. SSH root登录: 允许 (不安全，应禁用)"' >> /start.sh && \
    echo 'echo "6. SSH密码认证: 启用 (不安全，应禁用密钥)"' >> /start.sh && \
    echo 'echo "7. SSH X11转发: 启用 (不安全，应禁用)"' >> /start.sh && \
    echo 'echo "8. /etc/shadow权限: 644 (不安全，应000)"' >> /start.sh && \
    echo 'echo "9. sshd_config权限: 644 (不安全，应600)"' >> /start.sh && \
    echo 'echo "10. 防火墙: 未启用 (不安全)"' >> /start.sh && \
    echo 'echo ""' >> /start.sh && \
    echo 'echo "运行安全检查命令："' >> /start.sh && \
    echo 'echo "  python3 /opt/security_checker/security_checker.py --help"' >> /start.sh && \
    echo 'echo "  python3 /opt/security_checker/security_checker.py --os-type centos7 --strictness medium --output /report.html"' >> /start.sh && \
    echo 'exec "$@"' >> /start.sh && \
    chmod +x /start.sh

CMD ["/start.sh", "/bin/bash"]
