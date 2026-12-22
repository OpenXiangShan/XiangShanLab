# XiangShan Bug Test Suites

本目录包含 34 个已交付的 XiangShan bug 复现用例。每个 `issue-*/` 目录包含 `case/`、`artifacts/emulator/`、`artifacts/references/`（如有）、`run/`、`report/`、`environment/`、`validation/`、`manifest.json` 和 `SHA256SUMS` 等交付内容。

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

## Emulator 信息

预编译 emulator 二进制（`artifacts/emulator/emu-*`）不进入 Git 仓库，也不会被同步脚本复制、提交或推送。每个用例通过 `artifacts/emulator/README.md` 记录对应 emulator 的文件名、commit、配置、大小与 SHA256 等信息。

- emulator 路径：34 个
- 唯一 emulator 文件（按 SHA256 去重）：24 个
- 去重后总大小：6.41 GiB（6882080336 bytes）
- 本地使用：按各用例 `artifacts/emulator/README.md` 和 `manifest.tsv` 准备对应 emulator 后执行 `sha256sum -c SHA256SUMS`
- 资产清单：`manifest.tsv`，字段为 `issue_path`、`emulator_file`、`asset_name`、`sha256`

## Reference 信息

参考模型与辅助运行库二进制（`artifacts/references/` 下的 `.so`、`.so.*` 等非文本文档/脚本文件）不进入 Git 仓库，也不会被同步脚本复制、提交或推送。每个包含 `artifacts/references/` 的用例通过 `artifacts/references/README.md` 记录对应参考模型的文件名、commit、来源、大小、SHA256 和依赖信息。

- reference 二进制路径：20 个
- 唯一 reference 二进制（按 SHA256 去重）：9 个
- reference 去重后总大小：16.64 MiB（17451792 bytes）
- 本地使用：按各用例 `artifacts/references/README.md` 准备对应参考模型/运行库后执行 `sha256sum -c SHA256SUMS`
