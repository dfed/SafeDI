// Distributed under the MIT License
//
// Permission is hereby granted, free of charge, to any person obtaining a copy
// of this software and associated documentation files (the "Software"), to deal
// in the Software without restriction, including without limitation the rights
// to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
// copies of the Software, and to permit persons to whom the Software is
// furnished to do so, subject to the following conditions:
//
// The above copyright notice and this permission notice shall be included in all
// copies or substantial portions of the Software.
//
// THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
// IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
// FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
// AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
// LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
// OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
// SOFTWARE.

/// The comparator's own copy of the declaration of the places a mock's cycles enter, as
/// `MockEnteredSlot.mockEnteredPlacesDeclaration(form:entersNearest:passes:leavesOut:keepsHanded:slotCount:)` writes it, so that the
/// comparator reads only a text the generator writes and models it (`MockProgramRun`) rather than running it.
/// `MockProgramComparisonTests` checks the copy against the generator's for every argument.
public enum MockProgramEnteredPlaces {
	public enum Form: CaseIterable, Sendable {
		case plain
		case sendable
		case sendableBesidePlain

		var isPlain: Bool {
			self != .sendableBesidePlain
		}

		var placeTypeName: String {
			isPlain ? "__safeDI_Place" : "__safeDI_SendablePlace"
		}

		var configuredTypeName: String {
			isPlain ? "__safeDI_Configured" : "__safeDI_SendableConfigured"
		}

		var enteredTypeName: String {
			isPlain ? "__safeDI_Entered" : "__safeDI_SendableEntered"
		}

		var noneEnteredName: String {
			isPlain ? "__safeDI_entered" : "__safeDI_enteredSendable"
		}
	}

	/// The form whose declaration, for some arguments, is exactly `lines`.
	public static func form(declaredBy lines: [String]) -> MockProgramEnteredFormName? {
		let words = max(1, lines.count(where: { $0.hasPrefix("    let entered") }))
		for form in Form.allCases {
			for entersNearest in [false, true] {
				for passes in [false, true] {
					for leavesOut in [false, true] {
						for keepsHanded in [false, true] where Self.lines(form: form, entersNearest: entersNearest, passes: passes, leavesOut: leavesOut, keepsHanded: keepsHanded, slotCount: words * 64) == lines {
							return form == .sendableBesidePlain ? .sendableBesidePlain : .plain
						}
					}
				}
			}
		}
		return nil
	}

