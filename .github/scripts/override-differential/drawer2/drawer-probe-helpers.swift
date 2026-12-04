import Foundation
import SafeDI

// PROBE_LAPS bounds how often the walk goes round one edge (default 3); a graph whose cycles fan out needs 1.
let __buildersFirst = ProcessInfo.processInfo.environment["DRAWER_BUILDERS_FIRST"] == "1"
func __isBuilder(_ value: Any) -> Bool { value is __Called || __forwardedCallers.contains { $0.1(value) != nil } }
// DRAWER_FIELD_ORDER=reversed walks each value's fields last to first, so a side whose values depend on which field is
// read or called first (a lazy value built by whichever reads it first, a builder that shares what it built) prints other walks.
let __reversed = ProcessInfo.processInfo.environment["DRAWER_FIELD_ORDER"] == "reversed"
let __lapLimit = Int(ProcessInfo.processInfo.environment["PROBE_LAPS"] ?? "") ?? 3

protocol __Called { func __call() -> Any }
extension Instantiator: __Called where T.ForwardedProperties == Void { func __call() -> Any { instantiate() } }
extension SendableInstantiator: __Called where T.ForwardedProperties == Void { func __call() -> Any { instantiate() } }
extension ErasedInstantiator: __Called where ForwardedProperties == Void { func __call() -> Any { instantiate() } }
extension SendableErasedInstantiator: __Called where ForwardedProperties == Void { func __call() -> Any { instantiate() } }
protocol __Lazy { func __instance() -> Any }
extension LazilyInstantiated: __Lazy { func __instance() -> Any { instance } }
extension SendableLazilyInstantiated: __Lazy { func __instance() -> Any { instance } }

nonisolated(unsafe) var __forwardedCallers: [(String, (Any) -> ((Any) -> Any)?)] = []
nonisolated(unsafe) var __constructedSamples: [String: Any] = [:]
nonisolated(unsafe) var __sampleObjects: Set<ObjectIdentifier> = []
func __sample<V: AnyObject>(_ value: V) -> V { __sampleObjects.insert(ObjectIdentifier(value)); return value }
nonisolated(unsafe) var __marks: [ObjectIdentifier: String] = [:]
nonisolated(unsafe) var __kept: [AnyObject] = []
nonisolated(unsafe) var __markCalls: [String: Int] = [:]
// Marks what an override built with the field's path and how often that override has built so far (`tag#n`), so
// a side that calls an override more or fewer times, or in another order, prints other marks.
func __mark<V>(_ value: V, _ tag: String) -> V {
    __markCalls[tag, default: 0] += 1
    if Mirror(reflecting: value).displayStyle == .class {
        let object = value as AnyObject
        __kept.append(object)
        __marks[ObjectIdentifier(object)] = tag + "#\(__markCalls[tag]!)"
    }
    return value
}

