@preconcurrency import CoreWLAN
import CoreLocation
import Combine
import AppKit
import Foundation

@MainActor
final class WiFiScanner: NSObject, ObservableObject {
    @Published var networks: [WiFiNetwork] = []
    @Published var meshGroups: [MeshGroup] = []
    @Published var currentSSID: String = "—"
    @Published var currentBSSID: String = "—"
    @Published var currentRSSI: Int = -100
    @Published var currentNoise: Int = -100
    @Published var currentChannel: Int = 0
    @Published var currentTxRate: Double = 0
    @Published var isScanning = false
    @Published var locationAuthorized = false
    @Published var locationStatus: String = "Checking..."
    @Published var scanError: String?
    @Published var surveyPoints: [SurveyPoint] = []
    @Published var autoRefresh = false
    @Published var hasDataWithoutNames = false

    private let wifiClient = CWWiFiClient.shared()
    private let locationManager = CLLocationManager()
    private var refreshTimer: Timer?

    var interface: CWInterface? {
        wifiClient.interface()
    }

    override init() {
        super.init()
        locationManager.delegate = self
        // Delay the authorization request slightly so the app window is visible first
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
            self?.requestLocationPermission()
        }
    }

    func requestLocationPermission() {
        let status = locationManager.authorizationStatus
        switch status {
        case .authorizedAlways:
            locationAuthorized = true
            locationStatus = "Authorized (Always)"
        case .authorized:
            locationAuthorized = true
            locationStatus = "Authorized"
        case .notDetermined:
            locationAuthorized = false
            locationStatus = "Not yet granted — requesting permission..."
            // On macOS, requestWhenInUseAuthorization is more commonly supported
            if #available(macOS 11.0, *) {
                locationManager.requestWhenInUseAuthorization()
            }
            locationManager.requestAlwaysAuthorization()
        case .denied:
            locationAuthorized = false
            locationStatus = "Denied"
        case .restricted:
            locationAuthorized = false
            locationStatus = "Restricted by system policy"
        @unknown default:
            locationAuthorized = false
            locationStatus = "Unknown"
        }
    }

    func openLocationSettings() {
        // Opens System Settings > Privacy & Security > Location Services
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_LocationServices") {
            NSWorkspace.shared.open(url)
        }
    }

    func updateCurrentConnection() {
        guard let iface = interface else { return }
        let ssid = iface.ssid()
        let bssid = iface.bssid()

        currentSSID = ssid ?? (iface.rssiValue() != 0 ? "Connected (name hidden — grant Location access)" : "Not connected")
        currentBSSID = bssid ?? (iface.rssiValue() != 0 ? "Hidden — grant Location access" : "—")
        currentRSSI = iface.rssiValue()
        currentNoise = iface.noiseMeasurement()
        currentChannel = iface.wlanChannel()?.channelNumber ?? 0
        currentTxRate = iface.transmitRate()

        // Track whether we have signal but no names
        if ssid == nil && iface.rssiValue() != 0 {
            hasDataWithoutNames = true
        } else if ssid != nil {
            hasDataWithoutNames = false
        }
    }

    func scan() {
        guard let iface = interface else {
            scanError = "No Wi-Fi interface found"
            return
        }

        isScanning = true
        scanError = nil
        updateCurrentConnection()

        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            do {
                let results = try iface.scanForNetworks(withSSID: nil)
                var networkIndex = 1
                let wifiNetworks = results.map { net -> WiFiNetwork in
                    let channelBand: WiFiNetwork.Band
                    if let ch = net.wlanChannel {
                        switch ch.channelBand {
                        case .band2GHz: channelBand = .twoGHz
                        case .band5GHz: channelBand = .fiveGHz
                        case .band6GHz: channelBand = .sixGHz
                        @unknown default: channelBand = .unknown
                        }
                    } else {
                        channelBand = .unknown
                    }

                    var securityStr = "Open"
                    if net.supportsSecurity(.wpa3Personal) || net.supportsSecurity(.wpa3Enterprise) {
                        securityStr = "WPA3"
                    } else if net.supportsSecurity(.wpa2Personal) || net.supportsSecurity(.wpa2Enterprise) {
                        securityStr = "WPA2"
                    } else if net.supportsSecurity(.wpaPersonal) || net.supportsSecurity(.wpaEnterprise) {
                        securityStr = "WPA"
                    } else if net.supportsSecurity(.dynamicWEP) {
                        securityStr = "WEP"
                    }

                    let ssid = net.ssid
                    let bssid = net.bssid

                    // When SSID/BSSID are redacted, create a distinguishable label
                    let displaySSID: String
                    let displayBSSID: String
                    if ssid == nil && bssid == nil {
                        displaySSID = "Network #\(networkIndex) (name hidden)"
                        displayBSSID = "Hidden (Ch \(net.wlanChannel?.channelNumber ?? 0), \(channelBand.rawValue))"
                        networkIndex += 1
                    } else {
                        displaySSID = ssid ?? "<Hidden SSID>"
                        displayBSSID = bssid ?? "Unknown"
                    }

                    return WiFiNetwork(
                        id: bssid ?? "net-\(networkIndex - 1)-\(net.wlanChannel?.channelNumber ?? 0)-\(net.rssiValue)",
                        ssid: displaySSID,
                        bssid: displayBSSID,
                        rssi: net.rssiValue,
                        noise: net.noiseMeasurement,
                        channel: net.wlanChannel?.channelNumber ?? 0,
                        band: channelBand,
                        security: securityStr
                    )
                }.sorted { $0.rssi > $1.rssi }

                // Only group into mesh when we have real SSIDs
                let hasRealSSIDs = wifiNetworks.contains { !$0.ssid.contains("hidden") && !$0.ssid.contains("Hidden") && !$0.ssid.contains("Network #") }
                let meshGroups: [MeshGroup]
                if hasRealSSIDs {
                    var groups: [String: [WiFiNetwork]] = [:]
                    for net in wifiNetworks {
                        // Don't group redacted names together
                        if net.ssid.contains("Network #") || net.ssid.contains("hidden") {
                            groups[net.id, default: []].append(net)
                        } else {
                            groups[net.ssid, default: []].append(net)
                        }
                    }
                    meshGroups = groups.map { MeshGroup(ssid: $0.key, nodes: $0.value) }
                        .sorted { $0.bestSignal > $1.bestSignal }
                } else {
                    meshGroups = []
                }

                DispatchQueue.main.async {
                    self?.networks = wifiNetworks
                    self?.meshGroups = meshGroups
                    self?.isScanning = false
                }
            } catch {
                DispatchQueue.main.async {
                    self?.scanError = error.localizedDescription
                    self?.isScanning = false
                }
            }
        }
    }

    func startAutoRefresh(interval: TimeInterval = 3.0) {
        autoRefresh = true
        scan()
        refreshTimer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.scan()
            }
        }
    }

    func stopAutoRefresh() {
        autoRefresh = false
        refreshTimer?.invalidate()
        refreshTimer = nil
    }

    func recordSurveyPoint(label: String) {
        updateCurrentConnection()

        let scannedNetworks = networks.map {
            SurveyPoint.ScannedNetwork(
                ssid: $0.ssid,
                bssid: $0.bssid,
                rssi: $0.rssi,
                noise: $0.noise,
                channel: $0.channel,
                band: $0.band.rawValue
            )
        }

        let point = SurveyPoint(
            id: UUID(),
            timestamp: Date(),
            label: label,
            connectedBSSID: currentBSSID,
            connectedSSID: currentSSID,
            rssi: currentRSSI,
            noise: currentNoise,
            channel: currentChannel,
            txRate: currentTxRate,
            networks: scannedNetworks
        )
        surveyPoints.append(point)
    }

    func exportSurvey() -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(surveyPoints),
              let json = String(data: data, encoding: .utf8) else {
            return "Export failed"
        }
        return json
    }

    func clearSurvey() {
        surveyPoints.removeAll()
    }
}

extension WiFiScanner: CLLocationManagerDelegate {
    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        Task { @MainActor in
            requestLocationPermission()
            // Re-scan after permission changes
            if locationAuthorized {
                scan()
            }
        }
    }
}
