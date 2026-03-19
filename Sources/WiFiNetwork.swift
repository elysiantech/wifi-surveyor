import Foundation

struct WiFiNetwork: Identifiable, Hashable {
    let id: String  // BSSID or unique key
    let ssid: String
    let bssid: String
    let rssi: Int
    let noise: Int
    let channel: Int
    let band: Band
    let security: String

    enum Band: String, Hashable {
        case twoGHz = "2.4 GHz"
        case fiveGHz = "5 GHz"
        case sixGHz = "6 GHz"
        case unknown = "Unknown"

        var shortLabel: String {
            switch self {
            case .twoGHz: return "2.4G"
            case .fiveGHz: return "5G"
            case .sixGHz: return "6G"
            case .unknown: return "?"
            }
        }
    }

    var snr: Int { rssi - noise }

    var signalQuality: SignalQuality {
        switch rssi {
        case -50...0: return .excellent
        case -60...(-51): return .good
        case -70...(-61): return .fair
        case -80...(-71): return .weak
        default: return .unusable
        }
    }

    enum SignalQuality: String, CaseIterable {
        case excellent = "Excellent"
        case good = "Good"
        case fair = "Fair"
        case weak = "Weak"
        case unusable = "Unusable"
    }
}

struct MeshGroup: Identifiable {
    let ssid: String
    var nodes: [WiFiNetwork]
    var id: String { ssid }

    var bestSignal: Int { nodes.map(\.rssi).max() ?? -100 }
    var nodeCount: Int { nodes.count }

    var fiveGHzNodes: [WiFiNetwork] { nodes.filter { $0.band == .fiveGHz } }
    var twoGHzNodes: [WiFiNetwork] { nodes.filter { $0.band == .twoGHz } }
}

struct SurveyPoint: Identifiable, Codable {
    let id: UUID
    let timestamp: Date
    let label: String
    let connectedBSSID: String
    let connectedSSID: String
    let rssi: Int
    let noise: Int
    let channel: Int
    let txRate: Double
    var networks: [ScannedNetwork]

    struct ScannedNetwork: Codable, Identifiable {
        let ssid: String
        let bssid: String
        let rssi: Int
        let noise: Int
        let channel: Int
        let band: String
        var id: String { bssid }
    }
}
