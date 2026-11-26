# 历史快照：23.7 交接整理之前的 README

> **仅作历史参考。下文的“当前版本”、限制、测试数量和结论均可能已过时。** 最新入口是 [项目 README](<../../README.md>)。原文链接原本相对项目根目录，本快照不作为可操作的安装/清理指南。

# VpnTether — 热点共享 VPN 模块

> **当前安装版本：`VpnTether-v22.2-final.apk`（已装到 PD2520）**
> 包名 `com.vpnTether`　versionCode 35　versionName 22.2-final
> 签名 SHA-256：`35a9d5b5123961d01231a5735d49153e42ce789a9047aec872eb87098935597d`
> 安装方式：覆盖安装（与 v19+ 同签名）；v18.x → v19+ 需卸载重装。
>
> **共享功能已实机跑通。** 开关能建立完整转发路径，关闭后零残留：
>
> | 项 | 开启后的实测值 |
> |---|---|
> | iptables 标记规则 | 9 条（3 链 + 3 挂钩 + 放行链） |
> | ip6tables 拦截 | 4 条（INPUT / FORWARD×2 / OUTPUT） |
> | 地址转换 | 3 条（MASQUERADE + 2 条 DNS DNAT） |
> | 策略路由 | 17690 lookup 18399 + 17691 unreachable |
> | 私有表 18399 | `default dev tun0` |
> | 下游 IPv6 | `disable_ipv6=1`，全局地址 0 个 |
> | 客户端路由 | `1.1.1.1 from 10.38.4.100 dev tun0 table 18399` |
>
> **关闭后全部归零**，state 文件随规则一并删除。
>
> **关键架构变更**：整个事务现在由一个 **root 子进程一次性执行**，不再由 Java
> 分步驱动。原因是 OriginOS 会冻结本应用（详见 §6.4），分步事务会在步骤之间
> 被挂起而使超时失效；单个 root 子进程一旦启动就不受应用被冻结影响。
>
> **签名密钥已于 2026-11-24 更换。** 旧 `vpntether.keystore` 口令遗失，
> 备份为 `vpntether-v18-legacy.keystore.bak`。新口令在
> [`signing.properties`](<signing.properties>)，`build.ps1` 自动读取。

---

## 一、开发背景

### 1.1 目标

在 iQOO Neo11（PD2520 / OriginOS 7）的「设置 → 个人热点」里加一条原生样式的
**共享 VPN 网络** 开关，让连上热点的设备通过手机上的 VPN 上网。

### 1.2 需求演进

| 阶段 | 需求 | 结论 |
|---|---|---|
| 初版 | 热点共享 VPN | — |
| 修正 | 不能写死客户端包名（NekoBox / Clash / 加速器） | 改为按 VPN 传输类型发现 |
| 修正 | 加速器往往没有 SOCKS5，不能要求导出订阅 | 改为使用系统 VPN，不要求代理端口 |
| 决定 | **IPv6 一刀切**：下游只给 IPv4 | 放弃 IPv6 代理方案 |
| 决定 | 开关变动要重启个人热点 | 让客户端重新取网络配置 |
| 底线 | 不写裸块设备 / 受保护分区，不重启手机或关键服务 | 全程遵守 |
| 底线 | **没真实验证通过就不能显示已开启** | 当前版本固定关闭 |

### 1.3 为什么不能只是「调高路由优先级」

最初实现只把热点流量 `ip rule` 指到 `tun0`，实测两个问题：

1. **Android 会覆盖**：普通热点启动后系统自动加
   `21000: from all iif ap_br_wlan2 lookup rmnet_data3`，把流量导向移动数据。
2. **BPF 加速绕过 iptables**：见下节，这是本项目最关键的发现。

### 1.4 关键实测发现（本机）

即使 `settings get global tether_offload_disabled` 返回 `1`、`dumpsys tethering`
显示 `Offload disabled`，热点接口上**仍挂着 BPF 加速分类器**：

