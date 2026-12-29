> 最新修改时间：2026-12-29 11:07 UTC+8
> 版本号：1.0.202
> 文档状态：生效
> 读取等级：L0（当游标 contract_ref 指向本文件时读取）
# 0. 职责定位

本文件是唯一活开卡契约：阶段、路径、验证写在 `current_scope.json`。不写长文在本文件；不写版本历史；进度不写在本文件。活卡可追写 `acceptance`（分号非空）；每一条指向 `validation`；证据记录在 `current_scope.json` 的 `evidence`。取值变化更新版本号。
# 1. 契约字段

- `task_id`：`t131`
- `contract_status`：`active`
- `goal`：`普通局装置启动后动画保持打开并正常挂特效，只有启动改造词条时装置才闭合；装置特效支持按配置延迟挂出。`
- `profile_ref`：`profiles/map_modification.json`
- `source_root_mode`：`normal`
- `acceptance`：`Unity 编辑器内编译通过，MapDeviceViewComponentSystem、MapDeviceViewComponent、MapPrepareAreaClient 无报错。; 进 InstanceMode 为 2 的图，普通局确认后装置保持 open，不播 close；deviceEffects 正常挂上，retrofitOnly 不挂。; 改造局确认后装置按原速度播 close，energy 和芯片仍按现规则挂上；拆墙时 close 不能被加速或跳到末帧。; 普通局开战或同一间重进后装置仍保持 open 并保留特效；改造局重进停在 close 末帧并按本局词条恢复特效。; 确认后到拆墙前仍打不开 MapDevicePanel。GM 重置后装置回到 open 并卸特效。提交、扣件、拆墙时序不变。`
