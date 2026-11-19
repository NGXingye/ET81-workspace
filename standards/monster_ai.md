> 最新修改时间：2026-11-19 17:37 UTC+8
> 版本号：1.18.0
> 文档状态：生效
> 读取等级：L1（关键词命中怪物 / AI / NP树 / BuffVM / 召唤 / 受击时读取）

# 0. 速览

> 速览：怪物 AI 在服务端选技能。未替换的仍是老 AIConfig（距离带 + DistanceTrigger）；此后改怪物 AI 用 NP 树，老树逐只替换。技能本身是 BuffVM 技能图，服务端与客户端按同一进度各跑一份；召唤、孵化、被动死亡、受击 Buff 都挂在这套图上。
> 最大风险：客户端那份 VM 做了只该服务端做的事（加 Buff、读本端目标、拆单位），以及配置距离带互不相交导致「不放技能」。
> 做对的标准：怪物按配置距离放出预期技能；客户端表现只跟服务端 M2C_BuffAdd 走，无闪动、无叠射。
>
> 门禁：[`profiles/pet_locomotion.md`](../profiles/pet_locomotion.md)（宠物客户端起步）；怪物其余任务开工时仍可另建或借用。

# 1. 怎么运转

- 身份：MonsterScalingLevelConfig.CharacterType=3 → `Unit.IsMonster` → 数值、敌我、AI、动画分支才生效。CharacterType=0 时 AI current 为空、不攻击。
- 两套 AI 并存：老树是 `Config/AI/monster_c_<id>_ai.asset` 的 AIConfig，服务端四分支（警戒、巡逻、返家、追击），客户端另有一棵四状态树。NP 树是服务端一棵 NPBehave、状态同步；主流程套 100002（回家、有锁定目标才战斗、召集、巡逻、待机），该怪单独一棵技能选择子树。技能图不跟 AI 换成 NP。
- 距离：DetectionRange 相对自身看见；ChaseRange 相对出生点软拴绳；`[min_attack_range, attack_range]` 是追击停步出手带（不选技能）；DistanceTrigger 用表 `attack_distance` 选技能（Inspector Distance 条件已注释）。有效距离 = max(表距离, 自身半径) + 目标半径。
- 技能图：重复走 BuffVMRepeatHandler，圈内 true、圈外 false → 执行 OnExit；子 Buff 继承父 AlreadyRate。
- 技能伤害：一招先算一份 B，弹体命中再按这个创建节点均分。B = 该怪等级的元素伤害 × `MonsterSkillConfig.base_damage`。元素只有表上的 `elementtype` 一个。抗性在命中之后，用被打中的人的数值。
- 受击 AddBuff 四槽：1 命中持续（目标）、2 不命中=地面持续（加在施法者）、3 命中一次性、4 地面一次性。
- 关键入口：`Hotfix/Server/Demo/Map/Spell/BT/AI/AI_Monster*Handler.cs`、`Hotfix/Server/Demo/Map/Spell/BuffVM/`、`PetComponentSystem.cs`、`SpellHitActionAddBuffHelper.cs`、`Config/Json/cs/MonsterSkillConfig.txt`。
- 宠物跟随：`AI_PetFollow` 每帧 `NearMove`，力度按离槽距离衰减，不置 `UState.AIPetFollow`。游走才是稳定 `WalkSpeed` 寻路。分身和其它非普通宠物仍在判成跑时把 `moveSpeed` 抬过起步门槛。普通宠物（仅 `PetType.Normal`）的 Base、攻击层和八方向由 `NormalPetLocomotionPolicy` 一次写出。走停靠连线，`moveSpeed` 和八方向用这一帧提交的水平速度。没有连线的 `lockBlend`、`move_attack` 才同相位切。

# 2. 坑和不变量

