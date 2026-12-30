import Foundation

@main
struct LifecycleVerification {
    static func main() {
        var state = SystemOverlayState()
        precondition(state.toggle() == .open(1))
        precondition(state.toggle() == .none)
        precondition(state.requestClose() == .none)
        precondition(state.didOpen(1) == .close(1))
        precondition(state.didClose(1) && state.phase == .closed)
        precondition(state.toggle() == .open(2))
        precondition(state.requestClose(interruptOpening: true) == .close(2))
        precondition(state.didOpen(2) == .none)
        state.forceClose()
        precondition(!state.didClose(2))
        precondition(state.toggle() == .open(4))
        precondition(state.didOpen(2) == .none)
        precondition(state.didOpen(4) == .none && state.phase == .open)
        precondition(state.requestClose() == .close(4))
        precondition(state.requestClose() == .none)
        precondition(state.didClose(4) && state.phase == .closed)
        print("HUD lifecycle passed: queued close, interrupted entrance and stale completion rejection.")
    }
}