```
# tc filter show dev ap_br_wlan2 ingress
filter protocol ipv6 pref 2 bpf chain 0
filter protocol ipv6 pref 2 bpf chain 0 handle 0x1
        prog_offload_schedcls_tether_upstream6_ether direct-action
filter protocol ip  pref 3 bpf chain 0
filter protocol ip  pref 3 bpf chain 0 handle 0x1
        prog_offload_schedcls_tether_upstream4_ether direct-action

# tc qdisc show dev ap_br_wlan2
qdisc clsact ffff: parent ffff:fff1
```

同时 `dumpsys tethering` 的 BPF 映射里有真实转发记录：

```
[ap_br_wlan2]: ... 31(rmnet_data5) 52(52) 2408:8440:... [srcmac] [dstmac]
```

**结论：`Offload disabled` 只是配置位，不代表加速路径真的没启用。**
这直接否掉了「用 `ip6tables DROP` 就能保证 IPv6 不泄露」的假设。

---

## 二、当前版本能做什么

### 2.1 可以

- 安装到 PD2520（校验固件指纹，其他机型不注入）。
- 在「个人热点」页显示 **共享 VPN 网络** 开关，样式与原生一致。
- **开启后真正接管转发**：关闭普通热点 → 开启隔离热点（LocalOnly，无全局上游）
  → 封禁下游 IPv6 → 装闸门（先 DROP）→ 建立到 VPN 的策略路由、NAT 与 DNS 重定向
  → 全量读回校验 → 最后一步才把闸门改成放行。
- **关闭后精确撤销**：先停热点，再按 owner tag 删除自己建的每一条规则，
  恢复下游 IPv6，校验全部归零，最后删除 state 文件。
- 通用 VPN 发现：按 `TRANSPORT_VPN` 找当前唯一的用户可见 VPN，
  **不绑定任何代理客户端包名或接口名**（`tun0` 只是运行时读到的值）。
- 应用被系统冻结时共享仍然有效（规则在内核、热点在系统侧，详见 §6.4）。

### 2.2 明确不做

- ❌ 不改全局 `sysctl` / 不做全局 flush
- ❌ 不在设置进程里执行 root 命令（设置只投递请求）
- ❌ 不重启手机、zygote、SurfaceFlinger 或 networkstack
- ❌ 不写裸块设备或受保护分区
- ❌ 不在证明失败时显示「已开启」（失败即回到关闭并在中文里说明原因）

**实现方式**：`SharingService` 在清单中 `android:enabled="true"`；
`SessionControlProvider` 负责鉴权（只信任自身与 `com.android.settings` 的系统 UID）、
幂等判断（按内核侧 state 文件判断“是否已开”，而不是内存标志）与状态发布。

---

## 三、架构

```
┌──────────────────────────────────────────────────────┐
│ com.android.settings（LSPosed 唯一作用域）           │
│                                                       │
│  VpnTetherModule ──hook──> VivoTetherSettings        │
│    ├─ 注入「共享 VPN 网络」行                        │
│    └─ NativeSettingsBridge                           │
│         ├─ ContentResolver 与本应用通信              │
│         ├─ 上报已保存的热点名称/密码（仅 Settings 有权读）
│         └─ 反射原生 VivoTetherSwitchPreferenceController│
└───────────────────┬──────────────────────────────────┘
                    │ content://com.vpnTether.session
                    │ 校验调用者 UID == Settings
┌───────────────────▼──────────────────────────────────┐
│ com.vpnTether                                         │
│  SessionControlProvider  鉴权 / 幂等判断 / 状态发布   │
│  SharingService          投递事务并轮询结果           │
│  RootScript              生成完整事务脚本（新增）     │
│  FreezeGuard             冻结感知的等待预算（新增）   │
│  Ipv6Downstream          下游 IPv6 接口级封禁         │
│  Ipv4OnlyGuard           ip6tables 四向拦截（兜底）   │
│  KernelSnapshot/SafeRoot 状态解析 / 限时 root 执行   │
└───────────────────┬──────────────────────────────────┘
                    │ setsid 独立会话
┌───────────────────▼──────────────────────────────────┐
│ root 子进程：一次性执行整个事务                       │
│  关热点 → 开隔离热点 → 封 IPv6 → 装闸门(先DROP)      │
│  → 策略路由 + NAT + DNS → 全量读回 → 最后开闸门       │
│  失败时 EXIT trap 回滚自己建的东西                    │
└──────────────────────────────────────────────────────┘
```

