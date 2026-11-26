package com.vpnTether.session;

import android.util.Log;

import java.io.BufferedReader;
import java.io.InputStreamReader;
import java.util.ArrayList;
import java.util.List;
import java.util.concurrent.TimeUnit;

/**
 * Applies hotspot-to-VPN forwarding on an already-running hotspot.
 *
 * Safety invariants:
 *  - Only rules created by this engine are ever removed.
 *  - The terminal "unreachable" rule is removed last, so clients are never
 *    momentarily routed past the tunnel when tearing down.
 *  - If the VPN disappears, the lookup rule is dropped but the terminal rule
 *    stays: clients are blackholed instead of leaking over mobile data.
 *  - No partitions, no service restarts, no tunnel modification.
 */
public final class ForwardingEngine {
    private static final String TAG = "VpnTetherFwd";
    static final int PRIORITY_LOOKUP = 17700;
    static final int PRIORITY_TERMINAL = 17800;
    static final int TABLE = 18390;

    public enum State { INACTIVE, ACTIVE, BLOCKED_NO_VPN, ERROR }

    public static final class Link {
        public final String apName;
        public final String gateway;
        public final String subnet;
        public final String tunnelName;
        public final String dns;

        Link(String apName, String gateway, String subnet, String tunnelName, String dns) {
            this.apName = apName;
            this.gateway = gateway;
            this.subnet = subnet;
            this.tunnelName = tunnelName;
            this.dns = dns;
        }
    }

    private Link link;
    private State state = State.INACTIVE;

    public State state() { return state; }
    public Link link() { return link; }

    // ------------------------------------------------------------ discovery

    /** Finds the running hotspot bridge plus the VPN tunnel/DNS, or null if absent. */
    public Link discover() {
        String ap = null;
        String apCidr = null;
        for (String line : lines("ip -4 -o addr show")) {
            String[] f = line.trim().split("\\s+");
            if (f.length < 4) continue;
            String dev = f[1].endsWith(":") ? f[1].substring(0, f[1].length() - 1) : f[1];
            if (!dev.matches("[A-Za-z0-9_][A-Za-z0-9_.-]{0,14}")
                    || (!dev.startsWith("ap_br_") && !dev.startsWith("softap"))) continue;
            int i = line.indexOf("inet ");
            if (i < 0) continue;
            String cidr = line.substring(i + 5).trim().split("\\s+")[0];
            if (!cidr.contains("/")) continue;
            ap = dev;
            apCidr = cidr;
            break;
        }
        if (ap == null || apCidr == null) return null;

        String tun = null;
        String dns = null;
        List<String> connected = new ArrayList<>();
        for (String line : lines("dumpsys connectivity")) {
            if (line.contains("ni{VPN CONNECTED")) connected.add(line);
        }
        // Never silently select one of several user/profile VPNs.
        if (connected.size() != 1) return null;
        for (String line : connected) {
            int i = line.indexOf("InterfaceName: ");
            if (i < 0) continue;
            String candidate = line.substring(i + 15).trim().split("\\s+")[0];
            if (!candidate.matches("[A-Za-z0-9_]{2,15}")) continue;
            int d = line.indexOf("DnsAddresses: [");
            if (d >= 0) {
                String rest = line.substring(d + 14);
                int end = rest.indexOf(']');
                if (end > 0) {
                    for (String part : rest.substring(0, end).split(",")) {
                        String v = part.trim();
                        if (!v.isEmpty() && v.charAt(0) == '/') v = v.substring(1);
                        if (isIpv4(v)) { dns = v; break; }
                    }
                }
            }
            tun = candidate;
            break;
        }
        if (tun == null || dns == null || tun.equals(ap)) return null;

        String[] parts = apCidr.split("/");
        if (parts.length != 2) return null;
        String gateway = parts[0];
        int prefix;
        try {
            prefix = Integer.parseInt(parts[1]);
        } catch (NumberFormatException e) {
            return null;
        }
        if (prefix < 16 || prefix > 30) return null;
        if (!isIpv4(gateway)) return null;
        int ip = ipv4(gateway);
        int mask = -1 << (32 - prefix);
        int network = ip & mask;
        // Only forward private hotspot ranges, and never treat the resolver as local.
        if ((network & 0xff000000) != 0x0a000000
                && (network & 0xfff00000) != 0xac100000
                && (network & 0xffff0000) != 0xc0a80000) return null;
        if ((ipv4(dns) & mask) == network) return null;
        return new Link(ap, gateway, human(network) + "/" + prefix, tun, dns);
    }

