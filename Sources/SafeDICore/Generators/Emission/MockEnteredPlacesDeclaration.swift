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

/// The declarations a mock root's functions on its tree's cycles enter places with (`MockEnteredSlot`).
extension MockEnteredSlot {
	/// The lines, unindented, a mock root writes once before its functions where its tree holds a cycle: a struct that
	/// boxes a place's configuration; a class of the places entered along one path, each pointing at the one above it; a
	/// struct that pairs a configuration with the nearest of those places, which a function on a cycle is handed in one
	/// argument; and the value of that struct `mock()`'s own body hands on, with no place entered.
	///
	/// A place holds the number of the slot it was entered under, `nil` for a place entered only as the nearest of its
	/// type, and its configuration, boxed so that a cast to the box finds a place of one configuration type alone: a cast
	/// to a configuration type that is optional would find a `nil` of any other. `entering` returns the place entered
	/// before under a slot, with the places as they were when it was entered, and otherwise enters a new one, with the
	/// nearest configuration of its type where told to look for one, else the configuration handed, which it evaluates
	/// only then.
	///
	/// Looking a slot up does not grow with the places entered. Each place holds a bit per slot, set where the slot is
	/// entered at it or above it, so a slot not entered is one test and no walk. A path holds a slot once, since a call
	/// that finds it returns to it, so the places that hold a slot's bit are the slot's place and all beneath it, and the
	/// walk up to it skips: each place also points at one farther up (`jump`), at the distances of a skew binary number,
	/// and the walk takes that pointer wherever its place still holds the bit. It looks at a number of places that grows
	/// with the logarithm of the places entered (`entered_looksAtPlacesByTheLogarithmOfTheRing_whenALapClosesOnItsFirstFunction`).
	/// A place is immutable and made once, when entered; finding one makes nothing.
	///
	/// Where some place may be entered left out, the struct a function is handed and each place also say whether the
	/// place was: a call along an edge the configurations leave out enters its place from `leavingOut`, and every value
	/// entered from one that is left out is left out too, until a call closes on a place entered before that is not, or
	/// enters, for the nearest of its type, beneath one that is not: that place takes the nearest's configuration and is
	/// not left out, as the walk's function for a type built again beneath itself reads the overrides of the one above.
	/// A place entered left out keeps the configuration each call that is left out too hands, never one entered before: the
	/// walk leaves every other construction beneath such an edge to its initializer's own defaults, evaluated again each
	/// time. A call that is not left out, from a place that read the nearest of its type, returns the configuration the
	/// place was entered with, never the field it hands: the walk's function for that place reads no override. The nearest
	/// place of a type is the first of that type going up, taken only where it is not left out.
	///
	/// Looking the nearest place of a type up does not grow with the places entered either. A place entered for the nearest
	/// of its type keeps, by the type of the configuration it boxes, the nearest such place of each other type above it
	/// (`nearestOfEachTypeAbove`), made once from the one above, so the lookup looks at the nearest such place and then at
	/// most one more (`entered_looksAtOnePlaceForTheNearestOfItsType_whenEveryOtherTypeOfTheRingIsEnteredAbove`). A
	/// configuration type is a cast's: the box of one type is cast only to the box of that type.
	///
	/// The text follows the five arguments and nothing else, so it is one text on every run.
	/// - Parameter form: Whether the places take their `Sendable` form, where a function that is handed them is `@Sendable`
	///   or builds a value an actor is sent: the three types are then `Sendable`, and a place holds `any Sendable`. In either
	///   form they are `nonisolated`, so that a `nonisolated` function can enter a place in a module whose declarations
	///   default to the main actor. The `Sendable` twin of plain places is named apart from them (`MockEnteredPlacesDeclarationForm`).
	/// - Parameter entersNearest: Whether some function on no cycle enters the nearest place of its type alone.
	/// - Parameter passes: Whether some function only hands the places on.
	/// - Parameter leavesOut: Whether some place may be entered left out.
	/// - Parameter findsNearestLeftOut: Whether some call has its place entered left out where the nearest place of its type was
	///   left out, with the configuration of that one (`MockEnteredPlacesUse.findsNearestLeftOut`). Only calls that take the
	///   `Sendable` forms do.
	/// - Parameter leavesRepeatsOut: Whether, where calls read their own field first, a call that repeats a place no override
	///   reaches also hands a configuration without overrides, which is entered in place of its own field.
	/// - Parameter sharesWalkKeys: Whether some call hands the number of a walk key that its slot shares with others. A place
	///   sets that number's bit too, so one test says whether a place of any of these slots is entered above, however many
	///   there are.
	/// - Parameter tellsConstructionsApart: Whether some call names the way it builds its type, where loops build a type with
	///   its initializer and with its hand-written mock method. A place keeps it.
	/// - Parameter hidesValues: Whether some type of the loops hides a value that a test sets from what it builds. The places
	///   and the struct then say which values are hidden there (`hidingValuesFunction(form:leavesOut:)`), and a call that
	///   returns to a place entered before finds what was hidden at that place.
	/// - Parameter keepsValuesHidden: Whether some type of the loops builds such a value for a type beneath it that the loop
	///   goes on from. The value stays hidden from there on, also at a place entered before.
	/// - Parameter slotCount: How many slots the root's calls enter, numbered from zero, and walk keys these share, numbered
	///   after them (`numberCount(slotCount:sharedWalkKeys:)`). A place holds one `UInt64` of bits per 64 of them.
	static func mockEnteredPlacesDeclaration(form: MockEnteredPlacesDeclarationForm, entersNearest: Bool, passes: Bool, leavesOut: Bool, findsNearestLeftOut: Bool = false, leavesRepeatsOut: Bool = false, readsFieldBeforeNearest: Bool = false, sharesWalkKeys: Bool = false, tellsConstructionsApart: Bool = false, hidesValues: Bool = false, keepsValuesHidden: Bool = false, slotCount: Int) -> [String] {
		let indent = ScopeGenerator.standardIndent
		let isSendable = form != .plain
		let place = form.placeTypeName
		let configured = form.configuredTypeName
		let entered = form.enteredTypeName
		let made = ReservedName.mockEnteredMadeTypeName
		let configuration = ReservedName.mockEnteredConfigurationMemberName
		let nearestOfType = ReservedName.mockEnteringNearestOfTypeArgumentLabel
		let nearestLeftOut = ReservedName.mockEnteringNearestLeftOutArgumentLabel
		let handed = isSendable ? "<Handed: Sendable>" : "<Handed>"
		let isLeftOut = ReservedName.mockEnteredIsLeftOutMemberName
		// What each place and value made of a value that may be left out carries on.
		let hidden = ReservedName.mockEnteredHiddenValuesMemberName
		let hiddenOfPlace = hiddenValuesOfPlace(hidesValues: hidesValues, keepsValuesHidden: keepsValuesHidden)
		let hiddenCarriedOn = hidesValues ? ", \(hidden): \(hidden)" : ""
		let carriedOn = (leavesOut ? ", \(isLeftOut): \(isLeftOut)" : "") + hiddenCarriedOn
		let isNearestFound = findsNearestLeftOut ? "place.\(isLeftOut) == \(isLeftOut)" : "!place.\(isLeftOut)"
		let anyValue = isSendable ? "any Sendable" : "Any"
		let sharedWalkKey = ReservedName.mockEnteringSharingWalkKeyArgumentLabel
		let builtAlike = ReservedName.mockEnteringBuiltAlikeArgumentLabel
		let words = 0..<max(1, (slotCount + 63) / 64)
		var lines = [String]()
		if isSendable {
			lines += [
				"nonisolated struct \(configured)<Configuration: Sendable>: Sendable {",
				"\(indent)let \(configuration): Configuration",
				"}",
			]
		} else {
			lines += madeDeclaration + [
				"nonisolated struct \(configured)<Configuration> {",
				"\(indent)let made: \(made)<Configuration>",
				"}",
			]
		}
		lines += [
			isSendable ? "nonisolated final class \(place): Sendable {" : "nonisolated final class \(place) {",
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
		if hidesValues {
			lines.append("\(indent)let \(hidden): Set<Int>")
		}
		if tellsConstructionsApart {
			lines.append("\(indent)let \(builtAlike): Int?")
		}
		lines += words.map { "\(indent)let entered\($0): UInt64" }
		lines += [
			"\(indent)init(slot: Int?, isNearestOfType: Bool, configured: \(anyValue)\(leavesOut ? ", \(isLeftOut): Bool" : "")\(hidesValues ? ", \(hidden): Set<Int>" : ""), above: \(place)?\(sharesWalkKeys ? ", \(sharedWalkKey): Int? = nil" : "")\(tellsConstructionsApart ? ", \(builtAlike): Int? = nil" : "")) {",
			"\(indent)\(indent)self.slot = slot",
			"\(indent)\(indent)self.isNearestOfType = isNearestOfType",
			"\(indent)\(indent)self.configured = configured",
			"\(indent)\(indent)self.above = above",
		]
		if leavesOut {
			lines.append("\(indent)\(indent)self.\(isLeftOut) = \(isLeftOut)")
		}
		if hidesValues {
			lines.append("\(indent)\(indent)self.\(hidden) = \(hidden)")
		}
		if tellsConstructionsApart {
			lines.append("\(indent)\(indent)self.\(builtAlike) = \(builtAlike)")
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
		if sharesWalkKeys {
			lines.append("\(indent)\(indent)let wordOfWalkKey = \(sharedWalkKey).map { $0 >> 6 } ?? -1")
			lines.append("\(indent)\(indent)let bitOfWalkKey: UInt64 = \(sharedWalkKey).map { 1 << UInt64($0 & 63) } ?? 0")
		}
		lines += words.map { "\(indent)\(indent)entered\($0) = (above?.entered\($0) ?? 0) | (word == \($0) ? bit : 0)\(sharesWalkKeys ? " | (wordOfWalkKey == \($0) ? bitOfWalkKey : 0)" : "")" }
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
				lines.append("\(indent)var \(ReservedName.mockEnteredLeavingOutMemberName): \(entered)<Configuration> { .init(\(configuration): \(configuration), top: top, \(isLeftOut): true\(hiddenCarriedOn)) }")
			}
			if hidesValues {
				lines.append("\(indent)var \(hidden): Set<Int> = []")
				lines += hidingValuesFunction(form: form, leavesOut: leavesOut)
			}
			lines += [
				"\(indent)func nearest\(handed)(_: Handed.Type\(findsNearestLeftOut ? ", \(isLeftOut): Bool = false" : "")) -> Handed? {",
				"\(indent)\(indent)let type = ObjectIdentifier(\(configured)<Handed>.self)",
				"\(indent)\(indent)var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }",
				"\(indent)\(indent)if let candidate = place, candidate.configuredType != type {",
				"\(indent)\(indent)\(indent)place = candidate.nearestOfEachTypeAbove[type]",
				"\(indent)\(indent)}",
				leavesOut
					? "\(indent)\(indent)guard let place, let found = place.configured as? \(configured)<Handed>, \(isNearestFound) else { return nil }"
					: "\(indent)\(indent)guard let place, let found = place.configured as? \(configured)<Handed> else { return nil }",
				"\(indent)\(indent)return found.\(configuration)",
				"\(indent)}",
				"\(indent)func \(ReservedName.mockEnteringFunctionName)\(handed)(_ slot: Int, _ handed: @autoclosure () -> Handed, \(nearestOfType): Bool = false\(findsNearestLeftOut ? ", \(nearestLeftOut): Bool = false" : "")) -> \(entered)<Handed> {",
				"\(indent)\(indent)if var place = top, place.has(slot) {",
				"\(indent)\(indent)\(indent)while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {",
				"\(indent)\(indent)\(indent)\(indent)place = next",
				"\(indent)\(indent)\(indent)}",
				"\(indent)\(indent)\(indent)if let found = place.configured as? \(configured)<Handed> {",
				leavesOut
					? "\(indent)\(indent)\(indent)\(indent)return .init(\(configuration): place.\(isLeftOut) && \(isLeftOut) ? handed() : found.\(configuration), top: place, \(isLeftOut): place.\(isLeftOut)\(hiddenOfPlace))"
					: "\(indent)\(indent)\(indent)\(indent)return .init(\(configuration): found.\(configuration), top: place\(hiddenOfPlace))",
				"\(indent)\(indent)\(indent)}",
				"\(indent)\(indent)}",
				"\(indent)\(indent)if \(nearestOfType), let nearest = nearest(Handed.self) {",
				"\(indent)\(indent)\(indent)return .init(\(configuration): nearest, top: \(place)(slot: slot, isNearestOfType: true, configured: \(configured)(\(configuration): nearest)\(leavesOut ? ", \(isLeftOut): false" : "")\(hiddenCarriedOn), above: top)\(hiddenCarriedOn))",
				"\(indent)\(indent)}",
			]
			if findsNearestLeftOut {
				lines += [
					"\(indent)\(indent)if \(nearestLeftOut), !\(isLeftOut), let nearest = nearest(Handed.self, \(isLeftOut): true) {",
					"\(indent)\(indent)\(indent)return .init(\(configuration): nearest, top: \(place)(slot: slot, isNearestOfType: true, configured: \(configured)(\(configuration): nearest), \(isLeftOut): true\(hiddenCarriedOn), above: top), \(isLeftOut): true\(hiddenCarriedOn))",
					"\(indent)\(indent)}",
				]
			}
			lines += [
				"\(indent)\(indent)let \(configuration) = handed()",
				"\(indent)\(indent)return .init(\(configuration): \(configuration), top: \(place)(slot: slot, isNearestOfType: \(nearestOfType), configured: \(configured)(\(configuration): \(configuration))\(carriedOn), above: top)\(carriedOn))",
				"\(indent)}",
			]
			if readsFieldBeforeNearest {
				lines += mockEnteringFieldFirstDeclaration(form: form, leavesOut: leavesOut, leavesRepeatsOut: leavesRepeatsOut, sharesWalkKeys: sharesWalkKeys, tellsConstructionsApart: tellsConstructionsApart, hidesValues: hidesValues, keepsValuesHidden: keepsValuesHidden)
			}
			if entersNearest {
				lines.append("\(indent)func \(ReservedName.mockEnteringNearestFunctionName)\(handed)(_ handed: Handed) -> \(entered)<Handed> {")
				lines.append("\(indent)\(indent).init(\(configuration): handed, top: \(place)(slot: nil, isNearestOfType: true, configured: \(configured)(\(configuration): handed)\(carriedOn), above: top)\(carriedOn))")
				lines.append("\(indent)}")
			}
			if passes {
				lines.append("\(indent)func \(ReservedName.mockPassingFunctionName)\(handed)(_ handed: Handed) -> \(entered)<Handed> {")
				lines.append("\(indent)\(indent).init(\(configuration): handed, top: top\(carriedOn))")
				lines.append("\(indent)}")
			}
		} else {
			// The plain form holds each configuration in a box that makes it the first time it is read, and never where
			// nothing reads it: the walk makes no configuration where no override reaches, so an empty configuration a
			// call hands along an edge the configurations leave out, whose defaults may have effects, is made only where
			// a construction reads it, as the walk's construction evaluates its own defaults.
			lines += [
				"nonisolated struct \(entered)<Configuration> {",
				"\(indent)init(\(configuration): @autoclosure @escaping () -> Configuration, top: \(place)? = nil\(leavesOut ? ", \(isLeftOut): Bool = false" : "")\(hidesValues ? ", \(hidden): Set<Int> = []" : "")) {",
				"\(indent)\(indent)self.init(made: \(made)(\(configuration)), top: top\(carriedOn))",
				"\(indent)}",
				"\(indent)init(made: \(made)<Configuration>, top: \(place)?\(leavesOut ? ", \(isLeftOut): Bool = false" : "")\(hidesValues ? ", \(hidden): Set<Int> = []" : "")) {",
				"\(indent)\(indent)self.made = made",
				"\(indent)\(indent)self.top = top",
			]
			if leavesOut {
				lines.append("\(indent)\(indent)self.\(isLeftOut) = \(isLeftOut)")
			}
			if hidesValues {
				lines.append("\(indent)\(indent)self.\(hidden) = \(hidden)")
			}
			lines += [
				"\(indent)}",
				"\(indent)let made: \(made)<Configuration>",
				"\(indent)var \(configuration): Configuration { made.\(configuration) }",
				"\(indent)let top: \(place)?",
			]
			if leavesOut {
				lines.append("\(indent)let \(isLeftOut): Bool")
				lines.append("\(indent)var \(ReservedName.mockEnteredLeavingOutMemberName): \(entered)<Configuration> { .init(made: made, top: top, \(isLeftOut): true\(hiddenCarriedOn)) }")
			}
			if hidesValues {
				lines.append("\(indent)let \(hidden): Set<Int>")
				lines += hidingValuesFunction(form: form, leavesOut: leavesOut)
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
				"\(indent)func \(ReservedName.mockEnteringFunctionName)\(handed)(_ slot: Int, _ handed: @autoclosure @escaping () -> Handed, \(nearestOfType): Bool = false) -> \(entered)<Handed> {",
				"\(indent)\(indent)if var place = top, place.has(slot) {",
				"\(indent)\(indent)\(indent)while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {",
				"\(indent)\(indent)\(indent)\(indent)place = next",
				"\(indent)\(indent)\(indent)}",
				"\(indent)\(indent)\(indent)if let found = place.configured as? \(configured)<Handed> {",
				leavesOut
					? "\(indent)\(indent)\(indent)\(indent)return .init(made: place.\(isLeftOut) && \(isLeftOut) ? \(made)(handed) : found.made, top: place, \(isLeftOut): place.\(isLeftOut)\(hiddenOfPlace))"
					: "\(indent)\(indent)\(indent)\(indent)return .init(made: found.made, top: place\(hiddenOfPlace))",
				"\(indent)\(indent)\(indent)}",
				"\(indent)\(indent)}",
				"\(indent)\(indent)if \(nearestOfType), let nearest = nearest(Handed.self) {",
				"\(indent)\(indent)\(indent)return .init(made: nearest, top: \(place)(slot: slot, isNearestOfType: true, configured: \(configured)(made: nearest)\(leavesOut ? ", \(isLeftOut): false" : "")\(hiddenCarriedOn), above: top)\(hiddenCarriedOn))",
				"\(indent)\(indent)}",
				"\(indent)\(indent)let made = \(made)(handed)",
				"\(indent)\(indent)return .init(made: made, top: \(place)(slot: slot, isNearestOfType: \(nearestOfType), configured: \(configured)(made: made)\(carriedOn), above: top)\(carriedOn))",
				"\(indent)}",
			]
			if readsFieldBeforeNearest {
				lines += mockEnteringFieldFirstDeclaration(form: form, leavesOut: leavesOut, leavesRepeatsOut: leavesRepeatsOut, sharesWalkKeys: sharesWalkKeys, tellsConstructionsApart: tellsConstructionsApart, hidesValues: hidesValues, keepsValuesHidden: keepsValuesHidden)
			}
			if entersNearest {
				lines.append("\(indent)func \(ReservedName.mockEnteringNearestFunctionName)\(handed)(_ handed: @autoclosure @escaping () -> Handed) -> \(entered)<Handed> {")
				lines.append("\(indent)\(indent)let made = \(made)(handed)")
				lines.append("\(indent)\(indent)return .init(made: made, top: \(place)(slot: nil, isNearestOfType: true, configured: \(configured)(made: made)\(carriedOn), above: top)\(carriedOn))")
				lines.append("\(indent)}")
			}
			if passes {
				lines.append("\(indent)func \(ReservedName.mockPassingFunctionName)\(handed)(_ handed: @autoclosure @escaping () -> Handed) -> \(entered)<Handed> {")
				lines.append("\(indent)\(indent).init(made: \(made)(handed), top: top\(carriedOn))")
				lines.append("\(indent)}")
			}
		}
		lines.append("}")
		lines.append("let \(form.noneEnteredName) = \(entered)(\(configuration): ())")
		return lines
	}

