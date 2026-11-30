> 最新修改时间：2026-11-30 10:40 UTC+8
> 版本号：1.5.0
> 文档状态：生效
> 读取等级：L1（查找或新增编辑目标时读取）

# 0. 职责定位

本文件登记可被任务选中的编辑目标。每个目标一个 JSON，字段契约见 `runtime/schema/target.schema.json`。`target_id` 与磁盘目录名一致。知识在 `standards/`（框架与编辑器工程见 `standards/framework.md`）。走提交计划的目标才写 `hook_tasks`。本地专用（不提交）路径写 `local_only`：相对 `workspace_path`，`/` 结尾为目录，Unity `.meta` 随附；`etctl sync-ignores` 把名字同步进本机 svn 忽略，`commit-units.py` 直接按它拒绝。路径只写在各 JSON 的 `workspace_path`，不写进框架卡。

# 1. 文件索引

- [`trunk.json`](./trunk.json) — 主工程。路径见该文件 `workspace_path`。
- [`SkillEditor.json`](./SkillEditor.json) — 技能编辑器。路径见该文件 `workspace_path`。
- [`BridgeEditor.json`](./BridgeEditor.json) — 转化编辑器。路径见该文件 `workspace_path`。
- [`ActionEditor.json`](./ActionEditor.json) — 动作编辑器。路径见该文件 `workspace_path`。

读取时机：`current_scope.json` 的 `target_id` 对应该文件。

# 2. 版本历史

- 1.5.0（2026-11-30）：干净基线。不保留此前记录。
