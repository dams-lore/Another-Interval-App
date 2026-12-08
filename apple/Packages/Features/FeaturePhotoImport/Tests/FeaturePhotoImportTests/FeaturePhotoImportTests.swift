import Foundation
import Testing
import Domain
import TestSupport
@testable import FeaturePhotoImport

@MainActor @Suite struct PhotoImportViewModelTests {
    private let workout = Workout(name: "Fran", format: .forTime, steps: [Step(type: .reps, movement: "Thrusters", value: 21)])

    @Test func startsIdle() {
        let model = PhotoImportViewModel(service: FakeWorkoutImportService(result: .success(workout)), consent: FakeConsentService(granted: [.aiPhotoImport]))
        #expect(model.status == .idle)
    }

    @Test func successMovesToReview() async {
        let model = PhotoImportViewModel(service: FakeWorkoutImportService(result: .success(workout)), consent: FakeConsentService(granted: [.aiPhotoImport]))
        await model.importPhoto(data: Data([1]))
        #expect(model.status == .review(workout))
    }

    @Test func severalLevelsAskWhichOneBeforeReview() async {
        let rx = WorkoutVariant(label: "RX", format: .forTime, steps: [Step(type: .reps, movement: "C2B", value: 10)])
        let inter = WorkoutVariant(label: "Inter", format: .forTime, steps: [Step(type: .reps, movement: "C2B", value: 5)])
        let leveled = Workout(name: "Vaccin", format: .forTime, steps: rx.steps, variants: [rx, inter], variantIndex: 0)
        let model = PhotoImportViewModel(service: FakeWorkoutImportService(result: .success(leveled)), consent: FakeConsentService(granted: [.aiPhotoImport]))
        await model.importPhoto(data: Data([1]))
        #expect(model.needsLevelChoice)
        model.selectLevel(1)
        #expect(!model.needsLevelChoice)
        guard case .review(let chosen) = model.status else {
            Issue.record("pas en review")
            return
        }
        #expect(chosen.steps[0].value == 5)
        #expect(chosen.variantIndex == 1)
    }

    @Test func singleLevelNeverAsks() async {
        let model = PhotoImportViewModel(service: FakeWorkoutImportService(result: .success(workout)), consent: FakeConsentService(granted: [.aiPhotoImport]))
        await model.importPhoto(data: Data([1]))
        #expect(!model.needsLevelChoice)
    }

    @Test func validationErrorShowsItsMessage() async {
        let service = FakeWorkoutImportService(result: .failure(.validation("Photo illisible")))
        let model = PhotoImportViewModel(service: service, consent: FakeConsentService(granted: [.aiPhotoImport]))
        await model.importPhoto(data: Data([1]))
        #expect(model.status == .failed("Photo illisible"))
    }

    @Test func offlineGivesAFriendlyMessage() async {
        let model = PhotoImportViewModel(service: FakeWorkoutImportService(result: .failure(.offline)), consent: FakeConsentService(granted: [.aiPhotoImport]))
        await model.importPhoto(data: Data([1]))
        guard case .failed(let message) = model.status else {
            Issue.record("statut inattendu")
            return
        }
        #expect(message.contains("connexion"))
    }

    @Test func resetGoesBackToIdle() async {
        let model = PhotoImportViewModel(service: FakeWorkoutImportService(result: .success(workout)), consent: FakeConsentService(granted: [.aiPhotoImport]))
        await model.importPhoto(data: Data([1]))
        model.reset()
        #expect(model.status == .idle)
    }

    @Test func askForConsentWhenNotGivenYet() async {
        let consent = FakeConsentService()
        let model = PhotoImportViewModel(service: FakeWorkoutImportService(result: .success(workout)), consent: consent)
        await model.prepare()
        #expect(model.status == .needsConsent)
        await model.acceptConsent()
        #expect(model.status == .idle)
        #expect(await consent.grantCount == 1)
    }

    @Test func skipsTheConsentScreenWhenAlreadyGiven() async {
        let model = PhotoImportViewModel(service: FakeWorkoutImportService(result: .success(workout)), consent: FakeConsentService(granted: [.aiPhotoImport]))
        await model.prepare()
        #expect(model.status == .idle)
    }

    @Test func serverRefusalForConsentBringsTheConsentScreenBack() async {
        let service = FakeWorkoutImportService(result: .failure(.consentRequired))
        let model = PhotoImportViewModel(service: service, consent: FakeConsentService(granted: [.aiPhotoImport]))
        await model.importPhoto(data: Data([1]))
        #expect(model.status == .needsConsent)
    }

    @Test func quotaExceededShowsAClearMessage() async {
        let service = FakeWorkoutImportService(result: .failure(.quotaExceeded))
        let model = PhotoImportViewModel(service: service, consent: FakeConsentService(granted: [.aiPhotoImport]))
        await model.importPhoto(data: Data([1]))
        #expect(model.status == .failed("Tu as utilisé tous tes imports gratuits."))
    }

    @Test func consentCheckFailureIsShown() async {
        let model = PhotoImportViewModel(service: FakeWorkoutImportService(result: .success(workout)), consent: FakeConsentService(failure: .offline))
        await model.prepare()
        guard case .failed(let message) = model.status else {
            Issue.record("statut inattendu")
            return
        }
        #expect(message.contains("connexion"))
    }

    @Test func theImportedTitleCanBeRenamedBeforeConfirming() async {
        let model = PhotoImportViewModel(service: FakeWorkoutImportService(result: .success(workout)), consent: FakeConsentService(granted: [.aiPhotoImport]))
        await model.importPhoto(data: Data([1]))
        model.rename("Mon WOD du mardi")
        guard case .review(let renamed) = model.status else {
            Issue.record("statut inattendu")
            return
        }
        #expect(renamed.name == "Mon WOD du mardi")
        #expect(renamed.id == workout.id)
    }

    @Test func renamingOutsideTheReviewDoesNothing() {
        let model = PhotoImportViewModel(service: FakeWorkoutImportService(result: .success(workout)), consent: FakeConsentService())
        model.rename("x")
        #expect(model.status == .idle)
    }
}
