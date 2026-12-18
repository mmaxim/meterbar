import Foundation
import Network
import SystemConfiguration

enum IPAddressLookup {
    /// Read the LAN configuration without making a network request.
    static func localAddress() -> String? {
        let patterns = ["State:/Network/Global/IPv[46]", "State:/Network/Interface/en[0-9]+/IPv[46]"]
        guard let state = SCDynamicStoreCopyMultiple(nil, nil, patterns as CFArray) as? [String: [String: Any]]
        else { return nil }
        return localAddress(in: state)
    }

    static func localAddress(in state: [String: [String: Any]]) -> String? {
        // Prefer the default LAN interface. A VPN can own the default route,
        // so also consider active Wi-Fi and Ethernet interfaces directly.
        let prefix = "State:/Network/Interface/"
        for family in ["IPv4", "IPv6"] {
            let primary = state["State:/Network/Global/\(family)"]?["PrimaryInterface"] as? String
            var paths = state.keys.filter { $0.hasPrefix(prefix + "en") && $0.hasSuffix("/" + family) }.sorted()
            if let primary, let index = paths.firstIndex(of: prefix + primary + "/" + family) {
                paths.insert(paths.remove(at: index), at: 0)
            }
            for path in paths {
                guard let addresses = state[path]?["Addresses"] as? [String] else { continue }
                for address in addresses {
                    if let ip = IPv4Address(address), !ip.isLinkLocal, !ip.isLoopback {
                        return address
                    }
                    if let ip = IPv6Address(address), !ip.isLinkLocal, !ip.isLoopback {
                        return address
                    }
                }
            }
        }
        return nil
    }

    static var endpoint: URL? {
        let setting = UserDefaults.standard.string(forKey: "StaticflareIPURL")
            ?? ProcessInfo.processInfo.environment["STATICFLARE_IPURL"]
        return setting.flatMap(serverURL)
    }

    static func serverURL(_ value: String) -> URL? {
        guard let url = URL(string: value.trimmingCharacters(in: .whitespacesAndNewlines)),
              let scheme = url.scheme?.lowercased(), ["https", "http"].contains(scheme),
              let host = url.host, !host.isEmpty, url.user == nil, url.password == nil else { return nil }
        return url
    }

    enum LookupError: LocalizedError, Equatable {
        case httpStatus(Int)
        case invalidResponse

        var errorDescription: String? {
            switch self {
            case .httpStatus(let status): "Server returned HTTP \(status)."
            case .invalidResponse: "No valid RemoteIP in the server response."
            }
        }
    }

    static func remoteAddress(from url: URL) async throws -> String {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.urlCache = nil
        configuration.httpShouldSetCookies = false
        configuration.urlCredentialStorage = nil
        configuration.timeoutIntervalForResource = 6
        let session = URLSession(configuration: configuration)
        defer { session.finishTasksAndInvalidate() }
        let (data, response) = try await session.data(from: url)
        guard let http = response as? HTTPURLResponse else { throw LookupError.invalidResponse }
        return try parseResponse(data, statusCode: http.statusCode)
    }

    static func parseResponse(_ data: Data, statusCode: Int) throws -> String {
        struct Info: Decodable {
            let remoteIP: String
            enum CodingKeys: String, CodingKey { case remoteIP = "RemoteIP" }
        }
        guard statusCode == 200 else { throw LookupError.httpStatus(statusCode) }
        guard data.count <= 4096, let info = try? JSONDecoder().decode(Info.self, from: data) else {
            throw LookupError.invalidResponse
        }
        let address = info.remoteIP.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !address.contains("%"), !address.utf8.contains(0),
              IPv4Address(address) != nil || IPv6Address(address) != nil else { throw LookupError.invalidResponse }
        return address
    }
}
