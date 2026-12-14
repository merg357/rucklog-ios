import Foundation
import CoreLocation
import UserNotifications

/// RuckTracker — iOS counterpart of the Android RuckService for RuckLog
/// (active-ruck GPS recorder). The recording contract is mirrored exactly
/// from RuckService.java:
///  - recording runs ONLY while a ruck is in progress, started by an
///    explicit in-app tap and stopped by Finish/Discard; location is
///    never collected at any other time,
///  - distance is a haversine sum over accepted fixes; fixes with
///    accuracy worse than 50 m are rejected; segments implying > 12 m/s
///    are GPS jumps (position adopted, distance not counted),
///  - elevation gain uses the 3 m threshold accumulator,
///  - track segments {t: elapsed ms, d: cumulative meters, a: altitude m}
///    are kept in memory + mirrored to UserDefaults on every fix, so a
///    relaunch resumes the ruck; on Finish (save) the completed ruck is
///    appended to the pending queue the page imports and acks, and a
///    ruck under 80 m (~0.05 mi) is not saved. Track points are NOT part
///    of the saved record — totals + the segment series only.
/// iOS has no Android-style foreground service: while a ruck records the
/// tracker requests continuous updates with background location updates
/// enabled, shows the background location indicator, and posts a local
/// notification at start so the recording state is visible.
final class RuckTracker: NSObject, CLLocationManagerDelegate {
    private static let maxAccuracyM = 50.0
    private static let maxPlausibleMS = 12.0
    private static let elevThresholdM = 3.0
    private static let minSaveMeters = 80.0

    /// Called on the main queue whenever any JS-visible state changes.
    var onChange: (() -> Void)?
    /// Called when a pending start resolves its permission outcome
    /// (mirrors the Android shell's window.__onRuckPerm push).
    var onPermResult: ((Bool) -> Void)?

    private let manager = CLLocationManager()
    private let defaults = UserDefaults.standard

    // live state (mirrored to UserDefaults, keys prefixed ruckstate.)
    private var active = false
    private var startedAt: Int64 = 0
    private var distM = 0.0
    private var elevGainM = 0.0
    private var lastLat = 0.0, lastLon = 0.0, lastAlt = 0.0
    private var lastFixTime: Int64 = 0
    private var refAlt = Double.nan
    private var hasAlt = false
    private var fixes = 0
    private var rejected = 0
    private var lastSpeedMph = -1.0
    private var lastAccM = -1.0
    private var packLb = 0.0, bodyLb = 0.0, eta = 1.0
    private var terrain = "road"
    private var crew = ""
    private var segments: [[String: Any]] = []
    private var lastSegElapsed: Int64 = -10000
    private var lastSegDist = -100.0

