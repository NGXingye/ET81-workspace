> 最新修改时间：2026-12-30 14:18 UTC+8
> 版本号：1.12.0
> 文档状态：生效
> 读取等级：L1（关键词命中地图改造 / MapDevicePanel / CanRetrofit / MapRetrofit 时读取）

# 0. 速览

> 速览：自由推图的地图改造。准备区只负责墙、休眠和放行；道具和词条不进准备区组件。装置表现挂 `MapDeviceViewComponent`。
> 最大风险：用门形状或爬塔主界面规则判断改造图，或让类型 2 阻挡打开改造面板。词条同步后把 close 跳到末帧，或把改造芯片挂到会播 close 的 `launchpoint`。用视图 `startClosed` 决定准备区装置是否保持关闭，进图或 GM 重置后会打不开。准备区还开着时把上一间留下的开战键当成这间已开战，装置会误关。
> 做对的标准：`InstanceMode` 为 2 的图进图即准备中；类型 6 打开 `MapDevicePanel`；关闭面板不放行。`CanRetrofit` 不为 1 时只能普通启动。普通局确认后装置保持 open 并挂特效；只有改造局按原速度播 close，再挂 energy 和芯片。已首通选改造道具确认后扣件，保存成功才留墙 3 秒，词条在拆墙前生效。同一间已开战重进恢复战斗和本局词条，新开一间仍回准备区。
>
> 门禁：`profiles/map_modification.json`

# 1. 怎么运转

