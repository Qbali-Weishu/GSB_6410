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


class SecurityChecker:
    def __init__(self, args):
        self.args = args
        self.os_type = args.os_type
        self.rules_dir = Path(args.rules_dir)
        self.strictness = args.strictness
        self.output = Path(args.output)
        self.targets = args.targets.split(',')
        self.results = {
            "scan_time": datetime.now().isoformat(),
            "os_type": self.os_type,
            "strictness": self.strictness,
            "summary": {
                "total": 0,
                "passed": 0,
                "failed": 0,
                "error": 0
            },
            "checks": []
        }

    def load_checklist(self):
        checklist_path = Path(__file__).parent / "checklist.json"
        with open(checklist_path, 'r', encoding='utf-8') as f:
            return json.load(f)

    def get_rule_files(self):
        rule_files = []
        
        for target in self.targets:
            pattern = f"{target}_*.sh"
            files = list(self.rules_dir.glob(pattern))
            
            os_specific_pattern = f"{target}_{self.os_type}*.sh"
            os_files = list(self.rules_dir.glob(os_specific_pattern))
            
            all_files = set(files) - set(os_files)
            all_files.update(os_files)
            rule_files.extend(sorted(all_files))
        
        return rule_files

    def execute_rule(self, rule_file):
        rule_name = rule_file.stem
        try:
            env = os.environ.copy()
            env['OS_TYPE'] = self.os_type
            env['STRICTNESS'] = self.strictness
            
            result = subprocess.run(
                [str(rule_file)],
                capture_output=True,
                text=True,
                env=env,
                timeout=30
            )
            
            output = result.stdout.strip()
            error = result.stderr.strip()
            return_code = result.returncode
            
            check_result = {
                "id": rule_name,
                "name": self._get_rule_name(rule_name),
                "description": self._get_rule_description(rule_name),
                "category": self._get_category(rule_name),
                "status": "passed" if return_code == 0 else "failed",
                "return_code": return_code,
                "actual_value": output if output else "无输出",
                "expected_value": self._get_expected_value(rule_name),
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
            "account_unlock_time": "账户解锁时间",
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
            "account_unlock_time": "检查账户自动解锁时间",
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
                "password_min_length": ">= 6",
                "password_max_age": "<= 180",
                "account_lockout_threshold": "<= 10",
                "ssh_root_login": "prohibit-password 或 no",
                "file_permission_shadow": "<= 400"
            },
            "medium": {
                "password_min_length": ">= 8",
                "password_max_age": "<= 90",
                "account_lockout_threshold": "<= 5",
                "ssh_root_login": "no",
                "file_permission_shadow": "000"
            },
            "high": {
                "password_min_length": ">= 12",
                "password_max_age": "<= 30",
                "account_lockout_threshold": "<= 3",
                "ssh_root_login": "no",
                "file_permission_shadow": "000"
            }
        }
        return strict_values.get(self.strictness, strict_values["medium"]).get(
            rule_name, "符合安全基线"
        )

    def run(self):
        print(f"开始安全配置检查...")
        print(f"操作系统: {self.os_type}")
        print(f"严格程度: {self.strictness}")
        print(f"规则目录: {self.rules_dir}")
        print("-" * 60)
        
        rule_files = self.get_rule_files()
        
        if not rule_files:
            print(f"错误: 在 {self.rules_dir} 中未找到检查规则脚本")
            sys.exit(1)
        
        print(f"找到 {len(rule_files)} 个检查规则")
        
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
        .header .meta { display: flex; gap: 20px; opacity: 0.9; font-size: 14px; }
        .summary { display: grid; grid-template-columns: repeat(4, 1fr); gap: 15px; margin-bottom: 20px; }
        .summary-card { background: white; padding: 20px; border-radius: 10px; text-align: center; box-shadow: 0 2px 10px rgba(0,0,0,0.05); }
        .summary-card .value { font-size: 36px; font-weight: bold; margin-bottom: 5px; }
        .summary-card .label { font-size: 14px; color: #666; }
        .summary-card.total .value { color: #667eea; }
        .summary-card.passed .value { color: #10b981; }
        .summary-card.failed .value { color: #ef4444; }
        .summary-card.error .value { color: #f59e0b; }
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
        </div>
        
        <div class="checks">
            <h2>📋 检查详情</h2>
            {checks_content}
        </div>
    </div>
</body>
</html>"""
        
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
                            <th width="150">期望值</th>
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
