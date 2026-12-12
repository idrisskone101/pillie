import Testing

@testable import Pillie

/// What a payload writes when fields are missing or share a key. The key spellings
/// themselves are pinned by the telemetry tests of each feature.
struct AnalyticsPayloadTests {
    @Test
    func `A field with no value writes nothing`() {
        let payload = AnalyticsPayload(.source(nil), .isPlus(nil), .restoreOutcome(nil), .winback(nil))

        #expect(payload.properties.isEmpty)
        #expect(payload.personProperties.isEmpty)
    }

    @Test
    func `A later field wins a key two fields share`() {
        let restore = AnalyticsPayload(.result(.granted), .restoreOutcome(.noActivePurchase)).properties
        #expect(restore["result"] == .string("completed"))
        #expect(restore["reason"] == .string("no_active_purchase"))

        let surface = AnalyticsPayload(.paywallSurface(.trialEnd), .blockerSetupSurface(.settings)).properties
        #expect(surface["surface"] == .string("settings"))
    }

    @Test
    func `The acquisition source rides the event and the person`() {
        let payload = AnalyticsPayload(.acquisitionSource(.tiktok), .isPlus(false))

        #expect(payload.properties["acquisition_source"] == .string("tiktok"))
        #expect(payload.personProperties == ["acquisition_source": .string("tiktok")])
    }
}
