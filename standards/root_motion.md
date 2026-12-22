> 最新修改时间：2026-12-21 14:26 UTC+8
> 版本号：1.7.0
> 文档状态：生效
> 读取等级：L1（关键词命中根运动 / 技能无位移 / 姿态维持时读取）

# 0. 速览

> 速览：技能的逻辑位移来自绑到动作片段上的根运动曲线（Animator.applyRootMotion 关闭，动画只播骨骼）。
> 最大风险：曲线文件已经在，片段上的 RootMotionConfigId 仍是 0，节点失败，单位不动。
> 做对的标准：该动作的曲线编号非 0，且曲线已随 AnimationClipConfig 一起导出；放技能时逻辑坐标随烘焙位移移动。
>
> 门禁：无（开工时按任务新建或借用相近 profile）

# 1. 怎么运转

`BTSetRootMotion` 的 MotionType → 施法者 `AnimationClipConfig` 里该动作的片段 → 片段 `RootMotionConfigId` → `RootMotionConfig.Get` → 积分位移。

- 资源编号取预制体名末尾的数字；成长怪用当前等级对应的预制体。编号为 0、没有这个动作、或片段 `RootMotionConfigId` 为 0，都是未绑定。
- 烘焙按 `hash("{角色Id}_{动作名}")` 写入曲线资产的 Id。运行时不再哈希，只读片段上记下的编号。配置按 Id 字段索引，不按文件名。
- 关键入口：`SpellRootMotionConfigHelper.cs`、`BuffVMSetRootMotionHandler.cs`、`BTSetRootMotionHandler.cs`、`AnimationClipConfig.cs`、`AnimationClipScriptableObject.cs`、`RootMotionGenerator.cs`。

# 2. 坑和不变量

- `BTSetRootMotionHandler` 和 `BuffVMSetRootMotionHandler` 都走 `TryStart`。未绑定、曲线无效、缺动画组件或根运动组件时是 `Rejected`，节点失败。BuffVM 打出 `SimpleFail: (None)`，技能根按执行失败移除。`Pending` 时 BuffVM 让出，老树等下一帧。受理后才积分，并把本 Buff 的发射起点改成这一刻。同动作还在播且未勾「是否能重复刷新」时不另起，起点不改，后面的枪口会顶到末帧。勾上后同动作也从头再设。播放动画不改起点。AI 转身仍直接 SetRootMotion（t064，用户核对）。
- 烘焙只写 `Config/RootMotion/{角色Id}_{动作名}.asset`，不写 `AnimationClipConfig`。动作名用枚举小写，Attack 是 `attack`，不会用片段名 `attack_forma`。要生效，在 `AnimationClip_*` 的「片段绑定列表」选中这份曲线；重扫片段只按片段名保留已有编号，不会补绑定。改完同时导出 `AnimationClipConfig` 和 `RootMotionConfig`。只留着曲线文件，运行时仍是未绑定（用户核对）。
- BTSetRootMotion 加在随机选出的动画 Buff（01/03/05）上，排在 BTCastShape 前，不加在 master 00。
- `SpellConfig.MotionType` 给 AI 施法前探障碍和位移长度用，必须与节点类型一致，不能删。
- Inspector「启用根运动」要独立勾选；bool 与 `ShowIf` 放同一 BoxGroup 会被 Odin 整组藏掉。
- 烘焙器对纯位移攻击报 yaw≈0 红字是误报；总位移为 0 的攻击片段（转圈只在骨骼）SetRootMotion 也不会转单位。
- 出手姿态维持到主 Buff 结束：`SpellConfig.AttackPoseFollowsBuff`（不在 BuffConfig），施法成功后等主 Buff 的 EntityRef 失效再清 UState.Attack；尾段短于后摇时姿态会先掉。令牌取消和单位丢失也要落下；后来的施法已换上仍有效的令牌时不动。勾了这个开关时，同一次落下若攻击族根运动游标还在，由这次施法结束它。按时长等待的技能不结束游标。返回协程不写 Attack（t065，用户核对）。
- 未勾该开关时，UState.Attack 按主 Buff 的 Duration 落下，不跟 01/02 的寿命。00 到期不连带清 01/02（没有 ParentRemoveRemove）。Attack 不锁平移，位移锁只有冲锋和跳跃。循环段要走，不能靠姿态锁放行。短 00 会提前卸攻击层；卸层后的滑步尚未再验证。循环中能移动已由用户确认。
- 不改 Animator.applyRootMotion=false 的全局约定。双手撑地、根在脚底的原地转体，片段 RootT 仍可能晃；勾了根运动后积分的是这份烘焙位移，整只单位跟着飘。噪声在曲线里。技能管线预览用蓝点标出相对第 0 帧的位移，用来在转化前看见这段，不在管线里把曲线清零。
- 动画窗口里的 Root T / Root Q 是空路径曲线。A_Root01 的位移和旋转是另一根骨骼，对不上 RootT。第一次取样时曲线可能还没就绪，空结果不能当成片段没有根曲线，下一帧再读。
- 同步客户端的 `RootMotionComponent` 没有游标，也没有 `npOwned`。表现读观察样本。拿组件上的 `IsInRootMotion` 或 `motionType` 计空档，片段还没播就会超时。不连线的状态播完仍停在原状态，结束看观察样本离开该动作。`Norm_To_A` / `A_To_Norm` 走 `SetRootMotion`，游标表现标志是假（t069，用户看到先换控制器；改看观察样本后未再核对）（未验证）。

# 3. 怎么验证

该动作在 `AnimationClipConfig` 里的 `RootMotionConfigId` 非 0，导出的 `RootMotionConfig` 能按这个 Id 取到曲线。放技能单位有位移，不再报 `SimpleFail: (None)`。
