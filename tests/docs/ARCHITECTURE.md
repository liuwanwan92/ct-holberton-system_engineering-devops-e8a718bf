# 框架架构说明

## 设计理念

本测试框架专为 **ALX/Holberton DevOps 练习脚本仓库** 设计，解决以下核心痛点：

- 脚本在作者目录能跑，换环境就挂
- 连续执行两遍结果不一致（幂等性问题）
- 权限、符号链接、重定向类题目副作用互相污染
- CRLF 行尾导致 Linux 下 shebang 报错

### 为什么纯 Shell、零依赖？

- 运维/DevOps 练习本身就是 Shell 脚本，用 Shell 测试最自然
- 不需要安装 bats、shunit2 等外部框架
- bash ≥ 4.0（关联数组）+ coreutils 即可运行
- 可直接 `bash tests/run_tests.sh` 一键跑通

## 目录结构

```
tests/
├── run_tests.sh          ← 全局入口
├── config.sh             ← 全局常量
├── lib/                  ← 7 个可 source 的模块
│   ├── tap.sh            ← TAP v13 协议输出
│   ├── crlf.sh           ← CRLF 透明处理
│   ├── sandbox.sh        ← 沙箱隔离
│   ├── script_runner.sh  ← 脚本执行封装
│   ├── assert.sh         ← 17 个断言函数
│   ├── preconditions.sh  ← 测试数据工厂
│   └── env_utils.sh      ← 环境变量映射
├── suites/               ← 7 个测试套件
│   ├── test_0x00_shell_basics.sh
│   ├── test_0x01_shell_permissions.sh
│   ├── test_0x02_shell_redirections.sh
│   ├── test_0x03_shell_variables.sh
│   ├── test_0x04_loops.sh
│   ├── test_0x05_processes.sh
│   └── test_0x06_regex_ruby.sh
├── skip_list.sh          ← 不可测目录映射
└── docs/                 ← 本文档
```

## 数据流

```
练习脚本 → sandbox_stage(CRLF 剥离) → 沙箱目录
                                          ↓
run_tests.sh → source suite → run_script → bash 执行 → 捕获 stdout/stderr/exit
                                          ↓
                                        assert 断言 → TAP ok/not ok
                                          ↓
                                        tap_summary → 汇总报告
```

## 沙箱隔离模型

每个测试函数独立创建临时目录：

```
sandbox_create("test_name")
  → mktemp -d /tmp/selftest_test_name_XXXXX
  → cd 进入沙箱
  → 设置 _SANDBOX_DIR

run_script(...)
  → 在 subshell 中 cd $_SANDBOX_DIR
  → 执行 CRLF 剥离后的脚本副本
  → 捕获输出

sandbox_cleanup()
  → rm -rf 沙箱目录
  → cd 回到原始目录
```

全局 trap EXIT 确保即使测试中断也能清理所有沙箱。

## CRLF 处理策略

**永不修改仓库原文件**。三层透明处理：

1. **crlf_prepare**: 拷贝到沙箱时 `tr -d '\r'`
2. **_prepare_script**: 创建临时副本时剥离 CR
3. **crlf_audit**: 独立审计模式，仅扫描不修改

## 三种执行模式

| 模式 | 函数 | 用于 | 示例 |
|------|------|------|------|
| 正常执行 | `run_script` | 产出输出或副作用 | `pwd`, `mkdir`, `chmod` |
| 管道输入 | `run_script_with_stdin` | 从 stdin 读取 | `sort\|uniq`, `tr`, `rev` |
| source 执行 | `run_script_sourced` | 设置变量/alias | `BETTY=`, `alias ls=` |

## 扩展新测试类别

1. 在 `suites/` 下创建 `test_0xNN_name.sh`
2. 定义 `run_suite_0xNN()` 函数
3. 框架会自动发现并运行

详见 `WRITING_TESTS.md`。
