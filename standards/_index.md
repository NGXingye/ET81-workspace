> 最新修改时间：2026-12-30 20:55 UTC+8
> 版本号：5.157.0
> 文档状态：生效
> 读取等级：L1（每轮 /implement 开头、报错或新需求出现时按关键词路由）

# 0. 职责定位

`standards/` 存模块知识卡（一模块一个 `<模块>.md`）、收口账与审计。用法：拿需求或报错里的词对下面「关键词」，命中 1–2 张卡读它的「坑和不变量」；再扫本文末「跨模块的坑」。写入菜单不在这里，在 `profiles/<id>.json`。一张卡可以点多份菜单，也可以不点。不是一一对应。

卡片格式：四行版头 + 四节——`# 0. 速览`（三行：做什么 / 最大风险 / 做对的标准，再加一行「门禁：…」）、`# 1. 怎么运转`（数据流 + ≤5 个入口）、`# 2. 坑和不变量`（改代码前逐条过）、`# 3. 怎么验证`。每卡约 80 行以内，不设版本历史，任务号只在有用处括号内注明。

# 1. 卡片索引

- [`framework.md`](./framework.md) — trunk ET8.1 框架与四个编辑器工程。关键词：框架、Core、Loader、Fiber、程序集、asmdef、放置、Generate、YIUI 落点、YIUI Source、Prefabs、编译、验证、Combat、Numeric、背包、Quest、HLS、回滚快照、同步上下文、dotnet publish、CS0246、ExcelExporter、局部导出、Config/Excel/cs。
- [`skill_sync.md`](./skill_sync.md) — SkillEditor → Bridge 转化 → trunk Config 的本机同步与 SVN 提交。关键词：SkillSync、资源同步、转化到本地、转包围盒、SpellShape、HasBox、触发层级遮罩、BTCastShape、预检叠入、提交原料、提交配置、ConfigET、资源对照、只转轨迹、Headless、job.json、转换超时、单号、task:15、task:32、E165001、timeline svn、playable 提交、external、齐射、单次子弹发射、形状描述、JsonIgnore、全量转技能树、占位目录、EditorCustomPackages、3party、缺类型、技能强度、目标过滤、形状间隔、HitInterval。
- [`skill_pipeline.md`](./skill_pipeline.md) — SkillEditor 本地技能管线（一页管线、轨迹页、构建 Timeline、近战、碰撞导出）。关键词：技能管线、技能构建管线、SkillPipeline、事件槽、事件形状、共享事件、碰撞触发、载体无、弹道轨迹页、发射页、HasBox、钉发射、构建 Timeline、调整 Timeline、召唤物、近战、Life、显示碰撞体、公共弹道、初始化为公共ID、弹道 Key、导出碰撞体、导出发射表、colliderdata、Launch Points Dict、launchPointsDict、csvdemo、变体、placeholder、Override、静态开关、碰撞盒旋转、根位移曲线、强脱离、弱脱离、攻击类型、attackType、落点矩形、补写动画曲线、随机概率、复用弹道、母体技能、形状间隔、HitIntervalMs。
- [`ballistic.md`](./ballistic.md) — 弹道全链：SkillEditor 弹道作者面、Copy 转换、trunk 飞行、弹体二阶段。关键词：弹道、BallisticConfig、BallisticCopy、OffsetPositions、Directional、D、攻击时长、animDistance、useAnimDistance、视觉贴附、拉扯、枪口表、LaunchPoint、诡弹、红点、出生点、定点延迟、轨迹进度、二阶段、寿命结束、作用时间、销毁弹体、BTDelaySpellUnitAtPos、2000175、2000010、海豹头球、转向速度、命中容器、根旋转曲线、进池朝向。
- [`spell_unit_bt_phase.md`](./spell_unit_bt_phase.md) — 分阶段 Buff 单位的阶段管线与客户端 present。关键词：分阶段、阶段节点、BTCreatePhaseBuffUnit、接入骨骼、接入轨迹、接入碰撞、present、clientTempSpellUnit、预测弹、SpellUnitPhasePresent、位置创建特效。
- [`skill_spec.md`](./skill_spec.md) — 技能流水线方向卡（目标、不变原则、覆盖范围、补丁清单）。关键词：技能规格、规格、补丁清单、转化器、零手改、回归样本、手改出口。
- [`skill_tree.md`](./skill_tree.md) — 技能树结构、客户端技能攻击动画与 Buff 寿命边界。关键词：技能树、Buff、00、01、PlayAnim、PlayAction、BTAnimatorPlayAnim、Full_Layer、Synced Layer、同步层、empty、AnimationClipConfig、播放索引。
- [`code_structure.md`](./code_structure.md) — trunk 与本地控制工程的拆 / 合 / 不动、先挪后改、注释。关键词：拆文件、合文件、巨石、大文件、partial、先挪后改、头注释、文件职责表、trunk、本地控制工程、行数。
- [`monster_ai.md`](./monster_ai.md) — 怪物 AI、BuffVM 技能图、召唤/孵化/被动死亡、受击 Buff 四槽、怪物技能伤害与目标抗性。关键词：怪物、AI、NP树、NPBehave、老树、100002、current 为空、CharacterType、DetectionRange、ChaseRange、attack_range、min_attack_range、DistanceTrigger、MonsterSkillConfig、attack_distance、技能射程、base_damage、元素伤害、弹体均分、技能强度、目标过滤、火抗、全抗、BuffVM、BTRepeat、OnExit、AlreadyRate、攻击圈、召唤、孵化、出生施法、70006_ai_pet、脱离母体、被动死亡、BindPoint、受击特效、落点特效、BTCreateEffectOnPos、SpellHitActionAddBuff、BuffId_2、2000182、100282、2000178、槽登记、Current、姿态锁、时长钉住、宠物回人、lockBlend、TurnToUnitId、isAiming、普通宠物、MoveCommitVelocity、FightState、toRun、priorState、怪物召唤物、技能体追击、巡逻、追击、Norm_To_A、阶段进化、设置阶段、npPhase、npCastInPlace、阶段已过秒数、召唤位已满、写布尔黑板、移除单位。
- [`root_motion.md`](./root_motion.md) — 技能根运动的片段绑定、曲线烘焙和出手姿态维持。关键词：根运动、RootMotion、BTSetRootMotion、AnimationClipConfig、片段绑定、RootMotionConfigId、SimpleFail、技能没有位移、attack_forma、烘焙 Id、MotionType、AttackPoseFollowsBuff、姿态维持、转身、重复刷新、发射起点、npOwned、观察样本、RootMotionObservation。
- [`climbing_tower.md`](./climbing_tower.md) — 爬塔 UI、任务栏、胜利界面、三闸解锁、爬塔 GM、共用地图刷怪。关键词：爬塔、ClimbingTower、ClimbingTowerTaskTracing、MechaTracing、TowerPrepClient、TowerView、Item_Stage、Item_Stage1、Item_RewardPreview、Item_RewardPreviewComponent、Comm_Item_BaseItem、Comm_Item_BaseItem_New、RedDotBind、RedDotBindDynamicItem、RedDotIdBind、TowerFloorRewardViewHelper、TowerFloorRuleHelper、TowerClientHelper、TowerRunClientComponent、TowerFloorServerHelper、分页、楼梯背景、任务栏、已击杀、TowerWinView、死亡表现、离开倒计时、奖励 tip、Comm_Tip_BaseItem、TipClickDismiss、PreQuestID、PreStoryRaidID、MaxStoryRaidId、三闸、爬塔GM、CDE、UIDataBind、GuaranteedDrop、towerProgressFloorId、TowerCombatFloorId、TowerCombat、PrepareCombatKey、RewardKind、首通奖励、Panel_FirstClear、Panel_UnRetry、u_DataInfoState、childCde、刷怪、MonsterCount、召唤Id、共用地图、击杀变量、TryFill、入口红点、Key17、StaminaCost、准备区、功能开启、OpenedFunctionIds、空气墙、有效阻挡、TowerPrepConfirmView、SmallPopUpPanel、MessageTipsStyle1View、MessageTipsView、TipsHelper、Image_Musk、u_ComImage_MuskRectTransform、u_ComPanel_Window、点击开战、引导线、PathwayConfig、当日不再提示、宠物攻击、自由层、重复挑战、重新挑战、TowerReChallengeHelper、currentTowerRunSessionId、u_DataIsReChallenge、u_DataShowLeaveTime、u_DataIsClaimed、AllowReChallenge、上线续打、扫荡次数、u_DataSweepCount、u_ComSweepRewardList、Content_Retry、MapPrepareAreaClient、MapPrepareAreaComponent、PrepareActive、RestoreCombat、输入残留、ReleaseLeftMoveStick。
- [`map_modification.md`](./map_modification.md) — 自由推图地图改造，复用准备区墙、休眠和放行。关键词：地图改造、MapDevicePanel、MapDeviceTracing、MapDeviceView、MapItemComon、CanRetrofit、MapRetrofit、MapRetrofitSlot、InstanceMode、不使用道具、Image_Select、Image_Grey、u_ComU_MapItemList、u_ComImageBgRectTransform、HasFirstClear、u_DataFirstclear、u_DataIconPath、ContentSizeFitter、ThisId、ItemThisId、PrepareCombatKey、FreePushCombat、FreePushPrepServer、FreePushRetrofitServer、FreePushAffixes、u_ComContentAffix、Content_Affix、Item_Affix、RecordId、TaskCell、开启中、SetPreviewCount、重开房间、deviceEffects、delayMs、holdClose、launchpoint、item_c_103001、提交锁、StartDelayMs。
- [`guide.md`](./guide.md) — 战斗引导的武器轨迹预览，以及按住右摇杆时的抛射地面指引。关键词：战斗引导、BTGuide_FightGuide、弹道引导线、引导特效、InjuryTrajectoryType、GlobalCommonConfig、guide_spurt、guide_projection、fightguide、10005、抛射地面指引、ThrowGroundGuideEffect、Type 34、ProjectionFootGuide。
- [`scene_load.md`](./scene_load.md) — 进图身份、场景 bytes、Unity 场景与寻路。关键词：场景加载、场景数据、SceneConfig、scene_config、ScenesConfig、进图、切场景、SceneName、_runtime、Recast、小地图、minimap、地图表、MapConfig、pending、动态物件、怪物批次、DynSceneObj。
- [`phone_package.md`](./phone_package.md) — 真机 Client 包与本地服。关键词：打包、APK、真机、手机、HybridCLR、Prebuild、Bundles/Code、AssetBundle、StreamingAssets、BuildPackage、Build Tool、GameServerIp、Code Mode、Client、Build Type、Release、CompileDllsOnly、setup.cmd、phone-package、启动本地服、30300、未知错误、热更、打热更、8081、Host、baseline、Publish-win-x64-virtual、VIRTUAL_ENV、trunkvirtual、win-x64、启动服务器、StartMachine、AppVersionChannel、inner、15%、FunPlugin、RootMotion。
- [`world_map.md`](./world_map.md) — 世界地图传送。关键词：世界地图、WorldMap、传送、指路石、出生地、Born_MapSlot、Comm_Btn03、canTransfer、u_DataCanTransfer。
- [`yiui_joystick.md`](./yiui_joystick.md) — 左右摇杆扇形响应区。关键词：摇杆、左摇杆、右摇杆、扇形、IsDraging、LeftJoystickHitArea、Panel_LeftJoy、Gizmos、瞄准抖动、穿透、MoveBanned、转速、TurnSpeed、防反摆。
- [`control.md`](./control.md) — 控制面自身（本工作区规范与 runtime）。关键词：控制面、口令、钩子、guard、etctl、卡片、harvest、模板、schema、脚本编码、BOM。
- [`hand_animator.md`](./hand_animator.md) — 左右手攻击武器的四套主状态机和武器 IK。关键词：状态机、HasState、武器切换、OverrideController、overridecontroller、空手、泵枪、混乱抛射、MainSlot6、MainSlot7、手部攻击、武器IK、AimIK、瞄准轴、运行时偏移、aimpoint、后坐力、WeaponIKGeneric、TurnLayer、turnBleedSpeed、旋转曲线、蒙皮权重。
- [`gm_unit_debug.md`](./gm_unit_debug.md) — Game 视图里一只单位的头顶状态、距离数字和技能碰撞盒。关键词：GM、头顶、碰撞盒、距离线、SkillHitboxDebug、PhysicsDebugViewType、MatchServer、Incoming。

