> 最新修改时间：2026-12-30 12:30 UTC+8
> 版本号：1.38.0
> 文档状态：生效
> 读取等级：L2（用户发出 /implement 时由 Cursor 注入）

# 0. 职责定位

首次 `/implement` 用 `begin-implement`。同卡 implement / awaiting_verify 的明确故障反馈或参数微调自动用 `powershell -File runtime/etctl.ps1 continue-implement` 替代 §3 开工命令，不重复问；咨询、只看、跨模块、删除迁移、协议、目标变化及重构不自动续改。失败停手，不自行降级为 begin。`route=fast` 保留原明确同意流程。

每轮完成写入和验证后执行 `etctl release-implement` 释放窗口，保留授权。暂停、验收通过、同一问题三次失败时执行 `etctl close-implement` 并停手。不同窗口先交接，异常遗留占用须用户确认原窗口已停后关闭。无 CODEX_THREAD_ID 时由宿主提供唯一稳定 ET81_SESSION_ID。补路径须明确同意后重新开工绑定范围，不自动扩权。旧卡首次续改无授权须显式开工一次。

本对话已有分析包或 packet 时：不要重读游标、契约、冷启动、蓝图。直接跑命令。

拒绝并留在当前阶段：无活任务；任务只在 `contracts/candidates/`（先 `etctl promote`）；`write_paths` 或 `plan` 为空；target 或 profile 要变（换目标：新开候选，`/close-task` → idle → promote）；只改表（改走 `/close-task`）；`implement_round` 已 3 且 `blocked`。promote 后范围只在 `current_scope.json`（候选文件已删）；scope 只有 `task_id`、`phase`、`scope_revision` 三键是空闲形态，不是被重置。

禁止读取：`global_rules/`、`contracts/_template*`、`runtime/*.ps1` 源码、`runtime/schema/`、`profiles/`（门禁由脚本读）、`targets/*.json`。不要手改契约/游标/scope 来开工（补活卡除外，见下）。禁止重开 discovery。

补活卡（同 `target_id`+`profile_id`，且用户本轮明确说继续本卡——如「补进当前卡」「继续这张」「同类补上」；阶段为 discovery / implement / awaiting_verify）：活卡是合法执行的平台，冷启动建立后增量推进，不因同类补充而重置重写。禁止模型自行判定「同类」后补卡。直接改 `current_scope.json` 与 `current.md`，只追加：`plan` 与 `validation` 加项（`current.md` 的 `acceptance` 不再追加，保持非空，可以是一句指向 `validation`），被新需求推翻的旧项原地改；`goal` 可改写成一句更概括的表述（盖住原需求+新需求），不算换目标；`write_paths` 加项须用户本轮同意。越出菜单时先问：扩大菜单就改 `profiles/<id>.json`；只这一单且活卡还没有 `profile_menu` 才写成 `task`，不升 `scope_revision`。已是 `task` 则这一张卡不再问。guard 拒绝没确认的越出路径。加完跑 `etctl check`，`PROFILE_MENU` 仍只是警告。每次 `scope_revision` +1，并在 `evidence` 追加 `{"path": "user", "note": "amend rN：<用户需求摘要>", "status": "observed"}`（N 为新修订号，一行写短）。不改 `target_id`/`profile_id`；不在 `current.md` 写自由文本（idle 会保留）；不升 `current.md` 版本号。`implement_round` 不因细化重置；plan 原本没有的新需求可重置为 1。`target_id` 或 `profile_id` 要变就是换目标，走新任务。

仅采纳 [设计评估](review.md) 并要求写卡不算开工或续改。评估修订先受 review.md 的阶段限制，符合条件的活卡再沿用上述补卡规则；候选不得走补活卡入口。

# 1. 查卡（按需）

查法：优先 `powershell -File runtime/etctl.ps1 context '模块名 需求关键词 类名'`。命中相关卡且章节完整就不重读索引与卡片；未命中、误命中或缺节再按 [`standards/_index.md`](../../standards/_index.md) 查 1–2 张卡的坑和跨模块约束。已有上下文不重复调用。

何时查（卡已在本对话上下文里就不重读）：

1. 开工时读一次。
2. 出现已读卡没覆盖的模块或关键词时。
3. 同一个问题失败两次时。

优先级：源码、编译结果和用户运行验证高于卡片。卡片是过去踩坑的提示，不是结论。两者冲突时按实际情况走，并在回复或 `verify_feedback` 里把该条标为「疑似过时」；任务中途不改 `standards/`。卡里规则与 `plan` 冲突时停手说明。没命中就当未知领域，谨慎核对源码。

同一思路失败两次：先列出它依赖了哪些卡片条目或假设，逐条对照源码核实，再继续；不要沿同一方向接着打补丁。
# 2. SVN 新鲜度