### 3.1 设计原则

| 原则 | 原因 |
|---|---|
| 只 hook Settings | 最小作用域，不碰 `system_server` / networkstack |
| Settings 不执行 root | 界面进程不跑特权命令 |
| 开关只读后台快照 | 杜绝「点了就亮」的假状态 |
| 热点用 LocalOnlyHotspot | 无全局上游转发，BPF 四个映射全空（§6.1 实测） |
| 每次切换重开热点 | 让客户端重新取网络配置 |
| 规则带 owner 标签 | 只清理自己创建的，绝不误删系统规则 |
| 失败即拒绝 | 宁可不可用，不可误报安全 |
| **整个事务交给单个 root 子进程** | 应用会被 OriginOS 冻结（§6.4），分步事务会在步骤间失效 |
| **开闸门是最后一步** | 所有证明通过之后才放行，任何失败都停在关闭状态 |

---

## 四、接口说明

### 4.1 `RuntimeForwarding`（核心事务，当前不可达）

```java
RuntimeForwarding(Context context)

Snapshot capture()                // 捕获并校验唯一 VPN + 唯一热点
void     arm(Snapshot)            // 装闸门(默认 DROP)、IPv6 拦截、终止策略
void     configureAfterRestart()  // 重启后重新捕获并配置放行
void     closeGate()              // 只关闸门
boolean  healthy()                // 全量读回，任一不符即 false
boolean  stopped()                // 依据实时 dumpsys 判断
boolean  retireWhileApDown()      // 热点已停时精确撤销
void     abandon()                // 保留保护、放弃事务
```

`Snapshot` 字段：
`iface, gateway, subnet, vpnIface, dns, apIndex, vpnIndex, vpnHandle, localOnly`

**约束：**
- `arm()` 只接受 `localOnly == true` 的热点
- 任何强制命令失败 → 抛异常，不静默
- 读回用 `-C` + 有序 `-S`，验证存在性与顺序
- 清理按 journal 逆序，只删带自己 tag 的规则
- 单一 worker 线程，禁止主线程调用

### 4.2 `Ipv4OnlyGuard`

```java
new Ipv4OnlyGuard(String iface, int ifindex, String owner)
List<Rule> rules()          // OUTPUT / INPUT / FORWARD×2
List<Rule> reverseOrder()   // 撤销顺序（OUTPUT 最后撤）
```

四条规则精确限定热点接口，注释格式 `vpt4:<owner>:<ifindex>`。

> **为什么必须有 OUTPUT**：只挡 INPUT/FORWARD 时，手机仍会向客户端
> 发 IPv6 路由通告（RA）。实测：无 OUTPUT 规则时客户端能收到 RA。

### 4.3 `KernelSnapshot`

```java
String  liveHotspotIface(String dumpsysTethering)   // null = 无活跃热点
Hotspot hotspot(String dumpsysTethering, String ipAddrOutput)
```

只解析 `Tether state:` 到 `Hardware offload:` 之间的**实时段**，
不把 SharedLog 历史记录当作状态。

`Hotspot` 字段：`iface, gateway, subnet, cidr, localOnly`

### 4.4 `SafeRoot`

```java
Result exec(String script)   // Result{ int code; String out }
```

