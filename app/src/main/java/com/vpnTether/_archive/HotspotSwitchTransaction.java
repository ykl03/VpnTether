package com.vpnTether.session;

/**
 * Single-owner switch/restart protocol. Android callbacks carry the ticket returned
 * by request(); stale callbacks are ignored. No shell, UI, or platform service calls.
 * Caller must acknowledge each command using actual platform/rule readback.
 */
public final class HotspotSwitchTransaction {
    public enum Phase { IDLE, CLOSING_GATES, STOPPING_AP, UPDATING_RULES, STARTING_AP, VERIFYING, FAILED }
    public enum Command { NONE, CLOSE_DOWNSTREAM_GATES, STOP_PERSONAL_HOTSPOT, UPDATE_RULES,
        START_PERSONAL_HOTSPOT, VERIFY_EFFECTIVE_STATE }

    private long ticket;
    private Phase phase = Phase.IDLE;
    private boolean active;
    private boolean requested;
    private String failure;

    public long ticket() { return ticket; }
    public Phase phase() { return phase; }
    public boolean active() { return active && phase == Phase.IDLE; }
    public boolean requested() { return requested; }
    public String failure() { return failure; }
    public boolean busy() { return phase != Phase.IDLE; }

    /** No change -> no restart. A closed hotspot is never started unexpectedly. */
    public Command request(boolean value, boolean apRunning) {
        if (phase != Phase.IDLE) throw new IllegalStateException("A switch operation is already pending");
        if (value == active) return Command.NONE;
        if (!apRunning) throw new IllegalStateException("Personal hotspot is not running");
        ++ticket;
        requested = value;
        failure = null;
        phase = Phase.CLOSING_GATES;
        return Command.CLOSE_DOWNSTREAM_GATES;
    }

    public Command gatesClosed(long t, boolean verified) {
        if (!matches(t, Phase.CLOSING_GATES)) return Command.NONE;
        if (!verified) return fail("Downstream isolation not confirmed");
        active = false;
        phase = Phase.STOPPING_AP;
        return Command.STOP_PERSONAL_HOTSPOT;
    }

    public Command hotspotStopped(long t, boolean verified) {
        if (!matches(t, Phase.STOPPING_AP)) return Command.NONE;
        if (!verified) return fail("Hotspot stop not confirmed");
        phase = Phase.UPDATING_RULES;
        // UPDATE_RULES uses requested(): stage private rules or retire owned rules.
        // Do not remove safety guards merely because an interface temporarily vanished.
        return Command.UPDATE_RULES;
    }

    public Command rulesUpdated(long t, boolean verified) {
        if (!matches(t, Phase.UPDATING_RULES)) return Command.NONE;
        if (!verified) return fail("Rule update or removal not confirmed");
        phase = Phase.STARTING_AP;
        return Command.START_PERSONAL_HOTSPOT;
    }

    public Command hotspotStarted(long t, boolean verified) {
        if (!matches(t, Phase.STARTING_AP)) return Command.NONE;
        if (!verified) return fail("Hotspot restart not confirmed");
        phase = Phase.VERIFYING;
        // A restart can change the interface/ifindex/subnet. Reconcile and verify
        // those facts behind a closed gate before admitting any client traffic.
        return Command.VERIFY_EFFECTIVE_STATE;
    }

    public Command verified(long t, boolean success) {
        if (!matches(t, Phase.VERIFYING)) return Command.NONE;
        if (!success) return fail("Effective forwarding or IPv4-only policy not confirmed");
        active = requested;
        phase = Phase.IDLE;
        return Command.NONE;
    }

    /** Timeout/failure is not success. Stop only the personal AP; keep protective guards. */
    public Command abort(long t, String reason) {
        if (t != ticket || phase == Phase.IDLE || phase == Phase.FAILED) return Command.NONE;
        return fail(reason == null ? "Operation interrupted" : reason);
    }

    /** A retry is permitted only after AP-down and owned-rule cleanup are verified. */
    public void resetAfterCleanup(boolean verified) {
        if (phase != Phase.FAILED || !verified) throw new IllegalStateException("Cleanup not verified");
        ++ticket;
        active = false;
        requested = false;
        failure = null;
        phase = Phase.IDLE;
    }

    private boolean matches(long t, Phase expected) { return t == ticket && phase == expected; }
    private Command fail(String reason) {
        active = false;
        failure = reason;
        phase = Phase.FAILED;
        return Command.STOP_PERSONAL_HOTSPOT;
    }
}
