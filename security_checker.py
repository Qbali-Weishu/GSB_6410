#!/usr/bin/env python3
"""
系统配置安全检查工具 - 用于等保测评和日常加固后的配置检查
"""

import argparse
import json
import os
import subprocess
import sys
from datetime import datetime
from pathlib import Path


REQUIRED_SCRIPTS = {
    "password": [
        "password_min_length.sh",
        "password_max_age.sh",
        "password_complexity.sh",
        "password_history.sh"
    ],
    "account": [
        "account_lockout_threshold.sh",
        "account_lockout_duration.sh",
        "account_unlock_time.sh"
    ],
    "ssh": [
        "ssh_root_login.sh",
        "ssh_password_auth.sh",
        "ssh_x11_forwarding.sh",
        "ssh_idle_timeout.sh",
        "ssh_allow_users.sh"
    ],
    "file": [
        "file_permission_passwd.sh",
        "file_permission_shadow.sh",
        "file_permission_group.sh",
        "file_permission_gshadow.sh",
        "file_permission_ssh_config.sh"
    ],
    "firewall": [
        "firewall_status.sh",
        "firewall_default_policy.sh",
        "firewall_open_ports.sh"
    ]
}


OS_SPECIFIC_CONFIGS = {
    "centos7": {
        "pam_files": ["/etc/pam.d/system-auth"],
        "ssh_config": "/etc/ssh/sshd_config",
        "login_defs": "/etc/login.defs",
        "firewall_service": "firewalld",
        "package_manager": "yum"
    },
    "centos8": {
        "pam_files": ["/etc/pam.d/system-auth"],
        "ssh_config": "/etc/ssh/sshd_config",
        "login_defs": "/etc/login.defs",
        "firewall_service": "firewalld",
        "package_manager": "dnf"
    },
    "ubuntu18": {
        "pam_files": ["/etc/pam.d/common-auth", "/etc/pam.d/common-password"],
        "ssh_config": "/etc/ssh/sshd_config",
        "login_defs": "/etc/login.defs",
        "firewall_service": "ufw",
        "package_manager": "apt"
    },
    "ubuntu20": {
        "pam_files": ["/etc/pam.d/common-auth", "/etc/pam.d/common-password"],
        "ssh_config": "/etc/ssh/sshd_config",
        "login_defs": "/etc/login.defs",
        "firewall_service": "ufw",
        "package_manager": "apt"
    },
    "debian10": {
        "pam_files": ["/etc/pam.d/common-auth", "/etc/pam.d/common-password"],
        "ssh_config": "/etc/ssh/sshd_config",
        "login_defs": "/etc/login.defs",
        "firewall_service": "ufw",
        "package_manager": "apt"
    }
}


