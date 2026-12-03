import SwiftUI

struct ToastView: View {
    let message: String
    
    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "checkmark")
                .foregroundColor(CosmicTheme.successGreen)
                .font(.system(size: 11, weight: .semibold))
            
            Text(message)
                .font(CosmicFonts.medium(size: 12))
                .foregroundColor(CosmicTheme.textPrimary)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(
            Capsule()
                .fill(Color(hex: 0x1c1c22).opacity(0.96))
                .overlay(
                    Capsule()
                        .stroke(Color.white.opacity(0.12), lineWidth: 1)
                )
                .shadow(color: Color.black.opacity(0.4), radius: 12, x: 0, y: 5)
        )
    }
}
