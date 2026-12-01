import SafeDI
@testable import Catalog
@testable import Storefront
import Foundation
import SafeDI

// PROBE_LAPS bounds how often the walk goes round one edge (default 3); a graph whose cycles fan out needs 1.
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
            for child in children where child.label != "differentialValueCreationStamp" {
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

final class __ProbePriceFormatter: PriceFormatter, @unchecked Sendable { func format(_ cents: Int) -> String { "probe \(cents)" } }
final class __ProbeAnalytics: Analytics, @unchecked Sendable { func record(_ event: String) {} }
__forwardedCallers.append(("Storefront.Int", { value -> ((Any) -> Any)? in (value as? Instantiator<CheckoutScreen>).map { builder in { builder.instantiate($0 as! Int) } } ?? (value as? SendableInstantiator<CheckoutScreen>).map { builder in { builder.instantiate($0 as! Int) } } }))
__forwardedCallers.append(("Catalog.String", { value -> ((Any) -> Any)? in (value as? Instantiator<ProductRow>).map { builder in { builder.instantiate($0 as! String) } } ?? (value as? SendableInstantiator<ProductRow>).map { builder in { builder.instantiate($0 as! String) } } }))
__constructedSamples["Catalog.String"] = "probe" as String
__constructedSamples["Storefront.Int"] = 4242 as Int
// probes
_ = __probe("CatalogList.mock()", showsMarks: true) { CatalogList.mock() }
_ = __probe("CatalogList.mock(flat.formatter)", showsMarks: true) { CatalogList.mock(formatter: __mark(__ProbePriceFormatter(), "flat.formatter")) }
_ = __probe("CatalogList.mock(formatter.currencyCode)", showsMarks: true) { CatalogList.mock(safeDIOverrides: .init(formatter: .init(currencyCode: "probe"))) }
_ = __probe("CatalogList.mock(formatter.safeDIBuilder)", showsMarks: true) { CatalogList.mock(safeDIOverrides: .init(formatter: .init({ a0 in __mark(CurrencyFormatter(currencyCode: a0), "formatter.safeDIBuilder") }))) }
_ = __probe("CatalogList.mock(rowBuilder)", showsMarks: true) { CatalogList.mock(safeDIOverrides: .init(rowBuilder: { a0, a1 in __mark(ProductRow(productID: a0, formatter: a1), "rowBuilder") })) }
_ = __probe("CatalogList.mock(cache.capacity)", showsMarks: true) { CatalogList.mock(safeDIOverrides: .init(cache: .init(capacity: 4242))) }
_ = __probe("CatalogList.mock(cache.safeDIBuilder)", showsMarks: true) { CatalogList.mock(safeDIOverrides: .init(cache: .init({ a0 in __mark(ProductCache(capacity: a0), "cache.safeDIBuilder") }))) }
_ = __probe("CatalogList.mock(detail.reviews)", showsMarks: true) { CatalogList.mock(safeDIOverrides: .init(detail: .init(reviews: { a0 in __mark(ReviewLoader(cache: a0), "detail.reviews") }))) }
_ = __probe("CatalogList.mock(detail.safeDIBuilder)", showsMarks: true) { CatalogList.mock(safeDIOverrides: .init(detail: .init({ a0, a1 in __mark(ProductDetail(formatter: a0, reviews: a1), "detail.safeDIBuilder") }))) }
_ = __probe("CatalogList.mock(every field)", showsMarks: true) { CatalogList.mock(formatter: __mark(__ProbePriceFormatter(), "flat.formatter"), safeDIOverrides: .init(formatter: .init(currencyCode: "probe", { a0 in __mark(CurrencyFormatter(currencyCode: a0), "formatter.safeDIBuilder") }), rowBuilder: { a0, a1 in __mark(ProductRow(productID: a0, formatter: a1), "rowBuilder") }, cache: .init(capacity: 4242, { a0 in __mark(ProductCache(capacity: a0), "cache.safeDIBuilder") }), detail: .init(reviews: { a0 in __mark(ReviewLoader(cache: a0), "detail.reviews") }, { a0, a1 in __mark(ProductDetail(formatter: a0, reviews: a1), "detail.safeDIBuilder") }))) }
_ = __probe("CurrencyFormatter.mock()", showsMarks: true) { CurrencyFormatter.mock() }
_ = __probe("CurrencyFormatter.mock(flat.currencyCode)", showsMarks: true) { CurrencyFormatter.mock(currencyCode: "probe") }
_ = __probe("ProductCache.mock()", showsMarks: true) { ProductCache.mock() }
_ = __probe("ProductCache.mock(flat.capacity)", showsMarks: true) { ProductCache.mock(capacity: 4242) }
_ = __probe("ProductDetail.mock()", showsMarks: true) { ProductDetail.mock() }
_ = __probe("ProductDetail.mock(flat.cache)", showsMarks: true) { ProductDetail.mock(cache: __mark(ProductCache(capacity: 4242), "flat.cache")) }
_ = __probe("ProductDetail.mock(flat.formatter)", showsMarks: true) { ProductDetail.mock(formatter: __mark(__ProbePriceFormatter(), "flat.formatter")) }
_ = __probe("ProductDetail.mock(reviews)", showsMarks: true) { ProductDetail.mock(safeDIOverrides: .init(reviews: { a0 in __mark(ReviewLoader(cache: a0), "reviews") })) }
_ = __probe("ProductDetail.mock(formatter.currencyCode)", showsMarks: true) { ProductDetail.mock(safeDIOverrides: .init(formatter: .init(currencyCode: "probe"))) }
_ = __probe("ProductDetail.mock(formatter.safeDIBuilder)", showsMarks: true) { ProductDetail.mock(safeDIOverrides: .init(formatter: .init({ a0 in __mark(CurrencyFormatter(currencyCode: a0), "formatter.safeDIBuilder") }))) }
_ = __probe("ProductDetail.mock(every field)", showsMarks: true) { ProductDetail.mock(cache: __mark(ProductCache(capacity: 4242), "flat.cache"), formatter: __mark(__ProbePriceFormatter(), "flat.formatter"), safeDIOverrides: .init(reviews: { a0 in __mark(ReviewLoader(cache: a0), "reviews") }, formatter: .init(currencyCode: "probe", { a0 in __mark(CurrencyFormatter(currencyCode: a0), "formatter.safeDIBuilder") }))) }
_ = __probe("ProductRow.mock()", showsMarks: true) { ProductRow.mock(productID: "probe") }
_ = __probe("ProductRow.mock(flat.formatter)", showsMarks: true) { ProductRow.mock(productID: "probe", formatter: __mark(__ProbePriceFormatter(), "flat.formatter")) }
_ = __probe("ProductRow.mock(formatter.currencyCode)", showsMarks: true) { ProductRow.mock(productID: "probe", safeDIOverrides: .init(formatter: .init(currencyCode: "probe"))) }
_ = __probe("ProductRow.mock(formatter.safeDIBuilder)", showsMarks: true) { ProductRow.mock(productID: "probe", safeDIOverrides: .init(formatter: .init({ a0 in __mark(CurrencyFormatter(currencyCode: a0), "formatter.safeDIBuilder") }))) }
_ = __probe("ProductRow.mock(every field)", showsMarks: true) { ProductRow.mock(productID: "probe", formatter: __mark(__ProbePriceFormatter(), "flat.formatter"), safeDIOverrides: .init(formatter: .init(currencyCode: "probe", { a0 in __mark(CurrencyFormatter(currencyCode: a0), "formatter.safeDIBuilder") }))) }
_ = __probe("Cart.mock()", showsMarks: true) { Cart.mock() }
_ = __probe("Cart.mock(cache.capacity)", showsMarks: true) { Cart.mock(safeDIOverrides: .init(cache: .init(capacity: 4242))) }
_ = __probe("Cart.mock(cache.safeDIBuilder)", showsMarks: true) { Cart.mock(safeDIOverrides: .init(cache: .init({ a0 in __mark(ProductCache(capacity: a0), "cache.safeDIBuilder") }))) }
_ = __probe("Cart.mock(analytics)", showsMarks: true) { Cart.mock(safeDIOverrides: .init(analytics: { __mark(__ProbeAnalytics(), "analytics") })) }
_ = __probe("Cart.mock(every field)", showsMarks: true) { Cart.mock(safeDIOverrides: .init(cache: .init(capacity: 4242, { a0 in __mark(ProductCache(capacity: a0), "cache.safeDIBuilder") }), analytics: { __mark(__ProbeAnalytics(), "analytics") })) }
_ = __probe("CheckoutScreen.mock()", showsMarks: true) { CheckoutScreen.mock(total: 4242) }
_ = __probe("CheckoutScreen.mock(formatter.currencyCode)", showsMarks: true) { CheckoutScreen.mock(total: 4242, safeDIOverrides: .init(formatter: .init(currencyCode: "probe"))) }
_ = __probe("CheckoutScreen.mock(formatter.safeDIBuilder)", showsMarks: true) { CheckoutScreen.mock(total: 4242, safeDIOverrides: .init(formatter: .init({ a0 in __mark(CurrencyFormatter(currencyCode: a0), "formatter.safeDIBuilder") }))) }
_ = __probe("CheckoutScreen.mock(analytics)", showsMarks: true) { CheckoutScreen.mock(total: 4242, safeDIOverrides: .init(analytics: { __mark(__ProbeAnalytics(), "analytics") })) }
_ = __probe("CheckoutScreen.mock(cache.capacity)", showsMarks: true) { CheckoutScreen.mock(total: 4242, safeDIOverrides: .init(cache: .init(capacity: 4242))) }
_ = __probe("CheckoutScreen.mock(cache.safeDIBuilder)", showsMarks: true) { CheckoutScreen.mock(total: 4242, safeDIOverrides: .init(cache: .init({ a0 in __mark(ProductCache(capacity: a0), "cache.safeDIBuilder") }))) }
_ = __probe("CheckoutScreen.mock(cart)", showsMarks: true) { CheckoutScreen.mock(total: 4242, safeDIOverrides: .init(cart: { a0, a1 in __mark(Cart(cache: a0, analytics: a1), "cart") })) }
_ = __probe("CheckoutScreen.mock(every field)", showsMarks: true) { CheckoutScreen.mock(total: 4242, safeDIOverrides: .init(formatter: .init(currencyCode: "probe", { a0 in __mark(CurrencyFormatter(currencyCode: a0), "formatter.safeDIBuilder") }), analytics: { __mark(__ProbeAnalytics(), "analytics") }, cache: .init(capacity: 4242, { a0 in __mark(ProductCache(capacity: a0), "cache.safeDIBuilder") }), cart: { a0, a1 in __mark(Cart(cache: a0, analytics: a1), "cart") })) }
_ = __probe("StoreApp.mock()", showsMarks: true) { StoreApp.mock() }
_ = __probe("StoreApp.mock(formatter.currencyCode)", showsMarks: true) { StoreApp.mock(safeDIOverrides: .init(formatter: .init(currencyCode: "probe"))) }
_ = __probe("StoreApp.mock(formatter.safeDIBuilder)", showsMarks: true) { StoreApp.mock(safeDIOverrides: .init(formatter: .init({ a0 in __mark(CurrencyFormatter(currencyCode: a0), "formatter.safeDIBuilder") }))) }
_ = __probe("StoreApp.mock(cache.capacity)", showsMarks: true) { StoreApp.mock(safeDIOverrides: .init(cache: .init(capacity: 4242))) }
_ = __probe("StoreApp.mock(cache.safeDIBuilder)", showsMarks: true) { StoreApp.mock(safeDIOverrides: .init(cache: .init({ a0 in __mark(ProductCache(capacity: a0), "cache.safeDIBuilder") }))) }
_ = __probe("StoreApp.mock(analytics)", showsMarks: true) { StoreApp.mock(safeDIOverrides: .init(analytics: { __mark(__ProbeAnalytics(), "analytics") })) }
_ = __probe("StoreApp.mock(catalog.rowBuilder)", showsMarks: true) { StoreApp.mock(safeDIOverrides: .init(catalog: .init(rowBuilder: { a0, a1 in __mark(ProductRow(productID: a0, formatter: a1), "catalog.rowBuilder") }))) }
_ = __probe("StoreApp.mock(catalog.cache.capacity)", showsMarks: true) { StoreApp.mock(safeDIOverrides: .init(catalog: .init(cache: .init(capacity: 4242)))) }
_ = __probe("StoreApp.mock(catalog.cache.safeDIBuilder)", showsMarks: true) { StoreApp.mock(safeDIOverrides: .init(catalog: .init(cache: .init({ a0 in __mark(ProductCache(capacity: a0), "catalog.cache.safeDIBuilder") })))) }
_ = __probe("StoreApp.mock(catalog.detail.reviews)", showsMarks: true) { StoreApp.mock(safeDIOverrides: .init(catalog: .init(detail: .init(reviews: { a0 in __mark(ReviewLoader(cache: a0), "catalog.detail.reviews") })))) }
_ = __probe("StoreApp.mock(catalog.detail.safeDIBuilder)", showsMarks: true) { StoreApp.mock(safeDIOverrides: .init(catalog: .init(detail: .init({ a0, a1 in __mark(ProductDetail(formatter: a0, reviews: a1), "catalog.detail.safeDIBuilder") })))) }
_ = __probe("StoreApp.mock(catalog.safeDIBuilder)", showsMarks: true) { StoreApp.mock(safeDIOverrides: .init(catalog: .init({ a0, a1, a2, a3 in __mark(CatalogList(rowBuilder: a0, cache: a1, formatter: a2, detail: a3), "catalog.safeDIBuilder") }))) }
_ = __probe("StoreApp.mock(cart)", showsMarks: true) { StoreApp.mock(safeDIOverrides: .init(cart: { a0, a1 in __mark(Cart(cache: a0, analytics: a1), "cart") })) }
_ = __probe("StoreApp.mock(checkoutBuilder)", showsMarks: true) { StoreApp.mock(safeDIOverrides: .init(checkoutBuilder: { a0, a1, a2, a3 in __mark(CheckoutScreen(total: a0, formatter: a1, cart: a2, analytics: a3), "checkoutBuilder") })) }
_ = __probe("StoreApp.mock(every field)", showsMarks: true) { StoreApp.mock(safeDIOverrides: .init(formatter: .init(currencyCode: "probe", { a0 in __mark(CurrencyFormatter(currencyCode: a0), "formatter.safeDIBuilder") }), cache: .init(capacity: 4242, { a0 in __mark(ProductCache(capacity: a0), "cache.safeDIBuilder") }), analytics: { __mark(__ProbeAnalytics(), "analytics") }, catalog: .init(rowBuilder: { a0, a1 in __mark(ProductRow(productID: a0, formatter: a1), "catalog.rowBuilder") }, cache: .init(capacity: 4242, { a0 in __mark(ProductCache(capacity: a0), "catalog.cache.safeDIBuilder") }), detail: .init(reviews: { a0 in __mark(ReviewLoader(cache: a0), "catalog.detail.reviews") }, { a0, a1 in __mark(ProductDetail(formatter: a0, reviews: a1), "catalog.detail.safeDIBuilder") }), { a0, a1, a2, a3 in __mark(CatalogList(rowBuilder: a0, cache: a1, formatter: a2, detail: a3), "catalog.safeDIBuilder") }), cart: { a0, a1 in __mark(Cart(cache: a0, analytics: a1), "cart") }, checkoutBuilder: { a0, a1, a2, a3 in __mark(CheckoutScreen(total: a0, formatter: a1, cart: a2, analytics: a3), "checkoutBuilder") })) }
