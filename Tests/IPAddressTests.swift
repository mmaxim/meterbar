import Foundation
import Testing

struct IPAddressTests {
    @Test func prefersPrimaryLANInterface() {
        let state: [String: [String: Any]] = [
            "State:/Network/Global/IPv4": ["PrimaryInterface": "en4"],
            "State:/Network/Interface/en0/IPv4": ["Addresses": ["192.0.2.4"]],
            "State:/Network/Interface/en4/IPv4": ["Addresses": ["198.51.100.7"]]
        ]
        #expect(IPAddressLookup.localAddress(in: state) == "198.51.100.7")
    }

    @Test func keepsLANAddressWhenVPNIsPrimary() {
        let state: [String: [String: Any]] = [
            "State:/Network/Global/IPv4": ["PrimaryInterface": "utun5"],
            "State:/Network/Interface/utun5/IPv4": ["Addresses": ["10.0.0.1"]],
            "State:/Network/Interface/en0/IPv4": ["Addresses": ["169.254.1.1"]],
            "State:/Network/Interface/en2/IPv4": ["Addresses": ["192.0.2.22"]]
        ]
        #expect(IPAddressLookup.localAddress(in: state) == "192.0.2.22")
    }

    @Test func handlesIPv6OnlyAndDisconnectedNetworks() {
        var state: [String: [String: Any]] = [
            "State:/Network/Interface/lo0/IPv4": ["Addresses": ["127.0.0.1"]],
            "State:/Network/Interface/en0/IPv6": ["Addresses": ["fe80::1", "::1"]]
        ]
        #expect(IPAddressLookup.localAddress(in: state) == nil)
        state["State:/Network/Interface/en0/IPv6"] = ["Addresses": ["fe80::1", "2001:db8::5"]]
        #expect(IPAddressLookup.localAddress(in: state) == "2001:db8::5")
    }

    @Test func readsStaticflareInfo() throws {
        let v4 = Data(#"{"RemoteIP":"203.0.113.42"}"#.utf8)
        let v6 = Data(#"{"RemoteIP":"2001:db8::23"}"#.utf8)
        #expect(try IPAddressLookup.parseResponse(v4, statusCode: 200) == "203.0.113.42")
        #expect(try IPAddressLookup.parseResponse(v6, statusCode: 200) == "2001:db8::23")
    }

    @Test func reportsHTTPFailureEvenIfBodyContainsAnAddress() {
        let data = Data(#"{"RemoteIP":"203.0.113.42"}"#.utf8)
        #expect(throws: IPAddressLookup.LookupError.httpStatus(503)) {
            try IPAddressLookup.parseResponse(data, statusCode: 503)
        }
    }

    @Test func rejectsInvalidResponses() {
        for body in ["203.0.113.1", "{}", "<html>Sign in</html>", #"{"RemoteIP":"999.0.0.1"}"#,
                     #"{"RemoteIP":"hello"}"#, #"{"RemoteIP":"203.0.113.22:443"}"#, #"{"RemoteIP":"["}"#] {
            #expect(throws: IPAddressLookup.LookupError.invalidResponse) {
                try IPAddressLookup.parseResponse(Data(body.utf8), statusCode: 200)
            }
        }
    }

    @Test func usesOnlyWebURLsWithoutEmbeddedCredentials() {
        for url in ["https://example.com:1234/info", "http://other.example.org:8080/info"] {
            #expect(IPAddressLookup.serverURL(url)?.absoluteString == url)
        }
        #expect(IPAddressLookup.serverURL("not a url") == nil)
        #expect(IPAddressLookup.serverURL("file:///etc/hosts") == nil)
        #expect(IPAddressLookup.serverURL("https://user@example.com/info") == nil)
    }
}
