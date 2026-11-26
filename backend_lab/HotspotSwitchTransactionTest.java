package com.vpnTether.session;

import static com.vpnTether.session.HotspotSwitchTransaction.Command.*;

public final class HotspotSwitchTransactionTest {
    private static int checks;
    private static void expect(boolean v, String message) {
        if (!v) throw new AssertionError(message);
        ++checks;
    }

    private static void complete(HotspotSwitchTransaction t, boolean requested) {
        expect(t.request(requested, true) == CLOSE_DOWNSTREAM_GATES, "close gate before disrupting AP");
        long id = t.ticket();
        expect(t.gatesClosed(id, true) == STOP_PERSONAL_HOTSPOT, "stop personal hotspot only");
        expect(t.hotspotStopped(id, true) == UPDATE_RULES, "rules change only after AP down");
        expect(t.rulesUpdated(id, true) == START_PERSONAL_HOTSPOT, "restart after rules confirmed");
        expect(t.hotspotStarted(id, true) == VERIFY_EFFECTIVE_STATE, "restart is not forwarding success");
        expect(!t.active(), "no optimistic active state");
        expect(t.verified(id, true) == NONE && t.active() == requested && !t.busy(), "confirmed switch value");
    }

    public static void main(String[] args) {
        HotspotSwitchTransaction t = new HotspotSwitchTransaction();
        expect(t.request(false, true) == NONE, "initial off is idempotent");
        complete(t, true);
        expect(t.request(true, true) == NONE, "same value must not restart AP");
        complete(t, false);
        complete(t, true);
        complete(t, false);
        try { t.request(true, false); throw new AssertionError("Unexpected hotspot start"); }
        catch (IllegalStateException expected) { ++checks; }
        for (int phase=0;phase<5;++phase) {
            HotspotSwitchTransaction f = new HotspotSwitchTransaction();
            f.request(true,true); long id=f.ticket();
            expect(f.hotspotStarted(id,true)==NONE && !f.active(), "out of order callback ignored");
            expect(f.gatesClosed(id-1,true)==NONE, "previous operation ignored");
            if(phase>0) f.gatesClosed(id,true);
            if(phase>1) f.hotspotStopped(id,true);
            if(phase>2) f.rulesUpdated(id,true);
            if(phase>3) f.hotspotStarted(id,true);
            expect(f.abort(id,"timeout")==STOP_PERSONAL_HOTSPOT, "failure leaves AP stopped");
            expect(!f.active() && f.failure()!=null, "failed is not enabled");
            expect(f.hotspotStarted(id,true)==NONE && f.verified(id,true)==NONE, "late success cannot resurrect session");
            try {f.request(true,true);throw new AssertionError("unverified retry");}
            catch(IllegalStateException expected){++checks;}
            f.resetAfterCleanup(true);
            expect(f.verified(id,true)==NONE && !f.active(),"stale callback after cleanup ignored");
            complete(f,true);
        }
        System.out.println("PASS " + checks + " hotspot restart sequencing checks");
    }
}
