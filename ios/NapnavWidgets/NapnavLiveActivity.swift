import ActivityKit
import WidgetKit
import SwiftUI

/// Formatter helper
func formatDistance(_ distance: Double) -> String {
    if distance >= 1000 {
        return String(format: "%.1f km", distance / 1000.0)
    }
    return String(format: "%.0f m", distance)
}

func formatETA(_ seconds: Int) -> String {
    if seconds < 60 { return "<1 min" }
    let min = seconds / 60
    let hours = min / 60
    if hours > 0 {
        let remainingMin = min % 60
        return "\(hours)h \(remainingMin)m"
    }
    return "\(min) min"
}

@main
struct NapnavWidgetsBundle: WidgetBundle {
    var body: some Widget {
        if #available(iOS 16.1, *) {
            NapnavLiveActivity()
        }
    }
}

@available(iOS 16.1, *)
struct NapnavLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: NapnavActivityAttributes.self) { context in
            // ── Lock Screen / Banner UI ────────────────────
            ZStack {
                Color(red: 15/255, green: 23/255, blue: 42/255) // AppColors.bgDarkStatic equivalent

                VStack(spacing: 8) {
                    // Header
                    HStack {
                        Image(systemName: "alarm.fill")
                            .foregroundColor(Color(red: 56/255, green: 189/255, blue: 182/255)) // Teal Accent
                        Text("Tracking")
                            .font(.headline)
                            .foregroundColor(.white)
                        Spacer()
                        Text(context.attributes.destName)
                            .font(.subheadline)
                            .foregroundColor(.gray)
                    }

                    // Progress bar
                    GeometryReader { geometry in
                        ZStack(alignment: .leading) {
                            RoundedRectangle(cornerRadius: 4)
                                .fill(Color.white.opacity(0.1))
                                .frame(height: 8)
                            
                            RoundedRectangle(cornerRadius: 4)
                                .fill(Color(red: 56/255, green: 189/255, blue: 182/255))
                                .frame(width: max(0, geometry.size.width * CGFloat(context.state.progress)), height: 8)
                        }
                    }
                    .frame(height: 8)

                    // Footer Data
                    HStack {
                        VStack(alignment: .leading) {
                            Text("Distance")
                                .font(.caption2)
                                .foregroundColor(.gray)
                            Text(formatDistance(context.state.distance))
                                .font(.system(.body, design: .rounded).bold())
                                .foregroundColor(.white)
                        }
                        Spacer()
                        VStack(alignment: .trailing) {
                            Text("ETA")
                                .font(.caption2)
                                .foregroundColor(.gray)
                            Text(formatETA(context.state.eta))
                                .font(.system(.body, design: .rounded).bold())
                                .foregroundColor(.white)
                        }
                    }
                }
                .padding()
            }

        } dynamicIsland: { context in
            // ── Dynamic Island UI ──────────────────────────
            DynamicIsland {
                // EXPANDED VIEW
                DynamicIslandExpandedRegion(.leading) {
                    HStack {
                        Image(systemName: "mappin.and.ellipse")
                            .foregroundColor(Color(red: 56/255, green: 189/255, blue: 182/255))
                        VStack(alignment: .leading) {
                            Text("Destination")
                                .font(.caption2)
                                .foregroundColor(.gray)
                            Text(context.attributes.destName)
                                .font(.caption)
                                .bold()
                        }
                    }
                }
                
                DynamicIslandExpandedRegion(.trailing) {
                    VStack(alignment: .trailing) {
                        Text("ETA")
                            .font(.caption2)
                            .foregroundColor(.gray)
                        Text(formatETA(context.state.eta))
                            .font(.headline)
                            .foregroundColor(Color(red: 56/255, green: 189/255, blue: 182/255))
                    }
                }
                
                DynamicIslandExpandedRegion(.bottom) {
                    HStack {
                        Text(formatDistance(context.state.distance))
                            .font(.title2)
                            .bold()
                        Spacer()
                        // Progress bar snippet
                        ZStack(alignment: .leading) {
                            RoundedRectangle(cornerRadius: 4)
                                .fill(Color.white.opacity(0.1))
                                .frame(width: 100, height: 6)
                            
                            RoundedRectangle(cornerRadius: 4)
                                .fill(Color(red: 56/255, green: 189/255, blue: 182/255))
                                .frame(width: max(0, 100 * CGFloat(context.state.progress)), height: 6)
                        }
                    }
                }
                
            } compactLeading: {
                // COMPACT LEADING
                Image(systemName: "location.fill")
                    .foregroundColor(Color(red: 56/255, green: 189/255, blue: 182/255))
                    
            } compactTrailing: {
                // COMPACT TRAILING
                Text(formatDistance(context.state.distance))
                    .font(.caption2)
                    .bold()
                    
            } minimal: {
                // MINIMAL (when multiple activities run)
                Image(systemName: "location.fill")
                    .foregroundColor(Color(red: 56/255, green: 189/255, blue: 182/255))
            }
            .keylineTint(Color(red: 56/255, green: 189/255, blue: 182/255))
        }
    }
}