	/// The function that gives the places entered with more values hidden, by the numbers of the values
	/// (`TypeBody.Call.valuesHidden`): what a type builds that hides them from the types beneath it enters its place from there.
	static func hidingValuesFunction(form: MockEnteredPlacesDeclarationForm, leavesOut: Bool) -> [String] {
		let indent = ScopeGenerator.standardIndent
		let hidden = ReservedName.mockEnteredHiddenValuesMemberName
		let held = form == .plain ? "made" : ReservedName.mockEnteredConfigurationMemberName
		let isLeftOut = ReservedName.mockEnteredIsLeftOutMemberName
		return [
			"\(indent)func \(ReservedName.mockEnteredHidingValuesFunctionName)(_ values: Set<Int>) -> \(form.enteredTypeName)<Configuration> {",
			"\(indent)\(indent)\(form.enteredTypeName)<Configuration>(\(held): \(held), top: top\(leavesOut ? ", \(isLeftOut): \(isLeftOut)" : ""), \(hidden): \(hidden).union(values))",
			"\(indent)}",
		]
	}

	/// What a value handed at a place entered before says of the hidden values: those of the place, and those that are hidden
	/// for good now. The set holds the number of each of these with its complement, which no other value has.
	static func hiddenValuesOfPlace(hidesValues: Bool, keepsValuesHidden: Bool) -> String {
		let hidden = ReservedName.mockEnteredHiddenValuesMemberName
		return hidesValues ? ", \(hidden): place.\(hidden)\(keepsValuesHidden ? ".union(\(hidden).filter { \(hidden).contains(~$0) })" : "")" : ""
	}