范围：只对当时的 `write_paths` 做 `svn update`。status 为 `?`、`I` 的本地路径与 `add_file` 新文件不做 update，不算失败。禁止整树 update；不碰 `Library/`、`Res/`、`Bundles/`。基准见 [`AGENTS.md`](../../AGENTS.md)。

记号在 `current_scope.json` 的 `svn_update`，取值 `done` 或 `skipped`。只改这个字段，不升 `scope_revision`。

1. 没有这个字段：`/implement 更新`、`/implement 不更新` 或同一活卡本次开工前已明确的选择直接走 2 或 3，不重复问。未明确才问并停手。
2. 用户要：记 `done` 表示授权策略；实际成功记录由开工入口逐文件维护，不另跑更新。更新后重新读变动文件。
3. 用户不要：记 `skipped`，再改。
4. 后补路径沿用策略，跳过已覆盖文件。未入库、忽略、计划新增不更新，先核实归属。本地已修改的文件同样更新：仓库未再改则保留本地内容，两边都改则合并；合并后重新读这些文件。冲突或失败停手，不自动选边，等用户解决冲突后再 `/implement`。fast 不走开工入口，仍按选择手动核对并更新未覆盖路径，已修改文件同样更新，冲突停手。
5. 用户明确要求整个白名单重新更新：记 `done`，运行 `py -3 -X utf8 runtime/grant.py refresh <task_id>` 后显式重新开工；局部点名不得扩大。

`svn status` / `svn info` 可以看，不因此更新。没更新就下结论时，回复写「基于本地 WC，未对齐最新 SVN」。这一节只管改源码。用户已授权提交时，提交前的更新见 AGENTS，不看这个记号。
# 3. 执行

`powershell -File runtime/etctl.ps1 begin-implement`。失败则停。只消费 stdout。报 `outside profiles/` 时先问：扩大菜单就改 `profiles/<id>.json` 的 `allowed_write`；只这一单就在活卡写 `profile_menu` 为 `task`，不升 `scope_revision`，再开工。已有 `ready` 审计报告且 `land` 未开时，这条命令会把 `land` 写成 `open`，然后再改源码。审计裁定里要改的内容走这一轮，不另开口令。

- 首次（`implement_round` 为 1 且无 `verify_feedback`）：先查卡（见 §1），再按 `plan` 改 `write_paths`。只打开这些文件核对后改。禁止通读 `read_paths`、禁止重推改法、禁止把本单扩成 `plan` 未写的重构。文件与 plan 明显不符则停手。
- 开工核对 `plan`：trunk 或本地控制工程的脚本是否写了拆 / 合 / 不动及理由（信号见 [`code_structure.md`](../../standards/code_structure.md)，按需查卡）；技能流水线任务末行是否写了本次让 [`skill_spec.md`](../../standards/skill_spec.md) 前进哪一步、是否新增约定或补丁。缺了不拒绝、不为此改 `plan`，在开工回复里补一句判断；新增补丁由 `/harvest` 登记。
- 测不过：追加 `verify_feedback`，实施轮次最多记 3，不以总轮次判同一缺陷。仅核对相关源码；新增路径须明确授权。审计返工见 [`audit-apply.md`](./audit-apply.md)。
- 同一逻辑问题第三次改完仍未解决：停手，不改第四次，不因此 `blocked`，不增加 `implement_round`。在 `evidence` 加一条，写问题和断点（类型与方法），不升 `scope_revision`。能用 Unity MCP 下断点并读到数据就自己取数；不能就列出断点，请用户在 Rider 打断并回传数据。结论写入 `evidence` 后停住，等用户再发 `/implement` 才按结论改。

首次与续改均按 §2 核对增量更新。按 AGENTS §3.5 随代码补注释，不留到用户验收后。写复杂方法时先标清非显然的职责边界，长流程在关键阶段转换处说明先后依赖。

交付前在释放写权限前复查本轮差异，逐块检查：

- 数据：实例键与配置号、特殊值、默认项与排序、选中状态的唯一来源、同步字段与展示容量限制。
- 时序：初始化与回收、异步返回时对象或场景失效、事件解绑、首次执行与重进恢复、扣费与防重复。
- 分支：客户端与服务端谁裁定、提前返回或兜底的业务原因、不能直接使用常规 API 的条件。

命中非显然约束却缺注释、或旧注释与实现矛盾时，先补齐再交付。只写已核实的原因；已有说明不重复。无此类约束不强加注释。禁止读编辑器 md。`etctl check` 后请用户验证。不要自动 harvest，不要 `svn commit`。

# 4. 版本历史

- 1.38.0（2026-12-30）：区分评估修订与实施授权。

- 1.37.0（2026-12-29）：开工更新本地已修改文件并由 SVN 合并，冲突才停手。
- 1.36.0（2026-12-24）：主动补关键中文注释，交付前按数据、时序和分支复核改动
- 1.35.0（2026-12-24）：同卡持续实施授权，SVN 按路径增量更新
- 1.34.0（2026-12-18）：接入按需查卡和文档版头自动维护流程。
