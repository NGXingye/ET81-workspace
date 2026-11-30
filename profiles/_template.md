> 最新修改时间：2026-10-18 17:52 UTC+8
> 版本号：1.4.0
> 文档状态：草案
> 读取等级：L2（复制为本模块配置后读取）

# 0. 职责定位

本文件是模块配置模板。只填门禁键。预算见 [`../global_rules/kv_budget.md`](../global_rules/kv_budget.md) §3。何时新建见 [`.cursor/commands/harvest.md`](../.cursor/commands/harvest.md)。

# 1. 键（只有 4 项）

- `module_id`：`（与文件名一致）`
- `module_name`：`（中文名）`
- `profile_status`：`draft`
- `allowed_write`：`（目录前缀菜单，相对目标 workspace_path，跨工程写绝对路径，分号分隔；控制面写 workspace_only）`

# 2. 版本历史

- 1.4.0（2026-11-30）：干净基线。不保留此前记录。
