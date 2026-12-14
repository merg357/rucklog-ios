import Foundation
import UIKit
import WebKit
import Capacitor
import StoreKit

/// RuckBridgePlugin — iOS counterpart of the Android shell's native
/// surface for RuckLog:
///  - `BillingBridge` (Play Billing) backed by StoreKit 2
///    `rucklog_pro_unlock` ($0.99 non-consumable), state pushed through
///    `window.__onBilling` as a JSON string in the Android shape
///    {"owned","status","price","debug"}; the core calls buy() /
///    restore() / refresh() with zero arguments, exactly as on Android.
///  - `AndroidBridge`: saveTextFile / saveBlob (share sheet — blob-anchor
///    downloads are intercepted by a document-start shim mirroring the
///    Android shell's BLOB_SHIM), setSubScreen (back-nav signal; cached
///    only — iOS has no system back to route), firstInstallTime (this
///    install's first-launch time in epoch ms, persisted in UserDefaults
///    on first launch — the surface the core's grandfathering check keys
///    off; a fresh iOS install postdates the 2026-12-05 flip cutoff, so
///    no grant is made, which is the correct semantics: iOS installs
///    never paid the Android paid-upfront price), openStore (own bundle
///    → in-app review prompt, the iOS equivalent of the Android review
///    gate's store hand-off; another Mergify bundle → App Store search).
///  - `RuckBridge` GPS recording backed by RuckTracker (CoreLocation),
///    mirroring RuckService.java: permState / startRuck(json) /
///    stopRuck(save) / getState / getPending / ack, with the permission
///    outcome pushed through `window.__onRuckPerm` as on Android.
/// The Android bridges are synchronous; Capacitor plugin calls are
/// async, so the document-start shim keeps native-pushed caches
/// (window.__ruckState, window.__pendingRucks, window.__hasLocPerm,
/// window.__ruckBillingState) and the synchronous JS getters read those
/// caches — the same pattern the fleet uses for billing / tracking.
/// Safe-area insets are pushed through `window.__setInsets`.
/// The core's promo-code entry is cut from the iOS copy (Jim's
/// 2026-12-02 ruling: promo-code entry never ships on iOS), so the
/// promo grant path has no writer on this platform.
@objc(RuckBridgePlugin)
public class RuckBridgePlugin: CAPPlugin, CAPBridgedPlugin {

    public let identifier = "RuckBridgePlugin"
    public let jsName = "RuckBridge"
    public let pluginMethods: [CAPPluginMethod] = [
        CAPPluginMethod(name: "billingBuy", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "billingRestore", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "billingRefresh", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "saveTextFile", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "saveBlob", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "openStore", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "ruckStart", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "ruckStop", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "ruckAck", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "ruckRefresh", returnType: CAPPluginReturnPromise)
    ]