- 异步读输出线程，避免管道阻塞
- 12 秒硬超时，超时强杀
- 输出上限 2 MiB
- 拒绝在 `main` 线程调用

### 4.5 `SessionControlProvider`

```java
Bundle call(String method, String arg, Bundle extras)
```

| method | 说明 |
|---|---|
| `snapshot` | 读状态（预览版固定返回未开启） |
| `register` | Settings 注册，换取 token |
| `pending` | 取待执行的原生热点命令 |
| `ack` | Settings 回执是否接受 |
| `request` | 请求 on/off（当前被拒绝） |

调用者校验：仅本应用，或 `com.android.settings` 且 UID 尾数为系统 UID。

---

## 五、已完成的工作

| 项目 | 状态 | 证据 |
|---|---|---|
| 构建环境（JDK21 + SDK36 + build-tools 36） | ✅ | `build.ps1` 可重复构建 |
| LSPosed 新元数据格式（`META-INF/xposed/`） | ✅ | 无重启即被识别为 modern |
| 官方 libxposed API 102.0.0 接入 | ✅ | Maven Central AAR + SHA256 校验 |
| 去掉私有混淆 API 依赖 | ✅ | 改用官方接口，避免 `NoSuchMethodError` |
| 设置页注入原生样式开关 | ✅ | 实机确认出现且仅一条（见截图） |
| 原生热点控制器桥接 | ✅ | 反射 `VivoTetherSwitchPreferenceController` |
| LocalOnlyHotspot 与 VPN 并发 | ✅ | 实机 `LocalHotspotState` + `Upstream wanted:false` |
| IPv6 四向拦截规则 | ✅ | 隔离 Linux 实测 RA/DHCPv6 阻断、可还原 |
| **下游 IPv6 一刀切（接口级）** | ✅ | 实机：ULA/链路本地消失、IPv4 与上游不受影响 |
| **加速路径不转发（LocalOnly）** | ✅ | 实机：四个 BPF 映射全空，无上游 |
| 开关变动重开热点时序 | ✅ | 101 项离线时序测试 |
| 失败不误报开启 | ✅ | 状态机 + 快照超时 + 服务禁用 |
| 「点了就亮」问题 | ✅ | 改为只读后台快照 |
| `-N` 参数不兼容 | ✅ | 本机 iproute2-ss171113 不支持，已移除 |
| `[detached]` 清理死锁 | ✅ | 校验拒绝 / 清理接受 |
| 清理旧手动测试规则 | ✅ | 精确匹配执行并读回验证 |
| 移除不安全旧实现 | ✅ | `ForwardingEngine` 等仅在 `_archive/`，**不进入 APK** |

### 5.1 离线测试（全部通过，583 项）

```
PASS 29   IPv4-only guard ownership/rollback
PASS 20   IPv4 literal validation
PASS 101  hotspot restart sequencing
PASS 21   generic dual-stack selection
PASS 11   live tether parser
PASS 11   iproute2 compatibility & detached policy
PASS 116  forwarding plan and rollback
PASS 34   session-state checks
PASS 47   downstream IPv6 disable
PASS 12   offload/isolation proof（真机原始 fixture）
PASS 8    owned-table set（真机内核缺 ip6 nat）
PASS 22   freezer-aware wait budget
PASS 86   generated-transaction checks
PASS 65   source-encoding checks（16 个源文件）
```

`OffloadProofTest` 使用 2026-11-24 从 PD2520 抓取的**原始 dumpsys**
（`backend_lab/fixture_lohs_raw.txt`，49 KB）作为 fixture：1 项正向通过，
8 项投毒（伪造上游、改成普通热点、伪造 BPF 规则、删掉 BPF 状态行、
删掉 Offload 行等）全部正确拒绝，另有 3 项针对残留全局地址与
`disable_ipv6=0` 的拒绝检查。