	/// The class the plain form of a place holds its configuration in, which makes it the first time it is read.
	static var madeDeclaration: [String] {
		let indent = ScopeGenerator.standardIndent
		let configuration = ReservedName.mockEnteredConfigurationMemberName
		// Each declaration is `nonisolated`, since a module may put what spells no isolation on the main actor while a mock
		// of it is spelled `nonisolated`. Swift 6.2 refuses a lazy property there ("'nonisolated' is not supported on
		// lazy properties"), so the class keeps what it made itself.
		return [
			"nonisolated final class \(ReservedName.mockEnteredMadeTypeName)<Configuration> {",
			"\(indent)init(_ make: @escaping () -> Configuration) {",
			"\(indent)\(indent)self.make = make",
			"\(indent)}",
			"\(indent)var \(configuration): Configuration {",
			"\(indent)\(indent)if let kept { return kept }",
			"\(indent)\(indent)let made = make()",
			"\(indent)\(indent)kept = made",
			"\(indent)\(indent)return made",
			"\(indent)}",
			"\(indent)private var kept: Configuration?",
			"\(indent)let make: () -> Configuration",
			"}",
		]
	}

	/// The function a call of a function a path can close on hands its value with in a world whose cycles build one concrete
	/// type as two types (`ReservedName.mockEnteringFieldFirstFunctionName`): the place entered before under the call's slot
	/// where there is one, as `entering` finds it; otherwise the nearest configuration of its type only where its own field
	/// is left out, and the configuration handed where it is not. A place entered with a configuration left out is no
	/// nearest place of its type, as the walk reads no override path from a node that has none. Where `sharesWalkKeys`, the
	/// function also takes the number of the walk key the call's slot shares with others (`numbersOfSharedWalkKeys(_:)`), and
	/// reads the nearest of its type where a place of one of them is entered above, as the walk reads a node that repeats a
	/// node around it: none of the call's own slot is, or the call would have returned to it. Where `tellsConstructionsApart`,
	/// it takes the way the call builds the type, and only a place entered to build it that way is a nearest place of the
	/// type; looking for it passes at most the places entered above, one a slot.
	private static func mockEnteringFieldFirstDeclaration(form: MockEnteredPlacesDeclarationForm, leavesOut: Bool, leavesRepeatsOut: Bool, sharesWalkKeys: Bool, tellsConstructionsApart: Bool, hidesValues: Bool, keepsValuesHidden: Bool) -> [String] {
		let indent = ScopeGenerator.standardIndent
		let isSendable = form != .plain
		let place = form.placeTypeName
		let configured = form.configuredTypeName
		let entered = form.enteredTypeName
		let made = ReservedName.mockEnteredMadeTypeName
		let configuration = ReservedName.mockEnteredConfigurationMemberName
		let isLeftOut = ReservedName.mockEnteredIsLeftOutMemberName
		let ownFieldLeftOut = ReservedName.mockEnteringOwnFieldLeftOutArgumentLabel
		let handed = isSendable ? "<Handed: Sendable>" : "<Handed>"
		let handedType = isSendable ? "@autoclosure () -> Handed" : "@autoclosure @escaping () -> Handed"
		let sharedWalkKey = ReservedName.mockEnteringSharingWalkKeyArgumentLabel
		let repeats = "\(sharedWalkKey).flatMap { top?.has($0) } == true"
		let ownFieldOrSharedKeyLeftOut = sharesWalkKeys ? "\(ownFieldLeftOut) || \(repeats)" : ownFieldLeftOut
		let handsNoOverrides = leavesRepeatsOut && sharesWalkKeys
		let withoutOverrides = ReservedName.mockEnteringWithoutOverridesArgumentLabel
		let withoutOverridesType = isSendable ? "@autoclosure () -> Handed?" : "@autoclosure @escaping () -> Handed?"
		let leftOut = leavesOut ? "\(ownFieldOrSharedKeyLeftOut) || self.\(isLeftOut)" : ownFieldOrSharedKeyLeftOut
		let builtAlike = ReservedName.mockEnteringBuiltAlikeArgumentLabel
		let hidden = ReservedName.mockEnteredHiddenValuesMemberName
		let hiddenOfPlace = hiddenValuesOfPlace(hidesValues: hidesValues, keepsValuesHidden: keepsValuesHidden)
		let hiddenCarriedOn = hidesValues ? ", \(hidden): \(hidden)" : ""
		// What a place entered under the call's slot keeps of it beside the slot.
		let groups = (sharesWalkKeys ? ", \(sharedWalkKey): \(sharedWalkKey)" : "") + (tellsConstructionsApart ? ", \(builtAlike): \(builtAlike)" : "")
		let nearestValue = isSendable ? "\(configuration): nearest" : "made: nearest"
		let found = switch (isSendable, leavesOut) {
		case (true, true): ".init(\(configuration): place.\(isLeftOut) && \(isLeftOut) ? handed() : found.\(configuration), top: place, \(isLeftOut): place.\(isLeftOut)\(hiddenOfPlace))"
		case (true, false): ".init(\(configuration): found.\(configuration), top: place\(hiddenOfPlace))"
		case (false, true): ".init(made: place.\(isLeftOut) && \(isLeftOut) ? \(made)(handed) : found.made, top: place, \(isLeftOut): place.\(isLeftOut)\(hiddenOfPlace))"
		case (false, false): ".init(made: found.made, top: place\(hiddenOfPlace))"
		}
		var lines = [
			"\(indent)func \(ReservedName.mockEnteringFieldFirstFunctionName)\(handed)(_ slot: Int, _ handed: \(handedType), \(ownFieldLeftOut): Bool = false\(sharesWalkKeys ? ", \(sharedWalkKey): Int? = nil" : "")\(handsNoOverrides ? ", \(withoutOverrides): \(withoutOverridesType) = nil" : "")\(tellsConstructionsApart ? ", \(builtAlike): Int? = nil" : "")) -> \(entered)<Handed> {",
			"\(indent)\(indent)if var place = top, place.has(slot) {",
			"\(indent)\(indent)\(indent)while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {",
			"\(indent)\(indent)\(indent)\(indent)place = next",
			"\(indent)\(indent)\(indent)}",
			"\(indent)\(indent)\(indent)if let found = place.configured as? \(configured)<Handed> {",
			"\(indent)\(indent)\(indent)\(indent)return \(found)",
			"\(indent)\(indent)\(indent)}",
			"\(indent)\(indent)}",
			"\(indent)\(indent)let leftOut = \(leftOut)",
			tellsConstructionsApart
				? "\(indent)\(indent)if leftOut, let nearest = \(builtAlike) == nil ? nearest(Handed.self) : nearest(Handed.self, \(builtAlike): \(builtAlike)) {"
				: "\(indent)\(indent)if leftOut, let nearest = nearest(Handed.self) {",
			"\(indent)\(indent)\(indent)return .init(\(nearestValue), top: \(place)(slot: slot, isNearestOfType: true, configured: \(configured)(\(nearestValue))\(leavesOut ? ", \(isLeftOut): false" : "")\(hiddenCarriedOn), above: top\(groups))\(hiddenCarriedOn))",
			"\(indent)\(indent)}",
		]
		if isSendable {
			lines.append("\(indent)\(indent)let \(configuration) = \(handsNoOverrides ? "(\(repeats) ? \(withoutOverrides)() : nil) ?? " : "")handed()")
			lines.append("\(indent)\(indent)return .init(\(configuration): \(configuration), top: \(place)(slot: slot, isNearestOfType: !leftOut, configured: \(configured)(\(configuration): \(configuration))\(leavesOut ? ", \(isLeftOut): leftOut" : "")\(hiddenCarriedOn), above: top\(groups))\(leavesOut ? ", \(isLeftOut): leftOut" : "")\(hiddenCarriedOn))")
		} else {
			if handsNoOverrides {
				lines.append("\(indent)\(indent)let repeats = \(repeats)")
				lines.append("\(indent)\(indent)let made = \(made) { (repeats ? \(withoutOverrides)() : nil) ?? handed() }")
			} else {
				lines.append("\(indent)\(indent)let made = \(made)(handed)")
			}
			lines.append("\(indent)\(indent)return .init(made: made, top: \(place)(slot: slot, isNearestOfType: !leftOut, configured: \(configured)(made: made)\(leavesOut ? ", \(isLeftOut): leftOut" : "")\(hiddenCarriedOn), above: top\(groups))\(leavesOut ? ", \(isLeftOut): leftOut" : "")\(hiddenCarriedOn))")
		}
		lines.append("\(indent)}")
		if tellsConstructionsApart {
			lines += [
				"\(indent)func nearest\(handed)(_: Handed.Type, \(builtAlike): Int?) -> \(isSendable ? "Handed" : "\(made)<Handed>")? {",
				"\(indent)\(indent)var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }",
				"\(indent)\(indent)while let candidate = place, candidate.\(builtAlike) != \(builtAlike) {",
				"\(indent)\(indent)\(indent)place = candidate.nearestOfTypeAbove",
				"\(indent)\(indent)}",
				"\(indent)\(indent)guard let place, let found = place.configured as? \(configured)<Handed>\(leavesOut ? ", !place.\(isLeftOut)" : "") else { return nil }",
				"\(indent)\(indent)return found.\(isSendable ? configuration : "made")",
				"\(indent)}",
			]
		}
		return lines
	}
}

