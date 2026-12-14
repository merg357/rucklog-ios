import UIKit
import Capacitor

/// Bridge view controller for RuckLog. Registers the app-local
/// RuckBridgePlugin plugin before the page loads.
class ViewController: CAPBridgeViewController {
    override func capacitorDidLoad() {
        bridge?.registerPluginInstance(RuckBridgePlugin())
    }
}
