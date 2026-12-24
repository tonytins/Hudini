import Raylib
import Testing
@testable import Hudini

private let window = Rectangle(x: 100, y: 100, width: 300, height: 200)

// How dark a shadow is this far straight out from the middle of each of the window's sides.
private func darkness(of shadow: SoftShadow, _ distance: Float) -> (above: Float, beside: Float, below: Float) {
    (
        shadow.darkness(at: distance + shadow.inset + shadow.drop),
        shadow.darkness(at: distance + shadow.inset),
        shadow.darkness(at: distance + shadow.inset - shadow.drop)
    )
}

@Test func shadowsFallBelow() {
    for shadow in [SoftShadow.frontWindow, .backWindow, .menu] {
        let edge = darkness(of: shadow, 0)

        #expect(edge.below > edge.beside * 2)
        #expect(edge.beside > edge.above * 2)
        #expect(edge.above < 0.08)
    }
}

@Test func theFrontWindowsShadowIsDeepest() {
    for distance: Float in [0, 5, 10, 20] {
        #expect(darkness(of: .frontWindow, distance).below > darkness(of: .backWindow, distance).below)
    }
}

@Test func aShadowFadesOutWithoutAnEdge() {
    let shadow = SoftShadow.frontWindow
    let steps = stride(from: Float(-40), through: 40, by: 1).map(shadow.darkness)

    #expect(zip(steps, steps.dropFirst()).allSatisfy { $0 >= $1 && $0 - $1 < 0.05 })
    #expect(shadow.darkness(at: 25) < 0.01)
}

@Test func aShadowsOutlinesLineUp() {
    let small = SoftShadow.outline(of: window, grownBy: -30, radius: -5)
    let large = SoftShadow.outline(of: window, grownBy: 30, radius: 45)

    #expect(small.count == large.count)
    #expect(large.map(\.x).min() == 70 && large.map(\.x).max() == 430)
    #expect(small.map(\.y).min() == 130 && small.map(\.y).max() == 270)
}
