// Who has the keyboard among the windows and the shell under them.

@testable import Hudini
import Testing

private func windows(_ isShowing: Bool = true, focus: Bool = false, modal: Bool = false) -> KeyboardOwner.Claim {
    KeyboardOwner.Claim(layer: .windows, isShowing: isShowing, hasFocus: focus, isModal: modal)
}

private func shell(_ isShowing: Bool = true, focus: Bool = false) -> KeyboardOwner.Claim {
    KeyboardOwner.Claim(layer: .shell, isShowing: isShowing, hasFocus: focus)
}

@Test func theFrontLayerThatShowsHasTheKeyboard() {
    #expect(KeyboardOwner.layer(among: []) == nil)
    #expect(KeyboardOwner.layer(among: [windows(false), shell(false)]) == nil)
    #expect(KeyboardOwner.layer(among: [windows(), shell()]) == .windows)
    #expect(KeyboardOwner.layer(among: [windows(false), shell()]) == .shell)
}

@Test func aControlWithTheKeysBringsItsLayerTheKeyboard() {
    #expect(KeyboardOwner.layer(among: [windows(), shell(focus: true)]) == .shell)
    #expect(KeyboardOwner.layer(among: [windows(focus: true), shell()]) == .windows)
    #expect(KeyboardOwner.layer(among: [windows(focus: true), shell(focus: true)]) == .shell)
    // What doesn't show has nothing to type in.
    #expect(KeyboardOwner.layer(among: [windows(), shell(false, focus: true)]) == .windows)
}

@Test func aModalLayerHasTheKeyboardWhateverElseWantsIt() {
    #expect(KeyboardOwner.layer(among: [windows(modal: true), shell(focus: true)]) == .windows)
}

@Test func aLayerThatJustGotTheKeyboardWaitsAFrame() {
    var keyboard = KeyboardOwner()
    #expect(!keyboard.allows(.windows, among: [windows(), shell()]))
    keyboard.settle(among: [windows(), shell()])
    #expect(keyboard.allows(.windows, among: [windows(), shell()]))
    #expect(!keyboard.allows(.shell, among: [windows(), shell()]))

    // The window closes, on an Escape that the shell mustn't take as well.
    #expect(!keyboard.allows(.shell, among: [windows(false), shell()]))
    keyboard.settle(among: [windows(false), shell()])
    #expect(keyboard.allows(.shell, among: [windows(false), shell()]))
}

@Test func aReplacedLayerWaitsAgain() {
    var keyboard = KeyboardOwner()
    keyboard.settle(among: [windows(false), shell()])
    keyboard.forget(.windows)
    #expect(keyboard.allows(.shell, among: [windows(false), shell()]))
    keyboard.forget(.shell)
    #expect(!keyboard.allows(.shell, among: [windows(false), shell()]))
}
