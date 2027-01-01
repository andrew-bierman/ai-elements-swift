import AIElementsSwift
import SwiftUI

// One sample per component file, with the kind of content an app would show.

struct IconSample: View {
    var body: some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: 10), count: 4)
        return LazyVGrid(columns: columns, spacing: 10) {
            ForEach(AIIconName.allCases, id: \.self) { icon in
                VStack(spacing: 6) {
                    AIIcon(icon, size: 18)
                    Text(icon.rawValue)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                .padding(8)
                .frame(maxWidth: .infinity)
                
            }
        }
    }
}
