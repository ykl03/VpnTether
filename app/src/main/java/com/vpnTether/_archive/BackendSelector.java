package com.vpnTether.session;

import java.util.ArrayList;
import java.util.List;

/**
 * Client-independent admission policy. An IPv6 DROP/REJECT is never a backend.
 * Pure logic: no commands, root, application package matching or fallback route.
 */
public final class BackendSelector {
    public enum Requested { SYSTEM_VPN, SYSTEM_VPN_SOCKET, SOCKS5 }
    public enum Mode { NATIVE_DUAL_STACK, SYSTEM_VPN_SOCKET_DUAL_STACK, SOCKS5_DUAL_STACK, UNAVAILABLE }

    public static final class Vpn {
        public final long networkHandle;
        public final String iface;
        public final int ifindex;
        public final boolean selectedForUser, ipv4Usable, ipv6Usable, dnsUsable;
        public Vpn(long handle, String iface, int index, boolean selected,
                   boolean v4, boolean v6, boolean dns) {
            networkHandle = handle;
            this.iface = iface;
            ifindex = index;
            selectedForUser = selected;
            ipv4Usable = v4;
            ipv6Usable = v6;
            dnsUsable = dns;
        }
        boolean validIdentity() {
            return networkHandle != 0 && ifindex > 0 && iface != null
                    && iface.matches("[A-Za-z0-9_][A-Za-z0-9_.-]{0,14}");
        }
    }

    /** A successful TCP CONNECT is insufficient to certify UDP or an IPv6 destination. */
    public static final class SocksProof {
        public final boolean configured, handshake, ipv4Destination, ipv6Destination, udpAssociate;
        public final boolean udpV4, udpV6, dnsViaProxy, captureVerified, sameEndpoint;
        public SocksProof(boolean configured, boolean handshake, boolean v4, boolean v6,
                          boolean assoc, boolean udp4, boolean udp6, boolean dns,
                          boolean capture, boolean same) {
            this.configured = configured;
            this.handshake = handshake;
            ipv4Destination = v4;
            ipv6Destination = v6;
            udpAssociate = assoc;
            udpV4 = udp4;
            udpV6 = udp6;
            dnsViaProxy = dns;
            captureVerified = capture;
            sameEndpoint = same;
        }
    }

    /**
     * VPNHotspot-style userspace IPv6 proxy does not require SOCKS. Its outbound
     * AF_INET6 sockets still need an IPv6-capable selected Android Network.
     * These are evidence fields supplied after real tests, not feature flags.
     */
    public static final class VpnSocketProof {
        public final long networkHandle;
        public final int ifindex;
        public final boolean tcp4, udp4, tcp6, udp6, dnsViaVpn, captureVerified, noFallback;
        public VpnSocketProof(long handle, int index, boolean tcp4, boolean udp4,
                              boolean tcp6, boolean udp6, boolean dns, boolean capture,
                              boolean noFallback) {
            networkHandle = handle;
            ifindex = index;
            this.tcp4 = tcp4;
            this.udp4 = udp4;
            this.tcp6 = tcp6;
            this.udp6 = udp6;
            dnsViaVpn = dns;
            captureVerified = capture;
            this.noFallback = noFallback;
        }
    }

    public static final class Decision {
        public final Mode mode;
        public final String reason;
        public final Vpn vpn;
        Decision(Mode mode, String reason, Vpn vpn) {
            this.mode = mode;
            this.reason = reason;
            this.vpn = vpn;
        }
        public boolean available() { return mode != Mode.UNAVAILABLE; }
    }

    private BackendSelector() { }

    public static Decision select(Requested requested, List<Vpn> observed, SocksProof proxy,
                                  boolean nativeCaptureVerified) {
        if (requested == null) return no("请选择共享后端");
        if (requested == Requested.SOCKS5) {
            if (proxy == null || !proxy.configured || !proxy.sameEndpoint) return no("请配置并验证标准 SOCKS5 入口");
            if (!proxy.handshake) return no("SOCKS5 握手或认证失败");
            if (!proxy.ipv4Destination || !proxy.ipv6Destination) return no("代理出口未通过 IPv4/IPv6 目标连接验证");
            if (!proxy.udpAssociate || !proxy.udpV4 || !proxy.udpV6) return no("代理未通过双栈 UDP 转发验证");
            if (!proxy.dnsViaProxy || !proxy.captureVerified) return no("DNS 或热点双栈透明接管未通过验证");
            return new Decision(Mode.SOCKS5_DUAL_STACK, "双栈 TCP/UDP 交给标准代理入口；非保证节点支持任意协议", null);
        }
        List<Vpn> candidates = new ArrayList<>();
        if (observed != null) {
            for (Vpn v : observed) if (v != null && v.selectedForUser) candidates.add(v);
        }
        if (candidates.isEmpty()) return no("没有当前用户可用的系统 VPN");
        if (candidates.size() != 1) return no("存在多个 VPN，请明确选择，不自动取第一条");
        Vpn v = candidates.get(0);
        if (!v.validIdentity()) return no("无法确认 VPN 的网络和接口身份");
        if (!v.ipv4Usable || !v.ipv6Usable) return no("当前 VPN 未接收完整双栈，请启用双栈 TUN 或配置标准代理入口");
        if (!v.dnsUsable || !nativeCaptureVerified) return no("VPN DNS 或双栈接管尚未验证");
        return new Decision(Mode.NATIVE_DUAL_STACK, "已验证的系统双栈 VPN", v);
    }

    private static Decision no(String reason) {
        return new Decision(Mode.UNAVAILABLE, reason, null);
    }
}
