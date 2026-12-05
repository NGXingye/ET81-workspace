> 最新修改时间：2026-12-05 17:23 UTC+8
> 版本号：2.37.0
> 文档状态：生效
> 读取等级：L1（新增或修改 `runtime/` 脚本或 schema 前必读）

# 0. 职责定位

本文件是控制面运行时的写法与命名规范。登记与副作用见 [`../runtime/_index.md`](../runtime/_index.md)；准不准碰 SVN/trunk 见 [`code_governance.md`](./code_governance.md)。

替代已删除的 `tools_code.md`。政策只写在 Markdown；路径、阶段、证据只写 JSON。

# 1. 目录与命名

| 种类 | 规则 | 例 |
|---|---|---|
| 目录 | 小写英文；集合用复数 | `runtime/`、`targets/`、`contracts/` |
| 入口脚本 | kebab-case；唯一调度名固定 `etctl.ps1` | `runtime/etctl.ps1` |
| 实现脚本 | kebab-case 动词-名词 | `check-workspace.ps1` |
| 非入口库 | kebab-case；索引标明非独立入口 | `check-helpers.ps1` |
| JSON 数据 | snake_case；与职责同名 | `current_scope.json`、`trunk.json` |
| JSON 字段 | snake_case | `scope_revision`、`read_paths` |
| schema | `<stem>.schema.json`，放 `runtime/schema/` | `current_scope.schema.json` |

禁止：`final`/`new`/`v2`、日期归档、空 `lib/`、未登记脚本、把同一事实写成 MD 键值又写成 JSON。

# 2. 架构

- **调度**：`etctl.ps1` 只解析子命令并调用已登记入口，不内嵌机检政策或 SVN 步骤。`packet` 只读导出工作令，不写文件、不做 `svn update`。`begin-implement` 把活卡升到 implement 后打印 packet，无 SVN。`promote` 仅当活卡 idle 时把候选包写入活卡，无 SVN。**活动槽** `commit_plan.json` 还有未交笔则拒绝（可先 `etctl hold-plan`）；每笔都已提交则先把活动槽重置为空。`held_commit_plan.json` 是按模块的本地未交索引，不拦 promote，也不拦 interrupt，不能直接提交。`interrupt` 在活卡处于 discovery、awaiting_scope、implement、awaiting_verify 时把活卡勾进候选，新号升为 discovery。活动槽还有未交笔，或 `task_id` 不是当前活卡，则拒绝；对得上且已全部提交才先收成空。活卡非空闲时，活动槽 `task_id` 必须是空或就是这张活卡，否则机检报错。返回号只指向刚勾回的那张，被勾回的卡保留自己的返回号。`hold-plan` 把活动槽未交笔按目标合并进同编号模块（路径取并集，保留原阻碍；未登记工作副本按目录名分开编号）并清空活动槽；`restore-plan` 不再整份还原。`guard` 只读判定，不写文件。审计报告 `status` 为 `running`，或 `ready` 且 `land` 不是 `open` 时，`guard` 拒绝改源码。`begin-implement` 在报告 `ready` 时把 `land` 写成 `open`。`audit-begin` 写入单号、修订号和 svn 看不到的路径，并导出 UTF-8 diff。`audit-reopen` 在 ready 时清掉事实再开一审，轮次不动。`audit-rework` 只把 `audit_round` 加 1，最多 2。`audit-end` 核对后改为 ready。`audit-cancel` 在 `running` 时删掉这份报告和 diff。`audit-status` 只读。审计还在 `running` 时 `interrupt` 拒绝。
- **收回空闲**：`etctl idle`。把 scope、游标任务段、契约收成空闲最小形态；游标不改 `source_root`。已是空闲则不写文件。不写版本历史，不升版本号。还有未交笔时不删活动槽，没有未交笔则收成空。不删候选、不 svn、不 promote。删掉这一张活卡的审计报告和同名 diff，不删其它任务的。scope 里的 `resume_task_id` 打印后清掉。任何非空闲阶段都可调用。
- **源码拦截**：`etctl guard <path>`。路径不在游标 `source_root` 与任一 `targets/*.json` 的 `workspace_path` 之下则放行。在其下必须同时满足：`phase` 与 `task_status` 都不是 `idle`，且 `task_status` 为 `in_progress`；`phase=implement` 且契约 `active`，或 `phase=discovery` 且 `route=fast`；路径与 `write_paths` 某一项是同一文件（相对路径相对该目标 `workspace_path`，无目标则相对 `source_root`）；活动 profile 通过菜单校验，`allowed_write` 不是 `workspace_only`，且该路径没有越出菜单，或活卡 `profile_menu` 为 `task`。审计报告 `running`，或 `ready` 且 `land` 不是 `open`，也拒绝。任一不满足则退出码 2。`.cursor/hooks.json` 在写文件工具和会改文件的 shell 之前调用它。
- **一事一入口**：机检与将来的 SVN 预检不得写进同一脚本。
- **数据位置**：活卡范围 → `contracts/current_scope.json`；未开工分析 → `contracts/candidates/<task_id>.json`（平时 3，超过 5 拒绝；新号只经 `etctl next-id`（发号前：活动槽没有未交笔且任务号不是当前非空闲活卡，则收成空；还有未交笔且活卡空闲或对不上，则拒绝，不发号））；活动提交计划 → `contracts/commit_plan.json`；本地未交索引 → `contracts/held_commit_plan.json`（只收不在目标 `local_only`、且这一轮不进活动计划的文件；按模块，无总 `task_id`、无提交状态；`hold-plan` 同编号合并路径并保留原阻碍，跳过 `local_only`；不直接提交；提交成功后才划掉正好对上的文件；`--fill`/`--verify` 按工作区匹配，符号相交只报告不补进且退出码 1，无交集视同已覆盖，不镜像进活动 `omitted`）；编辑目标与本地专用路径 → `targets/<id>.json`（`local_only` 由 `etctl sync-ignores` 同步进本机 svn 忽略）；长期知识 → `standards/<模块>.md`；收口账 → `standards/records/task_outcomes.jsonl`（占用；仅四字段；`changed_paths` 不含控制面；上限 125 行，`etctl idle` 裁到最新 100 行，被契约或候选引用的号保留）；schema → `runtime/schema/`。`promote`、`interrupt`、`idle` 改完候选或活卡号后重写候选索引的候选行与版头时间，不升该索引版本号。写入或删除 `contracts/candidates/*.json` 后，`.cursor/hooks/sync-candidate-index.ps1` 同样重写。候选行不手改。
- **共享解析**：仅当两个入口都要用时，才允许已登记的非入口文件。禁止为尚未存在的命令先建空框架。
- 入口只编排：参数 → 调用检查/读写 JSON → 退出码。

