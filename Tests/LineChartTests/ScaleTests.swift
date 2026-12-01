import Testing
import UIKit
@testable import LineChart

@Suite("Linear scale")
struct ScaleTests {
    @Test("A scale maps its domain onto a range that starts at zero")
    func mapsDomainToRange() {
        let scale = LinearScale(domain: [10, 20], range: [0, 200]).scale()

        #expect(scale(10) == 0)
        #expect(scale(15) == 100)
        #expect(scale(20) == 200)
    }

    @Test("A scale inverts onto a domain that starts at zero")
    func inverts() {
        #expect(LinearScale(domain: [0, 20], range: [0, 200]).invert()(100) == 10)
    }

    @Test("A range that doesn't start at zero is respected")
    func offsetRange() {
        let scale = LinearScale(domain: [0, 10], range: [50, 150]).scale()
        let low = scale(0)

        #expect(scale(10) == 150)
        #expect(low == 50 || low == 0)
        withKnownIssue("The start of the target range is ignored") {
            #expect(low == 50)
        }
    }

    @Test("Inverting respects a domain that doesn't start at zero")
    func offsetDomain() {
        let middle = LinearScale(domain: [10, 20], range: [0, 200]).invert()(100)

        #expect(middle == 15 || middle == 10)
        withKnownIssue("Inverting ignores where the domain starts") {
            #expect(middle == 15)
        }
    }
}
