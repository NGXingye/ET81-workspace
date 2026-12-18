> 最新修改时间：2026-12-18 21:33 UTC+8
> 版本号：1.2.0
> 文档状态：生效
> 读取等级：L1（关键词命中战斗引导、弹道引导线、InjuryTrajectoryType、GlobalCommonConfig、抛射地面指引时读取）

# 0. 速览

> 速览：战斗引导在 1 级大件挂点上按 `InjuryTrajectoryType` 挂轨迹预览。抛射地面指引独立挂角色根。
> 最大风险：把 Type 8 教学抛物线当成脚底特效，或用 `equip_type` 选教学预制体。
> 做对的标准：教学类型 1 出喷射、类型 2 出抛射，有效伤害或离开该任务状态后卸掉。仅按住右摇杆且任一手装备抛射时显示 Type 34。
>
> 门禁：无。本卡不改可写菜单。

# 1. 怎么运转

- 任务状态的 `GuideId` 启动引导树。任务 2 状态 3「战斗教学」是引导 10005。状态 4「清理第一波怪物」是 101135，树里没有战斗引导节点。
- 10005 先检查已装大件：`equip_type` 为喷射 1、物理 4、抛射 5 才进入 `BTGuide_FightGuide`。`equip_type` 只做这道门。
- 节点同时做两件事：按特效名 `fightguide` 播全屏 UI；`FightGuideTrajectoryEffectHelper` 只扫等级为 1 的大件。
- `InjuryTrajectoryType` 1 对应枚举 `SprayTrajectoryGuideEffect = 7`，2 对应 `ProjectileTrajectoryGuideEffect = 8`。运行时把枚举数值转成字符串，去 `GlobalCommonConfig` 找 `Type` 相同的行，取 `ResourcePath`。现在 7 是 `vfx_c_guide_spurt_0001self01`，8 是 `vfx_c_guide_projection_0001self01`。其它数值不挂线。1→7、2→8 只写在 `TryGetTrajectoryGuideEffectType`，两张表不互相引用。
- 全局表是 `Unity/Assets/Config/Excel/GlobalCommonConfig.xlsx`。查找用 `Type` 列。`ResourcePath` 就是加载地址。位置和旋转用该行的 `PositionX`、`PositionY`、`RotationX`。
- 特效挂到该槽的 `MainSlotToBindPoints`（MainSlot6 是 `equippoint5`），与武器预制体同挂点。
- 卸线在节点 `finally`。玩家或宠物对怪物打出有效伤害（血量或护盾大于 0），且「达成条件后延时」为 0，当帧卸掉。`DestroyTime` 超时也卸，超时不走达成延时。任务离开该状态会停掉这棵引导，同样卸掉。10005 勾了「行为树完成即结束」。
- `ProjectionFootGuide` 在 Current 场景直接读右摇杆 `OnJoystickStateChanged.IsActive`，不依赖监听顺序；`PlayerActiveSkillComponent.Refresh` 读 `OperaComponent.isRightJoystickActive`。锁定时松手仍可保持 `UState.Aiming`，不能用它判断按住。按住且 `MainSlot6` 或 `MainSlot7` 的 `equip_type` 为抛射时，以 `preferRootBindPoint` 创建 `ThrowGroundGuideEffect = 34`；松开或卸掉最后一件抛射就回收。

# 2. 坑和不变量

- 换哪根线改大件表 `InjuryTrajectoryType`。1 级抛射原来是 0，写成 2 并导大件表后走已有的 Type 8。全局表和选择代码都不用改。（用户核对）
- 地面指引不读 Type 8。Type 34 的 `ResourcePath`、位置和旋转由打表工具配置。`PositionX` 与 `PositionY` 都为 0 时，`CreateDynamicEffectByConfigAsync` 按角色身高抬高；贴地改 `PositionY`。`PositionZ` 和停留时间这条创建不读。（用户核对：方向对，默认偏高）
- 大件表的 1、2 与全局表的 7、8 不是同一列。改枚举值或把 `Type` 列改得对不上，加载会空。
- 只挂 `Level == 1`。更高阶即使 `InjuryTrajectoryType` 已是 1 或 2 也不挂。
- 全屏 `fightguide` 与世界线一起出现。世界预制体名是 `vfx_c_guide_spurt_0001self01` 或 `vfx_c_guide_projection_0001self01`。
- 线性大件也可以把 `InjuryTrajectoryType` 写成 1。10005 的类型列表没有线性，进不了这个节点。
- 物理武器在类型列表里。`InjuryTrajectoryType` 为 0 时只有全屏引导，没有弹道线。
- 爬塔准备区的地面寻路线走 `PathwayConfig`，不走这张映射。细则在 `climbing_tower`。

# 3. 怎么验证

- 1 级喷射、`InjuryTrajectoryType` 为 1：状态 3 在武器挂点出 `vfx_c_guide_spurt_0001self01`；打出有效伤害或进入状态 4 后卸掉。
- 1 级抛射把 `InjuryTrajectoryType` 写成 2 并导表：同一教学挂 `vfx_c_guide_projection_0001self01`。全局表 Type 8 保持原路径。（用户核对）
- `InjuryTrajectoryType` 为 0 的 1 级武器：全屏 `fightguide` 仍可出现，挂点上没有轨迹预览。
- 任一手装上抛射大件，按住右摇杆才出现 Type 34，跟随角色移动；锁定后松手或按住时卸掉最后一件抛射都要消失。教学 10005 的武器点轨迹仍按原节点装卸。
