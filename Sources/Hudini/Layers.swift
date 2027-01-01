/// What draws together, under and over the rest, as one piece: what's in a document directly, in an instance,
/// or on a scrolling page.
///
/// A layer draws its boxes, then its visuals, then its controls and instances in order, each instance a layer
/// of its own, then its pages. A point is looked up the other way around, so what's seen is what's pressed.
struct Layer {
    /// A control, or a layer in the same order as the controls.
    enum Item {
        case control(UIScript.Control)
        case instance(UIScript.Instance)
    }

    var boxes: [UIScript.Box] = []
    var visuals: [UIScript.Visual] = []
    var items: [Item] = []
    var scrolls: [UIScript.Scroll] = []
}

/// A document's layers, and which one everything is in.
struct Layers {
    /// What's in the document directly.
    private(set) var outermost = Layer()
    private var inner: [String: Layer] = [:]
    /// The instance or scrolling page each thing in one is in, the nearest when there are several.
    let around: [String: String]
    /// The names of what's private: everything inside an instance, unless it's right inside one of Maxis' files.
    let outOfReach: Set<String>
    /// How many instances each thing inside one is in.
    private let depths: [String: Int]

    init(of script: UIScript) {
        let containers = script.containers
        func isLayer(_ name: String) -> Bool {
            containers[name] is UIScript.Instance || containers[name] is UIScript.Scroll
        }
        var around: [String: String] = [:]
        func visit(_ contents: [String], in layer: String) {
            for name in contents {
                around[name] = layer
                if !isLayer(name) {
                    visit(containers[name]?.contents ?? [], in: layer)
                }
            }
        }
        for (name, container) in containers where isLayer(name) {
            visit(container.contents, in: name)
        }
        var depths: [String: Int] = [:]
        for name in around.keys {
            var depth = 0
            var layer = around[name]
            while let current = layer {
                depth += containers[current] is UIScript.Instance ? 1 : 0
                layer = around[current]
            }
            depths[name] = depth == 0 ? nil : depth
        }
        self.around = around
        self.depths = depths
        outOfReach = Set(depths.filter { name, depth in
            let instance = around[name].flatMap { containers[$0] as? UIScript.Instance }
            return depth > 1 || instance.map { !SceneReader.isUIS($0.scene) } ?? true
        }.keys)

        for box in script.boxes {
            change(around[box.name]) { $0.boxes.append(box) }
        }
        for visual in script.visuals {
            change(around[visual.name]) { $0.visuals.append(visual) }
        }
        var instances = script.instances[...]
        for (index, control) in script.controls.enumerated() {
            while let instance = instances.first, instance.place <= index {
                change(around[instance.name]) { $0.items.append(.instance(instance)) }
                instances.removeFirst()
            }
            change(around[control.name]) { $0.items.append(.control(control)) }
        }
        for instance in instances {
            change(around[instance.name]) { $0.items.append(.instance(instance)) }
        }
        for scroll in script.scrolls {
            change(around[scroll.name]) { $0.scrolls.append(scroll) }
        }
    }

    /// The layer of an instance or scrolling page, or the document's own for `nil`.
    subscript(name: String?) -> Layer {
        guard let name else {
            return outermost
        }
        return inner[name] ?? Layer()
    }

    /// How many instances something is in.
    func depth(of name: String) -> Int {
        depths[name] ?? 0
    }

    private mutating func change(_ name: String?, _ change: (inout Layer) -> Void) {
        if let name {
            change(&inner[name, default: Layer()])
        } else {
            change(&outermost)
        }
    }
}
