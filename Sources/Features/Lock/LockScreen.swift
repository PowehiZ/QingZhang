import SwiftUI

struct LockScreen: View {
    var onUnlock: () -> Void
    @State private var attempted = false

    var body: some View {
        ZStack {
            AppBackground()
            VStack(spacing: 18) {
                ZStack {
                    Circle()
                        .fill(Theme.accent.opacity(0.16))
                        .frame(width: 96, height: 96)
                    Image(systemName: "faceid")
                        .font(.system(size: 40, weight: .light))
                        .foregroundStyle(Theme.accent)
                }

                VStack(spacing: 6) {
                    Text("轻账")
                        .font(.display(28))
                    Text("账本已锁定")
                        .font(.system(size: 14))
                        .foregroundStyle(.secondary)
                }

                Button {
                    onUnlock()
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "faceid")
                        Text("使用面容 ID 解锁")
                    }
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 24)
                    .padding(.vertical, 13)
                    .background(Theme.accentDeep, in: Capsule())
                }
                .padding(.top, 10)
            }
        }
        .onAppear {
            guard !attempted else { return }
            attempted = true
            onUnlock()
        }
    }
}
