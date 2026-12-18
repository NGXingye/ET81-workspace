> 最新修改时间：2026-12-10 16:18 UTC+8
> 版本号：1.0.0
> 文档状态：生效
> 读取等级：L1（关键词命中场景加载 / SceneConfig / 进图 / 地图表时读取）

# 0. 速览

> 速览：进图身份是四张地图表的 `SceneName`（带 `_runtime`）。视觉是同名 Unity 场景；碰撞、物件、批次在 `scene_config`；寻路在 Recast 文件。
> 最大风险：只改客户端 Bundles 或只改服务端 Config，或把 bytes 里的 `Navmesh` 当成寻路。
> 做对的标准：同一 `SceneName` 的 Unity 场景、两份 `scene_config`、主网格和 road 一起对齐；NPC、怪物和动态物件由服务端从 bytes 生成。
>
> 门禁：没有单独 profile。

# 1. 怎么运转

副本 `RaidConfig.Scenes` 是地图 Id。`RaidComponent.StartRaid` 到 Map / Global / Tower / TowerDefense 四张表取出 `SceneName`，`MapHelper.StartMap` 按这个名字装图。单独的 Map fiber 用场景自己的名字走同一条 `StartMap`。传送进图时 `M2C_StartSceneChange.SceneName` 就是这个名字。客户端 `CurrentScenesComponent.SceneChangeTo` 用它加载 Unity 场景，并再读一份场景数据。

`SceneConfig.Load` 读 `ScenesConfig/scene_config_{SceneName}.bytes`，解压后按 BSON 解析。`isServer` 不选目录：Unity 进程读 `Unity/Assets/Bundles/`，服务端进程读 `Config/`。bytes 里有 `Physics`、`MapBound`、`StaticItems`、`DynamicItems`、遗留 `Npcs`、`MonsterBatches`、`Routes`、同副本 `Teleporters`、嵌套 `Navmesh`。

服务端把 `Physics` 建成静态碰撞，另读 Recast，再按 `Npcs` 与 `MonsterBatches` 刷单位，`DynamicItems.configId` 走 `DynSceneObjConfig`。客户端把静态物件和批次交给 `StreamingLevelComponent`，物理和 Recast 各建一份，不从 bytes 刷 NPC 和怪。小地图优先 `minimap_config_{去掉_runtime}.bytes`，没有则用场景上的 `MinimapConfig`。

源在 `Unity/Assets/Res/prefabs/scene/{分组}/{场景目录}/`：`{名}_copy.unity` 是布置，`{名}_runtime.unity` 是进游戏的场景。表源是 `Unity/Assets/Config/Excel/` 的四张 Map、`RaidConfig.xlsx`、`DynSceneObjConfig.xlsx`、`NPCConfig.xlsx`。中间文件是场景目录里的 `scene_config_*_runtime.bytes.pending`、`minimap/`、`recast/`。

入口：`MapHelper.StartMap`、`SceneConfig.Load`、`CurrentScenesComponent.SceneChangeTo`、`RecastManagerComponent.Load`、`UpdateSceneDataWindow`（`VIRTUAL_ENV` 下另有 `ArtMapDataSyncWindow`）。

# 2. 坑和不变量

- 改场景内容时，客户端与服务端各有一份 `scene_config` 和 Recast。只改 `Assets/Bundles` 或只改 `Config`，另一端仍是旧数据。（未验证）
- 寻路不读 bytes 里的 `Navmesh`。运行时读 `Recast/{SceneName}.bytes` 与 `{SceneName}_road.bytes`。嵌套 `Navmesh` 只参与编辑器合并和查看。（未验证）
- 文件名用表里的完整 `SceneName`。`story_map_1` 的运行名是 `story_map_1_runtime`，对应 `scene_config_story_map_1_runtime.bytes` 和 `story_map_1_runtime.unity`。小地图文件去掉 `_runtime`。（未验证）
- 客户端不从 bytes 生成 NPC 和怪物。生成在服务端 `NpcManagerComponent.Init`。任务召唤（`isQuestSummon`）只登记不刷。`NPCConfig` 没有的定点 NPC 跳过并警告。（未验证）
- `Physics` 上存的摩擦、弹性不参与创建。静态体固定摩擦 1、弹性 0；带 `IgnoreRaycast` 的进空气墙层。（未验证）
- 「更新场景数据」是分段合并：覆盖物理、静态物件、包围盒、路径、传送点、嵌套 Navmesh，保留 NPC、怪物批次、动态物件。整文件覆盖会丢掉保留段。提交场景数据时清掉 pending、`minimap/`、`recast/`。（未验证）
- `scene_config` 加载失败得到空配置并打 `[scenestatic] interrupt`。客户端静态物件为 0 只记日志，切图继续；Unity 场景加载失败也会吞掉，静态流式可能出不来。（未验证）
- 爬塔刷怪额度、共用地图批次在 `climbing_tower`。世界地图传送按钮在 `world_map`。

# 3. 怎么验证

选一张已有图，例如 `story_map_1_runtime`。`Config/ScenesConfig` 与 `Unity/Assets/Bundles/ScenesConfig` 都有同名 `scene_config`；两边 Recast 都有主网格，road 可以没有。进图后服务端刷出批次和动态物件，客户端看到同名 Unity 场景和静态碰撞。只改一侧 bytes 时，另一端仍是改之前的布局。（未验证）
