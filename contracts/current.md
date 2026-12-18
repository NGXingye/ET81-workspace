> 最新修改时间：2026-12-18 22:26 UTC+8
> 版本号：1.0.184
> 文档状态：生效
> 读取等级：L0（当游标 contract_ref 指向本文件时读取）
# 0. 职责定位

本文件是唯一活开卡契约：阶段、路径、验证写在 `current_scope.json`。不写长文在本文件；不写版本历史；进度不写在本文件。活卡可追写 `acceptance`（分号非空）；每一条指向 `validation`；证据记录在 `current_scope.json` 的 `evidence`。取值变化更新版本号。
# 1. 契约字段

- `task_id`：`t116`
- `contract_status`：`active`
- `goal`：`角色同图死亡复活后恢复双手 IK，不依赖传送重建。`
- `profile_ref`：`profiles/hand_animator.json`
- `source_root_mode`：`normal`
- `acceptance`：`同图连续死亡复活两次，每次左右手攻击 IK 都能恢复。; 死亡期间 IK 不干扰死亡表现，复活不强切待机。; 跨图传送后 IK 正常，无 IK 模型不报错。`
