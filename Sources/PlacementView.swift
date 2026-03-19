import SwiftUI
import AppKit

struct PlacementView: View {
    @ObservedObject var scanner: WiFiScanner
    @State private var heatmap: NodeHeatmap?

    var body: some View {
        if scanner.surveyPoints.count < 3 {
            NotEnoughDataView(pointCount: scanner.surveyPoints.count)
        } else {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    if let heatmap = heatmap, !heatmap.nodes.isEmpty {
                        HeatmapGridView(heatmap: heatmap)
                            .padding(.horizontal)
                    } else {
                        VStack(spacing: 12) {
                            Image(systemName: "square.grid.3x3")
                                .font(.system(size: 36))
                                .foregroundColor(.secondary)
                            Text("No mesh nodes detected")
                                .font(.headline)
                            Text("Survey rooms while connected to your mesh network.\nAll visible nodes matching your SSID will appear here.")
                                .font(.callout)
                                .foregroundColor(.secondary)
                                .multilineTextAlignment(.center)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 40)
                    }
                }
                .padding(.vertical)
            }
            .onAppear { analyze() }
        }
    }

    private func analyze() {
        let analysis = PlacementAnalysis(surveyPoints: scanner.surveyPoints)
        heatmap = analysis.buildHeatmap()
    }
}

struct NotEnoughDataView: View {
    let pointCount: Int

    var body: some View {
        VStack(spacing: 16) {
            Spacer()
            Image(systemName: "map.fill")
                .font(.system(size: 48))
                .foregroundColor(.secondary)
            Text("Need More Survey Data")
                .font(.title3)
                .fontWeight(.semibold)
            Text("Record at least 3 survey points to see coverage data.\nYou have \(pointCount) so far.")
                .font(.callout)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
            VStack(alignment: .leading, spacing: 8) {
                Text("For best results:")
                    .fontWeight(.semibold)
                Label("Unplug all mesh nodes, leave only the main router", systemImage: "wifi.router")
                Label("Survey rooms close to the router (strong signal)", systemImage: "house")
                Label("Survey rooms far from the router (weak/no signal)", systemImage: "house.lodge")
                Label("Survey hallways and transition areas in between", systemImage: "arrow.left.and.right")
            }
            .font(.callout)
            .foregroundColor(.secondary)
            .padding()
            .background(Color.secondary.opacity(0.05))
            .cornerRadius(8)
            Spacer()
        }
        .padding()
    }
}

// MARK: - Heatmap Grid

struct HeatmapGridView: View {
    let heatmap: NodeHeatmap
    private let cellWidth: CGFloat = 70
    private let roomLabelWidth: CGFloat = 120

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Signal Strength by Node")
                    .font(.headline)

                Spacer()

                Button {
                    copyHeatmapToClipboard()
                } label: {
                    Label("Copy", systemImage: "doc.on.doc")
                        .font(.caption)
                }
                .help("Copy heatmap as tab-separated text")
            }

            ScrollView(.horizontal) {
                VStack(alignment: .leading, spacing: 0) {
                    // Header row
                    HStack(spacing: 0) {
                        Text("Room")
                            .font(.caption)
                            .fontWeight(.semibold)
                            .frame(width: roomLabelWidth, alignment: .leading)
                        ForEach(Array(heatmap.nodes.enumerated()), id: \.offset) { idx, node in
                            Text("Node \(idx + 1)")
                                .font(.system(size: 11, weight: .medium))
                                .frame(width: cellWidth, height: 36)
                                .help("\(shortBSSID(node.bssid)) · \(node.shortLabel)")
                        }
                    }
                    .padding(.bottom, 4)

                    Divider()

                    // Data rows
                    ForEach(Array(heatmap.rooms.enumerated()), id: \.offset) { roomIdx, room in
                        HStack(spacing: 0) {
                            Text(room)
                                .font(.callout)
                                .lineLimit(1)
                                .frame(width: roomLabelWidth, alignment: .leading)

                            ForEach(Array(heatmap.nodes.enumerated()), id: \.offset) { nodeIdx, node in
                                let cell = heatmap.cells[roomIdx][nodeIdx]
                                let isConnected = heatmap.connectedNode[room] == node.bssid
                                heatmapCell(cell: cell, isConnected: isConnected)
                            }
                        }
                    }
                }
                .padding()
            }
            .background(Color.secondary.opacity(0.03))
            .cornerRadius(8)

            // Legend
            HStack(spacing: 16) {
                legendItem(color: .green, label: "Strong")
                legendItem(color: Color(red: 0.6, green: 0.8, blue: 0.0), label: "Good")
                legendItem(color: .yellow, label: "Fair")
                legendItem(color: .orange, label: "Weak")
                legendItem(color: .red, label: "Poor")
                legendItem(color: Color.gray.opacity(0.3), label: "Not visible")

                Spacer()

                HStack(spacing: 4) {
                    RoundedRectangle(cornerRadius: 3)
                        .stroke(Color.primary, lineWidth: 2)
                        .frame(width: 14, height: 14)
                    Text("= connected node")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
            }
            .font(.caption2)
            .foregroundColor(.secondary)
        }
    }

    private func heatmapCell(cell: HeatmapCell, isConnected: Bool) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 4)
                .fill(rssiCellColor(cell.rssi))
            if let rssi = cell.rssi {
                Text("\(rssi)")
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                    .foregroundColor(.white)
            } else {
                Text("—")
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundColor(.secondary)
            }
        }
        .frame(width: cellWidth - 4, height: 28)
        .overlay(
            RoundedRectangle(cornerRadius: 4)
                .stroke(isConnected ? Color.primary : Color.clear, lineWidth: 2)
        )
        .padding(2)
    }

    private func rssiCellColor(_ rssi: Int?) -> Color {
        guard let rssi = rssi else { return Color.gray.opacity(0.15) }
        switch rssi {
        case -50...0: return .green
        case -60...(-51): return Color(red: 0.6, green: 0.8, blue: 0.0)
        case -70...(-61): return .yellow
        case -80...(-71): return .orange
        default: return .red
        }
    }

    private func legendItem(color: Color, label: String) -> some View {
        HStack(spacing: 4) {
            RoundedRectangle(cornerRadius: 2)
                .fill(color)
                .frame(width: 12, height: 12)
            Text(label)
        }
    }

    private func shortBSSID(_ bssid: String) -> String {
        let parts = bssid.split(separator: ":")
        guard parts.count >= 2 else { return bssid }
        return "\(parts[parts.count - 2]):\(parts[parts.count - 1])"
    }

    private func copyHeatmapToClipboard() {
        var lines: [String] = []
        // Header
        let nodeHeaders = heatmap.nodes.enumerated().map { "Node \($0.offset + 1)" }
        lines.append(["Room"] .joined() + "\t" + nodeHeaders.joined(separator: "\t"))
        // Rows
        for (roomIdx, room) in heatmap.rooms.enumerated() {
            let values = heatmap.cells[roomIdx].map { cell in
                cell.rssi.map { "\($0)" } ?? "—"
            }
            lines.append(room + "\t" + values.joined(separator: "\t"))
        }
        let text = lines.joined(separator: "\n")
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }
}