extension MockEnteredSlot {
	/// By slot, whose walk keys are `keys`: a number for each key that several slots have, counted after the slots in the
	/// order of their first, and `nil` for a key of one slot, whose place a call returns to.
	static func numbersOfSharedWalkKeys<Key: Hashable>(_ keys: [Key]) -> [Int?] {
		var isShared = [Key: Bool]()
		for key in keys {
			isShared[key] = isShared[key] != nil
		}
		var numberByKey = [Key: Int]()
		return keys.map { key in
			guard isShared[key, default: false] else { return nil }
			let number = numberByKey[key] ?? keys.count + numberByKey.count
			numberByKey[key] = number
			return number
		}
	}

	/// How many numbers a place sets bits for: the slots, and the walk keys they share (`numbersOfSharedWalkKeys(_:)`).
	static func numberCount(slotCount: Int, sharedWalkKeys: [Int?]) -> Int {
		max(slotCount, (sharedWalkKeys.lazy.compactMap(\.self).max() ?? -1) + 1)
	}
}

/// The form a `mock()` declares the places its cycles enter in (`MockEnteredSlot.mockEnteredPlacesDeclaration(form:entersNearest:passes:leavesOut:slotCount:)`).
enum MockEnteredPlacesDeclarationForm: Hashable, Sendable {
	/// The places of every cycle, plain.
	case plain
	/// The places of every cycle, `Sendable`.
	case sendable
	/// The `Sendable` places of the cycles whose functions build a value an actor is sent, declared after the plain places
	/// of the mock's other cycles and named apart from them, so that a function handed plain places holds no
	/// configuration of the `Sendable` form, and one handed `Sendable` places none of the plain form.
	case sendableBesidePlain

	var placeTypeName: String {
		switch self {
		case .plain, .sendable: ReservedName.mockEnteredPlaceTypeName
		case .sendableBesidePlain: ReservedName.mockEnteredSendablePlaceTypeName
		}
	}

	var configuredTypeName: String {
		switch self {
		case .plain, .sendable: ReservedName.mockEnteredConfiguredTypeName
		case .sendableBesidePlain: ReservedName.mockEnteredSendableConfiguredTypeName
		}
	}

	var enteredTypeName: String {
		switch self {
		case .plain, .sendable: ReservedName.mockEnteredTypeName
		case .sendableBesidePlain: ReservedName.mockEnteredSendableTypeName
		}
	}

	/// The name of the value `mock()` binds with none entered.
	var noneEnteredName: String {
		switch self {
		case .plain, .sendable: ReservedName.mockEnteredPlacesParameterName
		case .sendableBesidePlain: ReservedName.mockEnteredSendablePlacesName
		}
	}
}
