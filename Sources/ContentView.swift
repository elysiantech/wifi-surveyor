import SwiftUI

struct ContentView: View {
    @StateObject private var scanner = WiFiScanner()
    @State private var selectedTab = 0

    var body: some View {
        VStack(spacing: 0) {
            // Location permission banner (when needed)
            if !scanner.locationAuthorized {
                LocationBanner(scanner: scanner)
            }

            // Current connection status bar
            ConnectionStatusBar(scanner: scanner)
                .padding(.horizontal)
                .padding(.top, 8)

            Divider()
                .padding(.top, 8)

            // Tab selector
            Picker("View", selection: $selectedTab) {
                Text("Networks").tag(0)
                Text("Mesh View").tag(1)
                Text("Survey").tag(2)
                HStack {
                    Text("Coverage")
                    if scanner.surveyPoints.count >= 3 {
                        Circle().fill(.blue).frame(width: 6, height: 6)
                    }
                }.tag(3)
            }
            .pickerStyle(.segmented)
            .padding(.horizontal)
            .padding(.vertical, 8)

            // Content
            switch selectedTab {
            case 0:
                NetworkListView(scanner: scanner)
            case 1:
                MeshListView(scanner: scanner)
            case 2:
                SurveyView(scanner: scanner)
            case 3:
                PlacementView(scanner: scanner)
            default:
                EmptyView()
            }

            Divider()

            // Bottom toolbar
            BottomToolbar(scanner: scanner)
        }
        .frame(minWidth: 700, minHeight: 500)
        .onAppear {
            scanner.scan()
        }
    }
}

struct LocationBanner: View {
    @ObservedObject var scanner: WiFiScanner

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "location.slash.fill")
                .font(.title2)
                .foregroundColor(.white)

            VStack(alignment: .leading, spacing: 2) {
                Text("Location Services Required")
                    .font(.headline)
                    .foregroundColor(.white)
                Text("macOS requires Location access to reveal Wi-Fi network names (SSIDs) and access point IDs (BSSIDs). Without it, all networks appear as \"hidden\" — signal data still works.")
                    .font(.caption)
                    .foregroundColor(.white.opacity(0.9))
                Text("Status: \(scanner.locationStatus)")
                    .font(.caption2)
                    .foregroundColor(.white.opacity(0.7))
            }

            Spacer()

            VStack(spacing: 6) {
                Button("Open Location Settings") {
                    scanner.openLocationSettings()
                }
                .buttonStyle(.borderedProminent)
                .tint(.white)
                .foregroundColor(.orange)

                Button("Retry Permission") {
                    scanner.requestLocationPermission()
                }
                .buttonStyle(.bordered)
                .tint(.white)
                .foregroundColor(.white)
            }
        }
        .padding()
        .background(Color.orange.gradient)
    }
}

struct ConnectionStatusBar: View {
    @ObservedObject var scanner: WiFiScanner

    var body: some View {
        HStack(spacing: 20) {
            RSSIGauge(rssi: scanner.currentRSSI, noise: scanner.currentNoise)

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(scanner.currentSSID)
                        .font(.title2)
                        .fontWeight(.bold)
                    if scanner.currentRSSI != 0 && scanner.currentRSSI != -100 {
                        Image(systemName: "wifi")
                            .foregroundColor(.green)
                    }
                }
                Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 2) {
                    GridRow {
                        Text("BSSID:")
                            .foregroundColor(.secondary)
                        Text(shortBSSID(scanner.currentBSSID))
                            .textSelection(.enabled)
                            .help(scanner.currentBSSID)
                    }
                    GridRow {
                        Text("Channel:")
                            .foregroundColor(.secondary)
                        Text("\(scanner.currentChannel)")
                    }
                    GridRow {
                        Text("Tx Rate:")
                            .foregroundColor(.secondary)
                        Text("\(String(format: "%.0f", scanner.currentTxRate)) Mbps")
                    }
                    GridRow {
                        Text("Signal:")
                            .foregroundColor(.secondary)
                        Text(signalQualityText)
                            .foregroundColor(signalQualityColor)
                    }
                }
                .font(.caption)
            }

            Spacer()
        }
    }

    private func shortBSSID(_ bssid: String) -> String {
        let parts = bssid.split(separator: ":")
        guard parts.count >= 2 else { return bssid }
        return "\(parts[parts.count - 2]):\(parts[parts.count - 1])"
    }

    private var signalQualityText: String {
        switch scanner.currentRSSI {
        case -50...0: return "Excellent (\(scanner.currentRSSI) dBm)"
        case -60...(-51): return "Good (\(scanner.currentRSSI) dBm)"
        case -70...(-61): return "Fair (\(scanner.currentRSSI) dBm)"
        case -80...(-71): return "Weak (\(scanner.currentRSSI) dBm)"
        default: return "Very Weak (\(scanner.currentRSSI) dBm)"
        }
    }

    private var signalQualityColor: Color {
        switch scanner.currentRSSI {
        case -50...0: return .green
        case -60...(-51): return .blue
        case -70...(-61): return .yellow
        case -80...(-71): return .orange
        default: return .red
        }
    }
}

