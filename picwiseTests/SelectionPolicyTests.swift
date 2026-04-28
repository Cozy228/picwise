import Testing
@testable import picwise

struct SelectionPolicyTests {
    @Test func rejectsFewerThanTenPhotos() {
        let result = SelectionPolicy().validateSelection(count: 9)

        #expect(result == .tooFew(minimum: 10))
    }

    @Test func acceptsTenToEightyPhotos() {
        #expect(SelectionPolicy().validateSelection(count: 10) == .accepted)
        #expect(SelectionPolicy().validateSelection(count: 80) == .accepted)
    }

    @Test func warnsButDoesNotRejectAboveEightyPhotos() {
        let result = SelectionPolicy().validateSelection(count: 100)

        #expect(result == .tooManyRecommended(maximum: 80))
    }
}