`RootScriptTest` 固定生成脚本的结构不变量：闸门先建后开、开启是最后一步、
每条规则都带 owner 标签、撤销只删带标签的规则、**拒绝叠加的检查必须在回滚
trap 之前**、state 文件对应用可读但不可写、输入校验不接受任何可注入的字符。

`SourceEncodingTest` 防止一次真实事故复发：用按 GBK 读取的文本工具改写 UTF-8
源文件会双重编码中文（`热点共享` → `鐑偣鍏变韩`），而 `javac` 仍能编译通过，
错误只在设备上表现为乱码。该测试检查 BOM、非法 UTF-8、替换字符与乱码特征。

> **`_archive/` 不参与打包。** `build.ps1` 在编译源集合中排除
> `app/src/main/java/com/vpnTether/_archive`，并在 `d8` 之后校验
> `classes.dex` 中不出现任何归档类，否则构建失败。归档实现仍可被
> `backend_lab` 的测试引用，但绝不进入 APK。

### 5.2 隔离网络实测（WSL，legacy + nft 双前端）

RA / DHCPv6 在下游被阻断、其他接口正常、撤销后恢复；
IPv4 转发、DNS 重定向、断线阻断均验证通过。

---

## 六、未完成的部分

### 6.1 阻塞项：已于 2026-11-24 实测解除

**旧结论**：无法证明加速路径不参与转发，因此 `arm()` 主动拒绝。

**新结论（实机实测，iQOO Neo11 / PD2520，指纹已校验）**：阻塞不成立。
用户确定改为「IPv6 一刀切、开关变动必重启热点」后，直接检查运行中的
LocalOnly 热点，加速路径**没有任何上游可转发**：

```
Tether state:
  wlan2 - LocalHotspotState - lastError = 0
  Upstream wanted: false
  Current upstream interface(s): null

Forwarding rules:
  IPv6 Upstream:    No IPv6 upstream rules
  IPv6 Downstream:  No IPv6 downstream rules
  IPv4 Upstream:    No rules
  IPv4 Downstream:  No rules
```

四个 BPF 映射在 LocalOnly 模式下全空。对比同一台机器的**普通热点**
（`TetheredState`，上游 `rmnet_data4`）确实存在真实规则：

```
76(ap_br_wlan2) [2409:8929:1e2d:8152::/64] -> 28(rmnet_data4) 86dd ...
```

**差异的来源是上游，不是分类器**。`clsact` + 4 个 `schedcls_tether_*`
在 LocalOnly 下**依然挂着**，但没有上游映射就不会转发。因此
「BPF 挂载」不能证明泄露，「BPF 映射为空」才是有效证据，而
LocalOnly 提供了这一证据。

### 6.1.1 IPv6 一刀切：接口级封禁（新实现）

不再依赖事后 `ip6tables` 拦截，而是让下游接口**根本没有 IPv6 地址**。
实测结果（`wlan2` 为 LocalOnly 下游）：

| 检查 | 禁用前 | 禁用后 |
|---|---|---|
| 全局 ULA `fd48:2c18:d0f8::7e/64` | 存在 | **消失** |
| 链路本地 `fe80::.../64` | 存在 | **消失** |
| 相关 IPv6 路由 | 存在 | **无** |
| IPv4 `10.46.28.91/24` | 正常 | **不受影响** |
| 热点状态 | `LocalHotspotState` | `lastError=0` |
| 上游 `rmnet_data4` / `tun0` | `disable_ipv6=0` | **不受影响** |

实现见 [Ipv6Downstream](<app/src/main/java/com/vpnTether/session/Ipv6Downstream.java>)，
只写 `conf/<iface>/disable_ipv6`，绝不碰 `conf/all` 与 `conf/default`。
`RuntimeForwarding` 在 arm 前**先记录原值**，在撤销时恢复；由于每次开关
都会重启热点，接口配置本身也会被平台重置，因此恢复是保险而非依赖。

