import Testing

@testable import EvalKit

struct StatisticsTests {
    @Test func emptyInputsGiveZero() {
        #expect(Statistics.ratio(1, 0) == 0)
        #expect(Statistics.average([]) == 0)
        #expect(Statistics.percentile([], 0.5) == 0)
    }

    @Test func percentilesPickFromTheSortedValues() {
        let values: [Double] = [5, 1, 3, 2, 4]
        #expect(Statistics.percentile(values, 0.5) == 3)
        #expect(Statistics.percentile(values, 0.9) == 5)
        #expect(Statistics.percentile(values, 0) == 1)
    }
}
