> 最新修改时间：2026-11-19 22:14 UTC+8
> 版本号：1.0.126
> 文档状态：生效
> 读取等级：L0（当游标 contract_ref 指向本文件时读取）
# 0. 职责定位

本文件是唯一活开卡契约：阶段、路径、验证写在 `current_scope.json`。不写长文在本文件；不写版本历史；进度不写在本文件。活卡可追写 `acceptance`（分号非空）；每一条指向 `validation`；证据记录在 `current_scope.json` 的 `evidence`。取值变化更新版本号。
# 1. 契约字段

- `task_id`：`t077`
- `contract_status`：`active`
- `goal`：`胜利界面倒计时结束时，下一层可进则进入下一层，否则仍离开。`
- `profile_ref`：`profiles/climbing_tower.md`
- `source_root_mode`：`normal`
- `acceptance`：`下一层三闸通过时，胜利倒计时归零进入下一层，不发离开。; 下一层不可进时，归零仍离开。; 点奖励暂停后不恢复，归零不会自动进层或离开。; 体力不够时沿用下一层按钮的提示，界面留着。`
