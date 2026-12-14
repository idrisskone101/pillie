import Testing

@testable import Pillie

/// What a payload writes when a field has no value, and where the person properties come
/// from. The key spellings themselves are pinned by the telemetry tests of each feature.
struct AnalyticsPayloadTests {
    @Test
    func `A field with no value writes nothing`() {
        let payload = AnalyticsPayload(.source(nil), .isPlus(nil), .restoreOutcome(nil), .winback(nil))

        #expect(payload.properties.isEmpty)
        #expect(payload.personProperties.isEmpty)
    }

    @Test
    func `A restore outcome writes its result and reason`() {
        let properties = AnalyticsPayload(.restoreOutcome(.noActivePurchase)).properties

        #expect(properties == ["result": .string("completed"), "reason": .string("no_active_purchase")])
    }

    @Test
    func `The acquisition source rides the event and the person`() {
        let payload = AnalyticsPayload(.acquisitionSource(.tiktok), .isPlus(false))

        #expect(payload.properties["acquisition_source"] == .string("tiktok"))
        #expect(payload.personProperties == ["acquisition_source": .string("tiktok")])
    }
}
