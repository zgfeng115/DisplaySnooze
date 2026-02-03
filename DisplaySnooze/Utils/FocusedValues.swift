import SwiftUI

/// Focused values for window access
struct FocusedValuesKey: FocusedValueKey {
    typealias Value = NSWindow
}

extension FocusedValues {
    var window: NSWindow {
        get { self[FocusedValuesKey.self] ?? NSWindow() }
        set { self[FocusedValuesKey.self] = newValue }
    }
}