- 改怪物 AI 用 NP 树，不在老 AIConfig 上加行为。老树逐只替换，不一次改完全部。手改成 NP 后先测，再按测到的问题改。换行为树不改写 BuffVM 技能图。（用户决定）
- 距离设计顺序：先定技能 attack_distance，再定 min_attack_range（近战 0~1）、attack_range、DetectionRange、ChaseRange，满足 `0 ≤ min < 技能有效距离 ≤ attack_range ≤ Detection ≤ Chase`。表距离改 0 仍是贴身，不能用来禁用近战。
- 怪物 AI 只在服务端施放。客户端 VM 里的 BTAddBuff 对怪物直接成功不创建，表现只认 M2C_BuffAdd（玩家/宠物的 HLSPredict 预测保留）。不加「怪物客户端预测」或「客户端提前播表现」：那是旧加 Buff 节点上的补丁，没有时间轴权威，已撤（t043）。另做一颗表现球去跟预测弹，预测弹没提前出来时表现球停在脱手点，不用来补空档（t043）。出圈判断只读 Buff 上同步的 SpellTarget，不读本端 TargetComponent。
- 不同步字段在客户端是默认值：`PetComponent.DisposeWhenOnwerDispose` 不同步，HLSUpdate 只能在服务端执行，否则母体一移除客户端就拆蛋。
- 循环攻击：间隔不能只看动画结束缓存或游标剩余时间（会叠射或越来越密）；离圈动作挂 OnExit，不挂条件 Out；BTBreak 没有 BuffVM 处理器。无限循环（次数上限 ≤ 0，且不是运行时绑定）一开始把所在 Buff 的时长写成负数，到期检查不删它。离开条件或次数用尽时，退出段再把时长改回有限尾段。客户端不跑这次钉住，客户端那份仍按配置时长到期。循环还在发射、离圈能走退出，根 Buff 就还在。时长为负是钉住，不是技能没了（2000182，用户核对）。
- 填怪物技能冷却时，`MonsterSkillConfig.cooldown` 从出手起算，秒数已经包含技能有效时间，不吃攻速。动作结束后的空等 = 表秒数 − 有效时间。有效时间 3 秒还要再空等 3 秒就填 6；填成和有效时间一样，动作一结束就会再放。
- 客户端表现等待（BTTimeWaitViewAsync）默认不写 AlreadyRate、不改服务端时钟，从节点执行起用墙钟等。「对齐逻辑启动」仍是旧节点上的补丁，不是时间轴权威。服务器异步等待没有「对齐施法起点」，从节点执行起等（t043）。
- 阶段类 env 用 long 写入、TryToLosslessInt 读；`AddStruct/GetStruct<int>` 存不回去。
- 被动死亡是服务端节点，挂在特效 Buff 图的异步等待后面，等上层回空再播 Base 层死亡；不要为露出死亡去清 UState.Attack，也不挂客户端图。
- 节点保持通用：等待、延迟挂 AI、等 Buff 结束再移除各用自己的开关，不做只服务一只怪的复合节点；母体身份在召唤时从施法怪抄（宠物表没有母体 id）。
- 出生施法技能大于 0 用 AI 节点上的号，0 才读宠物表自身技能。两处都是 0 时，每秒报没有可放的技能并把 current 清掉，下一拍取消上一段，取消令牌抛错。召唤物因此放不出技能，技能图里的移除也不会跑。要放的技能写在这只宠物的 AI 资产上（70006_ai_pet 的出生施法，用户核对）。
- BindPoint 是主骨架上的同名挂点；新增挂点加在枚举末尾并写 BindPointDic，不改旧序号。
- 一份施法形状上的多个挂点名会各出一个碰撞盒，多挂点已经实现。看不见时先看 BTCastShape 碰撞信息里的持续时长：30 毫秒会马上结束，改成 900 毫秒就能看见各挂点的盒子。550005 的额外挂点因此被误判成没实现（t043，用户核对）。盒子寿命是这个节点的持续时长，不是所属 buff 的持续时间。
- 受击：无地面落点时 BuffId_2/4 必须为 0，否则扫地第一帧在施法者身上加角色受击。本地转化不再把空的地面槽填成角色槽（未验证）。前摇 Delay 内盒子跟随但不结算。挂点 Positions 为空时保持不结算。
- 不手改 Buff 资源的 Odin YAML 塞节点：反序列化失败会把 Effects 清空并覆盖文件。
- 宠物贴槽跟着走时，衰减后的力度常常过不了起步门槛，位置在动，动画停在 idle。普通宠物的 `moveSpeed` 用这一帧移动求解提交的水平速度（`MoveCommitVelocity`）除以跑速，不用姿态新旧位置差；提交速度为 0 就写 0，低于 0.1 且不是站桩出手才抬过门槛。状态同步要单独带上这个速度，样本里的 `PublishedVelocity` 在 State 上是位置差。站桩出手不抬。不加大 `NearMove` 力度，否则高速会冲过槽位；走停不要 `Animator.Play` 硬切（t049、t074，用户核对）。`isAiming` 只在锁定且正在出招时为真。`lockBlend` 只在移动、锁定、出招三者同时，从跑步同相位切过去。只锁定没出招仍按速度走停。移动中出招但没锁定同相位切 `move_attack`。站住出招是 `idle_attack`。分身、木桩、怪物召唤、伤害物、机械臂宿主不进这套决策（t074，用户核对）。攻击层是否在走跟这一次决策，只看提交速度过不过 0.1。出招时 `FightState` 由 `Attack` 算出来是开的，旧瞄准写入用的是 `targetMove`，普通宠物不能再走，否则撞墙把八方向盖掉（t075，用户核对）。发布被清成 0 就写 0，不要另记有效位或上一速度。
- 宠物回人：跟随优先于攻击。离主人超过 `max_owner_distance` 后闩住，回到编队槽位附近才允许再打。跟随只走到目标点，不写 `UState.Attack`，也不清转向。`UState.Attack` 由施法在根 Buff 存在时置上、结束时清掉；`SpellHelper` 不读行为树、不清转向。普通宠物攻击节点的 `Cast` 不带施法请求下标，请求的代次清理不会跑。出手前 `TurnToTarget` 把单位锁写在移动上。根运动期间 `AIComponent.Cancel` 会跳过 `ClearTurn`。这颗根 Buff 还在时，召回和非召回退出都等它结束再清转向；目标只在回人时延后清。Buff 还在就清转向，会和跟转对着拧（t070，用户核对）。
- 主人在安全区时攻击检查会直接返回，玩家站着跟随也不跑。根 Buff 没了还留着 `TurnToUnitId` 时，普通宠物也不会因此停在 `lockBlend`，因为 `isAiming` 还要正在出招。仍要清单位锁和攻击目标，根 Buff 还在不清。不要为了换姿态单独写 `isAiming`。普通宠物一次只放主人召唤槽上的一个技能，放完短等可以再放，根 Buff 没结束就叠成多颗，头顶按技能号计颗数。召回只停攻击循环，不拆已经挂上的根 Buff（t071，安全区清锁后尚未再进安全区核对）。
- 怪物槽（不是机械臂 MainSlot11/12）上任意一颗普通 Buff 被移除时，`BuffHelper.RemoveBuff` 会清掉整个 `SpellComponent.Current`。姿态锁是没有父 Buff、配置号等于技能 `BuffId` 的那颗根 Buff，它还在走。用槽登记看计时会提前变成没在施法，动作和后续子 Buff 仍继续。显示和「是否还在施法」要认这颗根 Buff。不要为了计时去改这次清槽：`SpellHelper.Stop`、攻击节点 `IsCastingSpell`、词条动作覆盖都读这个登记（t056）。
- 攻击姿态不锁平移，位移锁只有冲锋和跳跃。攻击中的追击每帧停下，除非施法者身上的追击租约还在，或 `is_tracking`。循环段要走：租约挂在施法者上，本段 Buff 在时刷新，消失后再留两帧，交接不断步。速度系数按跑速乘，战斗态的走路速度不参与；1 是跑速。不要开 `is_tracking`（会走过前摇和带根运动的后摇），不要用冲锋。循环期间怪物能走已由用户确认。
- 返回只朝向出生点，再按当前走速寻路回家，不写 UState.Attack。寻路把指定速度只做上限：等级表 `Speed×SpeedScale` 写成的跑速为 0 时位移保持 0，不用走速顶上。路径已提交但本帧归一化速度低于 0.1 时，怪物不播跑、不把速度写成 1；宠物贴槽抬速不变（t065，用户核对）。
- 追击的 current 在整段 Execute 里仍是追击节点。攻击子节点由调度器直接等 `Children[0]`，不进 childAIs，所以 current 不会变成攻击（t065，用户核对）。
- 播放动画的过渡时长默认 0，是硬切。服务器等待按逻辑帧量化，循环段会提前打断片段。过渡填在开始下一段的播放节点上，从当前姿势融到新动作开头，不补完被掐掉的尾巴。只改层权重的路径不播放、也不过渡。循环段过渡已由用户确认。
- 后摇播了不等于爆炸已加在发射物上。取施法者技能体按配置号写单位和 Pos；客户端怪物找不到时仍 Success 并写 0，后面的添加会继续。爆炸加在这颗技能体上。本轮退出循环有后摇，没有爆炸形状和触发特效；持握未测，根因未闭环。
- 怪物弹体伤害先总后分。B 用 `MonsterLevelConfig` 里这一招元素的伤害列，不乘 `MonsterScalingLevelConfig`；八项元素伤害在缩放表没有对应列。弹体命中是 B/N。N 是该 `BTCreateBuffUnit` 的单位 ID 列表条数；同一 ID 写多条各算一条。发射点列表多于 1 项才再乘项数，只有 1 项不乘。实际对上几条挂点数据、飞出几颗，不改这个分母。`本档发射数量` 是子体池字段，普通弹体列表不读。每个创建节点各自一份 B，几个节点、几个时刻各算各的，不合成一份再除。护盾先扣且不吃抗性，这一下盾还在则血量伤害为 0。盾空后该元素伤害乘 `(1 − min(该抗 + 全抗, 75) / 100)`。怪物抗性基数是等级表该抗 × 缩放表同名系数；系数没配或小于等于 0 时只留等级表。玩家等级表不写元素抗。（t067，读码，未在战斗里核对）

