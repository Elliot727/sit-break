import SwiftUI

struct BlockPicker: View {
    var selection: Int
    var onSelect: (Int) -> Void
    @Namespace private var pill

    static let choices = [15, 30, 45, 60]

    var body: some View {
        HStack(spacing: 2) {
            ForEach(Self.choices, id: \.self) { option in
                let on = option == selection
                Button {
                    withAnimation(.snappy) {
                        onSelect(option)
                    }
                } label: {
                    Text("\(option)")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(on ? Color.white : PhoneColor.ink)
                        .frame(maxWidth: .infinity)
                        .frame(height: 48)
                }
                .buttonStyle(.plain)
                .matchedGeometryEffect(id: option, in: pill)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .background {
            Capsule()
                .fill(PhoneColor.ink)
                .matchedGeometryEffect(id: selection, in: pill, isSource: false)
        }
        .padding(6)
        .frame(height: PhoneMetrics.pillHeight)
        .background(PhoneColor.surface, in: Capsule())
    }
}
