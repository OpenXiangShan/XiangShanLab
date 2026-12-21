# XiangShan Bug Test Suites

本目录包含 34 个已交付的 XiangShan bug 复现用例。每个 `issue-*/` 目录包含 `case/`、`artifacts/emulator/`、`run/`、`report/`、`environment/`、`validation/`、`manifest.json` 和 `SHA256SUMS` 等交付内容。

## 分类

| 目录 | 用例数 |
|---|---:|
| `01_前端_Frontend` | 2 |
| `02_后端执行_Backend-Execution` | 0 |
| `03_访存与缓存_Memory-Cache` | 16 |
| `04_控制与系统_Control-System` | 11 |
| `05_向量单元_Vector-Unit` | 5 |
| `06_其他模块_Other` | 0 |

共 34 个用例。

## Emulator 二进制

预编译 emulator 单个约 285–356 MiB，超过 GitHub 100 MiB 单文件限制，因此不进入 Git 仓库，改由 GitHub Release 托管：

- Release: <https://github.com/OpenXiangShan/XiangShanLab/releases/tag/bug-test-suites-34cases-emulators>
- 34 个用例路径对应 24 个唯一 emulator 文件（按 SHA256 去重），合计 6.41 GiB
- 清单：`manifest.tsv`，字段为 `issue_path`、`emulator_file`、`asset_name`、`sha256`
- 恢复目标：`<issue_path>/artifacts/emulator/<emulator_file>`

## 下载与校验

在 `xiangshan-bug-test-suites/` 目录下执行：

```bash
python3 tool/fetch_emulators.py
```

脚本会从 Release 下载附件、校验 SHA256，并写入各用例的 `artifacts/emulator/` 目录。下载完成后，在任一用例目录中可执行：

```bash
sha256sum -c SHA256SUMS
```

常用选项：

```bash
# 只检查本地文件是否齐全且 SHA256 正确
python3 tool/fetch_emulators.py --check

# 预览下载映射
python3 tool/fetch_emulators.py --dry-run

# 指定 Release tag
python3 tool/fetch_emulators.py --tag bug-test-suites-34cases-emulators
```