# 3. 怎么验证

- 怪物：xlsx CharacterType=3 后出现 LightShield / BoneAnimView，靠近能攻击；临时只留一个技能能稳定放出。改过的怪进场走 NP 树，不再挂老 RunAI；还没替换的仍走老树。
- 技能图：圈内 05→01→07 循环，离圈一次 06，无 attack2 闪动；勾脱离母体后母体死蛋还在，玩家死亡仍清召唤物。孵化蛋在自己的 AI 资产上写了出生施法后会放该技能，不再每秒报没有可放的技能，技能到期后蛋被拆掉（70006，用户核对）。
- 宠物：非战斗贴槽跟着走时离开 idle。普通宠物提交的水平速度为 0 时 `moveSpeed` 为 0，跑步回到 idle（t074，用户核对）。锁定且出招时八方向留在提交速度上，不被 `targetMove` 盖掉（t075，用户核对）。锁着、正在出招、人又在走时同相位切 `lockBlend`，`isAiming` 开。只锁定没出招不进 `lockBlend`。没锁着出招时按是否在走切 `move_attack` 或 `idle_attack`。主人超出回人距离后，回到槽位前不再开打。目标中途消失且根运动还在时先保持锁定，这颗根 Buff 结束后朝向松开，跟随只往槽位走。主人在安全区站着、技能已经是 0 时，不该停在 `lockBlend`（t071，清锁后尚未再核对）。
- 循环段挂施法者追击：攻击姿态里朝威胁目标走，交接不断步；播放节点过渡时长大于 0 时，片段被提前打断仍能融过去。
- 跑速为 0 时返回停在原地且不播跑；表把跑速调到不小于走速后，返回按两者较小值移动。2000182 主 Buff 拆掉或令牌取消后 Attack 为假。
