import SwiftUI
import AppKit

// MARK: - Room Data

struct RoomCategory: Identifiable {
    let id = UUID()
    let name: String
    let rooms: [String]
}

private let roomCategories: [RoomCategory] = [
    RoomCategory(name: "Living Spaces", rooms: [
        "Living Room", "Family Room", "Dining Room", "Kitchen", "Office",
    ]),
    RoomCategory(name: "Bedrooms", rooms: [
        "Master", "Bedroom 2", "Bedroom 3", "Bedroom 4",
    ]),
    RoomCategory(name: "Bathrooms", rooms: [
        "Bathroom 1", "Bathroom 2", "Bathroom 3", "Bathroom 4",
    ]),
    RoomCategory(name: "Other", rooms: [
        "Hallway", "Stairway", "Laundry", "Garage", "Basement",
        "Attic", "Patio / Deck", "Front Yard", "Backyard",
    ]),
]

// MARK: - SurveyView

struct SurveyView: View {
    @ObservedObject var scanner: WiFiScanner
    @State private var showExport = false
    @State private var exportText = ""
    @State private var recordingRoom: String? = nil
    @State private var showCustomField = false
    @State private var customRoomName = ""

    private var recordedRoomRSSI: [String: Int] {
        Dictionary(uniqueKeysWithValues: scanner.surveyPoints.map { ($0.label, $0.rssi) })
    }

