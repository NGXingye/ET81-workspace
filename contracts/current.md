> 最新修改时间：2026-11-28 16:53 UTC+8
> 版本号：1.0.145
> 文档状态：生效
> 读取等级：L0（当游标 contract_ref 指向本文件时读取）
# 0. 职责定位

本文件是唯一活开卡契约：阶段、路径、验证写在 `current_scope.json`。不写长文在本文件；不写版本历史；进度不写在本文件。活卡可追写 `acceptance`（分号非空）；每一条指向 `validation`；证据记录在 `current_scope.json` 的 `evidence`。取值变化更新版本号。
# 1. 契约字段

- `task_id`：`t089`
- `contract_status`：`active`
- `goal`：`无轨迹的阶段弹停在世界位姿；有轨迹松开时按烘焙时钟重采挂点作为弹道起点`
- `profile_ref`：`profiles/spell_unit_phase.md`
- `source_root_mode`：`normal`
- `acceptance`：`200020603：接入逻辑后炸弹停在当时世界位置，不跟 launchpoint2，也不下落；宿主 Buff 到期后单位销毁。; 带接入轨迹的分阶段弹仍先握持再飞，不改成停住。`
