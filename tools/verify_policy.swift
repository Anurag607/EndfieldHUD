import Foundation
import Darwin

/// Run independently from the app. This verifies a kernel rejection against
/// loopback only and confirms that ordinary local file access still works.
@main
struct PolicyVerification {
    static func main() throws {
        LocalOnlyPolicy.enforce()
        let file = FileManager.default.temporaryDirectory
            .appendingPathComponent("aster-policy-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: file) }
        let marker = Data("Local access works".utf8)
        try marker.write(to: file)
        guard try Data(contentsOf: file) == marker else {
            fatalError("Local file access did not survive policy enforcement")
        }

        let descriptor = socket(AF_INET, SOCK_STREAM, 0)
        if descriptor < 0 {
            guard errno == EPERM || errno == EACCES else {
                fatalError("Socket failed for a reason other than the policy")
            }
        } else {
            defer { close(descriptor) }
            var address = sockaddr_in()
            address.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
            address.sin_family = sa_family_t(AF_INET)
            address.sin_port = UInt16(9).bigEndian
            address.sin_addr.s_addr = inet_addr("127.0.0.1")
            let result = withUnsafePointer(to: &address) {
                $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                    Darwin.connect(descriptor, $0, socklen_t(MemoryLayout<sockaddr_in>.size))
                }
            }
            guard result == -1 && (errno == EPERM || errno == EACCES) else {
                fatalError("Kernel did not reject the outbound loopback connection")
            }
        }
        print("Kernel denied networking; local file access passed.")
    }
}
