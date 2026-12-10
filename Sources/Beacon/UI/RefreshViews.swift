import SwiftUI

/// A refresh interval in minutes: one of `RefreshSettings.choices` (plus a stored value outside them),
/// or `Inherit` when `inheritLabel` is given.
struct IntervalPicker: View {
    let label: String
    /// The text of the inherit choice, which stands for nil; nil offers no inherit choice.
    var inheritLabel: String?
    @Binding var minutes: Int?

    var body: some View {
        HStack(spacing: 8) {
            Text(label)
                .font(Theme.ui(12))
                .foregroundStyle(Theme.ink3)
                .lineLimit(1)
            Spacer(minLength: 8)
            Picker(label, selection: $minutes) {
                if let inheritLabel {
                    Text(inheritLabel).tag(Int?.none)
                }
                ForEach(RefreshSettings.choices(including: minutes), id: \.self) { value in
                    Text("\(value) min").tag(Int?.some(value))
                }
            }
            .labelsHidden()
            .pickerStyle(.menu)
            .fixedSize()
        }
    }
}