**必须同时保留 `Ipv4OnlyGuard`**：实测发现地址级封禁不会同步清理 BPF 映射
（普通热点下 `disable_ipv6=1` 后，BPF 仍保留旧前缀的上行规则）。已持有旧
地址的客户端由带 tag 的 DROP 规则拦，两者是纵深防御，不可互相替代。

### 6.2 待完成清单

1. ~~找到「加速路径不参与转发」证据~~ → **已完成**（见 6.1）。
2. ~~启用 `SharingService` 并接线到开关~~ → **已完成**（v20.0 起
   `enabled="true"`，v22 起由单个 root 事务执行）。
3. 真实客户端验收：IPv4 出口、DNS、`ip -6 addr` 无全局地址。
   **手机侧已验证**（路由指向 tun0、IPv6 已封禁），**客户端侧尚未验证**。
4. 验收开关两向切换、VPN 掉线、客户端断连。
   开关两向已实测通过（开启建立 9+4+3 条规则，关闭后全部归零）；
   VPN 掉线、客户端断连未测。
5. 端到端安装验证。

### 6.3 已知限制

- 客户端可能保留旧 IPv6 地址，重连不保证抹掉静态配置（由 DROP 规则兜底）
- 游戏加速器若只接管部分目标，共享后也只覆盖那部分
- 读回只是观测，无法与 netd / OEM 代码形成原子锁
- 外部进程修改规则时无法保证持续保护
- BPF 映射与接口地址状态不同步，不能只靠 sysctl 证明 IPv6 已封禁
- **应用被冻结时，VPN 掉线无法被及时察觉**：规则与热点在内核/系统侧继续工作，
  但本应用的监督线程是冻结的。掉线期间的流量由 17691 `unreachable` 兜底为断流，
  而不是回落移动数据；但恢复需要应用解冻后重新核对（见 6.4）。

### 6.4 OriginOS 冻结：本机实测结论与架构应对

这是本项目最长的一段弯路，值得完整记录。

**现象**：应用启动约 5 秒后被 `cgroup.freeze=1` 冻结，工作线程停在
`do_freezer_trap`，随后进程被回收重建。

**实测对照**（同一进程，只改变可见性）：

| 状态 | freeze | 前台服务 |
|---|---|---|
| `ShareActivity` 在最前面 | `0` | `isForeground=true` |
| 别的应用盖在上面 | `1` | `isForeground=true`（不变） |

**结论：vivo 只把「可见的前台 Activity」当作存活依据，前台服务不算。**
控制它的属性是 `persist.vivo.support.freeze_fgapp=true`（`fgapp` = 前台应用）。
这解释了为什么 `PARTIAL_WAKE_LOCK` 完全无效——它被系统直接标记为
`DISABLED (isFrozen=true)`。

**已排除的手段**：

| 手段 | 结果 |
|---|---|
| `PARTIAL_WAKE_LOCK` | ❌ 被标记 DISABLED |
| `ForegroundService` | ❌ 无效 |
| `cmd deviceidle whitelist` | ❌ 仍被冻结 |
| 改动 `persist.vivo.support.*` | ❌ 无效（且已还原，未擅改系统设置） |

**采用的架构**：既然冻结只影响应用进程，就把**全部工作移出应用进程**。
`RootScript` 生成一个完整事务脚本，经 `setsid` 以独立会话启动，脚本自行
完成关热点 → 开热点 → 封 IPv6 → 建闸门 → 建路由 → 建 NAT → 全量读回 →
开闸门。应用只负责投递脚本并轮询结果文件，**被冻结也不影响事务完成**。

实测证据：`freeze=1` 的同时，转发路径完整可用
（`1.1.1.1 from 10.38.4.100 dev tun0 table 18399`）。

---

## 七、安装与使用

### 7.1 安装

```powershell
$adb = 'D:\iQOO_Neo11_Backup\adbtools\adb.exe'
& $adb install -r "D:\iQOO_Neo11_Backup\VpnTether\build\VpnTether-v22.2-final.apk"
```

