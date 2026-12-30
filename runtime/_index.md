> 最新修改时间：2026-12-29 16:41 UTC+8
> 版本号：2.54.0
> 文档状态：生效
> 读取等级：L1（新增或修改 runtime 下脚本前必读）

# 0. 职责定位

本文件登记 `runtime/` 内允许存在的脚本与 schema。未出现在本表中的 `.ps1` / `.py` **禁止存在**。

写法见 [`../global_rules/runtime_code.md`](../global_rules/runtime_code.md)。不得替代 [`../global_rules/code_governance.md`](../global_rules/code_governance.md) 的 SVN 授权规则。

# 1. 文件索引

- [`etctl.ps1`](./etctl.ps1)  
  职责：运行时调度入口（`check`、`status`、`packet`、`begin-implement`、`promote`、`interrupt`、`guard`、`idle`、`sync-ignores`、`hold-plan`、`restore-plan`、`next-id`、`audit-begin`、`audit-reopen`、`audit-rework`、`audit-end`、`audit-cancel`、`audit-status`）。  
  副作用：开工与续改可按授权增量更新 SVN。`sync-ignores` 只写本机 svn 配置（先备份）。`packet` 只读导出活卡工作令。`promote <task_id>` 仅 idle 时把候选写入活卡。`interrupt <task_id>` 把活卡勾进 candidates，新号升活卡。这两条和 `idle` 写完后重写候选索引的候选行。
  入口：`powershell -File runtime/etctl.ps1 <command> [<task_id>]`
- [`grant.py`](./grant.py)  
  职责：开工和续改核对范围指纹、窗口租用及逐文件 SVN 更新。本地已修改的已入库文件也更新并合并，合并后仍为已修改则继续；冲突或其它异常状态停手。本地台账 `.et81-local/` 不入库。`release-implement` 释放窗口，`close-implement` 撤销授权但保留更新记录。
- [`begin-implement.ps1`](./begin-implement.ps1)  
  职责：把活卡升到 implement，再导出 packet。菜单无效，或 `write_paths` 越出前缀且活卡不是 `profile_menu` 为 `task`，都在改状态前拒绝。  
  副作用：经 grant.py 预检及增量更新后写游标、`current.md`、`current_scope.json`。仅显式开工可打开 ready 报告的 land。
  非独立入口，由 `etctl.ps1 begin-implement` 调用。
- [`promote.ps1`](./promote.ps1)  
  职责：活卡 idle 时把候选写入活卡。`parked` 包按原阶段提回（含 implement），卡上的 `resume_task_id` 一并提回。**活动槽** `commit_plan.json` 还有未交笔则拒绝（可先 `etctl hold-plan` 暂留）；每笔都已提交则先把活动槽重置为空。`held_commit_plan.json` **不挡** promote。提回时划掉这张卡 `write_paths` 里正好对上的 held 文件，目录项不拆。`-ParkedBy` 只认 `parked_by` 等于该号的一张候选；没有则不提，多张则拒绝。  
  副作用：写游标、`current.md`、`current_scope.json`、候选索引候选行；可能重置提交计划；删除候选 JSON。无 SVN。  
  非独立入口，由 `etctl.ps1 promote` 调用。
- [`interrupt.ps1`](./interrupt.ps1)  
  职责：把活卡（discovery/awaiting_scope/implement/awaiting_verify）勾进 candidates，新号以 discovery 升活卡。`resume_task_id` 只指向刚勾回的那张；被勾回的卡保留自己的返回号。活动槽还有未交笔，或 `task_id` 不是当前活卡，则拒绝。对得上且已全部提交才先收成空。勾回后超过 5 份拒绝，4 或 5 份只警告。held 不拦。不看父任务足迹。不删 `contracts/audit/<task_id>.json`。报告还是 `running` 时拒绝。  
  副作用：写游标、`current.md`、`current_scope.json`、候选 JSON、候选索引候选行；可能重置活动提交计划。无 SVN。  
  非独立入口，由 `etctl.ps1 interrupt` 调用。