    private var pendingParams: [String: Any]?

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBest
        manager.distanceFilter = 2
        manager.activityType = .fitness
        manager.allowsBackgroundLocationUpdates = true
        manager.pausesLocationUpdatesAutomatically = false
        manager.showsBackgroundLocationIndicator = true
        restore()
        // Sticky-restart equivalent: a relaunch while a ruck is active
        // resumes recording (the Android service resumes via START_STICKY).
        if active && hasPermission() {
            manager.startUpdatingLocation()
        }
    }

    // ---------------- permissions ----------------

    func hasPermission() -> Bool {
        let s = manager.authorizationStatus
        return s == .authorizedWhenInUse || s == .authorizedAlways
    }

    func permState() -> String { hasPermission() ? "granted" : "unknown" }

    // ---------------- start / stop (RuckService actions) ----------------

    func startRuck(json: String) {
        if let data = json.data(using: .utf8),
           let p = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            startRuck(params: p)
        } else {
            startRuck(params: [:])
        }
    }

    func startRuck(params: [String: Any]) {
        guard hasPermission() else {
            pendingParams = params
            let s = manager.authorizationStatus
            if s == .notDetermined {
                manager.requestWhenInUseAuthorization()
            } else {
                pendingParams = nil
                onPermResult?(false)
            }
            return
        }
        beginRuck(params: params)
        onPermResult?(true)
    }

    private func beginRuck(params: [String: Any]) {
        if !active {
            active = true
            startedAt = RuckTracker.nowMS()
            distM = 0; elevGainM = 0; fixes = 0; rejected = 0
            lastFixTime = 0; lastSpeedMph = -1; lastAccM = -1
            refAlt = .nan; hasAlt = false
            packLb = (params["packLb"] as? NSNumber)?.doubleValue ?? 0
            bodyLb = (params["bodyLb"] as? NSNumber)?.doubleValue ?? 0
            eta = (params["eta"] as? NSNumber)?.doubleValue ?? 1.0
            terrain = params["terrain"] as? String ?? "road"
            crew = params["crew"] as? String ?? ""
            segments = []
            lastSegElapsed = -10000; lastSegDist = -100
            persist()
        }
        manager.startUpdatingLocation()
        postRecordingNotification()
        onChange?()
    }

    func stopRuck(save: Bool) {
        finishRuck(save: save)
    }

    private func finishRuck(save: Bool) {
        let end = lastFixTime > 0 ? lastFixTime : RuckTracker.nowMS()
        if save && active && startedAt > 0 && distM >= RuckTracker.minSaveMeters {
            let o: [String: Any] = [
                "id": "n\(startedAt)",
                "start": startedAt,
                "end": max(end, startedAt),
                "distM": (distM * 10).rounded() / 10,
                "elevGainM": (elevGainM * 10).rounded() / 10,
                "packLb": packLb,
                "bodyLb": bodyLb,
                "eta": eta,
                "terrain": terrain,
                "crew": crew,
                "fixes": fixes,
                "segments": segments
            ]
            appendPending(o)
        }
        active = false
        startedAt = 0
        persist()
        manager.stopUpdatingLocation()
        UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: ["ruck.recording"])
        onChange?()
    }

    private func postRecordingNotification() {
        let content = UNMutableNotificationContent()
        content.title = "RuckLog — ruck in progress"
        content.body = "Recording your ruck. Finish or discard in the app to stop."
        let req = UNNotificationRequest(identifier: "ruck.recording", content: content, trigger: nil)
        UNUserNotificationCenter.current().add(req, withCompletionHandler: nil)
    }

    // ---------------- location fixes ----------------

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        if let p = pendingParams {
            if hasPermission() {
                pendingParams = nil
                beginRuck(params: p)
                onPermResult?(true)
            } else if manager.authorizationStatus != .notDetermined {
                pendingParams = nil
                onPermResult?(false)
            }
        }
        onChange?()
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        for loc in locations { process(loc) }
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {}

    private func process(_ loc: CLLocation) {
        guard active else { return }
        let t = loc.timestamp.timeIntervalSince1970 > 0
            ? Int64(loc.timestamp.timeIntervalSince1970 * 1000) : RuckTracker.nowMS()
        if loc.horizontalAccuracy < 0 || loc.horizontalAccuracy > RuckTracker.maxAccuracyM {
            rejected += 1
            return
        }
        lastAccM = loc.horizontalAccuracy

        let lat = loc.coordinate.latitude, lon = loc.coordinate.longitude
        var segDist = 0.0
        var jump = false
        if lastFixTime > 0 {
            segDist = RuckTracker.haversine(lastLat, lastLon, lat, lon)
            let dt = Double(t - lastFixTime) / 1000.0
            if dt > 0 && segDist / dt > RuckTracker.maxPlausibleMS { jump = true }
        }
        var derived = 0.0
        if !jump && lastFixTime > 0 && t > lastFixTime {
            derived = segDist / (Double(t - lastFixTime) / 1000.0)
        }
        let speed = loc.speed >= 0 ? max(loc.speed, derived) : derived
        lastSpeedMph = speed * 2.23694

        if lastFixTime > 0 && !jump { distM += segDist }

        // Elevation gain: threshold accumulator on GPS altitude.
        if loc.verticalAccuracy >= 0 {
            let alt = loc.altitude
            if !hasAlt { refAlt = alt; hasAlt = true }
            else if alt - refAlt >= RuckTracker.elevThresholdM { elevGainM += (alt - refAlt); refAlt = alt }
            else if refAlt - alt >= RuckTracker.elevThresholdM { refAlt = alt }
            lastAlt = alt
        }

        fixes += 1
        lastLat = lat; lastLon = lon; lastFixTime = t

        // Segment series for the calorie integral (kept lean, as Android).
        let elapsed = t - startedAt
        if (elapsed - lastSegElapsed >= 5000 || distM - lastSegDist >= 10) && segments.count < 4000 {
            var s: [String: Any] = ["t": elapsed, "d": (distM * 10).rounded() / 10]
            if hasAlt { s["a"] = (lastAlt * 10).rounded() / 10 } else { s["a"] = NSNull() }
            segments.append(s)
            lastSegElapsed = elapsed; lastSegDist = distM
        }

        persist()
        onChange?()
    }

    // ---------------- state / pending rucks (RuckService shapes) ----------------

    func stateJSON() -> String {
        var o: [String: Any] = [
            "active": active,
            "startedAt": startedAt,
            "distM": (distM * 10).rounded() / 10,
            "elevGainM": (elevGainM * 10).rounded() / 10,
            "fixes": fixes,
            "rejected": rejected,
            "fixAgeMs": lastFixTime > 0 ? (RuckTracker.nowMS() - lastFixTime) : -1,
            "packLb": packLb,
            "bodyLb": bodyLb,
            "eta": eta,
            "terrain": terrain,
            "crew": crew
        ]
        if lastSpeedMph < 0 { o["speedMph"] = NSNull() } else { o["speedMph"] = (lastSpeedMph * 10).rounded() / 10 }
        if lastAccM < 0 { o["accM"] = NSNull() } else { o["accM"] = (lastAccM * 10).rounded() / 10 }
        return RuckTracker.jsonString(o)
            ?? "{\"active\":false,\"startedAt\":0,\"distM\":0,\"elevGainM\":0,\"fixes\":0,\"speedMph\":null,\"accM\":null,\"fixAgeMs\":-1}"
    }

    private func readPending() -> [[String: Any]] {
        guard let raw = defaults.string(forKey: "ruckstate.pendingRucks"),
              let data = raw.data(using: .utf8),
              let arr = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else { return [] }
        return arr
    }

    private func writePending(_ arr: [[String: Any]]) {
        if let s = RuckTracker.jsonString(arr) { defaults.set(s, forKey: "ruckstate.pendingRucks") }
    }

    private func appendPending(_ ruck: [String: Any]) {
        var arr = readPending()
        arr.append(ruck)
        writePending(arr)
    }

    func pendingJSON() -> String {
        return defaults.string(forKey: "ruckstate.pendingRucks") ?? "[]"
    }

    func ack(id: String) {
        writePending(readPending().filter { ($0["id"] as? String) != id })
    }

    // ---------------- persistence ----------------

    private func persist() {
        defaults.set(active, forKey: "ruckstate.active")
        defaults.set(startedAt, forKey: "ruckstate.startedAt")
        defaults.set(distM, forKey: "ruckstate.distM")
        defaults.set(elevGainM, forKey: "ruckstate.elevGainM")
        defaults.set(lastLat, forKey: "ruckstate.lastLat")
        defaults.set(lastLon, forKey: "ruckstate.lastLon")
        defaults.set(lastAlt, forKey: "ruckstate.lastAlt")
        defaults.set(lastFixTime, forKey: "ruckstate.lastFixTime")
        defaults.set(fixes, forKey: "ruckstate.fixes")
        defaults.set(rejected, forKey: "ruckstate.rejected")
        defaults.set(lastSpeedMph, forKey: "ruckstate.lastSpeedMph")
        defaults.set(lastAccM, forKey: "ruckstate.lastAccM")
        defaults.set(packLb, forKey: "ruckstate.packLb")
        defaults.set(bodyLb, forKey: "ruckstate.bodyLb")
        defaults.set(eta, forKey: "ruckstate.eta")
        defaults.set(terrain, forKey: "ruckstate.terrain")
        defaults.set(crew, forKey: "ruckstate.crew")
        defaults.set(hasAlt, forKey: "ruckstate.hasAlt")
        defaults.set(refAlt.isNaN ? 0 : refAlt, forKey: "ruckstate.refAlt")
        if let s = RuckTracker.jsonString(segments) { defaults.set(s, forKey: "ruckstate.segments") }
    }

    private func restore() {
        active = defaults.bool(forKey: "ruckstate.active")
        startedAt = Int64(defaults.integer(forKey: "ruckstate.startedAt"))
        distM = defaults.double(forKey: "ruckstate.distM")
        elevGainM = defaults.double(forKey: "ruckstate.elevGainM")
        lastLat = defaults.double(forKey: "ruckstate.lastLat")
        lastLon = defaults.double(forKey: "ruckstate.lastLon")
        lastAlt = defaults.double(forKey: "ruckstate.lastAlt")
        lastFixTime = Int64(defaults.integer(forKey: "ruckstate.lastFixTime"))
        fixes = defaults.integer(forKey: "ruckstate.fixes")
        rejected = defaults.integer(forKey: "ruckstate.rejected")
        lastSpeedMph = defaults.object(forKey: "ruckstate.lastSpeedMph") == nil ? -1 : defaults.double(forKey: "ruckstate.lastSpeedMph")
        lastAccM = defaults.object(forKey: "ruckstate.lastAccM") == nil ? -1 : defaults.double(forKey: "ruckstate.lastAccM")
        packLb = defaults.double(forKey: "ruckstate.packLb")
        bodyLb = defaults.double(forKey: "ruckstate.bodyLb")
        eta = defaults.object(forKey: "ruckstate.eta") == nil ? 1.0 : defaults.double(forKey: "ruckstate.eta")
        terrain = defaults.string(forKey: "ruckstate.terrain") ?? "road"
        crew = defaults.string(forKey: "ruckstate.crew") ?? ""
        hasAlt = defaults.bool(forKey: "ruckstate.hasAlt")
        if hasAlt { refAlt = defaults.double(forKey: "ruckstate.refAlt") }
        if let raw = defaults.string(forKey: "ruckstate.segments"),
           let data = raw.data(using: .utf8),
           let arr = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] {
            segments = arr
            if let last = arr.last {
                lastSegElapsed = (last["t"] as? NSNumber)?.int64Value ?? -10000
                lastSegDist = (last["d"] as? NSNumber)?.doubleValue ?? -100
            }
        }
    }

    // ---------------- helpers ----------------

    static func nowMS() -> Int64 { Int64(Date().timeIntervalSince1970 * 1000) }

    static func jsonString(_ obj: Any) -> String? {
        guard let data = try? JSONSerialization.data(withJSONObject: obj) else { return nil }
        return String(data: data, encoding: .utf8)
    }

    static func haversine(_ lat1: Double, _ lon1: Double, _ lat2: Double, _ lon2: Double) -> Double {
        let r = 6371000.0
        let dLat = (lat2 - lat1) * .pi / 180
        let dLon = (lon2 - lon1) * .pi / 180
        let a = sin(dLat / 2) * sin(dLat / 2)
            + cos(lat1 * .pi / 180) * cos(lat2 * .pi / 180) * sin(dLon / 2) * sin(dLon / 2)
        return 2 * r * asin(min(1, sqrt(a)))
    }
}