    // ------------------------------------------------------------ lifecycle

    /** Applies rules for the discovered link; true only when verified active. */
    public boolean activate() {
        Link l = discover();
        if (l == null) {
            state = State.ERROR;
            Log.w(TAG, "activate refused: hotspot or VPN not found");
            return false;
        }
        link = l;
        try {
            removeRules(l);           // normalize a previous run
            addRules(l);
            state = State.ACTIVE;
            Log.i(TAG, "ACTIVE ap=" + l.apName + " tun=" + l.tunnelName
                    + " subnet=" + l.subnet + " dns=" + l.dns);
            return true;
        } catch (RuntimeException e) {
            Log.e(TAG, "activate failed: " + e.getMessage());
            removeRules(l);
            state = State.ERROR;
            return false;
        }
    }

    /** VPN lost: blackhole clients instead of falling back to mobile data. */
    public void blockWithoutVpn() {
        if (link == null) { state = State.BLOCKED_NO_VPN; return; }
        try {
            quiet("ip rule del priority " + PRIORITY_LOOKUP);
            state = State.BLOCKED_NO_VPN;
            Log.w(TAG, "VPN gone: clients blocked, no direct fallback");
        } catch (RuntimeException e) {
            state = State.ERROR;
            Log.e(TAG, "block failed: " + e.getMessage());
        }
    }

    /** Re-arms forwarding for the same hotspot once the VPN is back. */
    public boolean reactivate() {
        Link now = discover();
        if (now == null) return false;
        if (link == null || !now.subnet.equals(link.subnet) || !now.tunnelName.equals(link.tunnelName)) {
            link = now;
            try {
                removeRules(now);
                addRules(now);
                state = State.ACTIVE;
                return true;
            } catch (RuntimeException e) {
                state = State.ERROR;
                return false;
            }
        }
        try {
            if (!hasRule(PRIORITY_LOOKUP)) {
                run("ip rule add priority " + PRIORITY_LOOKUP + " iif " + now.apName + " lookup " + TABLE);
            }
            if (!hasRule(PRIORITY_LOOKUP)) throw new IllegalStateException("lookup rule not verified");
            state = State.ACTIVE;
            return true;
        } catch (RuntimeException e) {
            state = State.ERROR;
            Log.e(TAG, "reactivate failed: " + e.getMessage());
            return false;
        }
    }

    /** Full teardown. Safe to call repeatedly. */
    public boolean deactivate() {
        boolean ok = link == null || removeRules(link);
        link = null;
        state = ok ? State.INACTIVE : State.ERROR;
        return ok;
    }

    // ------------------------------------------------------------ rules

    private void addRules(Link l) {
        run("ip rule add priority " + PRIORITY_TERMINAL + " iif " + l.apName + " unreachable");
        run("ip rule add priority " + PRIORITY_LOOKUP + " iif " + l.apName + " lookup " + TABLE);
        if (!hasRule(PRIORITY_TERMINAL) || !hasRule(PRIORITY_LOOKUP)) {
            throw new IllegalStateException("rule readback failed");
        }
        run("ip route replace default dev " + l.tunnelName + " table " + TABLE);
        run("iptables -w 2 -I FORWARD 1 -i " + l.apName + " -o " + l.tunnelName
                + " -s " + l.subnet + " -j ACCEPT");
        run("iptables -w 2 -I FORWARD 1 -i " + l.tunnelName + " -o " + l.apName
                + " -d " + l.subnet + " -m conntrack --ctstate ESTABLISHED,RELATED -j ACCEPT");
        run("iptables -w 2 -t nat -I POSTROUTING 1 -s " + l.subnet + " -o " + l.tunnelName
                + " -j MASQUERADE");
        for (String proto : new String[]{"udp", "tcp"}) {
            run("iptables -w 2 -t nat -I PREROUTING 1 -i " + l.apName + " -s " + l.subnet
                    + " -d " + l.gateway + " -p " + proto + " --dport 53 -j DNAT --to-destination " + l.dns);
        }
        run("ip6tables -w 2 -I FORWARD 1 -i " + l.apName + " -j DROP");
        run("ip6tables -w 2 -I FORWARD 1 -o " + l.apName + " -j DROP");
    }

