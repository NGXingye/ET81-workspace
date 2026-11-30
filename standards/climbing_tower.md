> 最新修改时间：2026-11-27 16:47 UTC+8
> 版本号：1.13.0
> 文档状态：生效
> 读取等级：L1（关键词命中爬塔 / TowerView / 任务栏 / TowerWinView 时读取）

# 0. 速览

> 速览：爬塔的 YIUI 界面（关卡分页、楼梯背景、主界面任务栏、胜利界面）加上客户端与服务端同一套的层解锁三闸和爬塔 GM。
> 最大风险：手改 Gen / 运行时改预制体布局被 YIUI 数据绑定覆盖，以及只改客户端被服务端记账拒绝。
> 做对的标准：第一页右下为第 1 层、两端滑动卡死；任务栏显示「已击杀/总数」；锁提示与服务端判定一致。
>
> 门禁：`profiles/climbing_tower.md`

# 1. 怎么运转

- 关卡列表：`YIUIItemContainer<Item_Stage1>`，一页一个 clone 五槽（Stage01=页内最小层、右下）。组距固定 1080，页 0 锚点 (-741, 1175)，`itemIndex = pageCount-1-i`；ScrollRect 轴向关，跟手改 FloorList.Y。
- 层号显示只走 CDE：代码 SetValue `u_DataLayerNNum / FinishStateN / IsSelectN`，前提是原件已把每个 Text_Title 反向绑到对应键并点生成。
- 任务栏只走 CDE：Panel_Task01/02/03 的击杀、总数、完成、怪物进度条都 SetValue。total≤0 整行隐藏。机关没有配置总数，行保持隐藏。数字只绑 Panel_Unfinished；Panel_Finished 在预制体里保持不勾选。
- 三闸 AND（0 跳过）：PreFloorID（已通关层达到该号）、PreStoryRaidID（最高可抵达 `MaxStoryRaidId` 必须大于该号；清完推图 N 后进度写成 N+1，所以填 N 要等 N 打满）、PreQuestID（任务完成）。主线比较在客户端 `IsStoryPreMet`、服务端 `IsFloorUnlocked` 与 `TryRecordTowerFloorClear`，三处同一口径。任务闸是 `TowerFloorQuestUnlockHelper` 与 `TowerFloorQuestUnlockServerHelper`。
- 当前层击杀分普通怪、Boss 两份存档（`towerKilledMonsterCount` / `towerKilledBossCount`），另存剩余复活和分组击杀。服务端按整图累加并封顶，Pack 直推。人还在塔里关游戏不改当前层，上线仍续这一层。主动离开把层号抄到 `towerProgressFloorId`，再把 `CurrentTowerFloorId` 写成 0，击杀和复活次数不动；再进同一层时恢复层号后清暂存。`EndTowerChallenge` 把暂存清 0。
- 出怪和额度分开。`MonsterCount` / `BossCount` 只是本层清图额度（任务栏分母、击杀封顶、够数过关），不决定刷几只，也不随层去改场景。实际刷怪是该图任务召唤：`summonId` 等于场景 `MonsterBatches.batchId`，一批里有几个点就刷几只；同一 `RaidID`+`MapID` 的层共用这些批次。已在同一副本再进下一层会强制新建实例，击杀位却在玩家任务变量上（`varName` 空则 `.SummonMonster_{任务}_{状态}_{地图}_{副本}_{召唤Id}`，不含层号）。换层只清层击杀数，不把这些变量置 0。要重刷已击杀的点，把该图各批次的变量置 0。
- 首通额外 RewardKind=2：`GuaranteedDrop == 1` 的行全部发放且不进权重；其余行仍按 Probability 抽一条，权重全 0 退回第一条。Probability 等于 100 没有特殊含义。Kind 1 仍抽一条，Kind 4 仍按配置全发。
- 关卡奖励预览：`Mode == 2` 且配了扫荡则只显示 Kind 4，否则显示 Kind 1 和 2。同一 ItemId 合成一张，数量相加。图标挂组件表 `u_ComRewardList1`–`5`，该引用必须指到本格的 `Panel_Rewards`。
- 未扫荡页右侧：`RewardKind` 1 挂 `u_ComClearRewardList`，2 挂 `u_ComFirstClearRewardList`。两个键都指到各自 Scroll 的 Content。数量用配置值，不乘扫荡次数。旧键 `u_ComInfoRewardLIst` 已从组件表去掉。
- 正式胜利从 `YIUIMgrComponent.Inst.Root` 打开 ClimbingTowerPanel 再开 TowerWinView，仍发通关协议。GM 预览才设 GmPreviewOpen。倒计时归零与下一层按钮同一口径：`u_DataIsNextFloorOpen == 1` 走已有的进入下一层，否则离开。先关窗再发挑战。人还在本层时不要把 `towerWinTriggeredFloorId` 清 0，主界面会立刻再开胜利窗；进层后 `ClearTowerTaskList` 会清这个号。
- 主界面爬塔放 `MainPanelComponentSystem.ClimbingTower.cs`，不要再往 `MainPanelComponentSystem.cs` 里叠。`OnEventOpenClimbingTowerAction` 与 `OnEventOutClimbingTowerAction` 留在大文件：生成器只扫这一份，参数名必须是 `self`。
- 爬塔按钮与背包、强化同一规则：当前追踪任务是 `TaskId.ClimbingTower` 且状态已到 `TaskState.ClimbingTowerUnlocked`，或任务号更大，就 SetValue `u_DataShowClimbingTowerBtn`。服务端 `FunctionOpenComponentSystemServer` 用同一阈值 `TryOpen`。主界面 TimeCache 约 10 秒会销毁，显隐不能只记在面板字段上。解锁飞线播放期间先隐藏。
- 入口红点是 `Button_ClimbingTower/RedDotBindItem_2` 的 Key17。`TowerUnlockRedDotHelper` 用 `SetTips` 再 `SetCount`。节点保持激活，数量 0 时 CanvasGroup alpha 为 0。标记放 PlayerPrefs，不放主界面字段。
- 胜利界面 `ClimbingTowerPanel.YIUIOpen` 停用左摇杆并 `NotifyMoveStickReleased`，关闭再启用。主界面隐藏只淡 CanvasGroup，停不住已经按住的移动。
- 进图 `Panel_Toastmap` 留在 `MainPanelComponentSystem.RefreshToastMap`。当前层 `ReviveMode` 为无限复活时整段不打开。有限复活才播：播放期间停掉 `u_DataShowClimbingMark` 的显隐绑定，数字写 `TowerFloorConfig.ReviveCount`，播完再启用绑定并置假。
- 关键入口：`YIUISystem/ClimbingTower/ClimbingTowerPanelComponentSystem.cs`、`TowerViewComponentSystem.cs`、`Item_Stage1ComponentSystem.cs`、`TowerWinViewComponentSystem.cs`、`HotfixView/Client/RedDot/TowerUnlockRedDotHelper.cs`、`YIUISystem/Main/MainPanelComponentSystem.ClimbingTower.cs`、`MainPanelComponentSystem.cs`、`HotfixView/Client/Module/GM/GM_Command_ClimbingTower.cs`、`Hotfix/Server/Module/FunctionOpen/FunctionOpenComponentSystemServer.cs`。

