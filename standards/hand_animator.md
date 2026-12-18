> 最新修改时间：2026-12-18 14:38 UTC+8
> 版本号：1.6.0
> 文档状态：生效
> 读取等级：L1（关键词命中手部状态机、武器切换、OverrideController 时读取）

# 0. 速览

> 速览：角色主 Animator 只在左右手有没有攻击武器之间切换，一共四套 OverrideController。
> 最大风险：按零件真名各加载一套，或把防御件、别的种族手臂当成攻击武器。
> 做对的标准：泵枪、混乱抛射这类攻击武器落到对应的一套；初始手臂和防御件不单独换套；加载地址保留 `_overridecontroller`。
>
> 门禁：[`profiles/hand_animator.json`](../profiles/hand_animator.json)

# 1. 怎么运转

- 槽：`MainSlot6` 是左手臂，`MainSlot7` 是右手臂。
- 攻击武器：`MainItemTypeHelper.IsAttackWeapon`，类型 0 到 5（线性、喷射、召唤、木桩、近战、抛射）。泵枪是喷射，混乱抛射是抛射。
- 四套地址，后缀都是 `_overridecontroller`：空手只有骨架名；只左手是 `main5_0007` 加 `main6_角色编号`；只右手是 `main5_角色编号` 加 `main6_0007`；双手两侧都是 `0007`。
- 非攻击侧（空槽、本角色手臂、别的种族手臂、防御件）固定写成 `equip_c_main5_` 或 `equip_c_main6_` 加角色编号，不从槽位物体名现拼。
- 加载键是收集登记的定位地址，文件名再加 `_overridecontroller`。加载回来后，控制器自己的名字是不带这段的文件名。
- 入口：`AnimatorCombineComponentSystem.SwitchAnimatorController`。`EquipmentCombineComponentSystem.Main.cs` 的 `AttachEquipment` 在 6/7 槽进字典后等待这次切换。
- 文件：`AnimatorCombineComponentSystem.cs` 管四套地址和写入。`EquipmentCombineComponentSystem.cs` 管主骨架、骨骼缓存、槽位是否可拼。`Main.cs` 管大件装拆和碰撞。`Sub.cs` 管小件。`SummonArmor.cs` 管护甲、召唤器和按类型分发。`Vfx.cs` 管装备特效和元素特效。
- 武器瞄准：`WeaponIKGeneric` 禁用两个 `AimIK`，在 `LateUpdate` 调 `solver.Update`。瞄准轴是 Aim Transform 的局部负 X。基础偏移留在预制体，运行时偏移单独存。动态高度采手骨骼相对脊柱或根的 Y。`Update` 读 `Attack6`、`Attack7`；两手都为真时，以 Animator 第 1 层正在过渡的目标状态决定攻击手。左右攻击由 `AnimatorComponentSystem.LegacyAttack` 在这一层 `CrossFade`。

# 2. 坑和不变量

- 同图复活不一定重绑装备。`WeaponIKGeneric.OnDeath` 清零双手目标权重，`OnRevive` 只解除死亡标志。`SyncLifeFromUnitFact` 转存活时还要按 `AnimatorCombineComponent` 缓存的左右手装备状态调用 `UpdateWeaponEquipState`。运行时灰色连线表示该手目标权重未大于零，不代表仍处于死亡状态。（爬塔复活已验证）