- [`candidate-index.ps1`](./candidate-index.ps1)  
  职责：按候选目录里的 JSON 和游标 `task_id` 重写 `contracts/candidates/_index.md` 的候选行与版头时间。不升版本号。摘要取 `goal` 第一句，勾回的包带「勾回」。  
  副作用：写该索引。无 SVN。  
  非独立入口，由 `promote.ps1`、`interrupt.ps1`、`idle.ps1` dot-source。`.cursor/hooks/sync-candidate-index.ps1` 在候选 JSON 写入或删除后调用。机检调用其中的对照函数。
- [`check-workspace.ps1`](./check-workspace.ps1)  
  职责：机检实现（文档、游标、契约、JSON 范围、候选包、知识索引、脚本登记与体积）。知识索引检查：`standards/_index.md` 的链接都存在，且每个 `profiles/<id>.json` 都被某张 `standards/<模块>.md` 点名。边界：目标 `local_only` 不在本机 svn global-ignores 里（`IGNORE_DRIFT`）、`write_paths` 越出 profile 前缀时机检警告 `PROFILE_MENU`，开工则拒绝，除非活卡 `profile_menu` 为 `task`。活卡非空闲时，活动槽 `task_id` 必须是空或就是这张活卡。`source_root` 对上的目标 `editor` 为 `other` 时，不查 Unity 版本文件。  
  副作用：无。非独立入口，由 `etctl.ps1 check` 调用。
- [`check-helpers.ps1`](./check-helpers.ps1)  
  职责：机检函数库（版头、键值、行数、JSON、基线 Unity 版本（读 `standards/framework.md`）、候选包、知识索引）。  
  副作用：无。非独立入口，由 `check-workspace.ps1`、`begin-implement.ps1`、`promote.ps1`、`interrupt.ps1` dot-source。
- [`boundary.ps1`](./boundary.ps1)  
  职责：边界函数库（目标 JSON 与 `local_only` 校验、本地专用名单、本机 svn `global-ignores` 解析、profile 前缀菜单比对）。`$script:ProfilePrefixStrict` 改为 `$true` 则越出前缀由警告变为拒绝。  
  副作用：无。非独立入口，由 `check-workspace.ps1`、`begin-implement.ps1`、`sync-svn-ignores.ps1` dot-source。
- [`sync-svn-ignores.ps1`](./sync-svn-ignores.ps1)  
  职责：把所有目标 `local_only` 的文件名或目录名（连同 `.meta`）补进本机 `%APPDATA%\Subversion\config` 的 `global-ignores`（TortoiseSVN 同读）；已有记号保留，只补缺的。`-DryRun` 只打印差异。  
  副作用：写该配置，写前备份为 `config.bak-<时间>`。不调 svn。  
  非独立入口，由 `etctl.ps1 sync-ignores [-DryRun]` 调用。
- [`hold-plan.ps1`](./hold-plan.ps1)  
  职责：`hold` 把活动槽未交笔按目标合并进同编号模块（路径取并集，保留原阻碍）并清空活动槽。工作副本先统一斜杠并忽略大小写。未登记目标按目录名分开编号，不共用 `unknown`。命中目标 `local_only` 的路径不收进模块。同一路径已在别的模块则拒绝。清空后按 `parked_by` 提回刚被插的那张。`restore` 不把索引还原成提交计划。  
  副作用：只写两个计划 JSON。无 SVN。  
  非独立入口，由 `etctl.ps1 hold-plan` / `restore-plan` 调用。
- [`next-id.ps1`](./next-id.ps1)  
  职责：算出下一活卡号。占用集 = `task_outcomes` ∪ 活卡（游标/契约/scope）∪ 候选文件名 ∪ `commit_plan` 的 `task_id` ∪ held 模块 `source_task`（跳过 `none`）；取 `t`+数字最大号 +1，三位补零。发号前先看活动槽：没有未交笔、且任务号不是当前非空闲活卡，收成空；还有未交笔且活卡空闲或对不上，拒绝发号。  
  副作用：可能把已结清的活动槽收成空。不删未交笔。无 SVN。非独立入口，由 `etctl.ps1 next-id` 调用。
