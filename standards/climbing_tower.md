> 最新修改时间：2026-12-28 20:36 UTC+8
> 版本号：1.42.0
> 文档状态：生效
> 读取等级：L1（关键词命中爬塔 / TowerView / 任务栏 / TowerWinView 时读取）

# 0. 速览

> 速览：爬塔的 YIUI 界面（关卡分页、楼梯背景、主界面任务栏、胜利界面）加上客户端与服务端同一套的层解锁三闸和爬塔 GM。
> 最大风险：手改 Gen / 运行时改预制体布局被 YIUI 数据绑定覆盖，以及只改客户端被服务端记账拒绝。
> 做对的标准：第一页右下为第 1 层、两端滑动卡死；任务栏显示「已击杀/总数」；锁提示与服务端判定一致；可挑战自由层再进和上线都从准备区重开，主线层仍续打。
>
> 门禁：`profiles/climbing_tower.json`、`profiles/map_modification.json`（后者仅参考共用准备区接口，不沿用爬塔业务规则）

# 1. 怎么运转

- 关卡列表：`YIUIItemContainer<Item_Stage>`，一页一个 clone 五槽（Stage01=页内最小层、右下）。组距固定 1080，页 0 锚点 (-741, 1175)，`itemIndex = pageCount-1-i`；ScrollRect 轴向关，跟手改 FloorList.Y。旧 `Item_Stage1` 已迁到这一份。
- TowerView 文件：`TowerViewComponentSystem.cs` 管生命周期、开关和选层协调；`.StageList.cs` 管分页和楼梯背景；`.FloorInfo.cs` 管楼层信息、右侧奖励加载和楼层 Tips；`.RewardTip.cs` 管右侧奖励点击、选中和道具 tip；`.Sweep.cs` 管扫荡次数与请求。`TowerFloorRewardViewHelper` 管奖励预览加载、复用与清理，由 TowerView、关卡格、胜利界面和重试界面调用。
- 层号显示只走 CDE：代码 SetValue `u_DataLayerNNum / FinishStateN / IsSelectN`，前提是原件已把每个 Text_Title 反向绑到对应键并点生成。
- 任务栏是独立 Common 预制体 `ClimbingTowerTaskTracing`，Pkg/Res 都是 ClimbingTower。主界面用 `YIUIFactory.Instantiate` 挂到 `TaskCell`，`autoReset` 为 false。行节点是 `Panel_Monster` / `Panel_Trap` / `Panel_Boss`，数据键在本预制体：`u_DataTowerShow*`、击杀、总数、完成。不再写 `u_DataTowerMonsterProgress`。MainPanel 不再持有 `u_DataTower*` 和 `u_ComTowerTaskList`。展示和撑高在 `ClimbingTowerTaskTracingComponentSystem`。total≤0 整行隐藏。机关没有配置总数，行保持隐藏。显示行和完成图标的 `UIDataBindActive` 比较 1，未完成图标比较 0。数字只绑未完成侧。
- 三闸 AND（0 跳过）：PreFloorID（已通关层达到该号）、PreStoryRaidID（最高可抵达 `MaxStoryRaidId` 必须大于该号；清完推图 N 后进度写成 N+1，所以填 N 要等 N 打满）、PreQuestID（任务完成）。主线比较在客户端 `IsStoryPreMet`、服务端 `IsFloorUnlocked` 与 `TryRecordTowerFloorClear`，三处同一口径。任务闸是 `TowerFloorQuestUnlockHelper` 与 `TowerFloorQuestUnlockServerHelper`。
- 当前层击杀分普通怪、Boss 两份存档（`towerKilledMonsterCount` / `towerKilledBossCount`），另存剩余复活和分组击杀。服务端按整图累加并封顶，Pack 直推。主线层（Mode 1）人还在塔里关游戏不改当前层，上线仍续这一层；主动离开把层号抄到 `towerProgressFloorId`，再把 `CurrentTowerFloorId` 写成 0，击杀和复活次数不动，再进同一层时恢复层号后清暂存。可挑战自由层（Mode 2，且不是已通关又 `AllowReChallenge == 0`）不续打：再进和人还在图里上线都清击杀、复活和该图各批次召唤击杀变量，并把 `towerCombat` 清零。已通关且不可重挑战的层仍补满击杀，不整层重置。`EndTowerChallenge` 把暂存清 0。
- 出怪和额度分开。`MonsterCount` / `BossCount` 只是本层清图额度（任务栏分母、击杀封顶、够数过关），不决定刷几只，也不随层去改场景。实际刷怪是该图任务召唤：`summonId` 等于场景 `MonsterBatches.batchId`，一批里有几个点就刷几只；同一 `RaidID`+`MapID` 的层共用这些批次。已在同一副本再进下一层会强制新建实例，击杀位却在玩家任务变量上（`varName` 空则 `.SummonMonster_{任务}_{状态}_{地图}_{副本}_{召唤Id}`，不含层号）。主线层换层只清层击杀数，不把这些变量置 0。可挑战自由层再进或上线时，按该 `RaidID`+`MapID` 的每一条怪物召唤把变量置 0，不能只清 `TryFindMonsterSummon` 返回的第一条。爬塔不写 `PlayerRaidData`，新开的一间按这些变量刷怪。
- 首通额外 RewardKind=2：`GuaranteedDrop == 1` 的行全部发放且不进权重；其余行仍按 Probability 抽一条，权重全 0 退回第一条。Probability 等于 100 没有特殊含义。Kind 1 仍抽一条，Kind 4 仍按配置全发。
- 关卡奖励预览：`Mode == 2` 且配了扫荡则只显示 Kind 4，否则显示 Kind 1 和 2。同一 ItemId 合成一张，数量相加。图标挂组件表 `u_ComRewardList1`–`5`，该引用必须指到本格的 `Panel_Rewards`。预览用 ClimbingTower/`Item_RewardPreview`，绑定类型是 `Item_RewardPreviewComponent`，只写图标、数量、空格，不走 Common `Comm_Item_BaseItem` 的 Select。按组件自身的 `PkgName`/`ResName` 加载，不覆盖包名和资源名。`Item_Stage` 传入非空资源名时走预览组件；胜利界面、重试界面和选关右侧不传，仍走 Common。预览组件表 `u_ComRedDot` 绑 `RedDotBind`，与 Common `Comm_Item_BaseItem` 同一类型。Common 格子的 `u_ComRedDot` 指向嵌套 `RedDotBindDynamicItem` 上的 `RedDotBind`。
- 选关页右侧：`u_DataInfoState` 由 `TowerFloorInfoState.GetInfoState` 写入。未通关为 0，开 `Panel_Now`。已通关主线层（Mode 1）为 2，只开 `Panel_FirstClear`，出首通奖励。已通关自由层（Mode 2）为 1，开 `Panel_UnRetry`，出关卡奖励和重新挑战。`Panel_Retry` 不绑 Active，保持失活。`RewardKind` 1 挂 `u_ComClearRewardList`，2 挂 `u_ComFirstClearRewardList`。两个键都指到各自 Scroll 的 Content。数量用配置值，不乘扫荡次数。旧键 `u_ComInfoRewardLIst` 已从组件表去掉。扫荡奖励仍可挂 `u_ComSweepRewardList` 到 `Content_Retry`，但扫荡页当前不激活。点右侧奖励弹出的 `Comm_Tip_BaseItem` 挂在 Popup 层，锚在 Popup 中心，Pos `(300, 120)`。`ClimbingTowerPanel` 是 TimeCache，关页不立刻 Destroy；`TowerView.YIUIDisable` 要 `ClearRewardItemSelection`，否则 Tips 会留在主界面。胜利界面不读这两个值。关闭界面时三组奖励一起清。（t109、t130，用户核对）
- 正式胜利从 `YIUIMgrComponent.Inst.Root` 打开 ClimbingTowerPanel 再开 TowerWinView，仍发通关协议。开窗前先等计入战斗的怪离开 `Death` / `WaitRemove`，再留结算缓冲。GM 预览才设 GmPreviewOpen。倒计时归零与下一层按钮同一口径：`u_DataIsNextFloorOpen == 1` 走已有的进入下一层，否则离开。先关窗再发挑战。人还在本层时不要把 `towerWinTriggeredFloorId` 清 0，主界面会立刻再开胜利窗；进层后 `ClearTowerTaskList` 会清这个号。
- 主界面爬塔放 `MainPanelComponentSystem.ClimbingTower.cs`，不要再往 `MainPanelComponentSystem.cs` 里叠。本局击杀、层号、死亡去重、分组进度和胜败防重仍留在 `MainPanelComponent`，不新增 Manager。藏任务栏只 `HideView`，离塔或换层才清这些字段。`HandleTowerMonsterDeath` 先改计数并判胜，再通知可选追踪条。`OnEventOpenClimbingTowerAction` 与 `OnEventOutClimbingTowerAction` 留在大文件：生成器只扫这一份，参数名必须是 `self`。
- 主界面功能按钮只读单位上的 `FunctionOpenComponent.OpenedFunctionIds`（`FunctionOpenHelper.IsOpen`），不读任务进度，也不按 `TaskState` 补开。编号由该状态进入动作里的 `QuestActionOpenFunction` 在 `GotoState` 时写入并同步。爬塔是 `ClimbingTower`（3），配在任务 5 状态 5 的进入动作。人已经停在后面的状态，或只重导 `QuestConfigCatagory.bytes`，都不会补写；要补就跳回状态 5 再进一次。人在爬塔图内时 `u_DataShowClimbingTowerBtn` 仍写 0。显隐不记在主界面字段上。
- 未开战进塔就是准备区。`MapPrepareAreaComponent.Awake` 在爬塔图或 `RaidConfig.InstanceMode` 为 2 时写 `HasArea` 并 `Enter`，不看门形状。客户端阶段只认 `MapInfoComponent.HasPrepareArea` 与 `PrepareActive`，由切图消息和 `M2C_MapPrepareAreaState` 下发，不再用层号推算。已开战键是 `PrepareCombatKey`：存档 `towerCombat` 抄到 `PlayerData.TowerCombat` 再 `Pack`，不进 `CopyTowerRunState`。`PlayId` 是层号，`RoomId` 为 0。主线层已开战且该键对上当前层时，`TowerPrepServer.ApplyOnEnter` 让创建者走 `RestoreCombat`：关门、解除休眠、广播状态，不发 `MapPrepareAreaEnded`。自由层不走这条。确认窗在仍是准备区、且目标是类型 2 阻挡时打开：碰上，或屏幕点到 `NpcInteractType.DynamicBlock`。`IsPrepareWall` 只认 `DynSceneObjType.DynBlock`，不认配置 id，也不认碰撞形状。自由推图启动图不走这张确认窗，细则在 `map_modification`。确定发 `C2M_MapPrepareAreaConfirm`，`Exit` 后才发 `MapPrepareAreaEnded`，由 `MapPrepareAreaEnded_TowerHandler` 写层号。`MonsterGroupSleepComponent` 只让整场跳过行为树，不停物理。清掉该键后，下次进同一层再走准备区。传送前只把 `towerCombat` 清零并落盘，不调用 `TowerPrepServer.Reset`。旧档 `towerCombatFloorId` 读入后迁到 `towerCombat`。
- 准备区确认窗是 Tips 上的 View `MessageTipsStyle1View`，由 `TipsHelper.OpenStyle1` 打开，不再用 Common 面板 `SmallPopUpPanel`。不要为这张弹窗再打开爬塔面板。打开不要发 `SetMainPanelActive` 把主界面淡出；关掉弹窗时在当时的 UI 根场景上把主界面设回显示。正文和两按钮字走 `u_DataContentText`、`u_DataExecuteText`、`u_DataCancelText`。勾选仍是 `u_DataChecked`，节点保持隐藏。窗口 `BanTween`。打开时对 `u_ComImage_MuskRectTransform` 调用 `UIScaleHelper.UpdateUIScale`，只把遮罩铺到当前屏幕。非自由推图准备墙由 `DynBlockComponentSystemView` 调用 `TowerPrepClient.Open`。`TowerPrepClient` 打开 Style1，记下场景实例和窗口代数，回调只消费一次；切图后旧窗确认或取消只清自身，不改新局跳过、冷却、移动或主界面。确认发 `MapPrepareAreaClient.SendPrepareConfirm`。`MapPrepareAreaClient.Open` 不再打开爬塔开战窗。开战传入「离开准备区域后，将立刻开启本层挑战 / 开启挑战 / 返回准备」。退出确认也走这张窗：`MainPanelComponentSystem.ShowTowerOutConfirmation` 写入语言号 `110001456`、`110001462`、`110001023`，确认发 `C2M_TowerLeave`，取消只关窗。同一张窗的业务由打开时传入的 `OnResult` 决定。`SmallPopUpPanel` 脚本已删。（t129，用户核对）
- 右上角显隐绑 `u_DataShowTopRight`，比较值为 1。准备区该值为 1、`u_DataIsClimbingTower` 为 0；开战为 0 和 1。仅爬塔图准备区把 `u_DataMapLayoutHold` 写成 1，两块地图根保持激活，只改预制体上已有的 `CanvasGroup`。非爬塔图准备中保持 0，大小地图可切换，也不强制展开右侧功能栏。不运行时加组件，不设 `LayoutElement.ignoreLayout`。准备区不写 `u_DataMapZoomed`。
- 入口红点是 `Button_ClimbingTower/RedDotBindItem_2` 的 Key17。`TowerUnlockRedDotHelper` 用 `SetTips` 再 `SetCount`。节点保持激活，数量 0 时 CanvasGroup alpha 为 0。标记放 PlayerPrefs，不放主界面字段。
- 胜利界面 `ClimbingTowerPanel.YIUIOpen` 停用左摇杆并 `NotifyMoveStickReleased`，关闭再启用。主界面隐藏只淡 CanvasGroup，停不住已经按住的移动。
- 击杀存档 `M2C_SyncData` 直推，可先于 HLS 的血量、`UState.Death` 和死亡包到达。额度满就立刻开胜利界面时，半透明遮罩后还能看见未收完的尸体和血条。开窗要等死亡表现落地并删掉尸体；存档先到时不能因为当时还没有 `Death` 就开窗。还活着但未计入额度的怪不挡开窗。（t123，用户核对）
- 进图 `Panel_Toastmap` 留在 `MainPanelComponentSystem.RefreshToastMap`。当前层 `ReviveMode` 为无限复活时整段不打开。有限复活才播：播放期间停掉 `u_DataShowClimbingMark` 的显隐绑定，数字写 `TowerFloorConfig.ReviveCount`，播完再启用绑定并置假。
- 准备区确认窗勾选记在客户端 PlayerPrefs，键按玩家号，到期取场景 `Fiber.ServerNow` 的次日 6 点。Style1 打开时 `u_DataChecked` 写假，勾选节点保持隐藏，关窗时按当前勾选决定是否新记跳过。已记下的跳过在到期前再碰不再开窗，直接确定开战。GM 重置准备区走 `TowerPrepClient.ClearSkipToday`：存储仍由 `MapPrepareAreaClient` 清，打开中 Style1 的勾选由 `TowerPrepClient` 清。（t098、t129、t130，用户核对）
- 准备区任务引导不按引导号放行。`QuestState.GuideId` 大于 0，且 `MapId` 等于当前场景地图、人还在准备区，才启动整棵树。推图只看 `GuideId`。开战停整棵树。10031 仍是一棵顺序：点击在前，最后一个子节点是显示寻路路线。10107 只做解锁飞线。
- 显示寻路路线读 `PathwayConfig`。路径 `Map` 与 `Scene.Name` 一致（可只差 `_runtime`）时画到该条 X、Y、Z。对不上时，当前场景只绑了一条路径就用那条，否则不画。空 `Map` 仍画该条坐标。爬塔场景里单点点击直接成功，顺序才能跑到后面的寻路线。
- 关键入口：`YIUISystem/ClimbingTower/ClimbingTowerPanelComponentSystem.cs`、`TowerPrepClient.cs`、`HotfixView/Client/Module/MapPrepareArea/MapPrepareAreaClient.cs`、`YIUISystem/Tips/TipsHelper.cs`、`YIUISystem/Tips/MessageTipsStyle1ViewComponentSystem.cs`、`TowerViewComponentSystem.cs`、`TowerViewComponentSystem.StageList.cs`、`TowerViewComponentSystem.FloorInfo.cs`、`TowerViewComponentSystem.RewardTip.cs`、`TowerViewComponentSystem.Sweep.cs`、`TowerFloorRewardViewHelper.cs`、`Item_StageComponentSystem.cs`、`TowerWinViewComponentSystem.cs`、`HotfixView/Client/RedDot/TowerUnlockRedDotHelper.cs`、`YIUISystem/Main/MainPanelComponentSystem.ClimbingTower.cs`、`YIUISystem/ClimbingTower/ClimbingTowerTaskTracingComponentSystem.cs`、`MainFunctionOpenView.cs`、`Hotfix/Server/Demo/Map/Tower/TowerPrepServer.cs`、`Hotfix/Server/Demo/Map/MapPrepareAreaComponentSystem.cs`、`Model/Share/Quest/Action/QuestActionOpenFunction.cs`、`HotfixView/Client/Module/Guide/BTGuide_RouteShowHandler.cs`、`BTGuide_GuideClick_SingleNodeHandler.cs`。