- 不恢复按左右手零件真名拼的 `prefix` 加载。那会为每件武器要一个控制器。
- `_overridecontroller` 是收集后的定位地址，加载键保留。资源窗口里的显示名可以不带这段。
- 加载结果为空不算一次完成的切换，不能把已经配对的那次作废。骨架名为空或组件已失效的调用不占新版本。
- 名字校验接受骨架本名、本名后接 `#`、以及 `_overridecontroller`。
- 非攻击侧从槽位物体名拼时，空槽会出双井号。那个地址加载为空，代码不赋值，预制体上的默认控制器就留下。
- 攻击武器判定留在 `AnimatorCombineComponentSystem`。装配文件只负责在 6/7 槽等待切换。
- 控制器里新加的状态，编辑器不重启就进不了正在跑的 Animator。资源里看得到、`HasState` 仍为假时，先重启再查，别当成没做这个状态（t068，用户核对）。
- 动态后坐力放大的是手骨骼高度差，走跑也会改这个高度。非攻击且移动起伏为 0 时，基准等于当前高度，强度不再放大走跑。面板只留启用、后坐力强度、动作平滑度、移动起伏；限幅和响应留在代码里。`LabelText` 与 `Range` 或 `Min` 分成两个特性，中文才显示。（用户核对）
- `Attack6` 与 `Attack7` 会一起保持到统一停攻，两段攻击共用第 1 层。IK 跟随正在过渡的目标状态，另一只手只回收，不因混合的高度突变清基准。已在过渡到同一状态时不再 `CrossFade`；换手按当前进度过渡。同手下一次起手仍播，不改攻击次数和攻速。（用户核对）
- `WeaponIKGeneric` 手动求解时两个 `AimIK` 保持禁用。`IKSolverAim.axis` 为零时 `OnUpdate` 直接返回。瞄准轴在 `Initiate` 前写成局部负 X，不从机械臂的 IK 目标位置推断。新 APK 已观察到 IK 生效，不能从生成清单缺少 `AimIK` 推断旧包一定发生裁剪。（用户核对）
- 原地转向时角色和装备 Base 层都在 Idle，装备的 Additive `TurnLayer` 仍可按 `turnBleedSpeed` 混合转身片段。关闭该层后 4511 稳定；不是所有 Idle 旋转曲线都有问题。（用户核对）
- 暂置 `TurnLayer` 只看该手 `AimIK` 已初始化且权重大于 0。归还前控制器必须仍是借用时的那个；组件存在或摆动 Float 绑定成功都不算接管。（未验证）
- 停止攻击和无目标预瞄只清运行时偏移。不要用 `MainSlot6`、`MainSlot7` 去对 `aimpoint6`、`aimpoint7` 的 `localPosition` 再减进基础偏移；左手缓存的 Target 可以不叫 `aimpoint6`。（用户核对）
- `solver.target` 在绑定后清空。再次绑定时空引用不覆盖已有缓存，否则对象再次启用会丢掉目标。（用户核对）
- 左右缓存的 Target 都非空且是同一个时，两只手都不求解。一侧骨骼链失败不能跳过这次检查。瞄准骨骼必须在该手求解链末端之下。（用户核对）
- `HotfixView` 不直接引用 `AimIK`，是否接管由 `WeaponIKGeneric` 回答。未配置 Target 的手报错且不求解；缓存为空时 `Set` 不改偏移。攻击中高度跳变不改基准，非攻击仍可对齐。（高度部分未验证）
- 判断旋转曲线影响，沿 `subequipment` 向上查祖先，再查蒙皮权重和特效挂点。4501 的挂点在 Bone2，兄弟 Bone1 的旋转不传给它，但 Bone1 有蒙皮权重且带 `vfxpoint`；4511 的挂点在 Bone1 下，会继承其旋转。按职责分支，不按骨骼编号统一删曲线。

# 3. 怎么验证

- 保留原片段和 Base 层，用右摇杆原地转向，对照装备 `TurnLayer` 原权重与零权重。区分装备叠加层和角色攻击层，不要只看 Base 层状态名。
- 该手求解权重归零或控制器更换后，不保留暂置权重。（未验证）

- 右手装上泵枪或混乱抛射后，主控制器是带 `equip_c_main6_0007_overridecontroller` 的那套，离开预制体自带的空手控制器。
- 换上别的种族手臂或防御件时，仍只按手上有没有攻击武器在四套里选。
- 卸掉攻击武器后回到骨架名加 `_overridecontroller`。连续换装，结果不随先后颠倒。
- 后坐力强度拉高后，不攻击的走跑不额外起伏。单手攻击有表现并回正。双手连续交替不互相抢切，停攻不突然抽回。（用户核对）
- 按住右摇杆时武器跟着目标，基础偏移保持预制体值。松开后运行时偏移为 0。对象禁用再启用后仍跟随。（用户核对）