- [`commit-units.py`](./commit-units.py)  
  职责：命令行列出每笔，输入编号回车提交，已提交变灰并留在窗口。`--unit` 只交点名的那一笔。`--held` 直接拒绝。路径命中目标 `local_only`（含 `.meta`）直接拒绝；未入库路径遇 svn `I` 拒绝，否则先 `svn add`。只检查正在交的那一笔是否还在 held：窗口确认后才提交，成功后划掉正好对上的文件；非交互遇重叠须 `--extract`。失败不改 held。说明写入 UTF-8 文件再 `svn commit -F --encoding utf-8`。每笔都已提交后按 `parked_by` 提回被插的候选；没有这张候选则不动。  
  副作用：可 `svn add` 并 `svn commit` 该笔路径。无 `--all`。`--dry-run` 不提交、不核销。  
  入口：双击仓库根目录 `commit.cmd`。模型用 `py -3 runtime/commit-units.py --unit <id>`。窗口里 `r` 重新读取计划，`v` 验证 `Unity/Assets/Scripts` 是否还有漏提交或已标注文件，`d` 只读核对计划路径是否落后仓库。
- [`check-commit-fresh.py`](./check-commit-fresh.py)
  职责：只看待交笔路径。`svn status -u` 对照仓库；落后则打印 `BASE:HEAD` 差异并提示先更新再合并。未入库跳过。冲突单独报出。
  副作用：无。不 `svn update`，不提交。
  入口：`py -3 runtime/check-commit-fresh.py`。提交窗口 `d` 调用。
- [`idle.ps1`](./idle.ps1)  
  职责：把活卡收成空闲。scope、游标任务段、契约一次写回最小形态。已是空闲则不写文件。不写版本历史。还有未交笔时不删活动槽；没有未交笔则收成空。不删候选、不 svn、不 promote。删掉这一张活卡的审计报告和同名 diff，不删其它任务的。有 `resume_task_id` 时打印后清掉。收成空闲后重写候选索引的候选行。收口账超过 125 行时删最旧的行留 100 行，活卡、`current.md` 与候选包（`task_id`/`parent_task_id`/`resume_task_id`）引用的号不删。  
  非独立入口，由 `etctl.ps1 idle` 调用。
- [`guard.ps1`](./guard.ps1)  
  职责：源码写入门禁。`etctl guard <path>` 在写 `source_root` 或任一目标 `workspace_path` 下的文件前判定；不通过则退出码 2。不写文件、无 SVN。规则见 `global_rules/runtime_code.md`。  
  入口：`powershell -File runtime/etctl.ps1 guard <path>`。Cursor 钩子 `.cursor/hooks/guard-source.ps1` 在写工具和会改文件的 shell 前调用本脚本。
- [`audit-reference.py`](./audit-reference.py)
  `etctl audit-reference '路径关键词'` 只列候选。追加 `-Docs '相对路径|相对路径' -Symbol '具体符号'` 只读命中片段。限 trunk 同修订 running 审计，无缓存、无 SVN 写入。
- [`knowledge.py`](./knowledge.py)
  `etctl context '关键词'` 只读返回至多两张卡的速览、坑和跨模块约束。`etctl docs '相对路径|相对路径'` 只读生成基线；编辑后加 `-Before <基线> -Bump minor -Note '摘要'`，只更新有变化的文档和必要的知识索引。`-DryRun` 预览。新卡在创建前取基线。
- [`test-control.py`](./test-control.py)
  `py -3 runtime/test-control.py`：隔离副本测试收口和裁决，不写真实工作副本。
- [`finalize.py`](./finalize.py)
  `etctl diagnose` 只读；`etctl finalize <task_id>` 核验计划与收口记录，调用 idle，失败回滚。无 SVN 写入。
- [`plan_review.py`](./plan_review.py)
  提交检查的文件裁决与指纹，非独立入口。