# 2. 坑和不变量

- 不手改 `*Gen`、不手填 TMP、不运行时建文本节点：UIDataBind 会覆盖。主界面点生成会把技能槽名字覆盖写进预制体；覆盖丢了就不要按节点名另找，退回 `UIPanel_Skill0`–`6`。缺字先查反向绑定，不查 FinishState。代码不能替未绑的键自动挂绑定。
- 不在代码里改预制体已调好的 Rect / 对齐（LayoutGroup 会覆盖）。显隐、数字、进度优先 CDE SetValue，不 Find / FindChildRecursive。缺绑定先在原件补反向绑定再生成。
- 挑战扣 `StaminaCost`，扫荡扣 `SweepStaminaCost`。`Panel_Money/Text_Num` 的字绑 `u_DataInfoST`。`Text_Free` 与 `Text_Num` 的显隐如果绑 `u_DataFloorMode`，主线层（Mode 1）会一直出 Text_Free，表上消耗不是 0 也看不见。显隐跟 `u_DataInfoST`：0 出 Text_Free，大于 0 出 Text_Num。（用户改绑定后核对）
- 入口红点按一份消耗亮，不按每一档恢复。不可重复用当前首通层的 `StaminaCost`；可重复有多层时用层号最高那关的消耗。跨过一整份才亮；进页面把这一份记成看过，下次要再满一份。人在页面里涨的，退出不补亮。下线前灭，上线仍灭；下线前亮，上线仍亮。登录后 `MaxStoryRaidId` 或 `MaxTowerFloorId` 先回到 0 时，不能删已记住的层，也不能压低已查看份数，否则层回来会被当成新关再亮。任务列表是一条一条到的，等这一轮加完再判，否则半份任务会把已查看份数压低。次日 6 点的等待挂在根场景上，不挂 Current；切图会拆掉 Current，挂在上面的等待醒了就找不到人。（t079、t085，用户核对）
- 通关回大厅，或 GM 跳转任务把层解开：体力已经够这份消耗就要亮，不必满，也不必再等一档恢复。只认层表 `PreQuestID` 会漏掉主线任务跳转。回退后再解开时，往回跳发整表，再向前从隐藏变成可见走任务新增，都是普通刷新。已记住的层只在同一 `Unit` 上先见过放开、之后又消失时才去掉，这次才算新层；新 `Unit` 的第一拍不删。（t079、t085，用户核对）
- 爬塔按钮旁的绿色教学标不是 Key17。关掉 `RedDotBindItem_2` 它还在。
- 界面逻辑不写裸任务号和状态号，走 `TaskId` / `TaskState` 助手，和背包、强化一样。不在主界面上另记一份会随面板销毁丢掉的点亮标记。
- 列表自由滑，两端（第 1 层页与末页）卡死，不做松手吸附；楼梯只克隆前景 Image_Bg 跟滑，后景 ImageBg02 静止不克隆。
- 不再 Instantiate ClimbingTowerTaskTracingCell；机关没有配置总数，不新做击杀系统。重进后任务条叠行：追踪条还没激活时，文字首选高度仍是预制高度，提前 Rebuild 会直接返回。等加载结束且量到的高度大于当前高度再写；中途变矮不改位置。
- 胜利界面打开后角色还在走：主界面隐藏只淡 CanvasGroup。打开时停用左摇杆并 NotifyMoveStickReleased，关闭再启用。不改 zFrame Joystick。
- 爬塔进图黑色底展开前闪一下：显隐绑定在 Timeline 展开前 SetActive，节点回到预制尺寸。有限复活播放期间停掉 `u_DataShowClimbingMark` 这条绑定，播完再启用并置假。`ReviveMode` 为无限复活时整段 Panel_Toastmap 不打开。
- 离开钮是 `Comm_Btn02`（不是 `(1)`）；倒计时 10 秒用 WaitAsync + EntityRef，不跨 await 持有 TimerComponent；YIUIOpen 时重置状态；Hotfix 禁可变 static。
- 奖励 tip 用 Comm_Tip_BaseItem，不改 Common 预制体；CreateTipsWithHandle 会铺全屏 PassThroughMask 吃点击，创建后收根尺寸、关模糊射线、禁用遮罩。
- PlayerData 不是 IHLSData，NotifySyncData 帧末会丢；进度写入走 Pack + M2C_SyncData 直推并 DBSave。新号进主线图会把 MaxStoryRaidId 写成当前 raidId（常为 1）。前置推图不要用大于等于：刚进推图 N 的 0% 时进度已经是 N，大于等于会早开一关。（GM 改进度未验证）
- 任务栏回填只读击杀数，不能调用 `TryFillClearedFloorKillProgress`。已通关且不可重挑战时，它会把 `CurrentTowerFloorId` 写回任务栏还记着的层，并把击杀补成 `MonsterCount`。通关后客户端先抬 `MaxTowerFloorId`，每次刷新就把已加载的下一层钉回通关层和满击杀。重进已通关层的补满留在服务端。客户端不要按地图编号反写层号。进图用 `SceneChangeFinish` 刷一次，不要在加载进度 100 再刷。（t077，用户核对）
- GM 页签 `EGMType.ClimbingTower=13`（12 已被机械臂占用）；ServerGM 目录只加爬塔命令。GM 第二次打开同一胜利界面时点道具高亮不稳定（已知未收口）。
- 整数键的字典用 ArrayOfArrays。Document 配整数键会在离开存档时 SerializeKeyString，无法退出。旧的整图击杀字典只用于把已有进度并进普通怪/Boss，不作为现行计数。
- 主动离开不要调用 `EndTowerChallenge`，它会把击杀清掉。暂存层号不要写进旧的 `towerFloorKillCounts`，那份旧数据在当前层为 0 时会把人送回塔里。
- 奖励父节点绑到 `Panel_Reward` 时，隐藏模板会把 ImageBg 关掉，图标挂成它的兄弟。不要按名字再找 `Panel_Rewards`。
- 右侧奖励的 ScrollRect 不要挂在带标题的那一层，遮罩会裁掉标题。Content 的 ContentSizeFitter 只开横向 Preferred Size 时，高度停在窄条上，图标被压扁；纵向也要 Preferred Size。两组 Content 不能绑同一个节点，后刷新的会清掉先挂上的道具。
- 组件表删了键但没重新生成时，打开仍会 `FindComponent`，报「组件表中没有这个组件」。子 CDE 被删后列表里留下 null，报「存在null对象的childCde」；在 CDE 总表点自动检查，按当前层级重收。手改生成类下次点生成会被覆盖。
- 表里首通额外的 `GuaranteedDrop` 全是 1 时，该层额外全部掉落，不再多选一。想抽一条要把参与抽取的行改成 0。
- 不按配置顺序或刷怪点列表拆怪。那样会把后加载批次里没打过的怪一起拆掉，差几只卡关。任务批次里已经记上击杀位的槽位，重进不再刷；没记上的点会再刷。同一层击杀计数接着走。
- 两层共用一张爬塔图时，先打的层把召唤击杀位置上后，后一层新建实例仍跳过这些点，图是空的，任务栏额度却是后一层自己的 `MonsterCount`。召唤 Id 不编码数量，也不按层切换。重刷要置 0 的是击杀变量，不是改层表数量。（地图 10007 第七、八层，用户核对空图；批次与变量名读配置）
- 清图任务栏认服务端同步的绝对数。死亡后再 +1 会比存档多 1，未满就打开胜利界面。64 位任务击杀掩码装不下整图。（未验证）
- 当前场景上的 YIUIRoot 不挂 Layer3。正式胜利从 `YIUIMgrComponent.Inst.Root` 打开，不设 GmPreviewOpen。淡出主界面先 DOKill 并 SetTarget。（未验证）