    var body: some View {
        VStack(spacing: 0) {
            // Room grid
            HStack(alignment: .top, spacing: 16) {
                ForEach(roomCategories) { category in
                    VStack(alignment: .leading, spacing: 6) {
                        Text(category.name)
                            .font(.caption)
                            .fontWeight(.bold)
                            .foregroundColor(.secondary)
                            .textCase(.uppercase)

                        ForEach(category.rooms, id: \.self) { room in
                            roomButton(room)
                        }

                        if category.name == "Other" {
                            if showCustomField {
                                HStack(spacing: 4) {
                                    TextField("Room name", text: $customRoomName)
                                        .textFieldStyle(.roundedBorder)
                                        .font(.caption)
                                        .onSubmit { recordCustomRoom() }
                                    Button {
                                        recordCustomRoom()
                                    } label: {
                                        Image(systemName: "arrow.right.circle.fill")
                                    }
                                    .buttonStyle(.plain)
                                    .disabled(customRoomName.isEmpty || recordingRoom != nil)
                                }
                            } else {
                                Button {
                                    showCustomField = true
                                } label: {
                                    HStack(spacing: 4) {
                                        Image(systemName: "plus.circle")
                                            .font(.caption)
                                        Text("Custom")
                                            .font(.caption)
                                    }
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(.vertical, 4)
                                    .padding(.horizontal, 8)
                                    .background(Color.gray.opacity(0.1))
                                    .cornerRadius(6)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .padding()

            Divider()

            if scanner.surveyPoints.isEmpty {
                HStack(spacing: 6) {
                    Image(systemName: "arrow.up")
                        .foregroundColor(.secondary)
                    Text("Tap a room above to record a survey point")
                        .font(.callout)
                        .foregroundColor(.secondary)
                }
                .padding()
            } else {
                // Results table
                List {
                    ForEach(scanner.surveyPoints) { point in
                        SurveyPointRow(point: point)
                    }
                }

                // Summary bar
                HStack {
                    Text("\(scanner.surveyPoints.count) points recorded")
                        .font(.caption)
                        .foregroundColor(.secondary)

                    if let best = scanner.surveyPoints.max(by: { $0.rssi < $1.rssi }) {
                        Text("Best: \(best.label) (\(best.rssi) dBm)")
                            .font(.caption)
                            .foregroundColor(.green)
                    }
                    if let worst = scanner.surveyPoints.min(by: { $0.rssi < $1.rssi }) {
                        Text("Worst: \(worst.label) (\(worst.rssi) dBm)")
                            .font(.caption)
                            .foregroundColor(.red)
                    }

                    Spacer()

                    Button(role: .destructive) {
                        scanner.clearSurvey()
                    } label: {
                        Label("Clear", systemImage: "trash")
                            .font(.caption)
                    }

                    Button {
                        exportText = scanner.exportSurvey()
                        showExport = true
                    } label: {
                        Label("Export", systemImage: "square.and.arrow.up")
                            .font(.caption)
                    }
                }
                .padding(.horizontal)
                .padding(.vertical, 8)
            }
        }
        .sheet(isPresented: $showExport) {
            ExportSheet(json: exportText, isPresented: $showExport)
        }
    }

    @ViewBuilder
    private func roomButton(_ name: String) -> some View {
        let rssi = recordedRoomRSSI[name]
        let isRecording = recordingRoom == name

        Button {
            recordRoom(name)
        } label: {
            HStack(spacing: 6) {
                if isRecording {
                    ProgressView()
                        .scaleEffect(0.6)
                        .frame(width: 16, height: 16)
                } else if let rssi {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundColor(.white)
                    Spacer()
                    Text("\(rssi) dBm")
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundColor(.white.opacity(0.9))
                }
                Text(name)
                    .lineLimit(1)
            }
            .font(.system(size: 13))
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 6)
            .padding(.horizontal, 10)
            .background(rssi.map { rssiColor($0) } ?? Color.gray.opacity(0.1))
            .foregroundColor(rssi != nil ? .white : .primary)
            .cornerRadius(6)
        }
        .buttonStyle(.plain)
        .disabled(recordingRoom != nil)
    }

    private func rssiColor(_ rssi: Int) -> Color {
        switch rssi {
        case -50...0: return .green
        case -60...(-51): return Color(red: 0.6, green: 0.8, blue: 0.0)
        case -70...(-61): return .yellow
        case -80...(-71): return .orange
        default: return .red
        }
    }

    private func recordRoom(_ name: String) {
        guard recordingRoom == nil else { return }
        recordingRoom = name

        scanner.scan()
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
            scanner.recordSurveyPoint(label: name)
            recordingRoom = nil
        }
    }

    private func recordCustomRoom() {
        let name = customRoomName.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty, recordingRoom == nil else { return }
        customRoomName = ""
        showCustomField = false
        recordRoom(name)
    }
}

struct SurveyPointRow: View {
    let point: SurveyPoint

    var body: some View {
        HStack(spacing: 10) {
            Circle()
                .fill(rssiColor(point.rssi))
                .frame(width: 10, height: 10)

            Text(point.label)
                .fontWeight(.medium)

            Spacer()

            Text(point.timestamp, style: .time)
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .padding(.vertical, 2)
        .help(tooltipText)
    }

    private var tooltipText: String {
        let snr = point.rssi - point.noise
        let meshNodes = point.networks.filter { $0.ssid == point.connectedSSID }
        var lines = [
            "\(point.rssi) dBm · SNR \(snr) dB",
            "Ch \(point.channel) · \(String(format: "%.0f", point.txRate)) Mbps",
            "BSSID: \(point.connectedBSSID)",
        ]
        if meshNodes.count > 1 {
            let nodeStrs = meshNodes.sorted(by: { $0.rssi > $1.rssi }).map {
                "\($0.band) \($0.rssi) dBm\($0.bssid == point.connectedBSSID ? " ✓" : "")"
            }
            lines.append("Mesh: " + nodeStrs.joined(separator: ", "))
        }
        return lines.joined(separator: "\n")
    }

    private func rssiColor(_ rssi: Int) -> Color {
        switch rssi {
        case -50...0: return .green
        case -60...(-51): return Color(red: 0.6, green: 0.8, blue: 0.0)
        case -70...(-61): return .yellow
        case -80...(-71): return .orange
        default: return .red
        }
    }
}

struct ExportSheet: View {
    let json: String
    @Binding var isPresented: Bool

    var body: some View {
        VStack(spacing: 12) {
            HStack {
                Text("Survey Data (JSON)")
                    .font(.headline)
                Spacer()
                Button("Done") { isPresented = false }
            }
            ScrollView {
                Text(json)
                    .font(.system(.caption, design: .monospaced))
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            HStack {
                Button("Copy to Clipboard") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(json, forType: .string)
                }
                Button("Save to File") {
                    let panel = NSSavePanel()
                    panel.nameFieldStringValue = "wifi_survey.json"
                    panel.allowedContentTypes = [.json]
                    if panel.runModal() == .OK, let url = panel.url {
                        try? json.write(to: url, atomically: true, encoding: .utf8)
                    }
                }
            }
        }
        .padding()
        .frame(minWidth: 600, minHeight: 400)
    }
}
