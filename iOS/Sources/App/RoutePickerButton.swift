import AVKit
import SwiftUI

/// Presents Apple's system audio route list from inside Sonance EQ.
struct RoutePickerButton: UIViewRepresentable {
    func makeUIView(context: Context) -> AVRoutePickerView {
        let picker = AVRoutePickerView(frame: .zero)
        picker.prioritizesVideoDevices = false
        picker.activeTintColor = UIColor(red: 0.12, green: 0.35, blue: 0.83, alpha: 1)
        picker.tintColor = UIColor.secondaryLabel
        picker.accessibilityLabel = "Choose audio output"
        picker.accessibilityIdentifier = "sonanceRoutePicker"
        return picker
    }

    func updateUIView(_ picker: AVRoutePickerView, context: Context) {}
}