	public static func lines(form: Form, entersNearest: Bool, passes: Bool, leavesOut: Bool, keepsHanded: Bool, slotCount: Int) -> [String] {
		let indent = "    "
		let isSendable = form != .plain
		let place = form.placeTypeName
		let configured = form.configuredTypeName
		let entered = form.enteredTypeName
		let made = "__safeDI_Made"
		let configuration = "configuration"
		let nearestOfType = "nearestOfType"
		let keepsHandedParameter = keepsHanded ? ", keepsHanded: Bool = false" : ""
		let handed = isSendable ? "<Handed: Sendable>" : "<Handed>"
		let isLeftOut = "isLeftOut"
		// What each place and value made of a value that may be left out carries on.
		let carriedOn = leavesOut ? ", \(isLeftOut): \(isLeftOut)" : ""
		// A call keeps what it is handed only where the places it is entered from were not entered left out.
		let readsNearest = keepsHanded ? (leavesOut ? "\(nearestOfType), !keepsHanded || \(isLeftOut)" : "\(nearestOfType), !keepsHanded") : nearestOfType
		let anyValue = isSendable ? "any Sendable" : "Any"
		let words = 0..<max(1, (slotCount + 63) / 64)
		var lines = [String]()
		if isSendable {
			lines += [
				"nonisolated struct \(configured)<Configuration: Sendable>: Sendable {",
				"\(indent)let \(configuration): Configuration",
				"}",
			]
		} else {
			lines += [
				"final class \(made)<Configuration> {",
				"\(indent)init(_ make: @escaping () -> Configuration) {",
				"\(indent)\(indent)self.make = make",
				"\(indent)}",
				"\(indent)lazy var \(configuration): Configuration = make()",
				"\(indent)let make: () -> Configuration",
				"}",
				"struct \(configured)<Configuration> {",
				"\(indent)let made: \(made)<Configuration>",
				"}",
			]
		}
		lines += [
			isSendable ? "nonisolated final class \(place): Sendable {" : "final class \(place) {",
			"\(indent)let slot: Int?",
			"\(indent)let isNearestOfType: Bool",
			"\(indent)let configured: \(anyValue)",
			"\(indent)let above: \(place)?",
			"\(indent)let jump: \(place)?",
			"\(indent)let nearestOfTypeAbove: \(place)?",
			"\(indent)let configuredType: ObjectIdentifier",
			"\(indent)let nearestOfEachTypeAbove: [ObjectIdentifier: \(place)]",
			"\(indent)let depth: Int",
		]
		if leavesOut {
			lines.append("\(indent)let \(isLeftOut): Bool")
		}
		lines += words.map { "\(indent)let entered\($0): UInt64" }
		lines += [
			"\(indent)init(slot: Int?, isNearestOfType: Bool, configured: \(anyValue)\(leavesOut ? ", \(isLeftOut): Bool" : ""), above: \(place)?) {",
			"\(indent)\(indent)self.slot = slot",
			"\(indent)\(indent)self.isNearestOfType = isNearestOfType",
			"\(indent)\(indent)self.configured = configured",
			"\(indent)\(indent)self.above = above",
		]
		if leavesOut {
			lines.append("\(indent)\(indent)self.\(isLeftOut) = \(isLeftOut)")
		}
		lines += [
			"\(indent)\(indent)let depthAbove = above?.depth ?? 0",
			"\(indent)\(indent)let near = above?.jump",
			"\(indent)\(indent)let nearDepth = near?.depth ?? 0",
			"\(indent)\(indent)depth = depthAbove + 1",
			"\(indent)\(indent)jump = depthAbove - nearDepth == nearDepth - (near?.jump?.depth ?? 0) ? near?.jump : above",
			"\(indent)\(indent)let nearestAbove = above.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }",
			"\(indent)\(indent)nearestOfTypeAbove = nearestAbove",
			"\(indent)\(indent)configuredType = ObjectIdentifier(type(of: configured))",
			"\(indent)\(indent)if isNearestOfType, let nearestAbove {",
			"\(indent)\(indent)\(indent)var nearestOfEachType = nearestAbove.nearestOfEachTypeAbove",
			"\(indent)\(indent)\(indent)nearestOfEachType[nearestAbove.configuredType] = nearestAbove",
			"\(indent)\(indent)\(indent)nearestOfEachTypeAbove = nearestOfEachType",
			"\(indent)\(indent)} else {",
			"\(indent)\(indent)\(indent)nearestOfEachTypeAbove = [:]",
			"\(indent)\(indent)}",
			"\(indent)\(indent)let word = slot.map { $0 >> 6 } ?? -1",
			"\(indent)\(indent)let bit: UInt64 = slot.map { 1 << UInt64($0 & 63) } ?? 0",
		]
		lines += words.map { "\(indent)\(indent)entered\($0) = (above?.entered\($0) ?? 0) | (word == \($0) ? bit : 0)" }
		lines += [
			"\(indent)}",
			"\(indent)func has(_ slot: Int) -> Bool {",
			"\(indent)\(indent)let bit: UInt64 = 1 << UInt64(slot & 63)",
			"\(indent)\(indent)switch slot >> 6 {",
		]
		lines += words.map { "\(indent)\(indent)case \($0): return entered\($0) & bit != 0" }
		lines += [
			"\(indent)\(indent)default: return false",
			"\(indent)\(indent)}",
			"\(indent)}",
			"}",
		]
		if isSendable {
			lines += [
				"nonisolated struct \(entered)<Configuration: Sendable>: Sendable {",
				"\(indent)let \(configuration): Configuration",
				"\(indent)var top: \(place)?",
			]
			if leavesOut {
				lines.append("\(indent)var \(isLeftOut) = false")
				lines.append("\(indent)var \("leavingOut"): \(entered)<Configuration> { .init(\(configuration): \(configuration), top: top, \(isLeftOut): true) }")
			}
			lines += [
				"\(indent)func nearest\(handed)(_: Handed.Type) -> Handed? {",
				"\(indent)\(indent)let type = ObjectIdentifier(\(configured)<Handed>.self)",
				"\(indent)\(indent)var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }",
				"\(indent)\(indent)if let candidate = place, candidate.configuredType != type {",
				"\(indent)\(indent)\(indent)place = candidate.nearestOfEachTypeAbove[type]",
				"\(indent)\(indent)}",
				leavesOut
					? "\(indent)\(indent)guard let place, let found = place.configured as? \(configured)<Handed>, !place.\(isLeftOut) else { return nil }"
					: "\(indent)\(indent)guard let place, let found = place.configured as? \(configured)<Handed> else { return nil }",
				"\(indent)\(indent)return found.\(configuration)",
				"\(indent)}",
				"\(indent)func \("entering")\(handed)(_ slot: Int, _ handed: @autoclosure () -> Handed, \(nearestOfType): Bool = false\(keepsHandedParameter)) -> \(entered)<Handed> {",
				"\(indent)\(indent)if var place = top, place.has(slot) {",
				"\(indent)\(indent)\(indent)while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {",
				"\(indent)\(indent)\(indent)\(indent)place = next",
				"\(indent)\(indent)\(indent)}",
				"\(indent)\(indent)\(indent)if let found = place.configured as? \(configured)<Handed> {",
				leavesOut
					? "\(indent)\(indent)\(indent)\(indent)return .init(\(configuration): place.\(isLeftOut) ? handed() : found.\(configuration), top: place, \(isLeftOut): place.\(isLeftOut))"
					: "\(indent)\(indent)\(indent)\(indent)return .init(\(configuration): found.\(configuration), top: place)",
				"\(indent)\(indent)\(indent)}",
				"\(indent)\(indent)}",
				"\(indent)\(indent)if \(readsNearest), let nearest = nearest(Handed.self) {",
				"\(indent)\(indent)\(indent)return .init(\(configuration): nearest, top: \(place)(slot: slot, isNearestOfType: true, configured: \(configured)(\(configuration): nearest)\(leavesOut ? ", \(isLeftOut): false" : ""), above: top))",
				"\(indent)\(indent)}",
				"\(indent)\(indent)let \(configuration) = handed()",
				"\(indent)\(indent)return .init(\(configuration): \(configuration), top: \(place)(slot: slot, isNearestOfType: \(nearestOfType), configured: \(configured)(\(configuration): \(configuration))\(carriedOn), above: top)\(carriedOn))",
				"\(indent)}",
			]
			if entersNearest {
				lines.append("\(indent)func \("enteringNearest")\(handed)(_ handed: Handed) -> \(entered)<Handed> {")
				lines.append("\(indent)\(indent).init(\(configuration): handed, top: \(place)(slot: nil, isNearestOfType: true, configured: \(configured)(\(configuration): handed)\(carriedOn), above: top)\(carriedOn))")
				lines.append("\(indent)}")
			}
			if passes {
				lines.append("\(indent)func \("passing")\(handed)(_ handed: Handed) -> \(entered)<Handed> {")
				lines.append("\(indent)\(indent).init(\(configuration): handed, top: top\(carriedOn))")
				lines.append("\(indent)}")
			}
		} else {
			// The plain form holds each configuration in a box that makes it the first time it is read, and never where
			// nothing reads it: the walk makes no configuration where no override reaches, so an empty configuration a
			// call hands along an edge the configurations leave out, whose defaults may have effects, is made only where
			// a construction reads it, as the walk's construction evaluates its own defaults.
			lines += [
				"struct \(entered)<Configuration> {",
				"\(indent)init(\(configuration): @autoclosure @escaping () -> Configuration, top: \(place)? = nil\(leavesOut ? ", \(isLeftOut): Bool = false" : "")) {",
				"\(indent)\(indent)self.init(made: \(made)(\(configuration)), top: top\(carriedOn))",
				"\(indent)}",
				"\(indent)init(made: \(made)<Configuration>, top: \(place)?\(leavesOut ? ", \(isLeftOut): Bool = false" : "")) {",
				"\(indent)\(indent)self.made = made",
				"\(indent)\(indent)self.top = top",
			]
			if leavesOut {
				lines.append("\(indent)\(indent)self.\(isLeftOut) = \(isLeftOut)")
			}
			lines += [
				"\(indent)}",
				"\(indent)let made: \(made)<Configuration>",
				"\(indent)var \(configuration): Configuration { made.\(configuration) }",
				"\(indent)let top: \(place)?",
			]
			if leavesOut {
				lines.append("\(indent)let \(isLeftOut): Bool")
				lines.append("\(indent)var \("leavingOut"): \(entered)<Configuration> { .init(made: made, top: top, \(isLeftOut): true) }")
			}
			lines += [
				"\(indent)func nearest\(handed)(_: Handed.Type) -> \(made)<Handed>? {",
				"\(indent)\(indent)let type = ObjectIdentifier(\(configured)<Handed>.self)",
				"\(indent)\(indent)var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }",
				"\(indent)\(indent)if let candidate = place, candidate.configuredType != type {",
				"\(indent)\(indent)\(indent)place = candidate.nearestOfEachTypeAbove[type]",
				"\(indent)\(indent)}",
				leavesOut
					? "\(indent)\(indent)guard let place, let found = place.configured as? \(configured)<Handed>, !place.\(isLeftOut) else { return nil }"
					: "\(indent)\(indent)guard let place, let found = place.configured as? \(configured)<Handed> else { return nil }",
				"\(indent)\(indent)return found.made",
				"\(indent)}",
				"\(indent)func \("entering")\(handed)(_ slot: Int, _ handed: @autoclosure @escaping () -> Handed, \(nearestOfType): Bool = false\(keepsHandedParameter)) -> \(entered)<Handed> {",
				"\(indent)\(indent)if var place = top, place.has(slot) {",
				"\(indent)\(indent)\(indent)while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {",
				"\(indent)\(indent)\(indent)\(indent)place = next",
				"\(indent)\(indent)\(indent)}",
				"\(indent)\(indent)\(indent)if let found = place.configured as? \(configured)<Handed> {",
				leavesOut
					? "\(indent)\(indent)\(indent)\(indent)return .init(made: place.\(isLeftOut) ? \(made)(handed) : found.made, top: place, \(isLeftOut): place.\(isLeftOut))"
					: "\(indent)\(indent)\(indent)\(indent)return .init(made: found.made, top: place)",
				"\(indent)\(indent)\(indent)}",
				"\(indent)\(indent)}",
				"\(indent)\(indent)if \(readsNearest), let nearest = nearest(Handed.self) {",
				"\(indent)\(indent)\(indent)return .init(made: nearest, top: \(place)(slot: slot, isNearestOfType: true, configured: \(configured)(made: nearest)\(leavesOut ? ", \(isLeftOut): false" : ""), above: top))",
				"\(indent)\(indent)}",
				"\(indent)\(indent)let made = \(made)(handed)",
				"\(indent)\(indent)return .init(made: made, top: \(place)(slot: slot, isNearestOfType: \(nearestOfType), configured: \(configured)(made: made)\(carriedOn), above: top)\(carriedOn))",
				"\(indent)}",
			]
			if entersNearest {
				lines.append("\(indent)func \("enteringNearest")\(handed)(_ handed: @autoclosure @escaping () -> Handed) -> \(entered)<Handed> {")
				lines.append("\(indent)\(indent)let made = \(made)(handed)")
				lines.append("\(indent)\(indent)return .init(made: made, top: \(place)(slot: nil, isNearestOfType: true, configured: \(configured)(made: made)\(carriedOn), above: top)\(carriedOn))")
				lines.append("\(indent)}")
			}
			if passes {
				lines.append("\(indent)func \("passing")\(handed)(_ handed: @autoclosure @escaping () -> Handed) -> \(entered)<Handed> {")
				lines.append("\(indent)\(indent).init(made: \(made)(handed), top: top\(carriedOn))")
				lines.append("\(indent)}")
			}
		}
		lines.append("}")
		lines.append("let \(form.noneEnteredName) = \(entered)(\(configuration): ())")
		return lines
	}
}
