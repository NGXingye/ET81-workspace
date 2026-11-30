> 最新修改时间：2026-11-30 11:30 UTC+8
> 版本号：1.0.1
> 文档状态：生效
> 读取等级：L1（每轮 /implement 开头、报错或新需求出现时按关键词路由）

# 0. 职责定位

`standards/` 存模块知识卡（一模块一个 `<模块>.md`）、收口账与审计。用法：拿需求或报错里的词对下面「关键词」，命中 1–2 张卡读它的「坑和不变量」；再扫本文末「跨模块的坑」。写入门禁不在这里，在 `profiles/<id>.md`（卡的速览里写了对应门禁）。

卡片格式：四行版头 + 四节——`# 0. 速览`（三行：做什么 / 最大风险 / 做对的标准，再加一行「门禁：…」）、`# 1. 怎么运转`（数据流 + ≤5 个入口）、`# 2. 坑和不变量`（改代码前逐条过）、`# 3. 怎么验证`。每卡约 80 行以内，不设版本历史，任务号只在有用处括号内注明。

# 1. 卡片索引

- [`framework.md`](./framework.md) — ET8.1 程序集、放置与验证。编辑器路径只看 `targets/`。关键词：框架、Core、Loader、程序集、asmdef、放置、Generate、YIUI 落点、编译、验证。
- [`code_structure.md`](./code_structure.md) — trunk 与本地控制工程的拆 / 合 / 不动、先挪后改、注释。关键词：拆文件、合文件、巨石、大文件、partial、先挪后改、头注释、文件职责表、trunk、本地控制工程、行数。
- [`control.md`](./control.md) — 控制面自身（本工作区规范与 runtime）。关键词：控制面、口令、钩子、guard、etctl、卡片、harvest、模板、schema、脚本编码、BOM。

# 2. 账与审计

- [`records/task_outcomes.jsonl`](./records/task_outcomes.jsonl) — 收口账（占用）：一个 `task_id` 一行，只由 `/harvests` 写；字段仅 `task_id` / `changed_targets` / `changed_paths` / `recorded_at`。`changed_paths` 只留源码/配置路径，不含控制面。
- [`audit/source_import_record.md`](./audit/source_import_record.md) — trunk Markdown 授权审计；discovery 用到 `editor_md_paths` 后登记。

# 3. 跨模块的坑

只收在两个以上模块都踩过的；模块专属的写在各卡。框架约束见 `framework.md`。干净基线还没有跨模块的坑。

# 4. 版本历史

- 1.0.1（2026-11-30）：结构卡覆盖 trunk 与本地控制工程，不写业务名。
- 1.0.0（2026-11-30）：干净基线。不保留此前记录。
