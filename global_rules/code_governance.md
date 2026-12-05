> 最新修改时间：2026-12-02 14:39 UTC+8
> 版本号：1.23.0
> 文档状态：生效
> 读取等级：L1（改控制面运行时、trunk 或本地控制工程前必读）

# 0. 职责定位

本文件是代码读写的**全局门禁**。约束三棵树的读、写、版本更新与提交：控制面运行时、trunk、本地控制工程。

拆合阈值不在本文件，见 [`../standards/code_structure.md`](../standards/code_structure.md)。放置与验证见 [`../standards/framework.md`](../standards/framework.md)；路由见 [`../standards/_index.md`](../standards/_index.md)。

# 1. 三棵树与工作副本

| 树 | 根 | 允许的代码 | 版本 |
|---|---|---|---|
| 控制面运行时 | 本工作区 `runtime/` | 已登记的 `.ps1`/`.py` 与 schema | Git |
| trunk | `targets/trunk.json` 的 `workspace_path` | 契约白名单内的 C# 等 | SVN |
| 本地控制工程 | 其余 `targets/<id>.json` 的 `workspace_path` | 契约白名单内的 C# 等 | SVN |

禁止混用：控制面不复制 C#；trunk 与本地控制工程不堆治理脚本；未登记脚本禁止存在。阶段、路径、证据只写 `contracts/current_scope.json` 与 `targets/*.json`，不写入游标键值。

**默认** `source_root` 为 `C:\myProject\trunk`，`source_root_mode` 为 `normal`，直接改这一份。  
**第二工作副本**（另检出的目录）仅当用户**明确要求**时启用：写入 `isolated_source_root`，并把 `source_root` 指过去，`source_root_mode` 为 `isolated`。用户未点名则不得自行 checkout 或切换。

# 2. 读写真序

写权限、svn 基准和提交笔数见 [`AGENTS.md`](../AGENTS.md)。开工步骤见 [`.cursor/commands/implement.md`](../.cursor/commands/implement.md)。本文件写这三棵树的读写顺序。当前目标是 trunk 或本地控制工程时，§3 对这一棵生效。

写之前：

1. discovery 或改 runtime：读本文件与当前契约、`current_scope.json`、模块配置（若有）。`/implement` 以 `etctl begin-implement` 的 stdout 为准，不要为开工重读本文件。
2. 改源码按 [`.cursor/commands/implement.md`](../.cursor/commands/implement.md)。禁止对目标工程全树搜索。禁止读 runtime 源码。
3. 运行时：只打开 `runtime/_index.md` 已登记文件。
4. 改源码前的 `svn update` 按 AGENTS：scope 无 `svn_update` 先问再停；`done` 或 `skipped` 不再更新；用户明确说再更新才再更新一次 `write_paths`。`?`、`I` 与 `add_file` 不做 update，不算失败；更新失败则停止。未获选择前禁止 svn update。`route=fast` 同样先看这个记号。用户已授权提交时，每一笔提交前更新这一笔已在版本库的路径，不看 `svn_update`。
5. 再改文件。源码树内的写入须通过 `etctl guard <path>`（规则在 `runtime_code.md`）。Cursor 钩子会代跑，不通过则写不进去。
6. `powershell -File runtime/etctl.ps1 check`。
7. 同步地图、`runtime/_index.md` 或 `targets/`（若路径/脚本/目标集合变了）。
8. 不提交。等用户本机验证通过，并**明确授权提交**后才可按 §3 提交。

C# 细规未定时：只改白名单内现有文件或按基线放置新建；禁止顺手重构白名单外文件。

# 3. SVN 更新与授权提交

他人可能每天提交。改源码前，同一张活卡不默认反复更新。没有 `svn_update` 时先问；用户点名才对当时的 `write_paths` 更新一次。不要对整个目标做全树 `svn update`（资源与 Library 体积大）。用户已授权提交时，提交前只更新这一笔里已在版本库的路径，不看 `svn_update`。