- 准备区启用只认两处：`MapConfigResolver.IsTowerMapScene`，或 `RaidInstanceModeHelper.UsesRaidInstanceManagement`（`RaidConfig.InstanceMode == 2`）。`MapPrepareAreaComponent.Awake` 写 `HasArea` 后才收墙并 `Enter`。客户端阶段只读服务端下发的 `HasPrepareArea` 与 `PrepareActive`。
- 墙只收 `DynSceneObjType.DynBlock`（类型 2）。`IsPrepareWall` 不看根形状、子形状，也不看 `ExtraData`。没有墙时准备区仍可启用，只是没有可开关的门。
- 自由推图启动图上，类型 6（`MapRetrofitSlot` / `NpcInteractType.MapRetrofit`）打开 `MapDevicePanel`。客户端用 `MapPrepareAreaClient.IsFreePushStart`：非爬塔且已下发准备区。`CanRetrofit == 1` 只决定能不能选改造道具。类型 2 只挡接触并压提示冷却，不弹旧确认，也不跑改造。关闭面板只恢复移动；确认才发 `C2M_MapPrepareAreaConfirm`，并带上选中道具 `ItemThisId`，`0` 是普通局。点确认后 `MapPrepareAreaClient` 立刻上提交锁并开始装置表现，面板准入只认这把锁。自由推图先由 `FreePushRetrofitServer.TryCommitStart` 提交：房间记录和背包都落库成功才算提交，失败回滚且不放行。确认后服务端再留墙 3 秒，客户端显示「开启中」，满 3 秒才 `Exit` 拆墙开战。普通局拆墙前没有独立成功包，成功信号仍是拆墙后的开战键；改造局是拆墙前非空的 `FreePushAffixes`。爬塔确认仍立刻 `Exit`。
- 类型 6 表现在 `MapDeviceViewComponent`。准备中 `State` 为 1，停在 open。普通局启动后、开战后和重进都保持 open。只有改造局确认后写一次 2，播 close。同一 Animator 上目标 `State` 没变不再写。`ExtraData.deviceEffects` 挂到配置挂点；普通局跳过 `retrofitOnly`，改造局再挂这些特效。每条可配 `delayMs`，从本机确认时刻起延迟挂出，缺省或 0 立即挂出。改造芯片不进 `deviceEffects`，读 `GlobalCommonConfig` 改造装置显示芯片那一行的 `ResourcePath`、`Position` 和 `DurationTime`，挂装置根节点。已开战重进时改造局直接停在 close 末帧，并按本局词条恢复特效，不重播 close，不等延迟，也不补挂芯片。装置是否已启动先看 `PrepareActive`：准备区已关就算已启动；准备区还开着时开战键不能算已启动。准备区打开且没有提交锁、也没有本局词条时回到待启动。普通局没有词条，确认后靠提交锁保持已启动。GM 重置卸特效并回到 open。
- 改造效果复用已有 `MapRetrofitComponent.Apply`、`ApplyToSceneMonsters`、`ApplyRetrofitSpawnEffects`，不走背包 `TryUse`。进图时怪已刷出并休眠，落库成功后必须在延迟 `Exit` 前补挂。本局原始 `Affixes` 写入房间记录的 `FreePushStarted` / `FreePushAffixes`。重建时 `MapHelper` 在 `npcManager.Init` 前 `RestoreBeforeSpawn`。提交成功后先把 `PlayerData.FreePushAffixes` `Pack` 给追踪条；开战键仍等 `Exit` 后再写。`FreePushPrepServer` 继续管准备区和已开战键。
- 主界面自由推图追踪是独立 `MapDeviceTracing`，动态挂到 `TaskCell` 下，和 `Panel_TaskTracing`、动态挂上的 `ClimbingTowerTaskTracing` 平级。主界面只负责挂点和任务栏显隐，六态显示在 `MapDeviceTracingComponentSystem`。爬塔追踪在自由推图里按名字整场关掉。外层普通任务栏在准备中、开启中和首次开战的 5 秒里关掉；开战满 5 秒后打开，改造局与收起的词条追踪同时显示；重进已开战房间立刻打开。每次刷新都按 `CanShowRegularTaskBar` 重算，5 秒计时到点由追踪条通知主界面再刷一次。离开后只在关过的情况下重新打开。
- `MapDevicePanel` 是 Popup。列表绑 `u_ComU_MapItemList`，第一行数据 `0` 显示「不使用道具」，其后按 `ConfigId` 和整套词条合并背包里的 `MapRetrofitItem`，相同的合成一行，数量只改格子显示。行键仍是其中一件 `BagItem.ThisId`，确认只扣这一件。左侧 `Image_Icon` 绑 `u_DataIconPath`；发光效果 `Panel_Added` 绑 `u_DataHasAffix`，只在选中带词条的道具时显示。首通写 `u_DataFirstclear`，只认当前 `RaidId` 的 `StoryRaidBatchProgress.HasFirstClear`。遮罩是已绑定的 `u_ComImageBgRectTransform`（`Image_Mask`），`YIUIOpen` 调用 `UIScaleHelper.UpdateUIScale`。
- 主界面仍走 `RefreshClimbingTowerState`。非爬塔图准备中不写 `u_DataMapLayoutHold`，不调用 `ApplyTowerMapCanvas`，也不强制展开右侧功能栏。爬塔准备区仍藏地图槽并展开功能栏。细则在 `climbing_tower`。
- 已开战记在 `PrepareCombatKey`：`PlayerData.FreePushCombat` 与存档 `freePushCombat`。`PlayId` 是 `RaidId`，`RoomId` 是这间房 `RecordId`。开战由 `MapPrepareAreaEnded_FreePushHandler` 写入，抄到 `PlayerData` 再 `Pack` 直推。进图时 `FreePushPrepServer.ApplyOnEnter` 两号都对上才 `RestoreCombat`，不发 `MapPrepareAreaEnded`。`PublishCombatState` 只把对得上当前 `RaidId` 和 `RecordId` 的开战键推给客户端；对不上推空键，存档留给回到已开战那一间。GM 重置先 `Clear` 再 `Enter`。爬塔用另一份 `TowerCombat`，细则在 `climbing_tower`。
- 入口：`MapPrepareAreaComponentSystem.cs`、`MapPrepareAreaClient.cs`、`MapDevicePanelComponentSystem.cs`、`MapDeviceViewComponentSystem.cs`、`MapDeviceTracingComponentSystem.cs`、`FreePushPrepServer.cs`、`FreePushRetrofitServer.cs`、`C2M_MapPrepareAreaConfirmHandler.cs`、`MapRetrofitItemUseHelper.cs`。

# 2. 坑和不变量

