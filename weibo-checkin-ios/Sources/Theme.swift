import SwiftUI
import UIKit

// MARK: - 颜色

extension Color {
    init(hex: UInt32, alpha: Double = 1) {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: r, green: g, blue: b, opacity: alpha)
    }

    /// 根据浅色 / 深色模式自动切换的语义色
    init(light: UInt32, dark: UInt32) {
        self.init(uiColor: UIColor(dynamicProvider: { traits in
            let hex: UInt32 = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(
                red: CGFloat((hex >> 16) & 0xFF) / 255.0,
                green: CGFloat((hex >> 8) & 0xFF) / 255.0,
                blue: CGFloat(hex & 0xFF) / 255.0,
                alpha: 1.0
            )
        }))
    }
}

enum Palette {
    static let bg = Color(light: 0xFFF6EE, dark: 0x120E0B)
    static let card = Color(light: 0xFFFFFF, dark: 0x1E1814)
    static let soft = Color(light: 0xF6EFE9, dark: 0x2A221C)
    static let text = Color(light: 0x201A16, dark: 0xF6F0EA)
    static let text2 = Color(light: 0x8C8179, dark: 0xA79C93)
    static let text3 = Color(light: 0xB6ACA4, dark: 0x776D66)
    static let hair = Color(light: 0xEADFD5, dark: 0x2E2620)
    static let hairStrong = Color(light: 0xD8CFC8, dark: 0x5C524B)
    static let brand = Color(light: 0xFF8200, dark: 0xFF8A1F)
    static let brandDeep = Color(light: 0xE46400, dark: 0xFFB066)
    static let brandSoft = Color(light: 0xFFF0DF, dark: 0x35251A)
    static let ok = Color(light: 0x0FA968, dark: 0x2ED18B)
    static let okBg = Color(light: 0xE6F7EF, dark: 0x143A2C)
    static let fail = Color(light: 0xF04438, dark: 0xFF6B5E)
    static let failBg = Color(light: 0xFEECEA, dark: 0x3A1E1B)
    static let warn = Color(light: 0xE58500, dark: 0xFFA91F)
    static let infoBg = Color(light: 0xFFF2DC, dark: 0x3A2A14)
    static let ringTrack = Color(light: 0xFFEADC, dark: 0x3B2A1E)
    static let checkBorder = Color(light: 0xD8CFC8, dark: 0x5C524B)
    static let tabBg = Color(light: 0xFFFAF6, dark: 0x16110D)

    static let brandGradient = LinearGradient(
        colors: [Color(hex: 0xFF9A2E), Color(hex: 0xFF7A00), Color(hex: 0xFF5A2A)],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
}

// MARK: - 通用样式

struct CardStyle: ViewModifier {
    var padding: CGFloat

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Palette.card, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .shadow(color: Color(hex: 0xC86E1E, alpha: 0.07), radius: 12, x: 0, y: 6)
    }
}

extension View {
    func card(padding: CGFloat = 16) -> some View {
        modifier(CardStyle(padding: padding))
    }
}

struct Hairline: View {
    var body: some View {
        Rectangle()
            .fill(Palette.hair)
            .frame(height: 0.7)
    }
}

struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 17, weight: .semibold, design: .rounded))
            .foregroundColor(.white)
            .frame(maxWidth: .infinity, minHeight: 54)
            .background(Palette.brandGradient, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .opacity(isEnabled ? 1 : 0.45)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

struct SecondaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 15, weight: .semibold))
            .foregroundColor(Palette.brand)
            .frame(maxWidth: .infinity, minHeight: 48)
            .background(Palette.brandSoft, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .opacity(isEnabled ? 1 : 0.45)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

// MARK: - 状态外观

enum StatusLook {
    static func label(_ status: String) -> String {
        switch status {
        case "success": return "成功"
        case "already": return "已签到"
        case "expired": return "登录失效"
        case "failed": return "失败"
        default: return status.isEmpty ? "待签到" : status
        }
    }

    static func color(_ status: String) -> Color {
        switch status {
        case "success": return Palette.ok
        case "already": return Palette.warn
        case "expired": return Palette.fail
        case "failed": return Palette.fail
        default: return Palette.text2
        }
    }

    static func background(_ status: String) -> Color {
        switch status {
        case "success": return Palette.okBg
        case "already": return Palette.infoBg
        case "expired": return Palette.failBg
        case "failed": return Palette.failBg
        default: return Palette.soft
        }
    }

    static func icon(_ status: String) -> String {
        switch status {
        case "success": return "checkmark.circle.fill"
        case "already": return "checkmark.circle"
        case "expired": return "exclamationmark.triangle.fill"
        case "failed": return "xmark.circle.fill"
        default: return "circle"
        }
    }
}

// MARK: - 小工具

func initial(_ name: String) -> String {
    let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
    if let first = trimmed.first {
        return String(first)
    }
    return "微"
}

/// "2026-12-30 08:30:05" -> "12-30 08:30"
func shortTime(_ full: String) -> String {
    guard full.count >= 16 else { return full }
    let start = full.index(full.startIndex, offsetBy: 5)
    let end = full.index(full.startIndex, offsetBy: 16)
    return String(full[start..<end])
}