# 2. 账与审计

- [`records/task_outcomes.jsonl`](./records/task_outcomes.jsonl) — 收口账（占用）：一个 `task_id` 一行，只由 `/close-task` 写；字段仅 `task_id` / `changed_targets` / `changed_paths` / `recorded_at`。`changed_paths` 只留源码/配置路径，不含控制面。
- [`audit/source_import_record.md`](./audit/source_import_record.md) — trunk Markdown 授权审计；discovery 用到 `editor_md_paths` 后登记。

# 3. 跨模块的坑

只收在两个以上模块都踩过的；模块专属的写在各卡。

- **跨 await 持有实体（ET0035）**：实体、EntityRef、TimerComponent 不跨 await；await 后从 EntityRef 重取（爬塔倒计时 t020、怪物 AI t034）。
- **客户端与服务端各跑一份**：先确认逻辑在哪端执行；加 Buff、拆单位、记账、解锁判定的结果只认服务端。BuffVM 的服务端图客户端也会往下走，没有 Handler 时跳过，不能把整段施法报成失败后删掉。副本不在 ServerMask 里，服务端 Handler 要并上 Raid 才会在副本里跑。不同步字段在客户端是默认值。改分界时先问这个字段是权威结果，还是客户端节点上已经有的表现配置；表现配置不要再抄到服务器组件上同步（t022、t029、t034、t060、t078，用户核对）。
- **时长 / 相位用数据自己的时钟**：按进度查表时除数用被查数据自身的时长，不拿 Timeline 或别的 Buff 时长代替，也不垫数据迁就（t006、t029）。
- **同动作重设才换发射起点**：设置根运动返回成功，才把本 Buff 的发射起点改成这一刻。同动作还在播时默认直接返回，后面的枪口仍用上一次起点，相位会顶到末帧。片段结束前要再开同一段，勾节点「是否能重复刷新」，默认关（t064，用户核对）。
- **原点与单位两端一致**：写数据前对齐出生原点、单位（米还是归一化）、谁再乘一次；在转换处对齐，不改运行时公式（t004、t031）。
- **缺数据就报缺**：曲线、资产、配置缺失时不拿相近数据静默顶替；只有用户认可的回退才允许（t012、t031）。
- **生成或绑定的数据会覆盖手改**：Gen、导表代码、序列化 YAML、数据绑定字段都从源头改（t009、t034）。
- **共用资源不为一个需求改全局**：被多处共用的配置、Override、AI 超时、globalconfig，优先加只影响本例的开关；整份覆盖先问（t030、t032、t035）。
- **先排除放大器再找根因**：一次关掉一个可疑因素看症状是否消失；下游症状（碰撞放大、数量差）不当根因（t003、t004、t011）。
- **分析前先 scoped update**：只更新了调用方、它引用的定义还停在旧修订时，会缺方法或字段。先把要读的文件和直接依赖一起 update，再下结论。Bridge 脚本外链新、类型在另一份旧副本时，先按 `skill_sync` 列出的包路径对齐，不要先当缺程序集。
- **回滚快照的工作线程没有同步上下文**：并行恢复快照时，调用线程装上的同步上下文不会跟到工作线程。不在纤维线程上、且同步 Id 变了或缺失时，SetSyncId 对当前上下文投递；上下文为空就空引用，客户端停止预测。每个并行任务开始时挂上回滚那份上下文，改 Id 仍由并行结束后的排空在主线程登记。客户端预测里拆掉再挂上同步组件，快照 Id 就会和现场不一致（t063，用户核对）。
- **索引字典不是当前行**：ScriptableMap 第一次查到就把对象放进内存字典。列表改了行、资源刷新了，字典仍交回旧对象或空引用。烘焙会写进另一把 Key 的文件，转化会把已有 Key 报成没有。不要改共享字典。要当前行就按下标读 items，或按 `ballistics_m{怪}_{Key}` 文件名加载（t067，烘焙路径用户核对）。
- **怪物弹体先总后分**：一招的元素伤害乘 `base_damage` 得到一份 B，每个创建节点再按自己的单位 ID 列表均分。抗性在命中后按被打中的人乘，不进 B。不要把等级表那一列当成每颗的全额。细则在 `monster_ai`（t067，读码，未在战斗里核对）。
- **行为树技能强度不是怪物点伤**：碰到玩家不掉血时，先看伤害动作的目标过滤是不是 0。怪物结算会清掉行为树上的技能强度，改用等级元素伤害 × `base_damage`，没有小于 1 就抬到 1。中转不要为这个字段做保底。细则在 `monster_ai` 和 `skill_sync`（t099，读码，未验证）。
- **同一预制体只有一个借出主人**：阶段 present 和 `BTCreateBuffEffect` 都从 `GameObjectPoolMgr` 借同一颗预制体时会抢实例。阶段单位不要再为这颗预制体写特效节点。细则在 `spell_unit_bt_phase`（t084，用户核对）。
- **新加的动画状态要重启编辑器才进内存**：Animator 窗口和 Override 片段槽已经有新状态时，运行中的控制器仍可能是改之前的那份。`HasState` 会说没有这个状态，于是播不出来。这是编辑器里的状态机内存，不是资源丢了。改状态机、加不连线状态之后，先重启编辑器再查 `HasState` 和播放（t068，用户核对）。
- **功能开启不跟任务进度**：背包、强化、地图、爬塔按钮都读 `OpenedFunctionIds`。编号只在 `GotoState` 执行该状态的「开启功能」时写入。人已经停在后面的状态，或只重导 `QuestConfigCatagory.bytes`，列表里仍没有。要补就跳回那个状态再进一次。细则在 `climbing_tower`（t090，用户核对）。
- **准备区整场休眠挡不住宠物攻击**：攻击入口要自己看场景 `MonsterGroupSleepComponent.Sleeping`。距离休眠和安全区都不是这道门。细则在 `climbing_tower`（t091，用户核对）。
- **准备区启用不看门形状**：`HasArea` 只认爬塔图或 `RaidConfig.InstanceMode == 2`。按根形状或子形状判断时，多显示对象的门会让准备区起不来。藏地图和强制展开右侧功能栏只用于爬塔准备区。细则在 `climbing_tower` 与 `map_modification`（t126，用户核对）。
- **准备区已开战键按玩法各留一份**：`PrepareCombatKey` 的写入、比对、清零可以共用，但爬塔 `TowerCombat` 和自由推图 `FreePushCombat` 不能合成一个槽。后一次开战会盖掉另一边，回去就会误判准备区。细则在 `climbing_tower` 与 `map_modification`（t126，用户核对）。
- **TaskCell 追踪条根宽高保持 0**：`MapDeviceTracing` 与 `ClimbingTowerTaskTracing` 根宽高都保持预制体的 0。`TaskCell` 的 `ContentSizeFitter` 按子节点高度改格子，轴心在中心；把爬塔追踪根高写成内容高度后，格子顶边会上移，任务栏跟着偏。标题和任务行按自身锚点画出。细则在 `map_modification` 与 `climbing_tower`（t126、t135，用户核对）。
- **共享脚本的 using 以服务端工程为准**：Unity 能编过的 `using`，`dotnet publish` 仍会失败。服务端没有 MathNet，EPPlus 8 没有 `OfficeOpenXml.FormulaParsing.Excel.Functions.Math`，.NET 8 没有 `System.Runtime.Remoting.Contexts`。编辑器专用 using 放在 `#if UNITY_EDITOR`。只写不读的字段在 TreatWarningsAsErrors 下也是错误。不要为了消错误去加编辑器程序集引用。（用户核对）
- **语言表换行是两个字符**：反斜杠和斜杠加 n 都要在写入文本前换成换行。只换反斜杠时，确认框仍显示斜杠和 n。`UIDataBindTextTMP` 在格式串为空时直接赋值。格式写成 `{}` 时 `string.Format` 失败，`SetValue` 后画面不刷新。Wrapping 关掉只停自动折行，真正的换行仍会断行；Text Input 里还看得到这两个字符，就还没写进换行。确认框写在 `ConfirmationPopUpPanel`。（t109、t129，用户核对）
- **文本填充没有占位就不变**：`UIDataBindTextTMP` 的填充串里要有 `{0}`。写成字面数字时，`SetValue` 已经写入，画面仍是那个数字。扫荡次数的 `current` 填成 `1` 时，加减只改体力。（t109，用户核对）

# 4. 版本历史

- 5.157.0（2026-12-30）：爬塔任务栏根宽高保持 0，避免 TaskCell 被撑高后顶边上移
- 5.156.0（2026-12-30）：爬塔开战时 MechaTracing 不能绑 u_DataIsClimbingTower
- 5.155.0（2026-12-30）：爬塔按共用规则、局内流程和界面分层，并写明新增代码归属
- 5.154.0（2026-12-30）：自由推图主任务栏改为开战满 5 秒后显示，重进立刻显示
- 5.153.0（2026-12-29）：自由层按 Mode 重复挑战并重复发 Kind 1，中断清空回主界面，扫荡停用