    private static let shimJS = #"""
(function(){
  if (window.BillingBridge) return;
  function plugin(){ return window.Capacitor && window.Capacitor.Plugins && window.Capacitor.Plugins.RuckBridge; }
  function callNative(name, opts){ var p = plugin(); if (p && p[name]) { try { var r = p[name](opts || {}); if (r && r.catch) r.catch(function(){}); } catch(e){} } }
  window.__ruckBillingState = '';
  window.__ruckState = '{"active":false,"startedAt":0,"distM":0,"elevGainM":0,"fixes":0,"rejected":0,"speedMph":null,"accM":null,"fixAgeMs":-1}';
  window.__pendingRucks = '[]';
  window.__hasLocPerm = false;
  window.BillingBridge = {
    getState: function(){ callNative('billingRefresh', {}); return window.__ruckBillingState || ''; },
    refresh: function(){ callNative('billingRefresh', {}); },
    buy: function(){ callNative('billingBuy', {}); },
    restore: function(){ callNative('billingRestore', {}); }
  };
  window.AndroidBridge = {
    saveTextFile: function(name, content){ callNative('saveTextFile', {name: name || 'export.txt', content: content || ''}); },
    saveBlob: function(b64, name){ callNative('saveBlob', {base64: b64 || '', name: name || 'export.txt'}); },
    setSubScreen: function(sub){ window.__ruckSubScreen = !!sub; },
    firstInstallTime: function(){ return window.__fiTimeMs || 0; },
    openStore: function(pkg){ callNative('openStore', {pkg: pkg || ''}); }
  };
  window.RuckBridge = {
    permState: function(){ callNative('ruckRefresh', {}); return window.__hasLocPerm ? 'granted' : 'unknown'; },
    startRuck: function(json){ callNative('ruckStart', {json: json || '{}'}); },
    stopRuck: function(save){ callNative('ruckStop', {save: !!save}); },
    getState: function(){ callNative('ruckRefresh', {}); return window.__ruckState || '{}'; },
    getPending: function(){ callNative('ruckRefresh', {}); return window.__pendingRucks || '[]'; },
    ack: function(id){ try { var a = JSON.parse(window.__pendingRucks || '[]'); a = a.filter(function(r){ return r.id !== id; }); window.__pendingRucks = JSON.stringify(a); } catch(e){} callNative('ruckAck', {id: id || ''}); }
  };
  // Blob-download shim — mirrors the Android shell's BLOB_SHIM exactly:
  // intercept <a download> clicks on blob: URLs and hand the bytes to native.
  function blobToB64(blob, cb){ var r = new FileReader(); r.onload = function(){ cb((r.result || '').split(',')[1] || ''); }; r.readAsDataURL(blob); }
  document.addEventListener('click', function(e){
    var a = e.target && e.target.closest ? e.target.closest('a[download]') : null;
    if (!a) return;
    var href = a.getAttribute('href') || '';
    if (href.indexOf('blob:') === 0) {
      e.preventDefault();
      fetch(href).then(function(r){ return r.blob(); }).then(function(b){
        blobToB64(b, function(b64){ try { window.AndroidBridge.saveBlob(b64, a.getAttribute('download') || 'export.txt'); } catch(x){} });
      }).catch(function(){});
    }
  }, true);
  // Safe-area insets -> the page's __setInsets transport (Android parity).
  function probeInsets(){ try {
    var d = document.createElement('div');
    d.style.cssText = 'position:fixed;top:0;left:0;width:0;visibility:hidden;padding-top:env(safe-area-inset-top,0px);padding-bottom:env(safe-area-inset-bottom,0px)';
    (document.documentElement || document.body).appendChild(d);
    var cs = getComputedStyle(d);
    var t = parseFloat(cs.paddingTop) || 0, b = parseFloat(cs.paddingBottom) || 0;
    d.remove();
    if (window.__setInsets) window.__setInsets(Math.round(t), Math.round(b));
  } catch(e){} }
  document.addEventListener('DOMContentLoaded', function(){ probeInsets(); setTimeout(probeInsets, 600); });
  window.addEventListener('resize', probeInsets);
})();
"""#

    private let store = StoreKitManager()
    private var tracker: RuckTracker?

    private func onMain<T>(_ work: () -> T) -> T {
        if Thread.isMainThread { return work() }
        var result: T!
        DispatchQueue.main.sync { result = work() }
        return result
    }

    private func trackerOnMain() -> RuckTracker {
        return onMain {
            if let t = self.tracker { return t }
            let t = RuckTracker()
            t.onChange = { [weak self] in self?.pushRuck() }
            t.onPermResult = { [weak self] granted in
                self?.eval("window.__onRuckPerm&&window.__onRuckPerm(\(granted))")
                self?.pushRuck()
            }
            self.tracker = t
            return t
        }
    }

    /// First-install surface for grandfathering: the first launch time of
    /// THIS install, persisted in UserDefaults the first time it is read
    /// (epoch ms). Mirrors Android's PackageInfo.firstInstallTime shape.
    static func firstInstallTimeMs() -> Int64 {
        let key = "rucklog.firstInstallTimeMs"
        let d = UserDefaults.standard
        let existing = d.object(forKey: key) as? NSNumber
        if let existing, existing.int64Value > 0 { return existing.int64Value }
        let now = Int64(Date().timeIntervalSince1970 * 1000)
        d.set(now, forKey: key)
        return now
    }

    override public func load() {
        if let webView = bridge?.webView {
            let fi = RuckBridgePlugin.firstInstallTimeMs()
            webView.configuration.userContentController.addUserScript(
                WKUserScript(source: "window.__fiTimeMs = \(fi);", injectionTime: .atDocumentStart, forMainFrameOnly: true))
            webView.configuration.userContentController.addUserScript(
                WKUserScript(source: RuckBridgePlugin.shimJS, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        }
        store.onState = { [weak self] json in self?.pushBilling(json) }
        store.onToast = { [weak self] msg in self?.toast(msg) }
        store.refresh()
        _ = trackerOnMain()
        NotificationCenter.default.addObserver(self, selector: #selector(appDidBecomeActive),
                                               name: UIApplication.didBecomeActiveNotification, object: nil)
        for delay in [1.0, 2.0, 5.0] {
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
                guard let self else { return }
                self.pushBilling(self.store.stateJSON())
                self.pushRuck()
            }
        }
    }

    @objc private func appDidBecomeActive() {
        store.refresh()
        pushRuck()
        eval("window.__onNativeResume&&window.__onNativeResume()")
    }

    private func eval(_ js: String) {
        DispatchQueue.main.async { [weak self] in
            self?.bridge?.webView?.evaluateJavaScript(js, completionHandler: nil)
        }
    }

    private func jsStringLiteral(_ s: String) -> String {
        guard let data = try? JSONSerialization.data(withJSONObject: [s]),
              let arr = String(data: data, encoding: .utf8),
              arr.count >= 2 else { return "\"\"" }
        return String(arr.dropFirst().dropLast())
    }

    private func pushBilling(_ json: String) {
        eval("window.__ruckBillingState=\(jsStringLiteral(json));window.__onBilling&&window.__onBilling(\(jsStringLiteral(json)))")
    }

    private func pushRuck() {
        let t = trackerOnMain()
        let js = "window.__ruckState=\(jsStringLiteral(t.stateJSON()));"
            + "window.__pendingRucks=\(jsStringLiteral(t.pendingJSON()));"
            + "window.__hasLocPerm=\(t.hasPermission());"
        eval(js)
    }

    private func toast(_ msg: String) {
        eval("window.toast&&window.toast(\(jsStringLiteral(msg)))")
    }

    // ---------------- billing ----------------

    @objc func billingBuy(_ call: CAPPluginCall) { store.buy(); call.resolve() }
    @objc func billingRestore(_ call: CAPPluginCall) { store.restore(); call.resolve() }
    @objc func billingRefresh(_ call: CAPPluginCall) { store.refresh(); call.resolve() }

    // ---------------- ruck recording ----------------

    @objc func ruckRefresh(_ call: CAPPluginCall) { pushRuck(); call.resolve() }
    @objc func ruckStart(_ call: CAPPluginCall) {
        let json = call.getString("json") ?? "{}"
        onMain { trackerOnMain().startRuck(json: json) }
        pushRuck()
        call.resolve()
    }
    @objc func ruckStop(_ call: CAPPluginCall) {
        let save = call.getBool("save") ?? false
        onMain { trackerOnMain().stopRuck(save: save) }
        pushRuck()
        call.resolve()
    }
    @objc func ruckAck(_ call: CAPPluginCall) {
        let id = call.getString("id") ?? ""
        onMain { trackerOnMain().ack(id: id) }
        pushRuck()
        call.resolve()
    }

    // ---------------- store / review ----------------

    @objc func openStore(_ call: CAPPluginCall) {
        let pkg = call.getString("pkg") ?? ""
        DispatchQueue.main.async { [weak self] in
            if pkg == Bundle.main.bundleIdentifier {
                // The core's review gate: the iOS equivalent of opening the
                // own store page is the in-app review prompt.
                if let scene = self?.bridge?.viewController?.view.window?.windowScene {
                    SKStoreReviewController.requestReview(in: scene)
                }
            } else if !pkg.isEmpty {
                let term = pkg.split(separator: ".").last.map(String.init) ?? pkg
                if let url = URL(string: "https://apps.apple.com/search?term=\(term)") {
                    UIApplication.shared.open(url, options: [:], completionHandler: nil)
                }
            }
            call.resolve()
        }
    }

    // ---------------- file export ----------------

    private func presentShare(items: [Any], _ call: CAPPluginCall) {
        DispatchQueue.main.async { [weak self] in
            guard let vc = self?.bridge?.viewController else { call.resolve(); return }
            let activity = UIActivityViewController(activityItems: items, applicationActivities: nil)
            if let pop = activity.popoverPresentationController {
                pop.sourceView = vc.view
                pop.sourceRect = CGRect(x: vc.view.bounds.midX, y: vc.view.bounds.midY, width: 0, height: 0)
            }
            vc.present(activity, animated: true, completion: nil)
            call.resolve()
        }
    }

    private func sanitize(_ name: String) -> String {
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "._-"))
        let s = String(name.unicodeScalars.map { allowed.contains($0) ? Character($0) : "_" })
        return s.isEmpty ? "export" : s
    }

    @objc func saveTextFile(_ call: CAPPluginCall) {
        let name = sanitize(call.getString("name") ?? "export.txt")
        let content = call.getString("content") ?? ""
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        do {
            try content.write(to: url, atomically: true, encoding: .utf8)
            presentShare(items: [url], call)
        } catch {
            presentShare(items: [content], call)
        }
    }

    @objc func saveBlob(_ call: CAPPluginCall) {
        let name = sanitize(call.getString("name") ?? "export.bin")
        let b64 = call.getString("base64") ?? ""
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        if let data = Data(base64Encoded: b64), (try? data.write(to: url)) != nil {
            presentShare(items: [url], call)
        } else {
            presentShare(items: [b64], call)
        }
    }
}