# 3. 方法与 JSON

- `$ErrorActionPreference = 'Stop'`。外部命令非 0 必须停。
- 机检用错误/警告列表。禁止本地数据库或隐藏状态文件。
- 路径只从 `$PSScriptRoot` 推 workspace，从游标读 `source_root`。
- JSON 必须能被 `ConvertFrom-Json` 解析，并符合对应 schema 的必填字段。
- `phase` 取值：`idle` / `discovery` / `awaiting_scope` / `implement` / `awaiting_verify` / `harvest` / `blocked`。
- 分析包（phase≠idle）必须有 `intent`/`size`/`route`。discovery 允许 `unknown`/`unset`；进入 `awaiting_scope` 后必须解析完毕。
- 游标 `task_status` 必须与 phase 对齐：idle；discovery/implement/harvest→`in_progress`；awaiting_scope/awaiting_verify→`awaiting_approval`；blocked→`blocked`。
- `edit_ops`：`in_place` / `add_file` / `delete` / `move`。删除与移动必须写进契约，禁止快路径。
- 快路径 `route=fast` 仅当 size=trivial、intent 为 bug 或 feature、edit_ops 只有 in_place、write_paths≤2。跳过 `awaiting_scope` 与 `/implement`；不跳过分析包、用户授权、用户验证、`etctl check`。契约可保持 discovery。候选包即使 fast 也不能改 trunk。重构、首次无模块探索禁止快路径。
- `allowed_write` 为 `workspace_only` 时禁止改编辑器源码；否则是目录前缀数组。缺文件、坏 JSON、空数组或类型不对时，机检报错，开工在改状态前拒绝，guard 也拒绝。`write_paths` 越出时开工与 guard 拒绝，除非活卡 `profile_menu` 为 `task`。机检对越出仍只警告。`profile_menu` 表示这一整张卡，后加的路径不再问。
- `editor_md_paths`：discovery 允许读的目标编辑器 Markdown，必须是已点名路径。implement 忽略该字段。
- `plan`：分析模型提炼的改法，一行一项，指向 `write_paths`，不粘贴源码。`evidence.note` 写用户关键信息与观察结论。禁止让用户手填。进入 `awaiting_scope` 或 `route=fast` 且 `write_paths` 非空时 `plan` 必填。
- `scope_revision`：活卡范围修订号。建卡取分析包的值（模板为 1），idle 归 0；每次补活卡 +1，并在 `evidence` 记 `amend rN`；`/harvest` 收紧活卡不加。`target_id`、`profile_id` 不随补活卡改变，变了就是新任务；`goal` 可在用户明确继续本卡时改写成更概括的一句。脚本只读它，不自增。
- `implement` 的执行步骤见 [`.cursor/commands/implement.md`](../.cursor/commands/implement.md)。缺 `read_paths` 时等于 `write_paths`；缺 `implement_round` 时视为 1。

# 4. 体积与处置

物理行：软上限 180，硬上限 250。超硬上限不得抬上限或把文件改成 L2 规避。

| 违规 | 只允许 |
|---|---|
| 超 250 行 | 删重复 → 按职责拆成已登记脚本 → 先改 `_index.md` |
| 政策与脚本双写 | 删脚本里的政策，留 MD |
| 路径列表写入 MD 键值 | 改写入对应 JSON |
| 未登记 `.ps1/.py` | 删除或先登记再留 |
| 机检 `TOOL_LINE_MAX` / `TOOL_UNREG` | 按上表处理后重跑 `runtime/etctl.ps1 check` |

# 5. 版本历史

- 2.37.0（2026-12-05）：坏菜单直接拒绝。越出菜单时 guard 与开工同一句，快路径和补卡也走这句。
- 2.36.0（2026-12-02）：审计报告 ready 且 land 未开时，guard 拒绝写源码。开工才打开。
- 2.35.0（2026-11-24）：活动槽没有未交笔时，next-id 和 idle 收成空。还有未交笔且不是当前活卡，next-id 拒绝。
- 2.34.0（2026-11-20）：running 报告可取消。审计进行中不能插队。
- 2.33.0（2026-11-20）：ready 报告可再审。返工轮次由 audit-rework 加。svn 看不到的文件要列出。
