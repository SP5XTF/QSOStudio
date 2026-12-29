import Foundation
import Glibc

struct CLLocationCoordinate2D { var latitude: Double; var longitude: Double }
func L(_ key: String, _ args: Any...) -> String {
    var s = key
    for (i, a) in args.enumerated() { s = s.replacingOccurrences(of: "{\(i + 1)}", with: "\(a)") }
    return s
}
enum QRZClient {
    static func baseCall(_ call: String) -> String {
        let parts = call.uppercased().split(separator: "/").map(String.init)
        return parts.filter { $0.contains(where: \.isNumber) }.max(by: { $0.count < $1.count }) ?? call.uppercased()
    }
}
enum Keychain {
    nonisolated(unsafe) static var store: [String: String] = [:]
    @discardableResult static func set(_ v: String, service: String, account: String) -> Bool { store[service + account] = v; return true }
    static func get(service: String, account: String) async -> String? { store[service + account] }
    static func exists(service: String, account: String) -> Bool { store[service + account] != nil }
}
@MainActor final class AlertCenter {
    static let shared = AlertCenter()
    var mentions: [String] = []
    func chatMention(from call: String, text: String) { mentions.append(call + ": " + text) }
}

// MARK: Zamiennik Network.framework (tylko to, czego używa KSTChat) - gniazda POSIX i wątek odbioru
struct NWError: Error, CustomStringConvertible { let description: String; var localizedDescription: String { description } }
enum NWEndpoint {
    struct Host { let name: String; init(_ name: String) { self.name = name } }
    struct Port { let rawValue: UInt16; init?(rawValue: UInt16) { self.rawValue = rawValue } }
}
struct NWParameters { static let tcp = NWParameters() }
final class NWConnection: @unchecked Sendable {
    enum State { case setup, ready, failed(NWError), cancelled }
    enum SendCompletion { case contentProcessed((NWError?) -> Void) }
    var stateUpdateHandler: ((State) -> Void)?
    private let host: String, port: UInt16
    private var fd: Int32 = -1
    private let lock = NSLock()
    init(host: NWEndpoint.Host, port: NWEndpoint.Port, using: NWParameters) { self.host = host.name; self.port = port.rawValue }
    func start(queue: DispatchQueue) {
        queue.async {
            var addr = sockaddr_in()
            addr.sin_family = sa_family_t(AF_INET)
            addr.sin_port = self.port.bigEndian
            inet_pton(AF_INET, self.host == "www.on4kst.org" ? "127.0.0.1" : self.host, &addr.sin_addr)
            let s = socket(AF_INET, Int32(SOCK_STREAM.rawValue), 0)
            let ok = withUnsafePointer(to: &addr) { $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                connect(s, $0, socklen_t(MemoryLayout<sockaddr_in>.size)) } } == 0
            if ok { self.fd = s; self.stateUpdateHandler?(.ready) } else { self.stateUpdateHandler?(.failed(NWError(description: "connect"))) }
        }
    }
    func receive(minimumIncompleteLength: Int, maximumLength: Int,
                 completion: @escaping @Sendable (Data?, Any?, Bool, NWError?) -> Void) {
        DispatchQueue.global().async {
            while self.fd < 0 { usleep(10_000) }
            var buf = [UInt8](repeating: 0, count: maximumLength)
            let n = recv(self.fd, &buf, buf.count, 0)
            if n > 0 { completion(Data(buf[0..<n]), nil, false, nil) } else { completion(nil, nil, true, nil) }
        }
    }
    func send(content: Data?, completion: SendCompletion) {
        guard let content else { return }
        while fd < 0 { usleep(10_000) }
        _ = content.withUnsafeBytes { Glibc.send(fd, $0.baseAddress, content.count, Int32(MSG_NOSIGNAL)) }
        if case .contentProcessed(let done) = completion { done(nil) }
    }
    func cancel() { if fd >= 0 { shutdown(fd, Int32(SHUT_RDWR)); close(fd) }; stateUpdateHandler?(.cancelled) }
}

// MARK: Zamiennik Combine
final class ObjectWillChangePublisher { func send() {} }
protocol ObservableObject: AnyObject {}
extension ObservableObject { var objectWillChange: ObjectWillChangePublisher { ObjectWillChangePublisher() } }
@propertyWrapper struct Published<Value> {
    var wrappedValue: Value
    init(wrappedValue: Value) { self.wrappedValue = wrappedValue }
}
