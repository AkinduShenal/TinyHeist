#if !SWIFT_PACKAGE
import XCTest
@testable import TinyHeist

final class OnlineSessionTests: XCTestCase {
    @MainActor
    func testPublicServerConnectionsRequireSecureURLsWithoutEmbeddedSecrets() async {
        XCTAssertNotNil(OnlineSession.validServerURL("wss://example.com/rooms"))
        XCTAssertNotNil(OnlineSession.validServerURL("ws://127.0.0.1:8787/rooms"))
        XCTAssertNotNil(OnlineSession.validServerURL("ws://localhost:8787/rooms"))
        for address in ["", "https://example.com", "ws://example.com/rooms", "wss://user:secret@example.com/rooms", "wss://example.com/rooms?token=secret", "wss://example.com/rooms#fragment"] {
            XCTAssertNil(OnlineSession.validServerURL(address), address)
        }
    }
}
#endif
