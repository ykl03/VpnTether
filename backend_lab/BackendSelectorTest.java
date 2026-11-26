package com.vpnTether.session;

import java.util.Arrays;
import java.util.Collections;

public final class BackendSelectorTest {
    private static int count;
    private static void expect(BackendSelector.Mode expected, BackendSelector.Decision d, String msg) {
        if (d.mode != expected) throw new AssertionError(msg + ": " + d.mode + " " + d.reason);
        ++count;
    }
    private static BackendSelector.SocksProof socks(boolean[] b) {
        return new BackendSelector.SocksProof(b[0],b[1],b[2],b[3],b[4],b[5],b[6],b[7],b[8],b[9]);
    }
    public static void main(String[] args) {
        BackendSelector.Requested system = BackendSelector.Requested.SYSTEM_VPN;
        BackendSelector.Vpn v = new BackendSelector.Vpn(22,"vpn_pipe",19,true,true,true,true);
        expect(BackendSelector.Mode.NATIVE_DUAL_STACK, BackendSelector.select(system,Arrays.asList(v),null,true), "arbitrary interface name");
        expect(BackendSelector.Mode.UNAVAILABLE, BackendSelector.select(system,Collections.emptyList(),null,true), "no vpn");
        expect(BackendSelector.Mode.UNAVAILABLE, BackendSelector.select(system,Arrays.asList(v,v),null,true), "ambiguous vpn");
        expect(BackendSelector.Mode.UNAVAILABLE, BackendSelector.select(system,Arrays.asList(v),null,false), "no capture validation");
        for (int missing=0; missing<4; ++missing) {
            BackendSelector.Vpn bad = new BackendSelector.Vpn(22,"vpn_pipe",19,missing!=0,missing!=1,missing!=2,missing!=3);
            expect(BackendSelector.Mode.UNAVAILABLE,BackendSelector.select(system,Arrays.asList(bad),null,true),"missing native proof "+missing);
        }
        expect(BackendSelector.Mode.UNAVAILABLE, BackendSelector.select(system,Arrays.asList(
                new BackendSelector.Vpn(22,"tun0",32,true,true,false,true)),null,true), "IPv6 unreachable is not a dual stack backend");
        boolean[] all = new boolean[10]; Arrays.fill(all,true);
        expect(BackendSelector.Mode.SOCKS5_DUAL_STACK, BackendSelector.select(BackendSelector.Requested.SOCKS5,null,socks(all),false),"proxy does not require a named Android VPN app");
        for(int missing=0;missing<all.length;++missing){
            boolean[] flags=all.clone(); flags[missing]=false;
            expect(BackendSelector.Mode.UNAVAILABLE, BackendSelector.select(BackendSelector.Requested.SOCKS5,null,socks(flags),false),"missing SOCKS proof "+missing);
        }
        expect(BackendSelector.Mode.UNAVAILABLE, BackendSelector.select(null,null,null,false),"no automatic fallback mode");
        System.out.println("PASS " + count + " generic dual-stack selection tests");
    }
}
