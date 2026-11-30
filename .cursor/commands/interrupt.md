> 最新修改时间：2026-11-23 21:15 UTC+8
> 版本号：1.6.0
> 文档状态：生效
> 读取等级：L2（用户发出 /interrupt 时由 Cursor 注入）

# 0. 职责定位

仅当用户在本轮发出 `/interrupt` 时执行。不走冷启动。这一下只换活卡，不改源码。

先 `etctl next-id` 取新号（禁止用对话猜号）。复制 `contracts/_template_scope.json` 写成 `contracts/candidates/<new>.json`，填 `goal`，阶段保持 `discovery` 或 `awaiting_scope`。再跑 `etctl interrupt <new>`。

脚本把当前活卡原样勾进候选。能勾回的阶段是 discovery、awaiting_scope、implement、awaiting_verify。新号升成唯一活卡，`resume_task_id` 只指向刚勾回的那张。被勾回的卡若自己还有 `resume_task_id`，保留。收口后只提回刚被打断的一张。还有未交笔时先不提；活动槽清空后按 `parked_by` 提回。

拒绝并留在当前阶段：活卡 idle（改走 `etctl promote`）；活卡已是 blocked / harvest；勾回后候选会超过 5；活动提交计划还有未交笔（先提交或 `etctl hold-plan`）；活动槽 `task_id` 不是空、也不是当前活卡；活卡审计报告还是 `running`（先 `audit-end` 或 `audit-cancel`）。对得上且每笔都已提交时，脚本先把活动槽收成空。held 不挡。`ready` 的审计报告留在被勾回的卡上。4 或 5 份候选时照常换卡，stdout 带警告。

禁止读取：`global_rules/`、runtime 源码。本对话已有分析包则不要重写。新任务不读活卡写集。

执行：`powershell -File runtime/etctl.ps1 interrupt <task_id>`。失败则停。只消费 stdout。禁止 svn commit。用户确认被打断的窗口已停。

# 1. 版本历史

- 1.6.0（2026-11-23）：还有未交笔时先不提回。活动槽清空后按 parked_by 提回。
- 1.5.0（2026-11-20）：审计还在 running 时拒绝插队。
- 1.4.0（2026-11-19）：活动槽的任务号不是当前活卡时，插队拒绝。
- 1.3.0（2026-11-19）：插队只换卡。新任务直接插，不要求父任务足迹。候选平时 3 份，超过 5 份拒绝。
- 1.2.0（2026-10-30）：新号改由 `etctl next-id`，禁止上下文猜号。
