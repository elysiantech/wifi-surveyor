import Foundation

struct PlacementAnalysis {
    let surveyPoints: [SurveyPoint]

    func buildHeatmap() -> NodeHeatmap {
        guard let meshSSID = surveyPoints.first?.connectedSSID else {
            return NodeHeatmap(nodes: [], rooms: [], cells: [], connectedNode: [:])
        }

        // Collect all unique BSSIDs for the mesh SSID
        var nodeMap: [String: (band: String, channel: Int)] = [:]
        for point in surveyPoints {
            for net in point.networks where net.ssid == meshSSID {
                if nodeMap[net.bssid] == nil {
                    nodeMap[net.bssid] = (band: net.band, channel: net.channel)
                }
            }
        }

        let nodes = nodeMap.map { NodeInfo(bssid: $0.key, band: $0.value.band, channel: $0.value.channel) }
            .sorted { $0.bssid < $1.bssid }

        let rooms = surveyPoints.map { $0.label }

        // Build room × node matrix
        var cells: [[HeatmapCell]] = []
        var connectedNode: [String: String] = [:]

        for point in surveyPoints {
            connectedNode[point.label] = point.connectedBSSID
            var row: [HeatmapCell] = []
            let networksByBSSID = Dictionary(point.networks.filter { $0.ssid == meshSSID }.map { ($0.bssid, $0) }, uniquingKeysWith: { a, _ in a })
            for node in nodes {
                let rssi = networksByBSSID[node.bssid]?.rssi
                row.append(HeatmapCell(rssi: rssi))
            }
            cells.append(row)
        }

        return NodeHeatmap(nodes: nodes, rooms: rooms, cells: cells, connectedNode: connectedNode)
    }
}

// MARK: - Heatmap Types

struct NodeInfo: Identifiable {
    let bssid: String
    let band: String
    let channel: Int
    var id: String { bssid }
    var shortLabel: String { "\(bandShort) Ch\(channel)" }

    private var bandShort: String {
        switch band {
        case "2.4 GHz": return "2.4G"
        case "5 GHz": return "5G"
        case "6 GHz": return "6G"
        default: return "?"
        }
    }
}

struct HeatmapCell {
    let rssi: Int?
}

struct NodeHeatmap {
    let nodes: [NodeInfo]
    let rooms: [String]
    let cells: [[HeatmapCell]]           // [room index][node index]
    let connectedNode: [String: String]   // room label → BSSID connected at that room
}
