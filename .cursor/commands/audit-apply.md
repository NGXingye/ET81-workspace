> 最新修改时间：2026-12-02 14:14 UTC+8
> 版本号：1.3.0
> 文档状态：生效
> 读取等级：L2（用户发出 /audit-apply 时由 Cursor 注入）

# 0. 职责定位

仅当用户在本轮发出 `/audit-apply` 时，在原来的实现窗口执行。不走冷启动。先 `powershell -File runtime/etctl.ps1 audit-status`。失败则停。`revision_match` 为 false，或 `diff_match` 为 false，先说明报告过期，等用户决定还要不要消费。`diff_match` 为 unknown 只说明指纹没取到，不算过期。

每一条都要写明采纳、驳回或延后，并写一句理由。不能静默跳过。`ready` 只表示报告可以处理，不是实现通过。代码跟上后来的 `plan`、只是旧 goal 没改：驳回，不把实现改回旧 goal。推断还缺运行证据：可以延后到复现，不把推断当成已经证实的缺陷去改。

`label` 为 `bug`：可以改，也可以不改。要改须用户把目标说清。这一轮只裁定，不改源码，不改活卡。不明白就追问，然后停。目标明确后，用户发 `/implement` 才改，动作和实现同一套，不另开口令。报告是 `ready` 且 `land` 不是 `open` 时，钩子拒绝写源码。`audit_round` 仍只由 `audit-rework` 加，最多 2；这一轮不跑它。返工并重新验证之后，要再审就在新的 `/audit` 里跑 `audit-reopen`。加 `write_paths` 或越出 profile 须用户本轮同意。`target_id` 或 `profile_id` 要变就新开任务。

`label` 为 `intentional` 且 `goal_relation` 为 `direct`：停下来问用户。不决定推翻旧设计，还是收下这次需求。

`label` 为 `unknown`：问用户，或去问写这段代码的人。

全部驳回，或用户明确说不改：结束，不改源码。

收割沿用 [`harvest.md`](./harvest.md)。审计报告不进模块卡。`etctl idle` 只删这一张的报告。插队不删，提回后还能消费。

# 1. 版本历史

- 1.3.0（2026-12-02）：裁定这一轮不改源码。要落地由用户发 `/implement`。
- 1.2.0（2026-11-23）：依据不一致的条目驳回，不改回旧 goal。缺运行证据的推断可以延后。
- 1.1.0（2026-11-20）：返工轮次只由 audit-rework 加，最多 2。再审走 audit-reopen。
- 1.0.0（2026-11-20）：原窗口逐条裁审计事实。故意和需求冲突时停下问用户。