# 2. 坑和不变量

- 不手改 `*Gen`、不手填 TMP、不运行时建文本节点：UIDataBind 会覆盖。主界面点生成会把技能槽名字覆盖写进预制体；覆盖丢了就不要按节点名另找，退回 `UIPanel_Skill0`–`6`。缺字先查反向绑定，不查 FinishState。代码不能替未绑的键自动挂绑定。
- 不在代码里改预制体已调好的 Rect / 对齐（LayoutGroup 会覆盖）。处理 CDE 时，显隐、数字、进度、动画目标都走组件表或数据表。引用节点用生成的 `u_Com` 字段，不要 `Find("节点名")`。缺绑定先在原件组件表补上再生成。（t097，用户核对）
- 挑战扣 `StaminaCost`，扫荡扣 `SweepStaminaCost`。`Panel_Money/Text_Num` 的字绑 `u_DataInfoST`。`Text_Free` 与 `Text_Num` 的显隐如果绑 `u_DataFloorMode`，主线层（Mode 1）会一直出 Text_Free，表上消耗不是 0 也看不见。显隐跟 `u_DataInfoST`：0 出 Text_Free，大于 0 出 Text_Num。扫荡页关闭时，自由层首通后 `Panel_UnRetry` 仍显示 `Panel_Money`，`u_DataInfoST` 必须写挑战 `StaminaCost`。`CanSweep` 为真时 `GetStaminaCost` 会改成 `SweepStaminaCost`，不能拿来刷这块体力。（用户改绑定后核对，t130）
- 入口红点按一份消耗亮，不按每一档恢复。不可重复用当前首通层的 `StaminaCost`；可重复有多层时用层号最高那关的消耗。跨过一整份才亮；进页面把这一份记成看过，下次要再满一份。人在页面里涨的，退出不补亮。下线前灭，上线仍灭；下线前亮，上线仍亮。登录后 `MaxStoryRaidId` 或 `MaxTowerFloorId` 先回到 0 时，不能删已记住的层，也不能压低已查看份数，否则层回来会被当成新关再亮。任务列表是一条一条到的，等这一轮加完再判，否则半份任务会把已查看份数压低。次日 6 点的等待挂在根场景上，不挂 Current；切图会拆掉 Current，挂在上面的等待醒了就找不到人。（t079、t085，用户核对）
- 通关回大厅，或 GM 跳转任务把层解开：体力已经够这份消耗就要亮，不必满，也不必再等一档恢复。只认层表 `PreQuestID` 会漏掉主线任务跳转。回退后再解开时，往回跳发整表，再向前从隐藏变成可见走任务新增，都是普通刷新。已记住的层只在同一 `Unit` 上先见过放开、之后又消失时才去掉，这次才算新层；新 `Unit` 的第一拍不删。（t079、t085，用户核对）
- 爬塔按钮旁的绿色教学标不是 Key17。关掉 `RedDotBindItem_2` 它还在。
- 功能按钮不认任务当前停在几号。进度已经过了解锁状态，`OpenedFunctionIds` 里仍可能没有对应编号。先看这份列表；缺了就跳回配了「开启功能」的状态再进一次。重导任务引导二进制不回放进入动作。跳到后面的状态只执行那一状态的进入动作。（t090，用户核对）
- `UIDataBindActive` 检查器上的「值」是 `Refresh` 写下的快照。运行中以 MainPanel(Clone) 数据表为准。比较值写成 0 时，数据写 1 仍把 `Panel_TopRight` 关掉。（t090，用户核对）
- `RefreshClimbingTowerState` 末尾会刷新自由推图追踪。自由推图会关掉 `TaskCell` 下外层 `Panel_TaskTracing`。离开后若每次非改造图刷新都把这层打开，爬塔开战时任务栏会被重新打开。只在自由推图关过外层任务栏后恢复。（t126，用户核对）
- 整场休眠若把物理档打成 Sleep，怪会停在生成时的离地高度。只停行为树。（t090，用户核对浮空）
- 准备区地面引导不要拿空气墙或动态物件当终点。线的终点是路径管理里绑了当前 Runtime 场景名的路径点。顺序里点击失败会停住，后面的寻路线不会跑；寻路线不要挂在点击的子节点上。只改引导资产不生成数据，运行仍是旧树。（t091，用户核对）
- 战斗教学的武器弹道预览不走 `PathwayConfig`。那根线挂在 1 级武器挂点上，按 `InjuryTrajectoryType` 选全局表。细则在 `guide`。
- 当日不再提示只在客户端。服务端重置准备区清不到 PlayerPrefs。只在一个关闭按钮上记，另一个关掉就丢。（t091，用户核对）
- 准备区整场休眠挡不住宠物攻击。`AI_PetAttackHandler.Check` 看场景 `MonsterGroupSleepComponent.Sleeping`，不看单只距离休眠，也不看安全区。（t091，用户核对）
- 准备区点击开战不要再查 `IsBlockActivated`。碰撞上这道检查留给已经关掉的阻挡。普通阻挡关掉后交互类型是 `NpcInteractType.None`。多显示对象里常驻挖洞才会在关掉后仍保持 `DynamicBlock`，准备区这面墙不走那一支。开战之后准备区已经结束，点击也不会再开窗。（t094，开窗尚未在运行中核对）
- 爬塔准备区不认阻挡还开着。客户端阶段认 `PrepareActive`，不认已开战层号。副本重建后 `Awake` 会重新 `Enter`；主线已开战重登必须在进图时恢复战斗，恢复时不要发 `MapPrepareAreaEnded`，否则会再走一遍首次开战写层号。墙只在仍是准备区时弹出确认窗。弹窗不认 `DynSceneObjConfig` 的 id，也不认任务「设置动态阻挡是否生效」或状态所属场景。所属场景不在进图时重放进入动作。准备区启用只认爬塔图，不认门上的碰撞形状。确认窗认类型 2 阻挡。特效预制体不是碰撞形状；碰撞形状 id 为 0 且厚度大于 0 时是盒子，接触面在厚度的一半。（t090、t118、t126，用户核对）
- 进塔后马上碰空气墙：`ClimbingTowerPanel` 带 TimeCache，仍归属创建它的场景。用塔场景的 `YIUIRoot` 去 `OpenPanel` 会报已归属另一场景，选关页打开后关不干净。只关名字不以 Parent 结尾的同级物体留不住选关页，选关页在 `AllViewParent` / `TowerViewParent`。提示冷却从碰到墙起算的话，窗还开着就已经到点。（t090，用户核对）
- 列表自由滑，两端（第 1 层页与末页）卡死，不做松手吸附；楼梯只克隆前景 Image_Bg 跟滑，后景 ImageBg02 静止不克隆。
- 不再 Instantiate ClimbingTowerTaskTracingCell；机关没有配置总数，不新做击杀系统。追踪条根宽保持 0，不要套 `MapDeviceTracing` 根高永远为 0。显示行后必须按子节点撑高；轴心在中心，变高时回写位置，顶边才不飘。重进后任务条叠行：追踪条还没激活时，文字首选高度仍是预制高度，提前 Rebuild 会直接返回。等加载结束且量到的高度大于当前高度再写；中途变矮不改位置。延迟撑高前复核追踪实例、主界面和当前场景。（t130，用户核对）
- 藏任务栏或自由推图互斥关掉 `ClimbingTowerTaskTracing` 时，不能清本局击杀和胜利标记。击杀刷新若在自由推图追踪仍显示时把爬塔条重新打开，互斥会失效。（t130，用户核对）
- 胜利界面打开后角色还在走：主界面隐藏只淡 CanvasGroup。打开时停用左摇杆并 NotifyMoveStickReleased，关闭再启用。不改 zFrame Joystick。
- 准备区确认窗开着时角色还在走：这张窗不发 `SetMainPanelActive(false)`，盖住主界面时的停摇杆不会跑。开窗时 `ReleaseLeftMoveStick(true)`，并保持 `OperaComponent.isLeftJoystickActive` 为真，否则按住的 WASD 下一帧又写入。确定和取消都先启用左摇杆再松开。`MapPrepareAreaClient` 读 `u_ComLeftJoystick` 要 `FriendOf(typeof(Panel_JoystickComponent))`。不改 zFrame Joystick。（t110，用户核对）
- 开战弹窗遮罩盖不住：根宽高为 0 时，贴边的 `Image_Musk` 面积也是 0，`UpdateUIScale` 拉不起来。先给根一个非 0 尺寸。遮罩适配只打在 `u_ComImage_MuskRectTransform` 上，不打根，也不打 `Panel_Window`。（用户核对）
- Style1 是 Tips 池化 View，不能 `GetPanel`。`TowerPrepClient.ClearSkipToday` 用 `MessageTipsStyle1ViewComponentSystem.GetOpenView`。预制体根被手动失活时，窗能出来但按钮不跑业务，先确认根节点激活再 Play。（t129、t130，用户核对）
- 退出确认正文用语言号 `110001456`。红字来自字符串里的 `<color=#E14222>`，`u_DataContentText` 只写字，不切换样式。Style1 没有单独标题节点，不再显示 `110001453` 的「退出爬塔」。（t129，用户核对）
- 爬塔进图黑色底展开前闪一下：显隐绑定在 Timeline 展开前 SetActive，节点回到预制尺寸。有限复活播放期间停掉 `u_DataShowClimbingMark` 这条绑定，播完再启用并置假。`ReviveMode` 为无限复活时整段 Panel_Toastmap 不打开。
- 离开钮是 `Comm_Btn02`（不是 `(1)`）；倒计时 10 秒用 WaitAsync + EntityRef，不跨 await 持有 TimerComponent；YIUIOpen 时重置状态；Hotfix 禁可变 static。
- 奖励 tip 用 Comm_Tip_BaseItem，不改 Common 预制体。`Comm_Tip_BaseItem` 不铺 PassThroughMask，点外面走全局 TipClickDismiss。打开后仍收根尺寸、关模糊射线。楼层说明 Tips 的 `TipsClickCloseMask` 关的不是这张奖励 Tips。（t125，用户核对）
- 选关页 TimeCache 关回主界面后奖励 Tips 还在：Tips 在 Popup 层，Destroy 还没跑。只在 Destroy 里关不够，`YIUIDisable` 也要清选中并关 Tips。（t125，用户核对）
- TowerView 右侧奖励点击只绑 `Content_FirstClear`、`Content_Clear`、`Content_Retry` 上实际持有的 `Comm_Item_BaseItem`。刷新后遍历 `TowerView.Children` 绑点击会让选关列表消失。（t119，用户核对）
- 右侧奖励列表的 `EntityRef` 失效后，`ClearRewardPreviewItems` 清不掉 Clone。换层会复用这些格，绑定从列表取回为空，点击只打 `[BaseItemtips]` 且 `openTipsOnClick` 为假。刷新时按奖励父节点拆掉残留 Clone，收集槽位跳过已 Dispose。（t119，用户核对）
- `[BaseItemtips] 点击出弹窗=False` 在 `openTipsOnClick` 默认假时每次点击都会打，不能据此判断自定义点击没挂上。
- 拆 TowerView partial 后，被挪走的方法用到的 `using` 要跟到新文件。漏 `System.Linq` 或 `UnityEngine.Events` 会编不过。
- 关卡预览按 `Item_RewardPreviewComponent` 收集和实例化。`YIUIBind` 会挂上 `u_EventClickItem`，初始化必须卸掉；预览 `Graphic` 的 `raycastTarget` 必须关掉，否则挡住楼层点击。刷新后仍要再关一次射线。
- 预览组件表 `u_ComRedDot` 必须绑红点上的 `RedDotBind` 脚本。绑成节点的 `RectTransform` 时，生成会写成 `RectTransform`。r11226 已删 `RedDotIdBind`；工作副本插件落后时再生成，会把已删除的类型写进 Gen，别人更新后编不过。
- 打开胜利界面、重试界面或选关右侧奖励时，Common 格子先绑 `u_ComRedDot`。`RedDotBindDynamicItem` 丢掉 `RedDotBind` 后，`FindComponent` 得到空，`RefreshPreviewByConfig` 里 `SetManualNewMark` 空引用，图标和数量不刷新，胜利倒计时也不会启动。
- 只更新 `YIUIFramework`、不更新 `ThirdParty/RedDot` 时，新的 `RedDotBind` 会缺 `RedDotKey` 和 `RedDotDisplayMode`，生成前先把这两处一起对齐。
- `TowerViewComponent` 实现 `IYIUIDisable` 后，生命周期文件要有 `YIUIDisable`，关页走 `TowerUnlockRedDotHelper.NotifyPageClosed`。拆文件或解冲突时漏掉会编不过。
- PlayerData 不是 IHLSData，NotifySyncData 帧末会丢；进度写入走 Pack + M2C_SyncData 直推并 DBSave。新号进主线图会把 MaxStoryRaidId 写成当前 raidId（常为 1）。前置推图不要用大于等于：刚进推图 N 的 0% 时进度已经是 N，大于等于会早开一关。（GM 改进度未验证）
- 任务栏回填只读击杀数，不能调用 `TryFillClearedFloorKillProgress`。已通关且不可重挑战时，它会把 `CurrentTowerFloorId` 写回任务栏还记着的层，并把击杀补成 `MonsterCount`。通关后客户端先抬 `MaxTowerFloorId`，每次刷新就把已加载的下一层钉回通关层和满击杀。重进已通关层的补满留在服务端。客户端不要按地图编号反写层号。进图用 `SceneChangeFinish` 刷一次，不要在加载进度 100 再刷。（t077，用户核对）
- GM 页签 `EGMType.ClimbingTower=13`（12 已被机械臂占用）；ServerGM 目录只加爬塔命令。GM 第二次打开同一胜利界面时点道具高亮不稳定（已知未收口）。
- 整数键的字典用 ArrayOfArrays。Document 配整数键会在离开存档时 SerializeKeyString，无法退出。旧的整图击杀字典只用于把已有进度并进普通怪/Boss，不作为现行计数。
- 主动离开不要调用 `EndTowerChallenge`，它会把击杀清掉。暂存层号不要写进旧的 `towerFloorKillCounts`，那份旧数据在当前层为 0 时会把人送回塔里。
- 可挑战自由层有两道门。只改 `BeginTowerChallenge` 时，人还在塔里下线或死机仍从 `C2G_EnterMapHandler` 回到旧实例，而且击杀数先按存档取了最大值。清进度要在这次合并之后、回到旧实例之前，再 `GotoRaid` 另开一间。`TowerPrepServer.Reset` 会在传送前推送，和旧图移除撞在同一队列上。置 0 召唤变量会让共用这张图的主线层已击杀点也再刷。（t109，用户核对）
- 奖励父节点绑到 `Panel_Reward` 时，隐藏模板会把 ImageBg 关掉，图标挂成它的兄弟。不要按名字再找 `Panel_Rewards`。
- 右侧奖励的 ScrollRect 不要挂在带标题的那一层，遮罩会裁掉标题。Content 的 ContentSizeFitter 只开横向 Preferred Size 时，高度停在窄条上，图标被压扁；纵向也要 Preferred Size。两组 Content 不能绑同一个节点，后刷新的会清掉先挂上的道具。
- 组件表删了键但没重新生成时，打开仍会 `FindComponent`，报「组件表中没有这个组件」。子 CDE 被删后列表里留下 null，报「存在null对象的childCde」；在 CDE 总表点自动检查，按当前层级重收。手改生成类下次点生成会被覆盖。点生成在已有事件方法后面再写出空方法时，删掉空的那份。生成类去掉的子组件字段不要写回生成类，手写引用一起删。（t109，用户核对）
- 选关页已通关显隐跟 `u_DataInfoState`，不跟 `u_DataFloorMode`。旧绑定按 Mode 开 `Panel_UnRetry` / `Panel_Retry` 时，主线首通后会误出重新挑战。已通关出现动画走 `UnretryOpen`，不要按 Mode 2 播 `RetryOpen`，否则关闭会走 `RetryClose`。（t130，用户核对）
- 扫荡次数绑 `u_DataSweepCount` 与 `u_DataSweepTotal`。填充串没有占位时画面不跟数据走。`MaxSweepTaskCount` 是这一次的上限，没有按日累计。（t109，用户核对）
- 表里首通额外的 `GuaranteedDrop` 全是 1 时，该层额外全部掉落，不再多选一。想抽一条要把参与抽取的行改成 0。
- 不按配置顺序或刷怪点列表拆怪。那样会把后加载批次里没打过的怪一起拆掉，差几只卡关。任务批次里已经记上击杀位的槽位，重进不再刷；没记上的点会再刷。同一层击杀计数接着走。
- 两层共用一张爬塔图时，先打的层把召唤击杀位置上后，后一层新建实例仍跳过这些点，图是空的，任务栏额度却是后一层自己的 `MonsterCount`。召唤 Id 不编码数量，也不按层切换。重刷要置 0 的是击杀变量，不是改层表数量。（地图 10007 第七、八层，用户核对空图；批次与变量名读配置）
- 清图任务栏认服务端同步的绝对数。死亡后再 +1 会比存档多 1，未满就打开胜利界面。64 位任务击杀掩码装不下整图。（未验证）
- 当前场景上的 YIUIRoot 不挂 Layer3。正式胜利从 `YIUIMgrComponent.Inst.Root` 打开，不设 GmPreviewOpen。淡出主界面先 DOKill 并 SetTarget。（未验证）

