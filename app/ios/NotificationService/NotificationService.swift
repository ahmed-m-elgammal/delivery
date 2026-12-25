import UserNotifications

/// Downloads the picture an announcement carries and attaches it before iOS
/// shows the push.
///
/// APNs cannot carry an image, only a URL, so a push with `mutable-content: 1`
/// hands the notification here first. The server puts the URL where FCM passes
/// `apns.fcm_options.image` through, at `fcm_options.image` in the payload.
///
/// A slow connection must not lose the push: the download is bounded, and if it
/// fails or the system runs out of time the notification is still delivered,
/// just without the picture. A push is worth more than its photo.
final class NotificationService: UNNotificationServiceExtension {
    private var contentHandler: ((UNNotificationContent) -> Void)?
    private var bestAttempt: UNMutableNotificationContent?
    private var finished = false

    override func didReceive(
        _ request: UNNotificationRequest,
        withContentHandler contentHandler: @escaping (UNNotificationContent) -> Void
    ) {
        self.contentHandler = contentHandler
        bestAttempt = request.content.mutableCopy() as? UNMutableNotificationContent
        guard let bestAttempt else {
            finish(with: request.content)
            return
        }

        guard let urlString = imageURL(in: request.content.userInfo),
              let url = URL(string: urlString),
              url.scheme == "https"
        else {
            finish(with: bestAttempt)
            return
        }

        download(url) { [weak self] fileURL in
            guard let self else { return }
            if let fileURL,
               let attachment = try? UNNotificationAttachment(
                   identifier: "announcement_image",
                   url: fileURL,
                   options: nil
               ) {
                bestAttempt.attachments = [attachment]
            }
            self.finish(with: bestAttempt)
        }
    }

    /// The system is about to show the push without us: deliver what we have.
    override func serviceExtensionTimeWillExpire() {
        if let bestAttempt { finish(with: bestAttempt) }
    }

    private func finish(with content: UNNotificationContent) {
        guard !finished else { return }
        finished = true
        contentHandler?(content)
        contentHandler = nil
    }

    private func imageURL(in userInfo: [AnyHashable: Any]) -> String? {
        guard let options = userInfo["fcm_options"] as? [String: Any] else { return nil }
        return options["image"] as? String
    }

    /// Ten seconds is longer than a picture needs and shorter than the system
    /// gives the extension, so the push keeps its picture on a slow link
    /// instead of losing the whole notification.
    private func download(_ url: URL, done: @escaping (URL?) -> Void) {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 10
        config.timeoutIntervalForResource = 10
        URLSession(configuration: config).downloadTask(with: url) { location, response, _ in
            // exactly one call per download: the picture when it arrived, and
            // nil for every other way this can end
            guard let location,
                  let http = response as? HTTPURLResponse,
                  http.statusCode == 200
            else {
                done(nil)
                return
            }
            let type = http.mimeType ?? "image/jpeg"
            let ext = type == "image/png" ? "png" : (type == "image/gif" ? "gif" : "jpg")
            let kept = FileManager.default.temporaryDirectory
                .appendingPathComponent(UUID().uuidString)
                .appendingPathExtension(ext)
            guard (try? FileManager.default.moveItem(at: location, to: kept)) != nil else {
                done(nil)
                return
            }
            done(kept)
        }.resume()
    }
}
