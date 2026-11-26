# VpnTether

**让连接到手机热点（AP）的下游设备，通过手机当前已连接的 VPN 上网。**

一个 Xposed/LSPosed 模块，在系统「设置 → 个人热点」里加一条原生样式的 **共享 VPN 网络** 开关，并在通知栏控制中心提供 **热点共享** 磁贴。

[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)

## 界面预览

| 控制中心磁贴 | 系统设置页 | 应用主页 |
|---|---|---|
| ![热点共享磁贴](docs/images/tile-control-center.jpg) | ![共享 VPN 网络开关](docs/images/settings-hotspot.jpg) | ![VpnTether 主界面](docs/images/app-main.jpg) |
| 通知栏里的「热点共享」磁贴，与 NekoBox 等第三方磁贴并列 | 原生样式的「共享 VPN 网络」开关，位于个人热点页 | root 授权状态、强力清理旧记录、添加磁贴入口 |

截图中已隐去个人热点名称与密码。

## 定位

**不是 VPN 客户端**，也不内置任何节点或代理协议。它只做一件事：

> 把手机已经建立的 VPN 网络，转发给同一台手机热点下的其他设备。

因为 Android 系统本身不会把 VPN 转给热点客户端，普通热点总是走移动数据。本模块在 root 权限下，于内核里做 IPv4 分流与转发，让下游真正走 VPN。

**不针对任何特定 VPN 软件。** 没有写死包名、没有对 Clash/绿茶/NekoBox/99 加速器等做特殊分支；模块读取的是系统向 Android 声明的 VPN 路由范围，因此原则上对任何正规 VPN 应用通用。

## 已验证的机型与系统

| 项目 | 已验证值 |
|---|---|
| 机型 | iQOO Neo11（PD2520） |
| 系统 | OriginOS 7（Android 17） |
| 固件指纹 | `vivo/PD2520/PD2520:17/CP2A.260605.016_V000L1/261119020159:user/release-keys` |
| root | KernelSU（需给 VpnTether 本应用授权） |
| Xposed | LSPosed，官方 libxposed API 102.0.0 |

### 已验证与兼容范围

| 项目 | 值 |
|---|---|
| 机型 | iQOO Neo11（PD2520） |
| 系统 | OriginOS 7（Android 17） |
| 验证时固件 | `vivo/PD2520/PD2520:17/CP2A.260605.016_V000L1/261119020159:user/release-keys` |
| root | KernelSU（需给 VpnTether 本应用授权） |
| Xposed | LSPosed，官方 libxposed API 102.0.0 |

**没有固件指纹限制。** 模块不比对机型或 ROM，任何设备只要满足下列条件就会尝试加载：

- 系统「设置」中存在 vivo 的个人热点页面（`com.vivo.settings.tether.VivoTetherSettings`）与对应偏好控件
- Android 17 及以上（更低版本的分支行为未经验证）
- 具备 root，且系统提供模块所依赖的 `ip rule` / `iptables` 能力

**只有上表机型与系统经过完整实测。** 其他 vivo OriginOS 机型（尤其同代 Android 17 设备）有机会可用，但属于**未验证**：如果设置页里找不到对应控件，模块只会静默不加载，不会破坏系统；但代际差异较大的设备可能表现不同。

自行尝试前请先只读核对：热点能否切到 LocalOnlyHotspot、`ip -4 rule` 是否可用、`iptables` 的 `comment` 匹配是否支持。**不要**在未知设备上直接对活跃热点启用。

## 快速开始（普通用户，无需构建）

1. 从 [Releases](../../releases) 下载 `VpnTether-v1.1.0.apk`。

   校验（可选）：

   | 项目 | 值 |
   |---|---|
   | SHA-256 | `C833CA0C92C1BDB55667AEDB9117BDAD2B369D6A8279ECBE7A62FB4189287FF2` |
   | 签名证书 SHA-256 | `35a9d5b5123961d01231a5735d49153e42ce789a9047aec872eb87098935597d` |
   | 包名 / 版本 | `com.vpnTether` / `1.0.0`（versionCode 56） |

   ```powershell
   Get-FileHash .\VpnTether-v1.1.0.apk -Algorithm SHA256
   ```
