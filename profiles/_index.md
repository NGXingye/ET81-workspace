> 最新修改时间：2026-11-30 10:40 UTC+8
> 版本号：1.0.0
> 文档状态：生效
> 读取等级：L1（查找模块配置时读取）

# 0. 职责定位

本文件是 `profiles/` 的目录索引。每个配置只有 4 个键。`allowed_write` 是目录前缀菜单（相对目标 `workspace_path`，跨工程写绝对路径）：discovery 从中挑 `write_paths`，越出时 `begin-implement` 与机检警告（`runtime/boundary.ps1` 一处开关可改成拒绝）；值为 `workspace_only` 时 guard 拒绝源码写入。实际可写以活卡 `write_paths` 为准。禁区与本地专用在 `targets/<id>.json`，禁改的具体文件写在对应卡片。行为、风险与验证在 [`../standards/_index.md`](../standards/_index.md)，不要写进配置正文。活动配置由 `project_cursor.md` 的 `active_profile` 引用。implement 不打开本目录。

# 1. 文件索引

- [`_template.md`](./_template.md)  
  职责：模块配置模板（只有 4 个键）。  
  读取时机：新建 `profiles/<module_id>.md` 前。
- [`control.md`](./control.md)  
  职责：控制面自身任务；`allowed_write` 为 `workspace_only`。  
  读取时机：`active_profile` 为 `control` 时。

# 2. 版本历史

- 1.0.0（2026-11-30）：干净基线。不保留此前记录。