# 3. 怎么验证

入口红点：体力跨过一整份消耗才亮，进页面后下一份才再亮；通关或 GM 跳任务后体力够下一层即亮；GM 回退锁上后再解开，体力够消耗再亮；登录后进度仍是 0 的同步不误亮；下线前灭的重进仍灭，亮的仍亮。第一页 1–5、第二页 6–10 有字；翻到第三组只有 Image_Bg 克隆；进关显示 0/b，杀一只任务栏加 1，total=0 的行不显示；下一层可进时倒计时归零进入下一层，右上角和怪物计数是新层；不可进时仍离开；锁提示分「前置关卡 / 主线推图 / 前置任务」。前置推图填 N 时，人停在推图 N 的 0% 该层仍锁，N 打满后主线闸通过。主线层未通关退出再进，普通怪和 Boss 计数续上；击杀变量里已记下的点不再刷，没记下的点会再刷。可挑战自由层退出再进，或人还在该层下线、死机后重新登录，计数为 0，先在准备区，该图各批次已击杀的点会再刷，登录进的是新开的一间。已通关且不可重挑战的自由层不整层清空。两层共用一张图时，自由层把召唤变量置 0 会让主线层这些点也再刷，任务栏总数仍是各层自己的 `MonsterCount`。主线层主动离开后再登录停在进塔前的地图，再进同一层击杀还在。任务已过解锁状态但爬塔按钮不在时，看 `OpenedFunctionIds` 有没有 3；没有就跳回状态 5 再进一次，出现 3 后按钮为 1。只重导任务二进制不补这个号。人在爬塔图内按钮仍为 0。加载未完成就碰空气墙，只出确认窗，不闪选关页，不报面板已归属另一场景；关掉后再碰，要等关闭后的冷却。开战弹窗由 `TowerPrepClient` 打开 `MessageTipsStyle1View`，遮罩盖住屏幕；不要为弹窗再开 ClimbingTowerPanel。正文和两按钮字跟打开时写入的数据走。进爬塔开战图后 `TaskCell` 下动态挂上 `ClimbingTowerTaskTracing`，MainPanel 里不再嵌这条。准备区或离塔时追踪条隐藏，隐藏期间的击杀在重挂后仍在。爬塔图进图即在准备区，不看门的碰撞形状。类型 2 阻挡碰上或点到都弹窗，确定后这些阻挡一起关掉，不认配置 id。Style1 勾选节点保持隐藏，打开时不勾。已记下的当日跳过在次日 6 点前再碰直接开战。GM 重置准备区后再出窗。退出爬塔也弹 Style1，第二行是红字；点退出离开，点取消只关窗。准备区按住左摇杆或 WASD 碰墙，确认窗开着时停步，确定和取消后能重新输入。准备区宠物不打。进塔准备区不弹出点击，地面线画到本场景路径点；退出推图点击还在；确定开战后这棵引导停掉。主线已开战后强退重登仍是战斗，准备区不再挡住；开战前重登仍在准备区。从大厅再开选关页，`TowerView` 仍在。Mode 1 预览是通关加首通，同一物品一张；关卡预览不选中、不弹 tip、不挡楼层点击。预览 Gen 的 `u_ComRedDot` 是 `RedDotBind`。胜利界面和选关右侧 Common 格子也能刷出图标和数量，点击后选中并弹出 tip，离开倒计时从 10 递减。杀满后先看到死亡动作结束、尸体和血条消失，再留结算缓冲，然后弹出胜利界面。Mode 2 且有扫荡只显示扫荡。选关页未通关开 `Panel_Now`。主线首通后只开 `Panel_FirstClear`，不开 `Panel_UnRetry`。自由层首通后开 `Panel_UnRetry`，右侧体力是挑战消耗。`Panel_Retry` 不出现。未扫荡页选中一层，首通只出 Kind 2、通关只出 Kind 1，多过视口可以横滑，图标完整。点右侧首通或通关奖励，该格 Image_Select 亮起并弹出 Comm_Tip_BaseItem，tip 在 Popup 中心 `(300, 120)`。点 Tips 外空白处关掉；关闭选关页回到主界面后 Tips 也消失。杀满后 Layer3 上 ClimbingTowerPanel 与 MainPanel 同级，并完成服务端结算。