final class __Describer {
    var numbers: [ObjectIdentifier: Int] = [:]
    var countsByType: [String: Set<ObjectIdentifier>] = [:]
    var out: [String] = []
    var budget = 4000
    var samples: [String: Any] = __constructedSamples
    let showsMarks: Bool
    init(showsMarks: Bool) { self.showsMarks = showsMarks }
    func typeName(_ value: Any) -> String {
        String(reflecting: type(of: value)).replacing("App.", with: "")
    }
    func describe(_ value: Any, label: String, indent: String, path: [String: Int], owner: String) {
        guard budget > 0 else { if budget == 0 { out.append(indent + "(budget spent)"); budget -= 1 }; return }
        budget -= 1
        let mirror = Mirror(reflecting: value)
        if mirror.displayStyle == .optional {
            if let child = mirror.children.first { describe(child.value, label: label, indent: indent, path: path, owner: owner) } else { out.append(indent + label + ": nil") }
            return
        }
        let edge = owner + "." + label
        if let called = value as? __Called {
            let laps = path[edge, default: 0]
            guard laps < __lapLimit else { out.append(indent + label + ": " + typeName(value) + " (lap limit)"); return }
            var next = path; next[edge] = laps + 1
            out.append(indent + label + ": " + typeName(value))
            describe(called.__call(), label: "instantiate()", indent: indent + "  ", path: next, owner: owner)
            describe(called.__call(), label: "instantiate() again", indent: indent + "  ", path: next, owner: owner)
            return
        }
        for (forwardedName, caller) in __forwardedCallers {
            guard let call = caller(value) else { continue }
            let laps = path[edge, default: 0]
            guard laps < __lapLimit else { out.append(indent + label + ": " + typeName(value) + " (lap limit)"); return }
            var next = path; next[edge] = laps + 1
            out.append(indent + label + ": " + typeName(value))
            guard let sample = samples[forwardedName] else { out.append(indent + "  (no " + forwardedName + " seen yet to forward)"); return }
            let sampleName = __sampleObjects.contains(ObjectIdentifier(sample as AnyObject)) ? forwardedName + " sample" : "<\(numbers[ObjectIdentifier(sample as AnyObject)] ?? 0)>"
            describe(call(sample), label: "instantiate(" + sampleName + ")", indent: indent + "  ", path: next, owner: owner)
            describe(call(sample), label: "instantiate(" + sampleName + ") again", indent: indent + "  ", path: next, owner: owner)
            return
        }
        if let lazy = value as? __Lazy {
            let laps = path[edge, default: 0]
            guard laps < __lapLimit else { out.append(indent + label + ": " + typeName(value) + " (lap limit)"); return }
            var next = path; next[edge] = laps + 1
            out.append(indent + label + ": " + typeName(value))
            describe(lazy.__instance(), label: "instance", indent: indent + "  ", path: next, owner: owner)
            // read again: a lazy value is built once, so the second read is the first's instance (`(seen)`)
            describe(lazy.__instance(), label: "instance again", indent: indent + "  ", path: next, owner: owner)
            return
        }
        if mirror.displayStyle == .class {
            let object = value as AnyObject
            let identifier = ObjectIdentifier(object)
            __kept.append(object)
            let name = typeName(value)
            countsByType[name, default: []].insert(identifier)
            if samples[name] == nil { samples[name] = value }
            let mark = showsMarks ? " [" + (__marks[identifier] ?? "generated") + "]" : ""
            if __sampleObjects.contains(identifier) {
                out.append(indent + label + ": " + name + " (sample)")
                return
            }
            if let number = numbers[identifier] {
                out.append(indent + label + ": <\(number)> " + name + mark + " (seen)")
                return
            }
            let number = numbers.count + 1
            numbers[identifier] = number
            out.append(indent + label + ": <\(number)> " + name + mark)
            var children: [Mirror.Child] = []
            var current: Mirror? = mirror
            var chain: [Mirror] = []
            while let each = current { chain.append(each); current = each.superclassMirror }
            for each in chain.reversed() { children += each.children }
            if __reversed { children.reverse() }
            // Creation order (DRAWER_BUILDERS_FIRST=1): call every builder a value holds before reading any lazily built
            // value, so a side that builds a lazy value early (while a builder runs) prints another `creationStep`.
            if __buildersFirst { children = children.filter { __isBuilder($0.value) } + children.filter { !__isBuilder($0.value) } }
            for child in children where __buildersFirst || child.label != "differentialValueCreationStamp" {
                // Each field of the probed root walks on a budget of its own: a walk that went depth-first through the
                // first builder's laps spent the whole budget before it reached the root's later fields (1596's
                // t0Builder, the field its probe configured, at two laps).
                if indent.isEmpty { budget = 4000 }
                describe(child.value, label: child.label ?? "_", indent: indent + "  ", path: path, owner: name)
            }
            return
        }
        if mirror.displayStyle == .struct || mirror.displayStyle == .tuple || mirror.displayStyle == .enum, !mirror.children.isEmpty {
            out.append(indent + label + ": " + typeName(value))
            for child in mirror.children {
                describe(child.value, label: child.label ?? "_", indent: indent + "  ", path: path, owner: owner)
            }
            return
        }
        out.append(indent + label + ": " + typeName(value) + " " + String(describing: value).prefix(60))
    }
    func report(_ title: String, _ value: Any) {
        describe(value, label: title, indent: "", path: [:], owner: "")
        print(out.joined(separator: "\n"))
        print("instances " + countsByType.keys.sorted().map { "\($0)=\(countsByType[$0]!.count)" }.joined(separator: " "))
        print("")
    }
}
func __probe(_ title: String, showsMarks: Bool = false, _ build: () -> Any) -> [String] {
    let describer = __Describer(showsMarks: showsMarks)
    describer.report(title, build())
    return describer.out
}

