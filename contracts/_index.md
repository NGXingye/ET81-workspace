> 最新修改时间：2026-12-29 12:05 UTC+8
> 版本号：1.30.0
> 文档状态：生效
> 读取等级：L1（查找开工契约时读取）

# 0. 职责定位

本文件是 `contracts/` 的目录索引。活卡只有一张（`current.md` + `current_scope.json`）。未开工分析可停在 `candidates/`（平时 3，超过 5 拒绝），不是第二张活契约，不能 `/implement`，不能改 trunk。

# 1. 文件索引

- [`_template.md`](./_template.md)  
  职责：空闲/开工字段模板与省略规则。  
  读取时机：复制或重置 `current.md` 前。
- [`_template_scope.json`](./_template_scope.json)  
  职责：分析阶段数据包模板（intent/size/route/路径/证据/`plan`）。  
  读取时机：进入 discovery 或填写 `current_scope.json` 前。
- [`_template_commit_plan.json`](./_template_commit_plan.json)  
  职责：活动提交计划模板。笔数以 10 为参考；一笔最多 8 个 `.cs`。  
  读取时机：`/close-task` 写活动槽 `commit_plan.json` 前。
- [`commit_plan.json`](./commit_plan.json)  
  职责：**活动**提交计划槽。`/close-task` 写入；`commit-units` 默认读此文件；promote 只拦此槽未交笔。新开任务不手改本文件。没有未交笔且任务号不是当前非空闲活卡时，`next-id` 收成空；`idle` 在没有未交笔时也收成空。还有未交笔且活卡空闲或任务号对不上，`next-id` 拒绝。`omitted` 只记本槽真排除（不含 held 未交笔、不含 targets `local_only`）。  
  读取时机：收口写计划、授权提交、promote 前。
- [`held_commit_plan.json`](./held_commit_plan.json)  
  职责：按模块记还能以后提交、但这轮不进活动计划的文件。目标 `local_only` 已经不提交，不进本文件。被插的卡的 `write_paths` 不收；提回时划掉正好对上的文件，目录项不拆。对话点名留下的一块直接改本文件：同一目标且同一件事更新原模块，换目标或另一件事才新开。每模块有归属目标、路径、意图、阻碍、来源任务号。无总 `task_id`，无提交状态，不能直接提交。`hold-plan` 只在活动槽整单都不交时，按目标合并进同编号模块（路径取并集，保留原阻碍，跳过 `local_only`）并清空活动槽；未登记的工作副本按目录名分开编号。`restore-plan` 不整份还原。不拦 promote。活动槽 `--fill`/`--verify` 按工作区匹配：无符号交集视同已覆盖，有交集只报告不补进，退出码 1。提交成功后才划掉正好对上的文件，目录项不自动拆开。`--dry-run` 不核销。空骨架：`modules=[]`。  
  读取时机：对话里点名留下一块，或下一单要避开这些路径时。
- [`held_commit_plan.t059.json`](./held_commit_plan.t059.json)  
  职责：t059 迁出前的原件，只读。白名单、无逻辑差、备份和控制面路径留在这里，没有收进模块。  
  读取时机：核对这次迁移时。
- [`current.md`](./current.md)  
  职责：唯一活契约（目标、验收、本单 workspace 写集）。空闲时仅 2 个最小字段。  
  读取时机：`project_cursor.md` 的 `contract_ref` 指向本文件时。
- [`current_scope.json`](./current_scope.json)  
  职责：机读范围（phase、路径、证据、`plan`、`editor_md_paths`）。implement 工作令由 `etctl begin-implement` / `packet` 从此导出。  
  读取时机：与 `current.md` 同时；`/implement` 只消费命令 stdout，不要为开工手改本文件；同 target+profile 且用户明确继续本卡时按 `implement.md`「补活卡」追加（goal 可概括改写）。
- [`candidates/_index.md`](./candidates/_index.md)  
  职责：未开工分析包（平时 3，超过 5 拒绝）。活卡 idle 后用户点名 `etctl promote <task_id>`。插队由 `etctl interrupt` 把活卡勾进本目录（可含 implement），新任务升成活卡。  
  读取时机：活卡占用时新开分析窗口。
- `audit/<task_id>.json`  
  职责：可选审计报告，旁边可有同名 `.diff`（UTF-8 统一 diff）。`etctl audit-begin` 按活卡号创建，写入单号、修订号。文件不在或被忽略的路径记入 skipped。未入库但文件在的整文件写入 diff。`audit-reopen` 在 ready 时清掉事实再开一审。`audit-rework` 只加轮次，最多 2。`audit-cancel` 在 `running` 时删掉这份报告和 diff。模型只填事实，并给每条 `findings` 标方向。`findings` 最多 7 条。`old_logic` 最多 2 条。`out_of_scope` 最多 1 条。不占候选名额，没有模板。`status=running` 时不改源码，也不能插队。idle 只删这一张的 json 和 diff；插队留下 ready 的报告，提回后还能消费。  
  读取时机：用户发出 `/audit` 或 `/audit-apply` 时。

# 2. 版本历史

- 1.30.0（2026-11-24）：新开任务不手改活动槽。没有未交笔时 next-id 和 idle 收成空。
- 1.29.0（2026-11-24）：未入库但文件在的整文件进 diff。被插的卡的 write_paths 不进 held。
- 1.28.0（2026-11-24）：审计 diff 为 UTF-8 统一 diff。findings 最多 7 条，old_logic 最多 2 条。
- 1.27.0（2026-11-20）：审计事实按六个方向归类。范围外最多 1 条。
- 1.26.0（2026-11-20）：running 报告可取消。审计进行中不能插队。