| 步骤 | 规则 |
|---|---|
| 更新 | 改源码前仅用户点名的那一次，对当时的 `write_paths`。记 `svn_update` 为 `done` 或 `skipped`。已记下则跳过 |
| 提交前 | 用户已授权的那一笔，先更新该笔已在版本库的路径，再 commit。不看 `svn_update`。冲突或失败则停，不提交 |
| 更新成功 | 重读文件。基准见 [`AGENTS.md`](../AGENTS.md)。对不齐则停下说明，不改那份提交 |
| 更新失败 | 冲突、锁定、阻碍、网络错误：立即 `blocked`，停止改码。禁止自行 revert 他人文件或 `--accept` 覆盖 |
| 状态 | 动手前看 scoped `svn status`；白名单内已有不明改动则停下问用户 |
| 提交默认 | **禁止** `svn commit` / `svn add`（除非本步被授权） |
| 授权提交 | 仅当用户已完成本机运行验证，并明确说提交/commit 本单时 |
| 提交范围 | 只 add/commit 白名单内本单改动（新建 `.cs` 若已有同名 `.meta` 且在同一白名单目录，可纳入） |
| 说明 | 有工单号时一行：`task:<数字> <总任务>；<这一笔>`。`hook_task` 为空则不写 `task:`。`commit-units.py` 先 `svn add` 该笔未入库路径，再写入 UTF-8 文件，`svn commit -F --encoding utf-8` |
| 完整性 | `check-commit-plan.py` 只看 `Unity/Assets/Scripts`。与计划新增符号相交且不在 held 的漏文件补进未提交笔。held 按工作区匹配：无交集视同已覆盖，有交集不补进、不进 `omitted`，`--fill` 与 `--verify` 退出码都为 1，收口先停下。`local_only` 静默跳过。其余真排除才写 `omitted`。提交窗口 `v` 再提示。不因此提交 |
| 说明禁 | 控制台 `-m`、空消息、`update`、`fix`、粘贴 diff、一次提交多笔 |

`task:` 后的数字取该目标 `hook_tasks` 里的工单号，不是活卡号。

授权提交仍须先 scoped status：出现白名单外改动则只提交范围内文件，或停下由用户处理。禁止 `--force`。已提交的撤销由用户做反向合并；Agent 默认不 `svn merge`。

# 4. 创建、删除与工具登记

**trunk C#**

- 新建：只放 `Unity/Assets/Scripts/{Model,Hotfix,ModelView,HotfixView}/...`；禁止在 `DotNet/Model` 或 `DotNet/Hotfix` 新建 `.cs`。
- 禁止手改 `Model/Generate/`。
- 删除、移动、跨模块改名：须写进契约；未写则不做。默认仍在当前 `source_root` 执行，不自动切第二副本。
- 新建后由授权提交的 `commit-units.py` 对本笔未入库路径 `svn add`。

**workspace 运行时**

- 只允许 `runtime/` 下、且已写入 [`../runtime/_index.md`](../runtime/_index.md) 的脚本。
- **未登记 = 禁止存在**（含根目录、`local/`、一次性 `fix.py`）。
- 先改索引再加文件。写法见 [`runtime_code.md`](./runtime_code.md)。默认不得改 trunk 与本地控制工程的 C#、不得读 trunk Markdown、不得 `revert`/`commit`/`cleanup`。
- 控制面运行时的行数见 [`runtime_code.md`](./runtime_code.md)。C# 拆合阈值不在本文件。

**本地控制工程**

- 新建位置以该目标目录和契约 `write_paths` 为准，不套 trunk 的 `Unity/Assets/Scripts` 放置。
- 删除、移动、跨模块改名须写进契约；未写则不做。

# 5. 脚本结构

当前目标里的 C#，拆 / 合 / 不动、注释与文件职责表见 [`../standards/code_structure.md`](../standards/code_structure.md)。这套不覆盖 `runtime/` 的 `.ps1` / `.py`。

不提交的路径以该目标 `targets/<id>.json` 的 `local_only` 为准，`etctl sync-ignores` 同步进 svn 忽略；`commit-units.py` 命中 `local_only` 或遇 `I` 都拒绝。

# 6. 违规处置

| 违规 | 只允许 |
|---|---|
| 全树扫描 / 白名单外修改 | 停下；不 revert 他人改动；报告路径等用户 |
| `svn update` 失败 | `blocked`；不继续写；不自行解冲突 |
| 未授权提交 | 不 commit；把说明草稿交给用户 |
| 未登记脚本 | 删除或移出仓库；先补索引再实现 |
| 想用第二副本 | 用户未明确要求则继续改当前目标 |
| 需要 C# 细规 | 标 `unverified` 或问用户；不编造命名法 |

机检：`runtime/etctl.ps1 check`。脚本集合与索引不一致则失败。

# 7. 版本历史

- 1.23.0（2026-12-02）：授权提交前更新这一笔已在版本库的路径，不看 svn_update。
- 1.22.0（2026-11-30）：同一张活卡的 svn update 只在用户点名时做一次。
- 1.21.0（2026-11-30）：开工拒绝空的目标路径。没有工单号时提交说明不写 `task:`。
- 1.20.0（2026-11-30）：三棵树分开。拆合阈值归结构卡，`local_only` 只留本文件。
- 1.19.0（2026-11-30）：脚本结构覆盖 trunk 与本地控制工程，不写业务名。
