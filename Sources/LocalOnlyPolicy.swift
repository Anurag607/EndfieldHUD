import Foundation

// Apply before AppKit or any worker starts. The kernel denies network access
// to this process and its children, including framework-initiated requests.
// Fail closed: an unsupported/failed policy must never launch an online HUD.
@_silgen_name("sandbox_init")
private func initializeSandbox(_ profile: UnsafePointer<CChar>, _ flags: UInt64,
                               _ error: UnsafeMutablePointer<UnsafeMutablePointer<CChar>?>) -> Int32
@_silgen_name("sandbox_free_error")
private func freeSandboxError(_ error: UnsafeMutablePointer<CChar>)

enum LocalOnlyPolicy {
    static func enforce() {
        var error: UnsafeMutablePointer<CChar>?
        let result = "(version 1)(allow default)(deny network*)".withCString {
            initializeSandbox($0, 0, &error)
        }
        if let error { freeSandboxError(error) }
        guard result == 0 else {
            fputs("Aster could not enforce its local-only policy. Exiting.\n", stderr)
            exit(1)
        }
    }
}
