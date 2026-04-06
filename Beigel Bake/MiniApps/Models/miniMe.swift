
import SwiftUI

struct miniMe: View {
    @Binding var showTextEditor: Bool
    @State private var backgroundColor: Color = .white
    @AppStorage("backgroundColor") private var backgroundHex: String = "#FFFFFF"
    var body: some View {
        miniCanvas(showTextEditor: $showTextEditor)
            .background(Color(hex: backgroundHex))

    }
}
