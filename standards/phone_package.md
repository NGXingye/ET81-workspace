> 最新修改时间：2026-12-17 11:53 UTC+8
> 版本号：1.9.0
> 文档状态：生效
> 读取等级：L1（关键词命中真机打包 / 本地服 / trunkvirtual 时读取）

# 0. 速览

> 速览：手机包分离线和热更。离线是 Client、Offline 的 APK。热更是 Host 的 APK，补丁从本机 `8081` 下，登录仍走本地服 `30300`。
> 最大风险：`8081` 没听时登录停在登录页，闪一条很长的失败提示，不是红字未知错误。`30300` 不是管理员时才是红字未知错误。预加载停在 15% 且重装同一 APK 仍如此，是新 dll 对不上包内 AOT，要出新包。
> 做对的标准：热更 APK 装上后，打热更能让手机下到客户端逻辑和包内资源并进入场景。AOT、播放器程序集、`Resources` 和重新打热更基线才出新 APK。
>
> 门禁：`profiles/phone_package.json`。

# 1. 怎么运转

入口是 `C:\myProject\phone-package\setup.cmd`。各轨道都显示登录端口和热更服务状态，打开菜单不会启动服务。复测已装手机包不用切换 Unity 配置：`S` 启动已发布本地服，`H` 启动或检查已有热更服务，`X` 停止本工程的热更服务。离线与热更的前三项仍是打程序 DLL、打资源、出 APK。（用户核对）

1. 客户端模式是打包设置：CodeMode Client、BuildType Release、本机以太网地址、runtime Offline。双端模式回到 ClientServer、Debug、`127.0.0.1`。Unity 开着时把请求交给当前编辑器写回；关着且不符才 batchmode。CodeMode、BuildType、EnableView、DisableClientVerboseLog 有变化才 `CompileDllsOnly`。写回前按 BuildType 设置 `EditorUserBuildSettings.development`。
2. 更新收集目录只 `svn update` 收集器里的美术和配置。不含 `Assets/Bundles/Code` 与 AotDlls，不跑 cleanup。
3. 打程序 DLL 要求已经是 Client，且当前平台已经是 Android。不切平台。顺序是 `CompileDllsOnly`、`CopyHotUpdateDlls`、`ReGenerateProjectFiles`，再 `CompileDll` Android、`GenerateAll`、`CopyAotDll` Android。热更 DLL 进 `Assets/Bundles/Code`，AOT DLL 进 `Assets/Bundles/AotDlls`。不打资源，不出 APK。
4. 打资源按 DefaultPackage 的默认参数打进 StreamingAssets。不编译程序集，不另留 Release 下的 Patch 目录。离线打资源不改热更基线，并把热更 DiffBuild 记录备份拷回去。热更轨道打资源仍拷进 StreamingAssets，再把产物固定到 `phone-package\hotupdate\main\Android\DefaultPackage`，记下基线并清空补丁。
5. 出 APK 沿用 StreamingAssets 里的版本，只 Build。CodeMode 必须是 Client，平台必须是 Android。出包前写入 Custom Keystore。热更轨道要求该版本等于基线版本。
6. `S` 直接启动 `server\win-x64\App.dll`，沿用上一级 Config，不编译、不替换文件。`30300` 已有监听时不抢端口。只有「重新发布并启动本地服」才发布 `DotNet\App\DotNet.App.csproj`（Release、win-x64、`ETVirtualPublish=true`）并替换程序与配置。StartMachine 字节保持 `127.0.0.1`；只为启动服务器提权，setup 保持普通权限。
7. 热更模式与客户端模式同一套 Client、Release、本机以太网 IP，runtime 改为 Host，并写出 `Assets/Resources/phone-hotupdate-url.txt`，内容是 `http://本机IP:8081/`。客户端模式写回 Offline 时删掉该文件。`VersionManager` 仍写死地址。本地类 `LocalPhoneHotUpdateUrl` 在它写完之后，这份资源有内容才覆盖两个地址。该类和地址文件都在 trunk 的 `local_only`，不进 SVN。
8. 打热更要求已有基线，已是 Client，平台已是 Android，不切平台。只 `CompileDllsOnly`、`CopyHotUpdateDlls`，再 DiffBuild，且不拷进 StreamingAssets。产物替换热更目录，记下补丁版本。热更文件服务用独立的 Python 进程监听本机以太网 `8081`，只认解析后落在 `hotupdate/main/Android/DefaultPackage` 的文件，不提权。菜单状态按 `ConstValue.AppVersionChannel` 取版本；渠道不是 `main` 时用指向 `main` 的目录联接。菜单 `5` 启动或检查，`9` 停止本工程的热更服务，`0` 只退菜单。

手机走热点访问电脑以太网地址。能登录并且能进入场景，才算这套服和这个 APK 对齐。

# 2. 坑和不变量