# 3. 怎么验证

入口红点：体力跨过一整份消耗才亮，进页面后下一份才再亮；通关或 GM 跳任务后体力够下一层即亮；GM 回退锁上后再解开，体力够消耗再亮；登录后进度仍是 0 的同步不误亮；下线前灭的重进仍灭，亮的仍亮。第一页 1–5、第二页 6–10 有字；翻到第三组只有 Image_Bg 克隆；进关显示 0/b，杀一只任务栏加 1，total=0 的行不显示；下一层可进时倒计时归零进入下一层，右上角和怪物计数是新层；不可进时仍离开；锁提示分「前置关卡 / 主线推图 / 前置任务」。前置推图填 N 时，人停在推图 N 的 0% 该层仍锁，N 打满后主线闸通过。未通关层退出再进，普通怪和 Boss 计数续上；击杀变量里已记下的点不再刷，没记下的点会再刷。两层共用一张图时，先打完的层会让后一层这些点也不刷，任务栏总数仍是后一层自己的 `MonsterCount`。主动离开后再登录停在进塔前的地图，再进同一层击杀还在。Mode 1 预览是通关加首通，同一物品一张；Mode 2 且有扫荡只显示扫荡。未扫荡页选中一层，首通只出 Kind 2、通关只出 Kind 1，多过视口可以横滑，图标完整。杀满后 Layer3 上 ClimbingTowerPanel 与 MainPanel 同级，并完成服务端结算。