    private boolean removeRules(Link l) {
        boolean ok = true;
        // Remove the path away from the tunnel first, the blackhole last.
        ok &= quiet("ip rule del priority " + PRIORITY_LOOKUP);
        for (String proto : new String[]{"udp", "tcp"}) {
            ok &= quiet("iptables -w 2 -t nat -D PREROUTING -i " + l.apName + " -s " + l.subnet
                    + " -d " + l.gateway + " -p " + proto + " --dport 53 -j DNAT --to-destination " + l.dns);
        }
        ok &= quiet("iptables -w 2 -t nat -D POSTROUTING -s " + l.subnet + " -o " + l.tunnelName + " -j MASQUERADE");
        ok &= quiet("iptables -w 2 -D FORWARD -i " + l.tunnelName + " -o " + l.apName
                + " -d " + l.subnet + " -m conntrack --ctstate ESTABLISHED,RELATED -j ACCEPT");
        ok &= quiet("iptables -w 2 -D FORWARD -i " + l.apName + " -o " + l.tunnelName
                + " -s " + l.subnet + " -j ACCEPT");
        ok &= quiet("ip6tables -w 2 -D FORWARD -i " + l.apName + " -j DROP");
        ok &= quiet("ip6tables -w 2 -D FORWARD -o " + l.apName + " -j DROP");
        quiet("ip route flush table " + TABLE);
        ok &= quiet("ip rule del priority " + PRIORITY_TERMINAL);
        return ok;
    }

    boolean hasRule(int priority) {
        for (String line : lines("ip -4 rule show")) {
            if (line.trim().startsWith(priority + ":")) return true;
        }
        return false;
    }

    // ------------------------------------------------------------ shell

    /** Returns true when the command succeeded or the target was already absent. */
    private static boolean quiet(String cmd) {
        try {
            Result r = exec(cmd);
            return r.code == 0 || r.out.contains("No such") || r.out.contains("Bad rule")
                    || r.out.contains("does not exist");
        } catch (RuntimeException e) {
            return false;
        }
    }

    private static void run(String cmd) {
        Result r = exec(cmd);
        if (r.code != 0) throw new IllegalStateException(cmd + " -> " + r.code + ": " + r.out);
    }

    private static List<String> lines(String cmd) {
        List<String> out = new ArrayList<>();
        for (String line : exec(cmd).out.split("\n")) {
            if (!line.trim().isEmpty()) out.add(line);
        }
        return out;
    }

    static final class Result {
        final int code;
        final String out;
        Result(int code, String out) { this.code = code; this.out = out; }
    }

    /** Root shell with a hard timeout so the UI thread can never hang. */
    static Result exec(String cmd) {
        Process p = null;
        try {
            p = new ProcessBuilder("su", "-c", cmd).redirectErrorStream(true).start();
            StringBuilder sb = new StringBuilder();
            try (BufferedReader r = new BufferedReader(new InputStreamReader(p.getInputStream()))) {
                String line;
                while ((line = r.readLine()) != null) sb.append(line).append('\n');
            }
            if (!p.waitFor(8, TimeUnit.SECONDS)) {
                p.destroyForcibly();
                throw new IllegalStateException("timeout");
            }
            return new Result(p.exitValue(), sb.toString());
        } catch (InterruptedException e) {
            Thread.currentThread().interrupt();
            throw new IllegalStateException("interrupted");
        } catch (Exception e) {
            throw new IllegalStateException("shell unavailable: " + e.getClass().getSimpleName());
        } finally {
            if (p != null) p.destroy();
        }
    }

    static boolean isIpv4(String s) {
        if (s == null || s.length() > 15) return false;
        String[] p = s.split("\\.", -1);
        if (p.length != 4) return false;
        for (String o : p) {
            if (!o.matches("0|[1-9][0-9]{0,2}") || Integer.parseInt(o) > 255) return false;
        }
        return true;
    }

    static int ipv4(String s) {
        if (!isIpv4(s)) throw new IllegalArgumentException("Invalid IPv4 literal");
        int value = 0;
        for (String octet : s.split("\\.")) value = (value << 8) | Integer.parseInt(octet);
        // The sign bit is data; 172.19.0.2 and 192.168.0.1 are valid literals.
        return value;
    }

    private static String human(int ip) {
        return ((ip >>> 24) & 255) + "." + ((ip >>> 16) & 255) + "."
                + ((ip >>> 8) & 255) + "." + (ip & 255);
    }
}
