# WiFi Surveyor

A macOS app that helps you find the best spots for your mesh Wi-Fi nodes — so every room in your home gets a strong, reliable signal.

<!-- Drop screenshots into a screenshots/ folder and uncomment:
![Survey screen](screenshots/survey.png)
-->

## The Problem

Mesh Wi-Fi systems promise whole-home coverage, but where you place each node matters enormously. Put a node too close to the router and it's wasted. Too far and it can't maintain a reliable backhaul connection. Most people guess — and end up with dead zones in the rooms that matter most.

## How It Works

WiFi Surveyor turns your MacBook into a signal measurement tool. Walk through your home, tap each room on the survey grid, and the app records exactly what your Mac sees: signal strength, noise floor, which access point you're connected to, and every mesh radio in range.

Once you've surveyed enough rooms, switch to the **Coverage** tab to see a color-coded heatmap showing how well each mesh node reaches each room — making it obvious where coverage is strong, where it drops off, and which node is doing the heavy lifting.

### Survey

The survey screen shows a grid of common room names. Tap a room to record a 3-second signal snapshot. Each room lights up with a color showing signal quality — green for strong, red for dead zones. Hover any recorded point to see the full technical details (RSSI, SNR, channel, Tx rate, connected BSSID, mesh radios).

<!-- ![Survey grid](screenshots/survey.png) -->

### Coverage Heatmap

After surveying at least 3 rooms, the Coverage tab shows a **room × node** grid. Each cell is the signal strength (in dBm) that a specific mesh node delivered to a specific room. Connected nodes are outlined. You can copy the entire table to your clipboard for sharing or pasting into a spreadsheet.

<!-- ![Coverage heatmap](screenshots/coverage.png) -->

### Networks & Mesh View

The Networks tab lists every Wi-Fi network your Mac can see — sorted by signal strength with band, channel, and security info. The Mesh View groups access points by network name so you can see all the radios in your mesh system at a glance.

<!-- ![Networks list](screenshots/networks.png) -->

## Workflow

1. **Unplug all mesh nodes** — leave only the main router powered on
2. **Survey** — walk to each room and tap to record signal from just the router
3. **Review** — open the Coverage tab to see where signal is strong, weak, or gone
4. **Place nodes** — put mesh nodes in rooms that have a usable router signal but are adjacent to weak/dead areas
5. **Re-survey** — plug the mesh back in and survey again to verify coverage improved

## Requirements

- macOS 14+
- Location Services permission (macOS requires this to reveal Wi-Fi network names)

## Build & Run

```bash
bash build.sh
open "build/WiFi Surveyor.app"
```

> **Note:** The first time you launch, macOS will ask for Location Services permission. Without it, network names appear as "hidden" — signal data still works, but the app can't identify which access points belong to your mesh.
