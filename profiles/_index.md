> 最新修改时间：2026-12-23 16:55 UTC+8
> 版本号：1.19.0
> 文档状态：生效
> 读取等级：L1（查找模块配置时读取）

# 0. 职责定位

本文件是 `profiles/` 的目录索引。每份菜单是 JSON，只有 4 个键。`allowed_write` 是长期目录前缀：discovery 从中挑活卡 `write_paths`。越出时开工和 guard 都拒绝，除非活卡 `profile_menu` 为 `task`（这一整张卡，不改菜单，后加的路径不再问）。坏菜单同样拒绝，并且开工不改任务状态。扩大范围才改这份 JSON。值为 `workspace_only` 时 guard 拒绝源码写入。机检对越出只警告。这一单真正能写的文件仍是活卡 `write_paths`。菜单不限制读。知识在 [`../standards/_index.md`](../standards/_index.md)，可以点多份菜单，也可以不点。禁区与本地专用在 `targets/<id>.json`。活动配置由 `project_cursor.md` 的 `active_profile` 引用。

# 1. 文件索引

- [`_template.json`](./_template.json)  
  职责：模块配置模板（只有 4 个键）。  
  读取时机：新建 `profiles/<module_id>.json` 前。
- [`control.json`](./control.json)  
  职责：控制面自身任务；`allowed_write` 为 `workspace_only`。  
  读取时机：`active_profile` 为 `control` 时。
- [`map_modification.json`](./map_modification.json)  
  职责：自由推图地图改造，预留专属业务目录，不含共用准备区、背包、协议和爬塔。  
  读取时机：分析地图启动装置、普通局与改造局时。
- [`climbing_tower.json`](./climbing_tower.json)  
  职责：爬塔面板/关卡列表；写 ClimbingTower 四件套及 Main、GM、服务端 Tower 相关目录。  
  读取时机：`active_profile` 为 `climbing_tower` 时。
- [`playeffect.json`](./playeffect.json)  
  职责：SkillEditor PlayEffect / Directional 弹道与轨迹预览。  
  读取时机：`active_profile` 为 `playeffect` 时。
- [`skill_collider.json`](./skill_collider.json)  
  职责：SkillEditor 碰撞体导出与变体路由。  
  读取时机：`active_profile` 为 `skill_collider` 时。
- [`skill_pipeline.json`](./skill_pipeline.json)  
  职责：SkillEditor 本地管线；写 EditorTools/ 与 Bridge `Assets/Scripts/Editor/` 两个前缀。  
  读取时机：`active_profile` 为 `skill_pipeline` 时。
- [`skill_sync.json`](./skill_sync.json)  
  职责：本机输出同步；写 EditorTools/、PlayAnimation/ 与 Bridge `Assets/Scripts/Editor/` 三个前缀。  
  读取时机：`active_profile` 为 `skill_sync` 时。
- [`yiui_joystick.json`](./yiui_joystick.json)  
  职责：YIUI 左摇杆；写 Main 与 GM 目录（摇杆手写系统与红区命中）。  
  读取时机：`active_profile` 为 `yiui_joystick` 时。
- [`spell_unit_phase.json`](./spell_unit_phase.json)  
  职责：弹体二阶段；写轨迹摘下与客端寿命特效，Trunk 与 Bridge ScriptsET 成对改。  
  读取时机：`active_profile` 为 `spell_unit_phase` 时。
- [`pet_locomotion.json`](./pet_locomotion.json)  
  职责：宠物跟随的客户端起步动画；写 Unit 运动表现目录。  
  读取时机：`active_profile` 为 `pet_locomotion` 时。
- [`hand_animator.json`](./hand_animator.json)  
  职责：左右手攻击武器的四套主状态机；只写 Unit 表现目录。  
  读取时机：`active_profile` 为 `hand_animator` 时。
- [`phone_package.json`](./phone_package.json)  
  职责：本地手机包初始设置；写 `setup.cmd`、`setup.ps1`、`GlobalConfig.asset` 与 `LocalPhonePackage.cs`。  
  读取时机：`active_profile` 为 `phone_package` 时。

# 2. 版本历史

- 1.19.0（2026-12-23）：登记自由推图地图改造草稿菜单 `map_modification`。
- 1.18.0（2026-12-11）：`phone_package` 菜单加上 `setup.cmd`。
- 1.17.0（2026-12-11）：登记 `phone_package`。菜单只含初始设置的三个文件。
- 1.16.0（2026-12-05）：坏菜单拒绝。快路径和补卡越出菜单时 guard 同样拒绝。
- 1.15.0（2026-12-05）：菜单改成 JSON。越出菜单时开工拒绝，只这一单才记 `profile_menu`。
