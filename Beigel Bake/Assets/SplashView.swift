import SwiftUI
import Kingfisher

struct DynamicSplashView: View {
    let config: SplashConfig
    @State private var isRotating = false

    var body: some View {
        ZStack {
            Color.white
                .ignoresSafeArea()

            Image("circleLogo")
                .resizable()
                .scaledToFit()
                .frame(width: 100, height: 100)
                .clipShape(Circle())
                .rotationEffect(.degrees(isRotating ? 360 : 0))
                .animation(
                    Animation.linear(duration: 1)
                        .repeatForever(autoreverses: false),
                    value: isRotating
                )
                .onAppear {
                    isRotating = true
                }
        }
    }
}
