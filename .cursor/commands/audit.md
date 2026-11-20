> 最新修改时间：2026-11-20 20:55 UTC+8
> 版本号：1.2.0
> 文档状态：生效
> 读取等级：L2（用户发出 /audit 时由 Cursor 注入）

# 0. 职责定位

仅当用户在本轮发出 `/audit` 时执行。不走冷启动。可选：用户已经验证过，又怀疑这次改动是补丁时才走。这一窗只写事实，不改源码，不给改法。

活卡须是 `implement` 或 `awaiting_verify`。第一次审跑 `powershell -File runtime/etctl.ps1 audit-begin`。报告已经是 `ready`、上一轮事实已经消费完、要再审返工后的代码时，跑 `audit-reopen`。它清掉 `findings` 和 `old_logic`，刷新修订号、指纹、`skipped` 和 diff，`audit_round` 保持不变。`running` 时不要 reopen，也不要 begin。失败则停。只消费 stdout。不要另抄模板。

只改 `findings`、`old_logic` 和 `result`。不要改 `task_id`、`scope_revision`、`status`、`diff_hash`、`held_overlap`、`skipped`、`audit_round`。`held_overlap` 里的路径可能不是本单改的，事实里照实写。`skipped` 是 svn 看不到的 `write_paths`（`I` 忽略、`?` 未入库、文件不存在）。这些文件没有进入 diff，不能当成没改。

diff 读 stdout 里的 `diff_path`（`contracts/audit/<task_id>.diff`，`svn diff --xml` 的 UTF-8）。不要自己再跑 `svn diff`。

每条事实写：文件和行；代码实际做了什么；它和哪一条对不上。对不上的依据只来自目标或 `plan` 原文、模块卡里的不变量、源码里能查到的事实，并写入 `conflict_from`。影响面只写查到的调用方。`certainty` 标 `verified` 或 `inferred`，推断要写依据。

旧逻辑放进 `old_logic`。diff 里删掉或改写旧逻辑的地方，以及新代码绕开、抵消旧结果的地方，都列出来。每处写提交说明、旁边的注释或模块卡、还有谁依赖旧行为、和当前目标是 `direct` 还是 `bypass`。`label` 只标 `bug`、`intentional`、`unknown`，不写结论。

不写改法、不改的后果、要不要加路径或换目标、严重程度。代码风格、命名、注释，以及这次没碰到的旧问题，不进报告。`findings` 加 `old_logic` 最多 7 条。没有问题把 `result` 写成 `none`。有条目写成 `items`。

查调用方只许在 `Unity/Assets/Scripts` 下，按本单改到的符号名搜，禁止全树搜索。`svn log` 和 `svn blame` 只查本单改到的文件和行，并且必须加 `--xml`，按 UTF-8 读。不要读默认的文本输出，中文说明在这台机器上会乱码。

写完跑 `powershell -File runtime/etctl.ps1 audit-end`。失败则停。`status` 仍是 `running`，源码写入继续被拒绝。要放弃这次审计，跑 `audit-cancel`。它只删这份 `running` 的报告和同名 diff，不收卡。JSON 坏了也能删。`ready` 的报告不能 cancel。不收割，不 `/implement`，不 `svn commit`。

# 1. 版本历史

- 1.2.0（2026-11-20）：校验失败后用 audit-cancel 丢掉 running 报告，不必 idle。
- 1.1.0（2026-11-20）：ready 报告用 audit-reopen 再审。跳过的文件要列出。diff 和提交说明都走 UTF-8。
- 1.0.0（2026-11-20）：审计只写事实。单号和修订号由 audit-begin 写入。
