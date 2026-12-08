import Testing

@testable import Beacon

struct FeedbackTests {
    @Test func encodesEveryFieldSoTheFormReadsItBack() {
        let feedback = Feedback(
            app: "Beacon", version: "1.1.0", build: "abc1234-dirty", message: "a+b & c=d ✓\nline 2", email: "")
        #expect(
            feedback.formBody
                == "entry.1110684748=Beacon&entry.453646121=1.1.0&entry.728029446=abc1234-dirty"
                + "&entry.1447915239=a%2Bb%20%26%20c%3Dd%20%E2%9C%93%0Aline%202&entry.1551617301=")
    }

    @Test func postsToTheFormResponseEndpoint() {
        #expect(Feedback.formURL.lastPathComponent == "formResponse")
    }
}
