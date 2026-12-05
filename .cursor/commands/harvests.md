> 最新修改时间：2026-12-02 14:39 UTC+8
> 版本号：2.17.0
> 文档状态：生效
> 读取等级：L2（用户发出 /harvests 时由 Cursor 注入）

# 0. 职责定位

仅当用户在本轮发出 `/harvests` 时执行。这是全量收口：提炼知识、记收口账、写提交计划、收回 idle。不走冷启动。不必先 `/implement`。

正路：同窗口，你已验证（fast 小改、`/implement` 之后、或只收分析且你点名）。

拒绝并留在当前阶段：`idle`；刚改编辑器源码且尚未验证（除非你明确只收分析）；仍 `blocked` 且未选择收口。「无新增知识」不是拒绝理由，照常记账收口。

禁止读取：`global_rules/`、runtime 源码、discovery 读序。本对话已有证据则不要重读游标。新窗口仅当 `phase` 为 `awaiting_verify`，或 `route=fast` 且你点名，或你点名只收分析时，只读游标与 `current_scope.json`。

# 1. 执行

1. **知识**：按 [`harvest.md`](./harvest.md) §1 处理 `standards/` 的模块卡。本单 `/harvest` 已收过的不重复；无新增就不改卡。改了模块卡或 `_index` 关键词/跨模块坑时，按 harvest.md §1 热更 `_index` §4（滚动 ≤5）。
2. **收口账** `standards/records/task_outcomes.jsonl`：占用账（不是知识库）。一个 `task_id` 一行，已有则换掉该行，不改其它行。只写四字段：`task_id`、`changed_targets`、`changed_paths`、`recorded_at`。`changed_paths` 只记本单动过的**源码/配置**路径；不记控制面路径（`standards/`、`profiles/`、`targets/`、`contracts/`、`runtime/`、`.cursor/`、`global_rules/` 及 `project_cursor.md` / `AGENTS.md` 等工作区控制文件）。过滤后可为 `[]`，行仍保留占号。不写 `intent`/`promoted`/`discarded` 等旧字段；知识只进模块卡。路径条数不硬截断（约 >20 时可自检是否范围过大，不拒绝收口）。
3. **提交计划**：写计划前按 SVN 仓库身份和仓库相对路径认同源文件，不按本地路径重复列单。同一改动只安排一处提交；源头已提交、外链副本只是版本落后时，只提示同步，不再列一笔。外链副本若还有额外本地改动，先辨明，不直接忽略，也不自动 update、revert 或覆盖。有可交脚本时，收回 idle 前按 [`contracts/_template_commit_plan.json`](../../contracts/_template_commit_plan.json) 覆盖写**活动槽** `contracts/commit_plan.json`，不沿用文件里已有的 status。准备提交的只写入活动计划。还留在本地、且不在目标 `local_only`、也不是候选卡 `write_paths` 的，才直接改 `held_commit_plan.json`：同一目标且同一件事则更新该模块的路径和现状，不新开；换目标或另一件事才新开模块。`local_only` 已经不提交，不进 held，也不进活动计划。不要把留下的先写进计划。这一单全部还不交，才 `etctl hold-plan`（同编号合并路径并保留原阻碍；工作副本先统一斜杠、不区分大小写；未登记的按目录名分开编号，不并成同一个 unknown。然后清空活动槽）。held 不提交、不整份还原。同一文件里兼有要交和要留的改动时，整文件留在模块，不写入活动计划。窗口只检查正在交的那一笔：路径还在模块里就先确认，因为提交会带上该文件的全部本地改动；成功后才划掉正好对上的文件，失败不改 held。非交互 `--unit` 遇重叠要加 `--extract`。目录项成功后不自动拆开。笔数以 10 为参考，按内容浮动。一笔最多 8 个 `.cs`；`.meta` 跟着对应脚本，不计入。单独行为只有一个脚本时保持一笔。同一行为的 `.cs` 与 `.meta` 同笔。`summary` 是本单总任务。每笔 `hook_task` 从该笔 `workspace_path` 对应的 `targets` JSON 的 `hook_tasks` 里选；目标没有这份清单就留空。`paths` 相对 `workspace_path`。没有可交脚本则不写该文件。写完后运行 `py -3 runtime/check-commit-plan.py --fill`。它只看 `Unity/Assets/Scripts` 的 `svn status`。和计划新增符号有交集的漏文件补进未提交笔；满 8 个 `.cs` 就新开一笔。模块路径按工作区匹配。和计划新增符号没有交集的暂留文件视同已覆盖；有交集的不补进计划、不写入 `omitted`，列为「暂留相交，需决定」，`--fill` 与 `--verify` 都因此退出码 1。收口见到这个退出码先停下，等决定后再 idle。目标 `local_only` 静默跳过。活动 `omitted` 只留真排除。
4. 不 `svn commit`，不运行 `commit-units.py`。写进活动槽、准备提交的路径，对已在版本库的文件做一次 `svn update`，不看活卡 `svn_update`，不全树。`?`、`I` 与未入库新文件跳过。冲突或失败则停，计划先不收口。真正提交时仍按 AGENTS，在那一笔提交前再更新一次。
5. 以上写完，且用户没有再要补的内容：`powershell -File runtime/etctl.ps1 idle`。不手改游标、契约、scope。`--fill` 失败或用户还要补时先不要调用；下一轮补完 `standards/` 或 `commit_plan.json` 后再调用。还有未交笔时不删活动槽，没有未交笔则收成空。不 svn、不 promote。
6. stdout 有 `resume_task_id`，且活动槽没有未交笔：再 `powershell -File runtime/etctl.ps1 promote <resume_task_id>`。失败则停并报告候选仍在。还有未交笔时不要提回，候选留着。提交成功且每笔都已提交，或 `hold-plan` 把活动槽清空之后，脚本按 `parked_by` 提回刚收口的那一张。没有这张候选就不动。提回时脚本划掉这张卡 `write_paths` 里正好对上的 held 文件，目录项不拆。提回按勾住时的原阶段（含 implement）。提回的卡若还带着 `resume_task_id`，留在活卡上，等它自己收口再提。
7. idle 之后还能改什么，见 [`AGENTS.md`](../../AGENTS.md)。

# 2. 版本历史

- 2.17.0（2026-12-02）：写提交计划时更新准备提交且已在版本库的路径。
- 2.16.0（2026-11-24）：活动槽没有未交笔时，idle 收成空。
- 2.15.0（2026-11-24）：候选卡 `write_paths` 不进 held。提回时划掉正好对上的文件。
- 2.14.0（2026-11-23）：还有未交笔时不提回。活动槽清空后按 parked_by 提回刚被插的那张。
- 2.13.0（2026-11-19）：收口账只记占用。插队返回链一次只提回刚被打断的那张。