# `sail.json` 解压副本命名说明

- 原始附件中的文件名为 `sail.json`。
- 该文件实际内容为 27086 字节、包含 `//` 注释的 Sail 配置文本，并非合法 JSON。
- 为避免按 `.json` 解析时误判，本包仅将解压副本重命名为 `sail.cfg`。
- 原始 tar 附件及共享输入目录均未修改。
- 同目录原始 `README.md` 与 `run.sh` 中的 `sail.json` 是原始附件引用，保持原样；如需直接在该目录复跑，请将命令中的 `sail.json` 替换为 `sail.cfg`。
