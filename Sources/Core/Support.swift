import Foundation
import SwiftUI
import UIKit
import UniformTypeIdentifiers
import LocalAuthentication

/// 供 fileExporter 使用的纯文本文件（CSV / JSON 备份都走它）。
struct TextFileDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.commaSeparatedText, .json, .plainText] }

    var text: String

    init(text: String) {
        self.text = text
    }

    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents else {
            throw CocoaError(.fileReadCorruptFile)
        }
        text = String(decoding: data, as: UTF8.self)
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: Data(text.utf8))
    }
}

enum BiometricGate {
    /// 只探测一次，避免每次 body 求值都创建 LAContext（模拟器上很慢）。
    static let isAvailable: Bool = {
        let context = LAContext()
        var error: NSError?
        return context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error)
    }()

    static func authenticate(reason: String = "解锁你的账本") async -> Bool {
        let context = LAContext()
        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error) else {
            return false
        }
        do {
            return try await context.evaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, localizedReason: reason)
        } catch {
            return false
        }
    }
}

enum AppInfo {
    static var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0.0"
    }

    static var build: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "1"
    }

    static var commitStamp: String {
        Bundle.main.object(forInfoDictionaryKey: "GitCommitInfo") as? String ?? "local"
    }

    static var fingerprint: String {
        "\(version) · build \(build) · \(commitStamp)"
    }
}

/// 用 UIKit 的文档选择器，按 `public.item` 打开。
/// `asCopy: true` 会把文件复制到 App 沙盒，避免 iCloud / 第三方文件提供商
/// 的安全作用域在读取前失效——这也是之前「文件灰掉选不中」的根因之一。
struct DocumentPicker: UIViewControllerRepresentable {
    var contentTypes: [UTType] = [.item]
    var onPick: (URL) -> Void

    func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
        let picker = UIDocumentPickerViewController(forOpeningContentTypes: contentTypes, asCopy: true)
        picker.allowsMultipleSelection = false
        picker.shouldShowFileExtensions = true
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: UIDocumentPickerViewController, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(onPick: onPick)
    }

    final class Coordinator: NSObject, UIDocumentPickerDelegate {
        private let onPick: (URL) -> Void

        init(onPick: @escaping (URL) -> Void) {
            self.onPick = onPick
        }

        func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
            guard let url = urls.first else { return }
            onPick(url)
        }

        func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {}
    }
}

enum TextFileReader {
    static func read(_ url: URL) throws -> String {
        let data = try readData(url)
        if let text = String(data: data, encoding: .utf8) {
            return text
        }
        // 支付宝导出的 CSV 常见 GB18030 编码
        if let text = String(data: data, encoding: String.Encoding(rawValue: 0x80000632)) {
            return text
        }
        if let text = String(data: data, encoding: .unicode) {
            return text
        }
        throw CocoaError(.fileReadInapplicableStringEncoding)
    }

    static func readData(_ url: URL) throws -> Data {
        let accessing = url.startAccessingSecurityScopedResource()
        defer { if accessing { url.stopAccessingSecurityScopedResource() } }
        return try Data(contentsOf: url)
    }
}
