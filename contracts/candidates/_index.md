> 最新修改时间：2026-12-18 22:43 UTC+8
> 版本号：1.6.46
> 文档状态：生效
> 读取等级：L1（活卡占用时停写发现卡前读取）

# 0. 职责定位

本目录停放未激活的发现卡，平时 3 份 JSON，超过 5 份拒绝。不是第二张活契约，不能 /implement，即使 route=fast 也不能改 trunk。活卡 idle 后用户明确说再 etctl promote <task_id> 写入活卡。插队把当前活卡勾进本目录（可含 implement），新任务升成活卡。新卡和活卡候选项不复刻；写完或删除本目录 JSON 后成功再写 promote/interrupt/idle，也不得写本目录外文件和活卡号。

新号只来自 `etctl next-id`（占用集：收口账 ∪ 活卡 ∪ 候选文件名 ∪ 活动提交计划的 task_id ∪ held 模块的 source_task），禁止用对话上下文猜号。

# 1. 文件清单

当前 1 个候选：[`t110.json`](./t110.json)（爬塔准备区确认窗打开时停掉按住的左摇杆和方向键，确定或取消后能重新输入）。活卡 t116。

发现卡和插队卡都复制 `../_template_scope.json` 填 goal，写成 `<task_id>.json`。未 park 的 phase 应为 discovery 或 awaiting_scope。平时 3 条，超过 5 条拒绝。不写版本历史；进度不写在本文件。
