package com.vpnTether.session;

public final class Ipv4LiteralTest {
    public static void main(String[] args) {
        int checks = 0;
        String[] good = {"10.154.55.206", "172.19.0.2", "192.168.43.1", "128.0.0.1", "1.1.1.1", "255.255.255.255"};
        for (String s : good) {
            if (!ForwardingEngine.isIpv4(s)) throw new AssertionError("Valid literal rejected: " + s);
            int bits = ForwardingEngine.ipv4(s);
            String roundtrip = (bits >>> 24) + "." + ((bits >>> 16) & 255) + "." + ((bits >>> 8) & 255) + "." + (bits & 255);
            if (!s.equals(roundtrip)) throw new AssertionError("Signed parse corruption: " + s);
            checks += 2;
        }
        for (String s : new String[]{null, "256.1.2.3", "172.19.0", "172.19.0.2;id", "172.019.0.2", "::1", "", "1.1.1.1\n"}) {
            if (ForwardingEngine.isIpv4(s)) throw new AssertionError("Invalid literal accepted: " + s);
            try { ForwardingEngine.ipv4(s); throw new AssertionError("Invalid parse did not fail"); }
            catch (IllegalArgumentException expected) { ++checks; }
        }
        System.out.println("PASS " + checks + " IPv4 literal validation checks");
    }
}
