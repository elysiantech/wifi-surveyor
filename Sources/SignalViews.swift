import SwiftUI

struct SignalBars: View {
    let rssi: Int
    let maxBars: Int = 4

    private var filledBars: Int {
        switch rssi {
        case -50...0: return 4
        case -60...(-51): return 3
        case -70...(-61): return 2
        case -80...(-71): return 1
        default: return 0
        }
    }

    private var barColor: Color {
        switch filledBars {
        case 4: return .green
        case 3: return .blue
        case 2: return .yellow
        case 1: return .orange
        default: return .red
        }
    }

    var body: some View {
        HStack(alignment: .bottom, spacing: 2) {
            ForEach(0..<maxBars, id: \.self) { i in
                RoundedRectangle(cornerRadius: 1)
                    .fill(i < filledBars ? barColor : Color.gray.opacity(0.3))
                    .frame(width: 5, height: CGFloat(6 + i * 4))
            }
        }
    }
}

struct BandBadge: View {
    let band: WiFiNetwork.Band

    var body: some View {
        Text(band.shortLabel)
            .font(.caption2)
            .fontWeight(.bold)
            .padding(.horizontal, 5)
            .padding(.vertical, 2)
            .background(bandColor.opacity(0.2))
            .foregroundColor(bandColor)
            .cornerRadius(4)
    }

    private var bandColor: Color {
        switch band {
        case .fiveGHz: return .blue
        case .twoGHz: return .orange
        case .sixGHz: return .purple
        case .unknown: return .gray
        }
    }
}

struct RSSIGauge: View {
    let rssi: Int
    let noise: Int

    var body: some View {
        VStack(spacing: 4) {
            ZStack {
                Circle()
                    .stroke(Color.gray.opacity(0.2), lineWidth: 8)
                Circle()
                    .trim(from: 0, to: signalFraction)
                    .stroke(gaugeColor, style: StrokeStyle(lineWidth: 8, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(.easeInOut(duration: 0.5), value: rssi)
                VStack(spacing: 0) {
                    Text("\(rssi)")
                        .font(.system(size: 24, weight: .bold, design: .monospaced))
                    Text("dBm")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
            }
            .frame(width: 80, height: 80)
            Text("SNR: \(rssi - noise) dB")
                .font(.caption)
                .foregroundColor(.secondary)
        }
    }

    private var signalFraction: Double {
        let clamped = Double(max(-100, min(-20, rssi)))
        return (clamped + 100) / 80
    }

    private var gaugeColor: Color {
        switch rssi {
        case -50...0: return .green
        case -60...(-51): return .blue
        case -70...(-61): return .yellow
        case -80...(-71): return .orange
        default: return .red
        }
    }
}

struct NetworkRow: View {
    let network: WiFiNetwork
    let isConnected: Bool

    var body: some View {
        HStack(spacing: 12) {
            SignalBars(rssi: network.rssi)
                .frame(width: 24)

            BandBadge(band: network.band)

            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text(network.ssid)
                        .fontWeight(isConnected ? .bold : .regular)
                    if isConnected {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundColor(.green)
                            .font(.caption)
                    }
                }
                Text("BSSID: \(network.bssid)")
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .textSelection(.enabled)
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 2) {
                Text("\(network.rssi) dBm")
                    .font(.system(.body, design: .monospaced))
                    .foregroundColor(rssiColor(network.rssi))
                Text("Ch \(network.channel)")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            Text(network.security)
                .font(.caption)
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(Color.secondary.opacity(0.15))
                .cornerRadius(4)
        }
        .padding(.vertical, 4)
    }

    private func rssiColor(_ rssi: Int) -> Color {
        switch rssi {
        case -50...0: return .green
        case -60...(-51): return .blue
        case -70...(-61): return .yellow
        case -80...(-71): return .orange
        default: return .red
        }
    }
}

// MARK: - Mesh Views

struct MeshGroupView: View {
    let group: MeshGroup
    let connectedBSSID: String
    @State private var expanded = true

    var body: some View {
        DisclosureGroup(isExpanded: $expanded) {
            // List every radio individually, sorted by signal strength
            ForEach(group.nodes.sorted(by: { $0.rssi > $1.rssi })) { node in
                MeshRadioRow(network: node, isConnected: node.bssid == connectedBSSID)
            }
        } label: {
            MeshGroupHeader(group: group)
        }
    }
}

struct MeshGroupHeader: View {
    let group: MeshGroup

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: group.nodeCount > 1 ? "wifi.router" : "wifi")
                .foregroundColor(group.nodeCount > 1 ? .blue : .secondary)
                .font(.title3)

            VStack(alignment: .leading, spacing: 2) {
                Text(group.ssid)
                    .fontWeight(.semibold)

                if group.nodeCount > 1 {
                    HStack(spacing: 8) {
                        Text("\(group.nodeCount) radios")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        Text("\(group.fiveGHzNodes.count) × 5G")
                            .font(.caption2)
                            .foregroundColor(.blue)
                        Text("\(group.twoGHzNodes.count) × 2.4G")
                            .font(.caption2)
                            .foregroundColor(.orange)
                    }
                }
            }

            Spacer()

            if group.nodeCount > 1 {
                Text("Mesh")
                    .font(.caption)
                    .fontWeight(.semibold)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Color.blue.opacity(0.15))
                    .foregroundColor(.blue)
                    .cornerRadius(6)
            }

            Text("\(group.bestSignal) dBm best")
                .font(.system(.caption, design: .monospaced))
                .foregroundColor(.secondary)
        }
    }
}

struct MeshRadioRow: View {
    let network: WiFiNetwork
    let isConnected: Bool

    var body: some View {
        HStack(spacing: 10) {
            SignalBars(rssi: network.rssi)
                .frame(width: 22)

            BandBadge(band: network.band)

            Text("\(network.rssi) dBm")
                .font(.system(.body, design: .monospaced))
                .foregroundColor(rssiColor(network.rssi))
                .frame(width: 70, alignment: .trailing)

            if isConnected {
                Image(systemName: "antenna.radiowaves.left.and.right")
                    .font(.caption)
                    .foregroundColor(.green)
            }

            VStack(alignment: .leading, spacing: 1) {
                Text("Ch \(network.channel)")
                    .font(.caption)
                Text(network.bssid)
                    .font(.caption2)
                    .foregroundColor(.secondary)
                    .textSelection(.enabled)
            }

            Spacer()

            Text(network.signalQuality.rawValue)
                .font(.caption2)
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(rssiColor(network.rssi).opacity(0.15))
                .foregroundColor(rssiColor(network.rssi))
                .cornerRadius(4)
        }
        .padding(.vertical, 3)
        .padding(.leading, 8)
        .background(isConnected ? Color.green.opacity(0.05) : Color.clear)
        .cornerRadius(4)
    }

    private func rssiColor(_ rssi: Int) -> Color {
        switch rssi {
        case -50...0: return .green
        case -60...(-51): return .blue
        case -70...(-61): return .yellow
        case -80...(-71): return .orange
        default: return .red
        }
    }
}
