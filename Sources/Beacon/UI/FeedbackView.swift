import SwiftUI

/// The Send Feedback window: a native form that posts to the shared feedback Google Form.
struct FeedbackView: View {
    @Environment(\.dismissWindow) private var dismissWindow

    @State private var message = ""
    @State private var email = ""
    @State private var status = Status.editing

    enum Status: Equatable {
        case editing
        case sending
        case failed(String)
        case sent
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if status == .sent {
                Text("Thanks, your feedback was sent.")
                HStack {
                    Spacer()
                    Button("Close") { close() }.keyboardShortcut(.defaultAction)
                }
            } else {
                Text("What's working, what isn't, and what would you like to see?")
                TextEditor(text: $message)
                    .font(.body)
                    .frame(minHeight: 120)
                    .overlay(RoundedRectangle(cornerRadius: 4).stroke(.separator))
                    .accessibilityLabel("Message")
                TextField("Email, if you'd like a reply (optional)", text: $email)
                    .textContentType(.emailAddress)
                Text("Your message, email and the app version go to a Google Form.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if case .failed(let reason) = status {
                    Text("Your feedback couldn't be sent: \(reason)")
                        .font(.caption)
                        .foregroundStyle(.red)
                }
                HStack {
                    Spacer()
                    Button("Cancel") { dismissWindow(id: WindowID.feedback) }.keyboardShortcut(.cancelAction)
                    Button("Send") { Task { await send() } }
                        .keyboardShortcut(.defaultAction)
                        .disabled(message.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || status == .sending)
                }
            }
        }
        .padding()
        .frame(width: 420)
    }

    /// After a send, the next open starts with an empty form.
    private func close() {
        message = ""
        email = ""
        status = .editing
        dismissWindow(id: WindowID.feedback)
    }

    private func send() async {
        status = .sending
        let info = Bundle.main.infoDictionary ?? [:]
        let feedback = Feedback(
            app: info["CFBundleName"] as? String ?? "Beacon",
            version: info["CFBundleShortVersionString"] as? String ?? "unknown",
            build: info["CFBundleVersion"] as? String ?? "unknown",
            message: message,
            email: email)
        var request = URLRequest(url: Feedback.formURL)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.httpBody = Data(feedback.formBody.utf8)
        do {
            let (_, response) = try await URLSession.shared.data(for: request)
            let code = (response as? HTTPURLResponse)?.statusCode ?? 0
            // On failure the message and email stay in the form, so nothing typed is lost.
            status = (200..<300).contains(code) ? .sent : .failed("the form answered HTTP \(code)")
        } catch {
            status = .failed(error.localizedDescription)
        }
    }
}