- 准备区启用不要看门形状、`isPrepareAreaDoor` 或 `Walls.Count`。多显示对象的门根形状可以为空，按形状会让 `HasArea` 为假，类型 6 点击直接返回。（t126，用户核对）
- `CanRetrofit` 与准备区启用、装置面板入口不是同一开关。启用看爬塔图或 `InstanceMode == 2`；自由推图启动图都开 `MapDevicePanel`。`CanRetrofit == 1` 只决定改造道具能不能选。不要把爬塔确认窗、当日跳过或 `MapLayoutHold` 套到自由推图。（t126、t127，用户核对）
- 编辑器 ClientServer 读 `Config/Excel/cs`。只导了 `c` 的 `RaidConfig` 时，运行时 `CanRetrofit` 会落到 0，已首通也选不了改造道具。先核 `cs` 这份表，不要先改首通判断。（t127，用户核对）
- 改造局确认后 close 必须按原速度播完。词条会在拆墙前同步；这时刷新只能补特效和芯片，不能清掉开启中，也不能 `holdClose` 把 close 跳到末帧。`holdClose` 只用于改造局已开战重进，或 close 表现窗口结束之后。同一 Animator 上目标 `State` 没变不要再 `SetInteger`。（t127、t131，用户核对）
- 装置特效看 `started`，闭合看 `startClosed`，两者不能合用。普通局启动后不闭合，特效若跟着 `startClosed` 就挂不上；`FinishClosePresent` 也要结束普通局的 `presenting`。只有 `retrofitRun` 或本局词条才闭合，开战和重进同样如此。（t131，用户核对）
- 准备区进图或 GM 重置后，装置是否已启动先看 `PrepareActive`，不认视图 `started`。准备区已关就算已启动。准备区还开着时只认提交锁和本局词条，不认开战键：开战键在拆墙后才写，客户端 `MapInfo` 没有 `RecordId`，只看 `PlayId == RaidId && RoomId != 0` 会把上一间留下的键当成这间已开战。普通局没有词条，确认后靠提交锁保持已启动。模型就绪时 `PrepareActive` 可能还没到，刷新会先按已启动挂特效。准备区打开后，没有提交锁、也没有本局词条，必须退回 open 并卸特效。面板能不能再开也只认 `MapPrepareAreaClient` 的提交锁，模型卸下期间也不能再开。（t127、t128，用户核对）
- 给 `deviceEffects` 加字段要同时改 `DynSceneObjDeviceEffectDto`、`DynSceneObjDeviceEffect` 和 `ParseDeviceEffects`，漏一处配置就不生效。`delayMs` 每条都从确认时刻独立计时，不能在顺序加载循环里等待。词条同步和拆墙会再次刷新，还在等待的特效也算这批已发起，否则会被作废重来。等待结束先核对 `loadVersion`，重置或卸模型后不再挂出。（t131，用户核对）
- 改造芯片不要挂 `launchpoint`。这个挂点跟着 close 骨骼走，位置和朝向都会被带走。芯片挂装置根，偏移读 `GlobalCommonConfig` 的 `Position`。`DurationTime` 大于 0 时到点只收芯片。挂点缺失时记日志，装置特效不要改挂到根上。（t127，用户核对）
- 组件表缺 `u_ComU_MapItemList` 时循环列表初始化失败，面板是空的。缺绑定先在原件组件表补上再生成，不手改 Gen。（t126，用户核对）
- `MapItemComon` 根节点 `Image_Select`、`Image_Grey` 的 `UIDataBindActive` 若比较相等且参考值为假，数据写假时图会亮。参考值要为真，数据为真才显示。嵌套 `Comm_Item_BaseItem` 上的 `Image_Select` 是另一条绑定，不要一起改。（t126，用户核对）
- 循环列表按行号选中，不要用 `select || index == 0`，也不要只刷新被点的那一行。默认无道具行要能选中并亮根节点 `Image_Select`。行根尺寸为 0 时，视口会再刷出一行同样的「不使用道具」。列表键用 `BagItem.ThisId`，不要用 `ConfigId`。相同道具合并后仍用代表 `ThisId`，不要改背包堆叠。合并键必须是 `ConfigId` 加整套词条，不能只看行上画出的前两条。格子数量用 `SetPreviewCount` 覆盖，不要写 `BagItem.Count`。没有改造道具实例时不要补配置表行。（t126，用户核对）
- 点选列表后不要 `RefreshCells`。它会重绑可见行并 `UpdateBounds`，行会全部消失，拖动才回来。只刷新当前可见行的选中态。（t126，用户核对）
- 循环列表 `Content` 要留 `VerticalLayoutGroup`，并加 `ContentSizeFitter` 纵向 Preferred Size。关掉布局组行会叠在一起。没有 Fitter 时高度停在预制值，小于视口时 Clamped 拖不动，Elastic 会弹回。布局组件由预制手调，代码不要再加。（t126，用户核对）
- `MapItemComon` 行点击 `SkipWhenDrag` 为假时，拖动被点击吃掉，列表滑不到后面的行。（t126，用户核对）
- 首通只认当前 `RaidId` 的 `StoryRaidBatchProgress.HasFirstClear`。准备区打开面板时本间进度是 0，复玩也从 0 开始，不能看 HUD 百分比、`HasStoryGroupClear` 或 `MaxStoryRaidId >= raidId`。未首通写 `u_DataFirstclear` 为假才亮 `Text_Notallowed`，改造道具行变灰且不能选。（t126，用户核对）
- 左侧 `Image_Icon` 走 `UIDataBindImage` / `u_DataIconPath`，与 `Comm_Item_BaseItem` 相同。`ItemIcon` 是 YIUI 定位，不要用 `ResourcesLoader` 按 Sprite 地址加载。（t126，用户核对）
- 点「不使用道具」时空路径只关 `Image`，不清 `m_LastSpriteName`。改造芯片目前共用同一 `ItemIcon`，再选时必须先清这份缓存，否则图标不刷新，重开面板才加载。不要手改 `Image.sprite`。（t126，用户核对）
- 给左侧选中区加随选中变化的表现，要写在 `ApplySelectedIcon` 开头。打开面板和切换选中都走这里，但普通局和图标缺失会提前返回，写在后面会留下上一次的状态。`u_DataHasAffix` 用 `GetSelectedItemThisId` 取选中项，再看 `Affixes` 是否非空；不能复用 `u_DataFirstclear`，首通后选普通局它仍为真。（t131，用户核对）
- 遮罩已经绑到 `u_ComImageBgRectTransform` 仍可能盖不住屏幕边。打开时对这块遮罩调用 `UIScaleHelper.UpdateUIScale`，不要去缩根节点。（t126，用户核对）
- 自由推图确认不能直接 `Exit`。必须先 `TryCommitStart`：普通局 `ItemThisId` 为 0 不扣件；改造局校验首通、背包实例和词条后先扣件并写锁定，等房间记录和背包都保存成功，再 `Apply` 和补挂。保存失败要按原 `ThisId` 和原词条把道具放回，清掉本局锁定，且不放行。同一间已 `FreePushStarted` 再确认不重扣。自由推图启动图上背包 Tip 使用改造道具要拒绝，否则会和装置启动抢同一张图。（t126、t127，用户核对）
- 进图时怪已刷出。确认当下要按中途改造补挂属性和数量，不能只写收集表。`Apply` 是累加，房间记录写回时收集表已有词条不能再 `Apply`，否则地精会再掷一次。重建必须在刷怪前写回，生成期数量和地精才吃得到。（t126，用户核对）
- 追踪条只读 `PlayerData.FreePushAffixes`，不读面板预选。本局有几条锁定词条就开几行；启动面板行上只有两条绑定，那边仍只显示前两条。`FillAffixRows` 在 `u_ComContentAffix` 下找子节点 `Item_Affix`。这个绑定必须指向 `Content_Affix`；绑到 `Item_Affix` 时标题还在，词条行是空的。绑错改预制体，不要在代码里按路径兜底。（t126，用户核对）
- 调词条颜色时，启动面板和追踪条各有一处：`MapItemComonComponentSystem.AffixValueColor` 和 `MapDeviceTracingComponentSystem.FormatAffix`。`<color>` 只包数值，名称保持预制体原色。面板行靠节点名 `Text_Attri`、`Text_Attri02` 打开富文本，改名后可能原样显示标签。（t131，用户核对）
- `MapDeviceTracing` 挂到 `TaskCell` 后，根节点宽高保持预制体的 0，Scale 保持 1，代码不要改尺寸、不要加位置偏移。`TaskCell` 的 `VerticalLayoutGroup` 不改子节点宽高，同级追踪根节点也是 0。把根改成固定宽高后，布局会按中心轴心改写位置，子节点被撑开。Scale 不是 1 时，子节点会一起变大。（t126，用户核对）
- `MapDeviceTracing` 各状态面板叠在同一坐标。`UIDataBindActive` 要数据值等于参考值才显示。参考值是「所有计算结果的变量」里、类型 Bool 下面那个勾选框，不是数据表的「值」。参考值为假时，数据写真正会把当前状态藏掉，其余状态一起亮，文字叠在一起。数据默认只留待启动为真；`Panel_Waiting`、`Panel_Starting`、`Panel_Normal`、`Panel_Affix` 和 `Content_Affix` 的参考值都要勾上。`Content_Affix` 绑的是 `u_DataAffixExpanded`。（t126，用户核对）
- 自由推图开关的是 `TaskCell` 下外层 `Panel_TaskTracing`。`SyncRegularTaskHint` 只改内层 `UIBase`，外层关着时任务栏回不来。离开改造图后要重新打开外层。不要在每次非改造图刷新时都打开，否则爬塔开战时任务栏会被重新打开。（t126，用户核对）
- 主任务栏显隐每次刷新都要重算，不能只在 5 秒回调里打开，否则下一次同步又会把它藏起来。显示条件是准备区已关、开战键对上，且重进或首次 5 秒已走完；普通局拆墙前开战键仍是 0，只看准备区关闭会提前打开。开战中打开过也要保留 `mapDeviceTracingHidTaskBar`，离开时才会恢复。（t134，用户核对）
- 确认后的 3 秒里 `PrepareActive` 仍为真。刷新若先按准备中显示待启动，开启中会被盖掉。延迟放行每次登记都要递增序号；只删场景键时，同一场景再次启动仍可能对上旧回调。GM 重置要取消这次延迟放行，否则重置后旧等待仍会拆墙。（t126、t127，用户核对）
- 开启中超时不能只看准备墙还在。准备墙仍在也包括已提交待就绪。用已同步的开战键和本局词条判断，只有这两项都表明未提交才回待启动。普通局在拆墙前开战键仍是 0、词条为空。（t126，用户核对）
- 自由推图已开战不能只记 `RaidId`。同一张图新开一间 `RecordId` 会换号，只对副本号会跳过准备区。`RecordId` 为 0 时不要写开战键。客户端没有 `RecordId`，不能把任意非 0 `RoomId` 当成当前这间。服务端推给客户端的 `FreePushCombat` 必须 `Matches` 当前 `RaidId` 和 `RecordId`；存档键不清，回到已开战那一间仍按原键恢复。（t126、t128，用户核对）
- GM 重置自由推图准备区要先清 `FreePushCombat` 和本局 `FreePushAffixes`，并重置地图改造收集表。只 `Enter` 不清键时，重进同一间仍会 `RestoreCombat`。已清房间的批次还留在 `NpcManager` 上，`CanSummon` 会继续拦住出怪；要重刷得走重开房间，不能指望重置准备区。（t126，用户核对）

