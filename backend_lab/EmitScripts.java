package com.vpnTether.session;

import java.io.OutputStream;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.Paths;
import java.util.Arrays;
import java.util.List;

/** Emits generated scripts for real-shell syntax checking, both legacy and split plans. */
public final class EmitScripts {
    public static void main(String[] args) throws Exception {
        Path dir = Paths.get(args[0]);
        Files.createDirectories(dir);
        RootScript.Plan legacy = new RootScript.Plan("abcdef123456", "tun0", 73, "172.19.0.2",
                18399, 17690, 17691);
        Ipv4PrefixSet.Builder b = new Ipv4PrefixSet.Builder();
        b.put("0.0.0.0/0", Ipv4PrefixSet.Target.VPN);
        for (String cidr : new String[]{"0.0.0.0/8", "10.0.0.0/8", "127.0.0.0/8", "169.254.0.0/16",
                "172.16.0.0/12", "192.168.0.0/16", "224.0.0.0/4", "255.255.255.255/32"}) {
            b.put(cidr, Ipv4PrefixSet.Target.DIRECT);
        }
        Ipv4PrefixSet scope = b.build();
        VpnNetworkProfile.Physical up = new VpnNetworkProfile.Physical(114, "rmnet_data4", "10.88.133.173");
        RootScript.Plan split = new RootScript.Plan("abcdef123456", "tun0", 73, "1.1.1.1",
                18399, 17690, 17691, scope, up);
        write(dir.resolve("arm-split.sh"), RootScript.arm(split));
        write(dir.resolve("arm-legacy.sh"), RootScript.arm(legacy));
        write(dir.resolve("retire.sh"), RootScript.retire());
        write(dir.resolve("resume-split.sh"), VpnReconnect.command(split, 74, 99_999));
        write(dir.resolve("resume-close.sh"), VpnReconnect.command(split, 0, 99_999));
        write(dir.resolve("cleanup.sh"), StaleSessionCleanup.script());
        System.out.println("WROTE " + dir.toAbsolutePath() + " vpn=" + scope.vpn.size()
                + " direct=" + scope.direct.size());
        System.out.println("vpn sample " + scope.vpn.subList(0, Math.min(3, scope.vpn.size())));
    }

    private static void write(Path path, String content) throws Exception {
        try (OutputStream out = Files.newOutputStream(path)) {
            out.write(content.getBytes(StandardCharsets.UTF_8));
        }
    }
}