class SecurityChecker:
    def __init__(self, args):
        self.args = args
        self.os_type = args.os_type
        self.rules_dir = Path(args.rules_dir)
        self.strictness = args.strictness
        self.output = Path(args.output)
        self.targets = args.targets.split(',')
        self.os_config = OS_SPECIFIC_CONFIGS.get(self.os_type, OS_SPECIFIC_CONFIGS["centos7"])
        self.missing_scripts_list = []
        self.results = {
            "scan_time": datetime.now().isoformat(),
            "os_type": self.os_type,
            "strictness": self.strictness,
            "os_config": self.os_config,
            "summary": {
                "total": 0,
                "passed": 0,
                "failed": 0,
                "error": 0,
                "missing": 0
            },
            "missing_scripts": [],
            "checks": []
        }

    def load_checklist(self):
        checklist_path = Path(__file__).parent / "checklist.json"
        with open(checklist_path, 'r', encoding='utf-8') as f:
            return json.load(f)

    def validate_rules(self):
        """校验每个类别下脚本是否齐全"""
        print("校验检查脚本完整性...")
        print(f"  操作系统类型: {self.os_type}")
        print(f"  使用配置: PAM={self.os_config['pam_files']}, SSH={self.os_config['ssh_config']}")
        
        missing_scripts = []
        
        for target in self.targets:
            if target not in REQUIRED_SCRIPTS:
                print(f"  警告: 未知的检查类别 '{target}'")
                continue
            
            required = REQUIRED_SCRIPTS[target]
            for script in required:
                script_path = self.rules_dir / script
                if not script_path.exists():
                    missing_scripts.append(f"{target}/{script}")
                else:
                    if not os.access(script_path, os.X_OK):
                        print(f"  为 {script} 添加执行权限...")
                        os.chmod(script_path, 0o755)
        
        self.missing_scripts_list = missing_scripts
        self.results["missing_scripts"] = missing_scripts
        
        if missing_scripts:
            print("-" * 60)
            print("错误: 以下检查脚本缺失:")
            for script in missing_scripts:
                print(f"  - {script}")
            print("-" * 60)
            self.results["summary"]["missing"] = len(missing_scripts)
            return False
        
        print("  ✓ 所有检查脚本完整")
        return True

    def get_rule_files(self):
        rule_files = []
        
        for target in self.targets:
            if target not in REQUIRED_SCRIPTS:
                continue
            
            for script in REQUIRED_SCRIPTS[target]:
                script_path = self.rules_dir / script
                if script_path.exists():
                    rule_files.append(script_path)
        
        return rule_files

    def parse_script_output(self, output):
        """解析脚本输出，提取actual_value和expected_value"""
        actual_value = ""
        expected_value = ""
        
        for line in output.split('\n'):
            line = line.strip()
            if line.startswith("actual_value="):
                actual_value = line[len("actual_value="):]
            elif line.startswith("expected_value="):
                expected_value = line[len("expected_value="):]
        
        return actual_value, expected_value

    def execute_rule(self, rule_file):
        rule_name = rule_file.stem
        try:
            env = os.environ.copy()
            env['OS_TYPE'] = self.os_type
            env['STRICTNESS'] = self.strictness
            env['PAM_FILES'] = ':'.join(self.os_config['pam_files'])
            env['SSH_CONFIG'] = self.os_config['ssh_config']
            env['LOGIN_DEFS'] = self.os_config['login_defs']
            
            result = subprocess.run(
                ["bash", str(rule_file)],
                capture_output=True,
                text=True,
                env=env,
                timeout=30
            )
            
            output = result.stdout.strip()
            error = result.stderr.strip()
            return_code = result.returncode
            
            actual_value, expected_value = self.parse_script_output(output)
            
            if not actual_value:
                actual_value = output if output else "无输出"
            
            if not expected_value:
                expected_value = self._get_expected_value(rule_name)
            
            check_result = {
                "id": rule_name,
                "name": self._get_rule_name(rule_name),
                "description": self._get_rule_description(rule_name),
                "category": self._get_category(rule_name),
                "status": "passed" if return_code == 0 else "failed",
                "return_code": return_code,
                "actual_value": actual_value,
                "expected_value": expected_value,
                "error": error if error else None
            }
            
            return check_result
            
        except subprocess.TimeoutExpired:
            return {
                "id": rule_name,
                "name": self._get_rule_name(rule_name),
                "description": self._get_rule_description(rule_name),
                "category": self._get_category(rule_name),
                "status": "error",
                "return_code": -1,
                "actual_value": "执行超时",
                "expected_value": self._get_expected_value(rule_name),
                "error": "脚本执行超时（30秒）"
            }
        except Exception as e:
            return {
                "id": rule_name,
                "name": self._get_rule_name(rule_name),
                "description": self._get_rule_description(rule_name),
                "category": self._get_category(rule_name),
                "status": "error",
                "return_code": -1,
                "actual_value": "执行失败",
                "expected_value": self._get_expected_value(rule_name),
                "error": str(e)
            }

    def _get_rule_name(self, rule_name):
        name_map = {
            "password_min_length": "密码最小长度",
            "password_complexity": "密码复杂度要求",
            "password_history": "密码历史记录",
            "password_max_age": "密码最大有效期",
            "account_lockout_threshold": "账户锁定阈值",
            "account_lockout_duration": "账户锁定时长",
            "account_unlock_time": "账户解锁策略",
            "ssh_root_login": "SSH根用户登录",
            "ssh_password_auth": "SSH密码认证",
            "ssh_x11_forwarding": "SSH X11转发",
            "ssh_allow_users": "SSH允许用户列表",
            "ssh_idle_timeout": "SSH空闲超时",
            "file_permission_passwd": "/etc/passwd文件权限",
            "file_permission_shadow": "/etc/shadow文件权限",
            "file_permission_group": "/etc/group文件权限",
            "file_permission_gshadow": "/etc/gshadow文件权限",
            "file_permission_ssh_config": "SSH配置文件权限",
            "firewall_status": "防火墙状态",
            "firewall_default_policy": "防火墙默认策略",
            "firewall_open_ports": "防火墙开放端口"
        }
        return name_map.get(rule_name, rule_name)

    def _get_rule_description(self, rule_name):
        desc_map = {
            "password_min_length": "检查密码最小长度是否符合安全要求",
            "password_complexity": "检查密码复杂度要求是否启用",
            "password_history": "检查密码历史记录数量是否限制",
            "password_max_age": "检查密码最大有效期是否设置",
            "account_lockout_threshold": "检查账户登录失败锁定阈值",
            "account_lockout_duration": "检查账户锁定后持续时间",
            "account_unlock_time": "检查账户自动解锁策略",
            "ssh_root_login": "检查是否禁止root用户直接SSH登录",
            "ssh_password_auth": "检查是否启用密码认证",
            "ssh_x11_forwarding": "检查是否禁用X11转发",
            "ssh_allow_users": "检查是否配置了允许的SSH用户列表",
            "ssh_idle_timeout": "检查SSH空闲超时设置",
            "file_permission_passwd": "检查/etc/passwd文件权限是否为644",
            "file_permission_shadow": "检查/etc/shadow文件权限是否为000或400",
            "file_permission_group": "检查/etc/group文件权限是否为644",
            "file_permission_gshadow": "检查/etc/gshadow文件权限是否为000或400",
            "file_permission_ssh_config": "检查sshd_config文件权限是否为600",
            "firewall_status": "检查防火墙是否启用并运行",
            "firewall_default_policy": "检查防火墙默认策略是否为拒绝",
            "firewall_open_ports": "检查开放端口是否符合安全基线"
        }
        return desc_map.get(rule_name, "安全配置检查")

    def _get_category(self, rule_name):
        categories = {
            "password": "密码策略",
            "account": "账户锁定",
            "ssh": "SSH配置",
            "file": "文件权限",
            "firewall": "防火墙规则"
        }
        for prefix, category in categories.items():
            if rule_name.startswith(prefix):
                return category
        return "其他检查"

    def _get_expected_value(self, rule_name):
        strict_values = {
            "low": {
                "password_min_length": "minlen >= 6",
                "password_max_age": "PASS_MAX_DAYS <= 180天",
                "password_complexity": "low严格度不强制要求复杂度",
                "password_history": "remember >= 5",
                "account_lockout_threshold": "deny <= 10次",
                "account_lockout_duration": "unlock_time <= 900秒 (15分钟)",
                "account_unlock_time": "允许自动解锁 (low严格度)",
                "ssh_root_login": "PermitRootLogin = no 或 prohibit-password",
                "ssh_password_auth": "PasswordAuthentication = no (推荐)",
                "ssh_x11_forwarding": "X11Forwarding = no",
                "ssh_allow_users": "已配置AllowUsers或AllowGroups (推荐)",
                "ssh_idle_timeout": "总超时 <= 1800秒 (30分钟)",
                "file_permission_passwd": "权限 = 644",
                "file_permission_shadow": "权限 <= 400",
                "file_permission_group": "权限 = 644",
                "file_permission_gshadow": "权限 <= 400",
                "file_permission_ssh_config": "权限 = 600",
                "firewall_status": "防火墙已启用并运行",
                "firewall_default_policy": "默认策略为 DROP 或 REJECT",
                "firewall_open_ports": "开放端口数 <= 20 (允许: 22,80,443)"
            },
            "medium": {
                "password_min_length": "minlen >= 8",
                "password_max_age": "PASS_MAX_DAYS <= 90天",
                "password_complexity": "已启用密码复杂度 (minclass >= 2)",
                "password_history": "remember >= 10",
                "account_lockout_threshold": "deny <= 5次",
                "account_lockout_duration": "unlock_time <= 600秒 (10分钟)",
                "account_unlock_time": "禁止自动解锁，需管理员手动解锁",
                "ssh_root_login": "PermitRootLogin = no",
                "ssh_password_auth": "PasswordAuthentication = no",
                "ssh_x11_forwarding": "X11Forwarding = no",
                "ssh_allow_users": "已配置AllowUsers或AllowGroups (白名单模式)",
                "ssh_idle_timeout": "总超时 <= 900秒 (15分钟)",
                "file_permission_passwd": "权限 = 644",
                "file_permission_shadow": "权限 = 000 或 400",
                "file_permission_group": "权限 = 644",
                "file_permission_gshadow": "权限 = 000 或 400",
                "file_permission_ssh_config": "权限 = 600",
                "firewall_status": "防火墙已启用并运行",
                "firewall_default_policy": "默认策略为 DROP 或 REJECT",
                "firewall_open_ports": "开放端口数 <= 10 (仅限必需: 22,80,443)"
            },
            "high": {
                "password_min_length": "minlen >= 12",
                "password_max_age": "PASS_MAX_DAYS <= 30天",
                "password_complexity": "已启用密码复杂度 (minclass >= 3)",
                "password_history": "remember >= 24",
                "account_lockout_threshold": "deny <= 3次",
                "account_lockout_duration": "unlock_time <= 300秒 (5分钟)",
                "account_unlock_time": "禁止自动解锁，需管理员手动解锁",
                "ssh_root_login": "PermitRootLogin = no",
                "ssh_password_auth": "PasswordAuthentication = no",
                "ssh_x11_forwarding": "X11Forwarding = no",
                "ssh_allow_users": "已配置AllowUsers (严格白名单模式)",
                "ssh_idle_timeout": "总超时 <= 300秒 (5分钟)",
                "file_permission_passwd": "权限 = 644",
                "file_permission_shadow": "权限 = 000",
                "file_permission_group": "权限 = 644",
                "file_permission_gshadow": "权限 = 000",
                "file_permission_ssh_config": "权限 = 600",
                "firewall_status": "防火墙已启用并运行",
                "firewall_default_policy": "默认策略为 DROP",
                "firewall_open_ports": "开放端口数 <= 5 (高度限制: 仅22)"
            }
        }
        return strict_values.get(self.strictness, strict_values["medium"]).get(
            rule_name, "符合安全基线要求"
        )

    def run(self):
        print(f"开始安全配置检查...")
        print(f"操作系统: {self.os_type}")
        print(f"严格程度: {self.strictness}")
        print(f"规则目录: {self.rules_dir}")
        print("-" * 60)
        
        if not self.validate_rules():
            self._generate_report()
            print("错误: 检查脚本不完整，报告已生成但检查未执行")
            sys.exit(1)
        
        rule_files = self.get_rule_files()
        
        if not rule_files:
            print(f"错误: 在 {self.rules_dir} 中未找到检查规则脚本")
            sys.exit(1)
        
        print(f"找到 {len(rule_files)} 个检查规则")
        print("-" * 60)
        
        for rule_file in rule_files:
            print(f"执行: {rule_file.name}...", end=" ", flush=True)
            result = self.execute_rule(rule_file)
            self.results["checks"].append(result)
            
            if result["status"] == "passed":
                print("✓ 通过")
            elif result["status"] == "failed":
                print("✗ 失败")
            else:
                print("! 错误")
        
        self._update_summary()
        self._generate_report()
        
        print("-" * 60)
        print(f"检查完成! 总计: {self.results['summary']['total']}")
        print(f"通过: {self.results['summary']['passed']} | 失败: {self.results['summary']['failed']} | 错误: {self.results['summary']['error']}")
        if self.results['summary']['missing'] > 0:
            print(f"缺失脚本: {self.results['summary']['missing']}")
        print(f"报告已生成: {self.output}")

    def _update_summary(self):
        total = len(self.results["checks"])
        passed = sum(1 for c in self.results["checks"] if c["status"] == "passed")
        failed = sum(1 for c in self.results["checks"] if c["status"] == "failed")
        error = sum(1 for c in self.results["checks"] if c["status"] == "error")
        
        self.results["summary"]["total"] = total
        self.results["summary"]["passed"] = passed
        self.results["summary"]["failed"] = failed
        self.results["summary"]["error"] = error

    def _generate_report(self):
        output_path = self.output
        
        if output_path.suffix == '.json':
            self._generate_json_report()
        else:
            self._generate_html_report()

    def _generate_json_report(self):
        with open(self.output, 'w', encoding='utf-8') as f:
            json.dump(self.results, f, ensure_ascii=False, indent=2)

    def _generate_html_report(self):
        html_template = """<!DOCTYPE html>
<html lang="zh-CN">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>系统配置安全检查报告</title>
    <style>
        * { margin: 0; padding: 0; box-sizing: border-box; }
        body { font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, "Helvetica Neue", Arial, sans-serif; background: #f5f7fa; padding: 20px; }
        .container { max-width: 1200px; margin: 0 auto; }
        .header { background: linear-gradient(135deg, #667eea 0%, #764ba2 100%); color: white; padding: 30px; border-radius: 10px; margin-bottom: 20px; }
        .header h1 { font-size: 24px; margin-bottom: 10px; }
        .header .meta { display: flex; flex-wrap: wrap; gap: 15px; opacity: 0.9; font-size: 14px; }
        .summary { display: grid; grid-template-columns: repeat(5, 1fr); gap: 15px; margin-bottom: 20px; }
        .summary-card { background: white; padding: 20px; border-radius: 10px; text-align: center; box-shadow: 0 2px 10px rgba(0,0,0,0.05); }
        .summary-card .value { font-size: 36px; font-weight: bold; margin-bottom: 5px; }
        .summary-card .label { font-size: 14px; color: #666; }
        .summary-card.total .value { color: #667eea; }
        .summary-card.passed .value { color: #10b981; }
        .summary-card.failed .value { color: #ef4444; }
        .summary-card.error .value { color: #f59e0b; }
        .summary-card.missing .value { color: #8b5cf6; }
        .missing-section { background: #ede9fe; border: 1px solid #c4b5fd; border-radius: 10px; padding: 15px; margin-bottom: 20px; }
        .missing-section h3 { color: #5b21b6; font-size: 16px; margin-bottom: 10px; }
        .missing-section ul { list-style-position: inside; color: #6d28d9; }
        .missing-section li { padding: 5px 0; }
        .checks { background: white; border-radius: 10px; padding: 20px; box-shadow: 0 2px 10px rgba(0,0,0,0.05); }
        .checks h2 { font-size: 18px; margin-bottom: 15px; padding-bottom: 10px; border-bottom: 2px solid #e5e7eb; }
        .category-section { margin-bottom: 25px; }
        .category-title { font-size: 16px; font-weight: 600; color: #374151; margin-bottom: 10px; padding-left: 10px; border-left: 4px solid #667eea; }
        .check-table { width: 100%; border-collapse: collapse; font-size: 14px; }
        .check-table th { background: #f9fafb; padding: 12px; text-align: left; font-weight: 600; color: #374151; border-bottom: 2px solid #e5e7eb; }
        .check-table td { padding: 12px; border-bottom: 1px solid #f3f4f6; vertical-align: top; }
        .check-table tr:hover { background: #f9fafb; }
        .status-badge { display: inline-block; padding: 4px 12px; border-radius: 20px; font-weight: 600; font-size: 12px; }
        .status-passed { background: #d1fae5; color: #065f46; }
        .status-failed { background: #fee2e2; color: #991b1b; }
        .status-error { background: #fef3c7; color: #92400e; }
        .value-cell { max-width: 300px; word-break: break-all; font-family: 'Courier New', monospace; font-size: 13px; }
        .error-text { color: #ef4444; font-style: italic; }
        @media (max-width: 768px) {
            .summary { grid-template-columns: repeat(2, 1fr); }
            .check-table { font-size: 12px; }
            .check-table th, .check-table td { padding: 8px; }
        }
    </style>
</head>
<body>
    <div class="container">
        <div class="header">
            <h1>🔒 系统配置安全检查报告</h1>
            <div class="meta">
                <span>📅 扫描时间: {scan_time}</span>
                <span>💻 操作系统: {os_type}</span>
                <span>⚡ 严格程度: {strictness}</span>
            </div>
        </div>
        
        <div class="summary">
            <div class="summary-card total">
                <div class="value">{total}</div>
                <div class="label">总计检查</div>
            </div>
            <div class="summary-card passed">
                <div class="value">{passed}</div>
                <div class="label">✓ 通过</div>
            </div>
            <div class="summary-card failed">
                <div class="value">{failed}</div>
                <div class="label">✗ 失败</div>
            </div>
            <div class="summary-card error">
                <div class="value">{error}</div>
                <div class="label">! 错误</div>
            </div>
            <div class="summary-card missing">
                <div class="value">{missing}</div>
                <div class="label">? 缺失脚本</div>
            </div>
        </div>
        
        {missing_section}
        
        <div class="checks">
            <h2>📋 检查详情</h2>
            {checks_content}
        </div>
    </div>
</body>
</html>"""
        
        missing_section = ""
        if self.results["missing_scripts"]:
            missing_items = "\n".join([f"            <li>{script}</li>" for script in self.results["missing_scripts"]])
            missing_section = f"""
        <div class="missing-section">
            <h3>⚠️ 缺失的检查脚本 ({len(self.results['missing_scripts'])} 项)</h3>
            <ul>
{missing_items}
            </ul>
        </div>"""
        
        checks_by_category = {}
        for check in self.results["checks"]:
            category = check["category"]
            if category not in checks_by_category:
                checks_by_category[category] = []
            checks_by_category[category].append(check)
        
        checks_content = ""
        for category, checks in checks_by_category.items():
            table_rows = ""
            for check in checks:
                status_class = f"status-{check['status']}"
                status_text = {
                    "passed": "通过",
                    "failed": "失败",
                    "error": "错误"
                }.get(check["status"], check["status"])
                
                error_display = ""
                if check["error"]:
                    error_display = f'<br><span class="error-text">错误: {check["error"]}</span>'
                
                table_rows += f"""
                <tr>
                    <td><span class="status-badge {status_class}">{status_text}</span></td>
                    <td>
                        <strong>{check['name']}</strong><br>
                        <small style="color: #666;">{check['description']}</small>
                    </td>
                    <td class="value-cell">{check['actual_value']}{error_display}</td>
                    <td class="value-cell">{check['expected_value']}</td>
                </tr>"""
            
            checks_content += f"""
            <div class="category-section">
                <div class="category-title">📌 {category}</div>
                <table class="check-table">
                    <thead>
                        <tr>
                            <th width="80">状态</th>
                            <th width="200">检查项</th>
                            <th>实际值</th>
                            <th width="200">期望值</th>
                        </tr>
                    </thead>
                    <tbody>{table_rows}
                    </tbody>
                </table>
            </div>"""
        
        html = html_template.format(
            scan_time=self.results["scan_time"],
            os_type=self.results["os_type"],
            strictness=self.results["strictness"],
            total=self.results["summary"]["total"],
            passed=self.results["summary"]["passed"],
            failed=self.results["summary"]["failed"],
            error=self.results["summary"]["error"],
            missing=self.results["summary"]["missing"],
            missing_section=missing_section,
            checks_content=checks_content
        )
        
        with open(self.output, 'w', encoding='utf-8') as f:
            f.write(html)


def load_argument_definitions():
    checklist_path = Path(__file__).parent / "checklist.json"
    with open(checklist_path, 'r', encoding='utf-8') as f:
        return json.load(f)


def create_argument_parser():
    arg_defs = load_argument_definitions()
    
    parser = argparse.ArgumentParser(
        description="系统配置安全检查工具 - 用于等保测评和日常加固后的配置检查",
        formatter_class=argparse.RawDescriptionHelpFormatter
    )
    
    for arg_def in arg_defs:
        keyword = arg_def["keyword"]
        dest = keyword.lstrip('-').replace('-', '_')
        parser.add_argument(
            keyword,
            dest=dest,
            help=f"{arg_def['desc']} (默认: {arg_def['default']})",
            default=arg_def['default'],
            required=arg_def['must']
        )
    
    return parser


def main():
    parser = create_argument_parser()
    args = parser.parse_args()
    
    checker = SecurityChecker(args)
    checker.run()


if __name__ == "__main__":
    main()