struct NetworkListView: View {
    @ObservedObject var scanner: WiFiScanner

    var body: some View {
        if let error = scanner.scanError {
            VStack {
                Spacer()
                Image(systemName: "exclamationmark.triangle")
                    .font(.largeTitle)
                    .foregroundColor(.orange)
                Text(error)
                    .foregroundColor(.secondary)
                Button("Retry Scan") { scanner.scan() }
                Spacer()
            }
        } else if scanner.networks.isEmpty && !scanner.isScanning {
            VStack {
                Spacer()
                Text("No networks found. Click Scan to search.")
                    .foregroundColor(.secondary)
                Spacer()
            }
        } else {
            List(scanner.networks) { network in
                NetworkRow(network: network, isConnected: network.bssid == scanner.currentBSSID)
            }
        }
    }
}

struct MeshListView: View {
    @ObservedObject var scanner: WiFiScanner

    var body: some View {
        if !scanner.locationAuthorized {
            VStack(spacing: 12) {
                Spacer()
                Image(systemName: "wifi.router")
                    .font(.system(size: 48))
                    .foregroundColor(.secondary)
                Text("Mesh View requires Location Services")
                    .font(.headline)
                    .foregroundColor(.secondary)
                Text("Without Location access, macOS hides network names.\nThe app can't tell which access points belong to your mesh\nvs. your neighbors' networks.")
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                Button("Open Location Settings") {
                    scanner.openLocationSettings()
                }
                Spacer()
            }
        } else if scanner.meshGroups.isEmpty && !scanner.isScanning {
            VStack {
                Spacer()
                Text("No networks found. Click Scan to search.")
                    .foregroundColor(.secondary)
                Spacer()
            }
        } else {
            List(scanner.meshGroups) { group in
                MeshGroupView(group: group, connectedBSSID: scanner.currentBSSID)
            }
        }
    }
}

struct BottomToolbar: View {
    @ObservedObject var scanner: WiFiScanner

    var body: some View {
        HStack {
            Text("\(scanner.networks.count) networks")
                .font(.caption)
                .foregroundColor(.secondary)

            if !scanner.locationAuthorized {
                Image(systemName: "location.slash")
                    .font(.caption)
                    .foregroundColor(.orange)
                Text("Names hidden")
                    .font(.caption)
                    .foregroundColor(.orange)
            }

            if scanner.isScanning {
                ProgressView()
                    .scaleEffect(0.6)
                Text("Scanning...")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            Spacer()

            Toggle("Auto-refresh", isOn: Binding(
                get: { scanner.autoRefresh },
                set: { on in
                    if on { scanner.startAutoRefresh() }
                    else { scanner.stopAutoRefresh() }
                }
            ))
            .toggleStyle(.switch)
            .font(.caption)

            Button {
                scanner.scan()
            } label: {
                Label("Scan", systemImage: "arrow.clockwise")
            }
            .disabled(scanner.isScanning)
            .keyboardShortcut("r", modifiers: .command)
        }
        .padding(.horizontal)
        .padding(.vertical, 8)
    }
}
