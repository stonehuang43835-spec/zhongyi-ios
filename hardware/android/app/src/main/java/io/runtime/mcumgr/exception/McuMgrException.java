package io.runtime.mcumgr.exception;

/** Minimal binary-compatibility stub; Veepoo only calls {@link #toString()} on it. */
public class McuMgrException extends Exception {
    public McuMgrException() {
        super();
    }

    public McuMgrException(String message) {
        super(message);
    }
}