- 真机连本地服时不改 StartMachine 的 InnerIP、OuterIP。`VIRTUAL_ENV` 在启动时把 OuterIP 换成第一块以太网 IPv4。手机上的游戏服务器 IP 填这个地址，不填 `127.0.0.1`。（用户核对）
- 手机要连的是刚从 setup 拉起、带 `VIRTUAL_ENV` 的那一进程。编辑器 Play、不带该宏的 `trunk\Bin\App.dll`、以及还开着的 `trunkvirtual` 窗口，都不是。（用户核对）
- 旧进程还占着端口时，手机会连到旧服。登录能过、进不了场景时，先关掉旧窗口，再启动本地服。（用户核对）
- 发布要指定 `DotNet.App.csproj`。不指定项目时 `dotnet publish` 会绑上根目录的 `ET.sln`。进程从 `win-x64` 按 `../Config` 读表，版本文件用 `Tools\Version` 盖进这份 Config。（用户核对）
- 单机 Mongo 连上之后会提示不支持事务。服继续跑。场景已创建、`30301` 之后的端口在听，也不说明手机连得上。手机登录先访问 `30300`。（用户核对）
- 登录界面红字未知错误是语言 `60009`，登录抛异常都会落到这里。`RouterManager` 用 `HttpListener` 听 `http://*:30300/`，服务器窗口不是管理员就起不来。setup 保持普通权限，选启动本地服时弹出确认，只提升 `phone-package server`。等这个管理员进程退出会把 setup 冻住，所以服务器窗口要单独打开。（用户核对）
- `FunPlugin` 与 `RootMotion` 不在四个热更程序集里。改 `WeaponIKGeneric` 或旁边的保留清单，打热更 DLL 进不了手机，要出新 APK。程序集归属已核对，手机表现尚未核对。（未验证）
- 四个热更程序集和 DefaultPackage 里已收集的资源、配置走打热更，装好的 APK 不用换。手机完全退出再进。补丁含代码时要换进程，新 dll 才生效；纯资源在同一进程继续登录。AOT、IL2CPP、原生 so、Android 清单、`Unity.Loader`、`Unity.Core`、`Assets/Resources`（含运行模式和热更地址）变了才出新 APK。热更轨道再打资源会换掉基线，已装的包对不上，也要出新 APK。基线记在 `phone-package\hotupdate\baseline.json`，不记在 targets。（用户核对）
- `8081` 没听时，登录转圈后弹出「请求远端版本失败」和一长段原因，提示很快消失，停在登录页。再点开始游戏仍是这一次失败，不是红字未知错误。热更服务和本地服是两台进程。（用户核对）
- 检查热更服务按 `ConstValue.AppVersionChannel` 拼手机实际请求的目录，不按产物目录名 `main`。当前渠道是 `inner`。GET `PackageManifest_DefaultPackage.version` 的正文必须读完，且与 `main` 磁盘文件逐字节一致，才显示「运行中」。该渠道 404 时显示客户端渠道异常。渠道目录不是 `main` 时用指向 `main` 的联接，不复制资源。响应头先到不能当成功，监听标记也不算。（用户核对）
- 登录前预加载停在 15% 时，还在 `Init` 里初始化资源包并加载沙盒里的热更 dll，登录页还没创建，也不访问 `30300`。同一份 APK 能下完补丁、重启后仍停在 15%，是新 dll 对不上包内 AOT 和 `link.xml`。先打程序 DLL，再打资源，再出新 APK。不要反复重装旧包。（用户核对）
- 能下载正确版本只说明服务可用，不代表可以停止它。停止时核对当前监听进程的 Python 启动参数、服务脚本和资源目录，不凭端口或旧 PID 停进程；外部服务可复用、不可停止。（用户核对）
- 出 APK 链接 `libil2cpp.so` 报 section header string table index 1 does not exist 时，Bee 的中间 so 已损坏。删掉 `Library/Bee/artifacts/Android` 再出，不删整个 Library。（用户核对）
- `BuildAllYooAssetBundles` 会把同一份包再放到 Release 的 Patch 目录，手机不读。菜单直接打进 StreamingAssets。（未验证）
- 出 APK 前菜单写入 Custom Keystore。未勾选时构建对话框只能取消。（用户核对）
- 全量 svn update 会把已入库的 `Model/Generate/Client/Ignore.asmdef` 带回，生成类整目录不进 `Unity.Model`，表现为一串 CS0246。Client 模式再执行一次 ET/Compile（F6）。不要当成别人漏交生成类。逐个看 `Ignore.asmdef` 不能代替切到 Client。（用户核对）
- Build Type 要 Release。写回前先按 BuildType 设 `EditorUserBuildSettings.development`。资产写成 Release 之后先打开 Inspector，会按 Development 把 Build Type 写回 Debug。（用户核对）
- Unity 正打开工程时不能再附着 batchmode。写回交给当前编辑器。（用户核对）

# 3. 怎么验证

打开 `setup.cmd` 先是菜单。打程序 DLL 之后，`Assets/Bundles/Code` 有四个热更 `dll.bytes`，`Assets/Bundles/AotDlls` 里有 bytes。启动本地服时 setup 仍是普通窗口，确认之后回到菜单，`phone-package server` 是管理员，`30300` 在听。热更 APK 在 `8081` 有文件服务时，打热更后手机能下到补丁并进入场景。（用户核对）

热更菜单选 `5` 后连续两次取版本，再选 `0` 退出，版本仍可下载。重开菜单应能识别同一服务；选 `9` 后确认热更地址不再监听，`30300` 不受影响；再选 `5` 可恢复下载。（用户核对）
