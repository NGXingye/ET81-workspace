> 最新修改时间：2026-12-15 22:56 UTC+8
> 版本号：1.5.0
> 文档状态：生效
> 读取等级：L1（关键词命中摇杆 / 扇形 / IsDraging 时读取）

# 0. 速览

> 速览：主界面左右摇杆固定不跟手，响应区是画布左右下角两个 90° 扇形；扇形把按下/抬起转发给 zFrame 摇杆本体。
> 最大风险：只转发事件不设 fingerId，`IsDraging` 为假，主界面会清 Aiming，瞄准开关抖动。
> 做对的标准：扇形内空地拖动连续稳定；左摇杆禁止时左扇形不接射线；未禁止时点到屏幕点击交互让出，空地仍拖动。GM 打开能看到两个绿色扇形。
>
> 门禁：`profiles/yiui_joystick.json`

# 1. 怎么运转

扇形命中组件 `LeftJoystickHitArea`（ModelView）→ `ExecuteEvents.pointerDown/Up` 到 Joystick → `IsDraging = fingerId != MinValue` → `Panel_JoystickComponentSystem` 读摇杆。半径 = 画布高度 × RadiusOverHeight（默认 0.7）；尖角钉在 (-1200,-539) 与 (1202,-542)；约 140 像素拉满 maxRadius。射线先看左摇杆是否禁止，未禁止才按扇形，再让给屏幕点击交互。右摇杆转速和防反摆在 `HLSMoveComponentSystem.RightStick.cs`，主移动文件只挂接。

# 2. 坑和不变量

- 左右摇杆 `IsDynamic=false`；旧的 Panel_Range 绿区与铺满的红区方案已废。
- 右摇杆跟手问题改 `HLSMoveComponentSystem.RightStick`，不改扇形和摇杆本体。不设 55° 转速阶梯。A 档保持半径平方再乘 `ManualTurnDirScale`。其它档按角色朝向与摇杆方向的夹角连续加到 `NumericType.TurnSpeed` 全额。防反摆只在非 A 档保住绕背方向；最短弧仍会在正背后翻面。档位和绕行历史进预测快照，预测与服务端同值。原转身混合不另开一条。角色栏用无参数点按，不用枚举下拉：循环列表底部的下拉展开后点不到。（GM 点按已在手机核对；正式手感档位未选定）
- 不改 zFrame 摇杆本体 `Unity/Assets/3party/Comm/Joystick/`，扇形只转发事件。
- 扇形是射线目标时，`OperaComponent` 见指针在 UI 上会整段返回，传送阵点击进不去。左摇杆禁止（`u_DataMoveBanned`）时左扇形先不参与射线；未禁止时，该点打到 `NpcInteract` 且类型不是 None 才让出，空地仍拖动。右摇杆技能禁止仍只停转发，射线照旧。点怪和掉落不让（t100，用户核对）。
- 扇形让位不覆盖摇杆圆盘和技能槽。技能槽高于传送阵。圆盘与扇形同类，尚未接同一让位（t100，用户核对）。
- 尖角不要用 `parent.rect` 推窗口角。
- 不改 MainPanel、WASD 和左右监听：左/WASD 管移动，右管 SetTurnDirection + Aiming；只有左时朝向跟移动。
- 命中组件放 ModelView：Hotfix 不能声明实例字段，静态字段要 `[StaticField]`。
- GM「摇杆扇形范围」只涂色、不改响应，不画 Scene Gizmos。
- 游戏窗口线条用 `UnlitWireframeLines` 的线段网格，`Graphics.DrawMesh` 到 Game 的 Base 相机。`OnRenderObject` 的 GL 在 URP 的 Game 窗口不显示；不要因为相机有 `targetTexture` 就跳过。
- 选单位用 `GameObjectComponent.Id`，不用 `InstanceId`。颜色和粗细在未播放时由编辑器 GM 写入；单位 Id 和显示开关在运行时 GM，要点执行才生效。
- 身体胶囊读 `PhysicsCharacterComponent` 的当前形状。整体胶囊开关尚未在运行中确认。（未验证）

# 3. 怎么验证

右摇杆扇形内离开本体拖动时瞄准不闪断；左右同时操作各司其职。扇形盖住已激活传送阵时点击打开世界地图，摇杆不进入拖动。左摇杆禁止时左扇形内点击能落到场景。角色栏顶部能点按五档转速和防反摆，小字写明推满、推一半和还差多少度。（用户核对）正式档位用同一套动作对比内外圈、绕背和主动反向后再定。
