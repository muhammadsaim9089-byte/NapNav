import Foundation
import ActivityKit

// This struct MUST match the keys passed from Dart (live_activity_service.dart).
// Dart sends: destName, distance, eta, progress, status
struct NapnavActivityAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable {
        var distance: Double
        var eta: Int
        var progress: Double
        var status: String
    }

    // Fixed attribute (doesn't change during the activity)
    var destName: String
}