# 3. 怎么验证

进一张 `InstanceMode` 为 2 的图。`CanRetrofit` 不为 1 时，改造道具全部置灰，只能普通启动。`CanRetrofit` 为 1 时，例如 `story_map_13`。从其他地图进这张准备图后处于准备中，装置停在 open，大小地图可切换，右侧功能栏保持原样。左侧出现「地图待启动 / 请点击入口装置」，普通任务栏不叠在上面。点类型 6 打开 `MapDevicePanel`，遮罩铺满。列表第一行是「不使用道具」，其后是背包改造道具；配置和整套词条相同的合成一行并显示件数。未首通时 `Text_Notallowed` 显示，改造道具行变灰且不能选。已首通可选芯片，左侧图标和发光效果出现；再点「不使用道具」后发光效果隐藏，重选时图标仍要刷新。列表能拖到后面的行，点选后行不消失。点类型 2 门不打开这张面板。关闭面板后能重新移动，准备区仍在。普通局确认不扣件，装置保持 open 并挂特效。已首通选改造道具确认后扣 1 件，点确认后先显示「开启中」，装置按原速度播 close，约 3 秒内准备墙还在；满 3 秒后墙消失并开战。拆墙时 close 可以还没播完，但不能被加速或跳到末帧。确认后到拆墙前，再点装置打不开 `MapDevicePanel`。确认后按 `deviceEffects` 挂特效，普通局不挂 `retrofitOnly`。改造局再挂 energy，配了 `delayMs` 的特效到点才出现，芯片出现在装置根节点上方，到点后只收芯片。改造局展开「地图词条」显示本局全部服务端锁定词条，数值橙色。启动面板列表仍只显示前 2 条，数值着色。准备中和开启中主任务栏隐藏；开战约 5 秒、地图追踪收起后主任务栏出现，改造局与收起的词条追踪同时显示且不重叠。开战前重进仍在准备区；开战后重进同一间恢复战斗和原词条，主任务栏立刻出现，普通局装置保持 open，改造局停在 close 末帧，特效不等延迟，不重扣，也不再播 close。同一张图新开一间仍在准备区，装置停在 open，特效不挂，不能被上一间留下的开战键关掉。自由推图上背包 Tip 使用改造道具应失败。离开自由推图后，左侧普通任务栏要重新出现。GM 重置后回到准备区，装置回到 open，锁定词条清掉，再重进也不续打。重开房间后怪重新刷出并回到准备区。爬塔图准备区仍走原来的确认窗和藏地图，不打开 `MapDevicePanel`，确认后仍立刻放行。
