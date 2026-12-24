import UIKit

/// The pages about the app on our website.
enum AppInfo {
    static let name = "Roadprint"
    static let termsURL = URL(string: "https://jobcatcherapp.com/terms")!
    static let privacyURL = URL(string: "https://jobcatcherapp.com/privacy/roadprint")!
    static let helpURL = URL(string: "https://jobcatcherapp.com/support/roadprint")!

    /// An empty mail to us. It says only which version it is about, and the person sees that before sending.
    @MainActor static var feedbackURL: URL {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
        var mail = URLComponents(string: "mailto:inquiries@jobcatcherapp.com")!
        mail.queryItems = [URLQueryItem(name: "subject", value: "\(name) \(version), iOS \(UIDevice.current.systemVersion)")]
        return mail.url!
    }
}
