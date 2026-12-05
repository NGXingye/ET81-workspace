> 最新修改时间：2026-12-03 22:31 UTC+8
> 版本号：1.0.0
> 文档状态：生效
> 读取等级：L1（关键词命中 GM 单位信息 / 头顶字 / 碰撞盒 / 距离线时读取）

# 0. 速览

> 速览：编辑器 Game 视图里看一只单位的头顶状态、到目标的距离和技能碰撞盒。采样在 Share 的逻辑帧上，绘制在编辑器里。
> 最大风险：客户端和服务器各写一份进同一个列表，两套位姿叠在一起会闪。
> 做对的标准：头顶字在单位上方；碰撞盒只剩物理调试视图选中的那一侧；距离数字能看清，并随距离线加粗。
>
> 门禁：无单独门禁。写 `Unity/Assets/Scripts/Editor/SkillHitboxDebugDraw.cs` 与 `Unity/Assets/Scripts/Hotfix/Share/Module/Unit/SpellUnit/BuffSensorSystem.HitboxDebug.cs`。借用其它门禁时会越出前缀。

# 1. 怎么运转

- Game 视图由 `SkillHitboxDebugDraw` 画。头顶字和距离数字走 `OnGUI`。碰撞盒先记进 `SkillHitboxDebug.Incoming`，编辑器 `LateUpdate` 里 `Publish` 再画。
- 记录挂在 Share 的 `IHLSPushFrameSystem` 上，客户端和服务器都会跑。监视的是同一个单位 Id。
- 留哪一侧跟 `GlobalConfig.physicsDebugViewType`。编辑器每帧把这个选项写成 `SkillHitboxDebug.MatchServer`，纤维上只读这个值。
- 场景里的 `PhysicsShapeDebugViewDrawer` 只在 Scene 视图按层画整棵视图，不进 Game 窗口。
- 入口：`SkillHitboxDebugDraw.cs`、`BuffSensorSystem.HitboxDebug.cs`。

# 2. 坑和不变量

- 两端都写入 `SkillHitboxDebug.Incoming` 会叠成两套线。只收 `PhysicsDebugViewType` 选中的那一侧（t095，用户核对）。
- `GUI.Label` 从矩形顶向下排。头顶字的底边留在锚点之上，宽用 `GUIStyle.CalcSize`。只抬世界锚点，字块仍会盖住身子（t095，用户核对）。
- 场景全量物理线框留在 Scene 视图。搬进 Game 窗口会把空气墙、角色和传感器一起画在单位上（t095，用户核对）。

# 3. 怎么验证

- 打开头顶状态：四行字在头上方，身体不被挡住。
- 打开碰撞盒：同一只单位只剩一套线，与 GlobalConfig 物理调试视图同一侧。
- 打开距离线：默认粗细下数字能看清；把距离线调粗，数字跟着变大，仍贴在线段上。
