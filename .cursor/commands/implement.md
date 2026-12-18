> 最新修改时间：2026-12-18 22:13 UTC+8
> 版本号：1.34.0
> 文档状态：生效
> 读取等级：L2（用户发出 /implement 时由 Cursor 注入）

# 0. 职责定位

仅当用户在本轮发出 `/implement` 时执行。`route=fast` 的小改走分析包 + 用户同意，不必本口令。越出菜单时同样先问，再写。guard 没看到 `profile_menu` 为 `task` 会拒绝这一次写入。

本对话已有分析包或 packet 时：不要重读游标、契约、冷启动、蓝图。直接跑命令。

拒绝并留在当前阶段：无活任务；任务只在 `contracts/candidates/`（先 `etctl promote`）；`write_paths` 或 `plan` 为空；target 或 profile 要变（换目标：新开候选，`/harvests` → idle → promote）；只改表（改走 `/harvests`）；`implement_round` 已 3 且 `blocked`。promote 后范围只在 `current_scope.json`（候选文件已删）；scope 只有 `task_id`、`phase`、`scope_revision` 三键是空闲形态，不是被重置。

禁止读取：`global_rules/`、`contracts/_template*`、`runtime/*.ps1` 源码、`runtime/schema/`、`profiles/`（门禁由脚本读）、`targets/*.json`。不要手改契约/游标/scope 来开工（补活卡除外，见下）。禁止重开 discovery。

补活卡（同 `target_id`+`profile_id`，且用户本轮明确说继续本卡——如「补进当前卡」「继续这张」「同类补上」；阶段为 discovery / implement / awaiting_verify）：活卡是合法执行的平台，冷启动建立后增量推进，不因同类补充而重置重写。禁止模型自行判定「同类」后补卡。直接改 `current_scope.json` 与 `current.md`，只追加：`plan` 与 `validation` 加项（`current.md` 的 `acceptance` 不再追加，保持非空，可以是一句指向 `validation`），被新需求推翻的旧项原地改；`goal` 可改写成一句更概括的表述（盖住原需求+新需求），不算换目标；`write_paths` 加项须用户本轮同意。越出菜单时先问：扩大菜单就改 `profiles/<id>.json`；只这一单且活卡还没有 `profile_menu` 才写成 `task`，不升 `scope_revision`。已是 `task` 则这一张卡不再问。guard 拒绝没确认的越出路径。加完跑 `etctl check`，`PROFILE_MENU` 仍只是警告。每次 `scope_revision` +1，并在 `evidence` 追加 `{"path": "user", "note": "amend rN：<用户需求摘要>", "status": "observed"}`（N 为新修订号，一行写短）。不改 `target_id`/`profile_id`；不在 `current.md` 写自由文本（idle 会保留）；不升 `current.md` 版本号。`implement_round` 不因细化重置；plan 原本没有的新需求可重置为 1。`target_id` 或 `profile_id` 要变就是换目标，走新任务。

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
2. 用户要：更新一次，记 `done`，再改。
3. 用户不要：记 `skipped`，再改。
4. 已是 `done` 或 `skipped`：不再更新。后补的路径也不自动更新。本单自己的编译错误也不更新。
5. 用户明确说再更新：再更新一次当时的 `write_paths`，记 `done`。

`svn status` / `svn info` 可以看，不因此更新。没更新就下结论时，回复写「基于本地 WC，未对齐最新 SVN」。这一节只管改源码。用户已授权提交时，提交前的更新见 AGENTS，不看这个记号。
# 3. 执行

`powershell -File runtime/etctl.ps1 begin-implement`。失败则停。只消费 stdout。报 `outside profiles/` 时先问：扩大菜单就改 `profiles/<id>.json` 的 `allowed_write`；只这一单就在活卡写 `profile_menu` 为 `task`，不升 `scope_revision`，再开工。已有 `ready` 审计报告且 `land` 未开时，这条命令会把 `land` 写成 `open`，然后再改源码。审计裁定里要改的内容走这一轮，不另开口令。

- 首次（`implement_round` 为 1 且无 `verify_feedback`）：先查卡（见 §1），再按 `plan` 改 `write_paths`。只打开这些文件核对后改。禁止通读 `read_paths`、禁止重推改法、禁止把本单扩成 `plan` 未写的重构。文件与 plan 明显不符则停手。
- 开工核对 `plan`：trunk 或本地控制工程的脚本是否写了拆 / 合 / 不动及理由（信号见 [`code_structure.md`](../../standards/code_structure.md)，按需查卡）；技能流水线任务末行是否写了本次让 [`skill_spec.md`](../../standards/skill_spec.md) 前进哪一步、是否新增约定或补丁。缺了不拒绝、不为此改 `plan`，在开工回复里补一句判断；新增补丁由 `/harvest` 登记。
- 测不过：保持 implement，追加 `verify_feedback`，`implement_round+1`；按 §1 的触发条件决定是否再查卡，再读 `read_paths` 并思考。可把与现有 `write_paths` 同目录或被其直接引用的文件追加进包。满 3 轮 `blocked`。审计返工不走这一轮，见 [`audit-apply.md`](./audit-apply.md)。
- 同一逻辑问题第三次改完仍未解决：停手，不改第四次，不因此 `blocked`，不增加 `implement_round`。在 `evidence` 加一条，写问题和断点（类型与方法），不升 `scope_revision`。能用 Unity MCP 下断点并读到数据就自己取数；不能就列出断点，请用户在 Rider 打断并回传数据。结论写入 `evidence` 后停住，等用户再发 `/implement` 才按结论改。

按 §2 决定是否更新。已记下则跳过。本单改到的脚本，注释只按 AGENTS §3：用 Unity 类型名和 API 名写抽象的一条，不举例子，不照抄文件里已有注释。改完删掉复述、例子和含糊句。没碰到的旧注释不动。禁止读编辑器 md。`etctl check` 后请用户验证。不要自动 harvest，不要 `svn commit`。

# 4. 版本历史

- 1.34.0（2026-12-18）：接入按需查卡和文档版头自动维护流程。
- 1.33.0（2026-12-18）：同次开工的明确更新选择不再重复询问。
- 1.32.0（2026-12-05）：快路径和补卡越出菜单时先问。guard 拒绝没确认的越出。`profile_menu` 覆盖这一整张卡。
- 1.31.0（2026-12-05）：越出写入菜单时开工先问。扩大菜单，或只这一单记 `profile_menu`。
- 1.30.0（2026-12-02）：这一节只管改源码。提交前的更新不看 svn_update。