若被 vivo 拦截（`INSTALL_FAILED_ABORTED: User rejected permissions` 是本机
实测到的常态，并非签名问题），改用 root：

```powershell
& $adb push "...\VpnTether-v22.2-final.apk" /data/local/tmp/vt.apk
& $adb shell 'su -c "pm install --user 0 /data/local/tmp/vt.apk"'
```

**从 v18.x 升级必须卸载重装**（签名已更换，`-r` 会报
`INSTALL_FAILED_UPDATE_INCOMPATIBLE`）：

```powershell
& $adb shell 'su -c "pm uninstall --user 0 com.vpnTether"'
# 再执行上面的安装命令
```

> 卸载会清除 LSPosed 的作用域记录，**重装后必须重新勾选**（见 §7.2）。

### 7.2 LSPosed 作用域

**只勾「设置」（`com.android.settings`）**，不要勾系统框架或 networkstack。

未生效时只重开设置应用：
```powershell
& $adb shell 'am force-stop com.android.settings'
```
**不要**重启手机、zygote、SurfaceFlinger 或 networkstack。

### 7.3 注意事项

| 事项 | 说明 |
|---|---|
| 临时 root | KernelSU 重启失效，但**本预览版不需要 root** |
| 不要开普通热点做 IPv6 实验 | BPF 加速会导致 IPv6 泄露 |
| 若曾手动加过规则 | 用 `backend_lab/cleanup_legacy_exact.sh` 精确清理 |
| 开关固定关闭 | 这是设计，不是故障 |
| 换代理客户端 | 通用方案，不绑定包名 |

### 7.4 安全边界

- 不写 `/dev/block/*`
- 不写受保护分区（boot / system / vbmeta / persist 等）
- 不重启手机或关键系统服务
- 不用 `sysctl` 改全局转发
- 所有规则带 owner tag，可精确撤销

---

## 八、构建

```powershell
cd D:\iQOO_Neo11_Backup\VpnTether
.\build.ps1 -OutName VpnTether-v22.2-final.apk
```

口令由 `signing.properties` 自动提供，无需手动设置环境变量。若环境变量
`VPNTETHER_KEYSTORE_PASSWORD` 已存在，则以它为准。仅校验构建不带签名时：

```powershell
.\build.ps1 -OutName VpnTether-check.apk -Unsigned   # 产出 .unsigned.apk，不可安装
```

`-OutName` 是**必填参数**：没有默认值，避免误覆盖旧产物。

**签名密钥（重要）**

| 项 | 值 |
|---|---|
| 密钥库 | `vpntether.keystore`（PKCS12，RSA 3072，有效期 ~30 年） |
| 别名 | `vpntether` |
| 口令 | 见 `signing.properties`（本地测试用，非生产密钥） |
| 证书 SHA-256 | `35a9d5b5123961d01231a5735d49153e42ce789a9047aec872eb87098935597d` |

> **与 v18.x 不签名兼容。** 旧密钥库口令遗失，v19.0 起使用新密钥，
> 升级必须 `pm uninstall com.vpnTether` 后重装，**且卸载会清除 LSPosed
> 的作用域勾选**，重装后需在 LSPosed 管理器中重新启用模块并只勾选
> 「设置」。旧库备份在 `vpntether-v18-legacy.keystore.bak`。

**依赖**
- JDK 21（`D:\jdk\jdk-21`）
- Android SDK 36（`D:\AndroidSdk`）
- build-tools 36.0.0
- `libs/libxposed-api-102.0.0.jar`（官方 AAR 提取）

**构建流程**：javac（排除 `_archive`）→ d8 → 校验归档类未入库 →
aapt2 → 打包元数据 → zipalign → apksigner

---

## 九、目录结构