2. 安装后，在 **LSPosed 中启用模块**，作用域**只勾选「设置」**（`com.android.settings`）。
3. 打开 VpnTether，点「申请 root 授权」并允许；页面显示「root 授权：已获得」。
4. **先连接一个 VPN**（任何 VPN 客户端均可）。
5. 打开 **设置 → 个人热点 → 共享 VPN 网络**，等待状态稳定（不是看瞬间勾选）。
6. 让第二台设备连接热点，验证上网、DNS 与实际出口。

**通知栏磁贴**：在 VpnTether 内点「添加到通知栏快捷开关」，然后在控制中心确认添加。点一下切换，长按进入「个人热点」设置页。**有 VPN 时走 VPN 共享，没有 VPN 时开启普通热点。**

## 行为说明

- **下游只有 IPv4。** 开启共享时会对本次热点接口设置 `disable_ipv6=1`，并安装四向 IPv6 DROP。**手机自身的 IPv6、VPN 的 IPv6 不受影响。**
- **开启共享会重启热点**（先停原热点，再建 LocalOnlyHotspot），已连接设备会短暂断开。
- **不会**切换移动数据、飞行模式或 VPN 客户端；也**不会**修改系统冻结策略。
- 热点由系统持有、规则驻留内核，因此手机把应用冻结后共享仍继续工作；但监控与重连调度仍有应用线程参与，5 秒重连不是硬实时保证。
- 关闭共享不会自动帮你重新打开普通热点（磁贴会按当前状态开启普通热点）。

## 已知限制

- VPN 向 Android **声明的路由范围 ≠ 该 VPN 实际代理的范围**。若某个加速器只声明全隧道却只代理特定游戏，模块会照它声明的范围转发，网页仍可能失败。这不是模块能替你补齐的。
- 分应用代理、游戏加速器兼容性必须实测。
- 跨 VPN 应用切换（接口名/DNS/网段变化）需要**重新开启**，不做无缝迁移。
- 旧记录卡住时可用「强力清理旧共享记录与规则」；它不是无条件全局 reset，会先核验归属再删除。

更多边界与排障见 [注意事项](docs/注意事项.md)，协议与内核资源见 [接口文档](docs/接口文档.md)。

## 自己构建（可选）

普通用户不需要构建，直接下载 Release 即可。想自行编译需要：

- JDK 17 或更高（`JAVA_HOME`）
- Android SDK，含 `platforms/android-36/android.jar` 与 `build-tools/36.0.0`（`ANDROID_HOME`）
- [libxposed API 102.0.0](https://github.com/libxposed/api) 的 `classes.jar`，放到 `libs/libxposed-api-102.0.0.jar`
- 自己的签名密钥

```powershell
$env:JAVA_HOME = 'C:\path\to\jdk'
$env:ANDROID_HOME = 'C:\path\to\android-sdk'
$env:VPNTETHER_KEYSTORE = 'C:\path\to\your.keystore'
$env:VPNTETHER_KEYSTORE_PASSWORD = 'your-password'

powershell -ExecutionPolicy Bypass -File .\build.ps1 -OutName VpnTether-local.apk
```

可选：`-Unsigned` 只产出未签名包用于检查，**不可安装**。

密钥别名需为 `vpntether`。仓库不包含任何私钥或口令。

## 安全与责任

本模块需要 **root**，并会在内核中写入路由、iptables 规则。请自行评估风险。

- 未在除上表机型/固件外的设备验证；刷机、换机、升级系统后请先只读核对，再决定是否启用。
- 作者不对数据丢失、流量泄漏、设备异常或 VPN 服务条款问题负责。
- **请遵守当地法律法规及你的 VPN 服务商条款。**

## 许可

[MIT](LICENSE) —— 最宽松的许可之一：可自由使用、修改、商用、再分发，**只需保留原作者版权声明**。