- [`check-commit-plan.py`](./check-commit-plan.py)  
  职责：核对 Scripts。仅自动补配套 meta，符号相交需确认，不自动扩大脚本范围。
  副作用：`--fill` 或用户确认后的 `--exclude <相对路径> --workspace <工作副本> --note <原因>` 写活动计划。无 SVN 写入。
  入口：`py -3 runtime/check-commit-plan.py --fill` 或 `--verify`。
- [`held_paths.py`](./held_paths.py)  
  职责：按工作区匹配 held 模块路径。目录项覆盖其下文件。`strike` 只划掉正好对上的文件，目录项保留并提示改成剩余文件列表。  
  副作用：`strike` 写 `contracts/held_commit_plan.json`。无 SVN。  
  非独立入口，由 `commit-units.py` 与 `check-commit-plan.py` 调用。
- [`schema/target.schema.json`](./schema/target.schema.json)  
  职责：`targets/<id>.json` 的字段契约。
- [`schema/profile.schema.json`](./schema/profile.schema.json)  
  职责：`profiles/<id>.json` 的字段契约。正好 4 个键。`allowed_write` 为 `workspace_only` 或目录前缀数组。
- [`schema/current_scope.schema.json`](./schema/current_scope.schema.json)  
  职责：活卡 scope 与候选分析包的字段契约（候选另需 `goal`）。
- [`schema/commit_plan.schema.json`](./schema/commit_plan.schema.json)  
  职责：活动槽 `contracts/commit_plan.json` 的字段契约。笔数以 10 为参考；一笔最多 8 个 `.cs`。`omitted` 记录不纳入的 Scripts 改动。
- [`audit-report.ps1`](./audit-report.ps1)  
  职责：审计报告的字段核对、held 重合、跳过路径和 diff 指纹。多出来的字段拒绝，避免改法混进事实。文件不在或被忽略才记入 `skipped`。未入库但文件在的整文件写入 diff。  
  副作用：无。非独立入口，由 `audit.ps1` 与 `check-workspace.ps1` dot-source。
- [`audit.ps1`](./audit.ps1)  
  职责：`audit-begin` 在 implement 或 awaiting_verify 且还没有报告时创建 `contracts/audit/<task_id>.json`，写入单号、`scope_revision`、diff 指纹、held 重合、`skipped` 和 `land` 为 `closed`，并导出 `contracts/audit/<task_id>.diff`（UTF-8 统一 diff；为空则不开审）。`audit-reopen` 只在 `ready` 时清掉事实再开一审，轮次不动，`land` 重新写成 `closed`。`audit-rework` 只把 `audit_round` 加 1，最多 2，不改事实。`audit-end` 核对事实条目后改为 ready；单号与文件名不一致则拒绝。`audit-cancel` 只在 `running` 或 JSON 坏了时删掉报告和同名 diff。`audit-status` 只读对照修订号和 diff。没有模板。  
  副作用：begin 与 reopen 写报告和 diff；rework 只改轮次数字；end 只把 `status` 改成 ready；cancel 删除这份 running 报告。可能调用 `svn diff`。不改源码。  
  非独立入口，由 `etctl.ps1` 调用。机检 dot-source 其中的对照函数。
- [`schema/audit.schema.json`](./schema/audit.schema.json)  
  职责：审计报告字段契约。只收事实，不收改法。`findings` 带 `dimension`。`findings` 最多 7 条。`old_logic` 最多 2 条。`out_of_scope` 最多 1 条。  
- [`schema/held_work.schema.json`](./schema/held_work.schema.json)  
  职责：`contracts/held_commit_plan.json` 的字段契约。按模块记这轮不交、以后还能交的文件。不收目标 `local_only`，不记提交状态。

# 2. 版本历史

- 2.54.0（2026-12-29）：开工更新本地已修改文件并由 SVN 合并，冲突才停手。
- 2.53.0（2026-12-24）：同卡持续实施授权，SVN 按路径增量更新
- 2.52.0（2026-12-24）：提交窗口可只读核对计划路径是否落后仓库
- 2.51.0（2026-12-21）：仅在审计中按疑点参考 SVN 文档，独立核实后再提炼知识。
- 2.50.0（2026-12-18）：按需读取知识，按正文变更维护文档版头和历史。