```
VpnTether\
├── app\src\main\
│   ├── java\com\vpnTether\
│   │   ├── hook\
│   │   │   ├── VpnTetherModule.java      入口 + 设置页注入
│   │   │   └── NativeSettingsBridge.java 原生控制器桥接
│   │   ├── session\
│   │   │   ├── RuntimeForwarding.java    规则事务
│   │   │   ├── Ipv4OnlyGuard.java        下游 IPv6 拦截
│   │   │   ├── KernelSnapshot.java       状态解析
│   │   │   ├── SafeRoot.java             限时 root 执行
│   │   │   ├── SharingService.java       前台会话（禁用）
│   │   │   ├── SessionControlProvider.java 状态桥
│   │   │   └── ShareActivity.java        只读说明界面
│   │   └── _archive\                     已弃用的旧实现
│   ├── meta-inf\xposed\  module.prop / scope.list / java_init.list
│   └── res\values\
├── backend_lab\      离线测试与隔离实验
├── libs\             官方 libxposed API jar
├── build\            构建产物
├── build.ps1
└── README.md
```

---

## 十、上游参考

- [libxposed/api 102.0.0](https://github.com/libxposed/api)（Apache-2.0）
- [Mygod/VPN Hotspot v3.0.8](https://github.com/Mygod/VPNHotspot)（Apache-2.0）
  - 已校验 GitHub release SHA256 与 APK 签名，源码锁定 `20ed657`
  - **未安装、未调用其未导出服务**
  - 其 NAT66 是透明 IPv6 socket 代理，需要上游 VPN 本身能到达 IPv6 目标，
    不提供任意 IPv6→IPv4 转换

---

## 十一、结论

**这个模块现在可以共享 VPN，并且已在真机跑通开关的两个方向。**

开启（`VPTOK`）后内核里的实测状态：

```
v4=9  v6=4  nat=3  chains=3
rule17690=1  rule17691=1  table=1
gate        -j VPT4_A4                    （闸门已放行）
hotspot     wlan2 LocalHotspotState, Upstream wanted: false
downstream  disable_ipv6=1, 全局 IPv6 地址 0 个
client     1.1.1.1 from 10.38.4.100 dev tun0 table 18399
```

关闭（`VPTOK`）后：`v4=0 v6=0 nat=0 chains=0 rule=0 table=0`，
state 文件一并删除。

过程中发现并修复的真机缺陷（每一条都是离线测试抓不到、只有实机能暴露的）：

| 缺陷 | 根因 |
|---|---|
| `ip6tables -t nat` 不存在 | 本机内核无该表，`requireFresh()` 遍历时抛异常 |
| 热点未开时无法 capture | `capture()` 要求热点已运行，用户从关闭状态开启时无对象 |
| `sed` 的 `\(A\|B\)` 静默不匹配 | toybox sed 不支持 GNU 交替，导致等待热点永远超时 |
| 删除时引号丢失 | `${line#-A chain}` 拆分会丢掉 `--comment "..."` 的引号，删不掉规则 |
| 重复开启毁掉有效会话 | 拒绝叠加的检查被放在回滚 trap **之后**，拒绝时会回滚别人的会话 |
| 界面误报“未开启” | 内存标志在冻结/重建后丢失，与内核侧实际状态不一致 |
| 12 秒超时过短 | 脚本自身要等热点关闭 45 s、启动 60 s，父进程先超时把它杀了 |
| 应用被冻结 | OriginOS 只认可见前台 Activity（§6.4），改造为单个 root 子进程执行 |

**尚未验证**：真实客户端侧的 IPv4 出口与 DNS、VPN 掉线、客户端断连、
至少两台客户端。手机侧的路由与封禁已确认，但“客户端确实能上网”
必须由第二台设备实测，本机观测不能代替。

**已知代价**：应用被冻结期间（熄屏/后台），VPN 掉线不会被及时察觉；
掉线期间由 17691 的 `unreachable` 兜底为断流，不会回落移动数据。
