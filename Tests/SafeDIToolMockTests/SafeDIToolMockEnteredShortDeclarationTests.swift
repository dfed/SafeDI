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

import Foundation
import Testing
@testable import SafeDICore
@testable import SafeDIToolTestSupport

/// The short form of the types a module's mocks enter the places of small loops with
/// (`MockEnteredSlot.mockEnteredShortPlacesDeclaration(form:use:)`). One test compares its lookups with the long form's
/// (`MockEnteredSlot.mockEnteredPlacesDeclaration`), the others the whole text and the choice between the two.
struct SafeDIToolMockEnteredShortDeclarationTests: ~Copyable {
	// MARK: Initialization

	init() {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try! FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: Tests

	@Test
	func mockEnteredShortPlacesDeclaration_declaresOnlyWhatEntersASlot_whenNoCallAsksForMore() {
		let use = MockEnteredPlacesUse(entersNearest: false, passes: false, leavesOut: false, readsFieldBeforeNearest: false, sharesWalkKeys: false, slotCount: 1, readsNearestOfType: false, mostPlacesOnPath: 1)
		#expect(MockEnteredSlot.mockEnteredShortPlacesDeclaration(form: .plain, use: use).joined(separator: "\n") == """
		nonisolated final class __safeDI_Made<Configuration> {
		    init(_ make: @escaping () -> Configuration) {
		        self.make = make
		    }
		    var configuration: Configuration {
		        if let kept { return kept }
		        let made = make()
		        kept = made
		        return made
		    }
		    private var kept: Configuration?
		    let make: () -> Configuration
		}
		nonisolated final class __safeDI_Place {
		    let slot: Int
		    let configured: AnyObject
		    let above: __safeDI_Place?
		    init(slot: Int, configured: AnyObject, above: __safeDI_Place?) {
		        self.slot = slot
		        self.configured = configured
		        self.above = above
		    }
		}
		nonisolated struct __safeDI_Entered<Configuration> {
		    init(configuration: @autoclosure @escaping () -> Configuration) {
		        self.init(made: __safeDI_Made<Configuration>(configuration), top: nil)
		    }
		    init(made: __safeDI_Made<Configuration>, top: __safeDI_Place?) {
		        self.made = made
		        self.top = top
		    }
		    let made: __safeDI_Made<Configuration>
		    var configuration: Configuration { made.configuration }
		    let top: __safeDI_Place?
		    func place(of slot: Int) -> __safeDI_Place? {
		        var next = top
		        while let place = next, place.slot != slot {
		            next = place.above
		        }
		        return next
		    }
		    func entering<Handed>(_ slot: Int, _ handed: @autoclosure @escaping () -> Handed) -> __safeDI_Entered<Handed> {
		        if let place = place(of: slot), let found = place.configured as? __safeDI_Made<Handed> {
		            return __safeDI_Entered<Handed>(made: found, top: place)
		        }
		        let made = __safeDI_Made<Handed>(handed)
		        return __safeDI_Entered<Handed>(made: made, top: __safeDI_Place(slot: slot, configured: made, above: top))
		    }
		}
		let __safeDI_entered = __safeDI_Entered(configuration: ())
		""")
	}

	@Test
	func mockEnteredShortPlacesDeclaration_declaresEveryMemberSendable_whenCallsAskForAllOfThem() {
		let use = MockEnteredPlacesUse(entersNearest: true, passes: true, leavesOut: true, leavesRepeatsOut: true, readsFieldBeforeNearest: true, sharesWalkKeys: true, tellsConstructionsApart: true, slotCount: 6, readsNearestOfType: true, mostPlacesOnPath: 7)
		#expect(MockEnteredSlot.mockEnteredShortPlacesDeclaration(form: .sendableBesidePlain, use: use).joined(separator: "\n") == """
		nonisolated struct __safeDI_SendableConfigured<Configuration: Sendable>: Sendable {
		    let configuration: Configuration
		}
		nonisolated final class __safeDI_SendablePlace: Sendable {
		    let slot: Int
		    let isNearestOfType: Bool
		    let isLeftOut: Bool
		    let configured: any Sendable
		    let above: __safeDI_SendablePlace?
		    let sharedWalkKey: Int?
		    let builtAlike: Int?
		    init(slot: Int, isNearestOfType: Bool, isLeftOut: Bool, configured: any Sendable, above: __safeDI_SendablePlace?, sharedWalkKey: Int? = nil, builtAlike: Int? = nil) {
		        self.slot = slot
		        self.isNearestOfType = isNearestOfType
		        self.isLeftOut = isLeftOut
		        self.configured = configured
		        self.above = above
		        self.sharedWalkKey = sharedWalkKey
		        self.builtAlike = builtAlike
		    }
		}
		nonisolated struct __safeDI_SendableEntered<Configuration: Sendable>: Sendable {
		    let configuration: Configuration
		    var top: __safeDI_SendablePlace?
		    var isLeftOut = false
		    var leavingOut: __safeDI_SendableEntered<Configuration> { __safeDI_SendableEntered<Configuration>(configuration: configuration, top: top, isLeftOut: true) }
		    func place(of slot: Int) -> __safeDI_SendablePlace? {
		        var next = top
		        while let place = next, place.slot != slot {
		            next = place.above
		        }
		        return next
		    }
		    func nearest<Handed: Sendable>(_: Handed.Type) -> Handed? {
		        var next = top
		        while let place = next {
		            if place.isNearestOfType, let found = place.configured as? __safeDI_SendableConfigured<Handed> {
		                return place.isLeftOut ? nil : found.configuration
		            }
		            next = place.above
		        }
		        return nil
		    }
		    func enteringFieldFirst<Handed: Sendable>(_ slot: Int, _ handed: @autoclosure () -> Handed, ownFieldLeftOut: Bool = false, sharedWalkKey: Int? = nil, withoutOverrides: @autoclosure () -> Handed? = nil, builtAlike: Int? = nil) -> __safeDI_SendableEntered<Handed> {
		        if let place = place(of: slot), let found = place.configured as? __safeDI_SendableConfigured<Handed> {
		            return __safeDI_SendableEntered<Handed>(configuration: place.isLeftOut && isLeftOut ? handed() : found.configuration, top: place, isLeftOut: place.isLeftOut)
		        }
		        let repeats = isEntered(sharedWalkKey)
		        let leftOut = ownFieldLeftOut || repeats || self.isLeftOut
		        if leftOut, let configuration = builtAlike == nil ? nearest(Handed.self) : nearest(Handed.self, builtAlike: builtAlike) {
		            return __safeDI_SendableEntered<Handed>(configuration: configuration, top: __safeDI_SendablePlace(slot: slot, isNearestOfType: true, isLeftOut: false, configured: __safeDI_SendableConfigured(configuration: configuration), above: top, sharedWalkKey: sharedWalkKey, builtAlike: builtAlike), isLeftOut: false)
		        }
		        let configuration = (repeats ? withoutOverrides() : nil) ?? handed()
		        return __safeDI_SendableEntered<Handed>(configuration: configuration, top: __safeDI_SendablePlace(slot: slot, isNearestOfType: !leftOut, isLeftOut: leftOut, configured: __safeDI_SendableConfigured(configuration: configuration), above: top, sharedWalkKey: sharedWalkKey, builtAlike: builtAlike), isLeftOut: leftOut)
		    }
		    func isEntered(_ sharedWalkKey: Int?) -> Bool {
		        guard let sharedWalkKey else { return false }
		        var next = top
		        while let place = next, place.sharedWalkKey != sharedWalkKey {
		            next = place.above
		        }
		        return next != nil
		    }
		    func nearest<Handed: Sendable>(_: Handed.Type, builtAlike: Int?) -> Handed? {
		        var next = top
		        while let place = next {
		            if place.isNearestOfType, place.builtAlike == builtAlike, let found = place.configured as? __safeDI_SendableConfigured<Handed> {
		                return place.isLeftOut ? nil : found.configuration
		            }
		            next = place.above
		        }
		        return nil
		    }
		    func enteringNearest<Handed: Sendable>(_ handed: @autoclosure () -> Handed) -> __safeDI_SendableEntered<Handed> {
		        let configuration = handed()
		        return __safeDI_SendableEntered<Handed>(configuration: configuration, top: __safeDI_SendablePlace(slot: -1, isNearestOfType: true, isLeftOut: isLeftOut, configured: __safeDI_SendableConfigured(configuration: configuration), above: top), isLeftOut: isLeftOut)
		    }
		    func passing<Handed: Sendable>(_ handed: @autoclosure () -> Handed) -> __safeDI_SendableEntered<Handed> {
		        __safeDI_SendableEntered<Handed>(configuration: handed(), top: top, isLeftOut: isLeftOut)
		    }
		}
		let __safeDI_enteredSendable = __safeDI_SendableEntered(configuration: ())
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func shortForm_handsEveryFunctionWhatTheLongFormHandsIt_whenRandomCallsEnterPlaces() async throws {
		var program = Self.comparison
		var comparisons = [String]()
		for form in [MockEnteredPlacesDeclarationForm.plain, .sendable] {
			for (leavesOut, findsNearestLeftOut) in [(false, false), (true, false)] + (form == .plain ? [] : [(true, true)]) {
				for readsFieldBeforeNearest in findsNearestLeftOut ? [false] : [false, true] {
					let use = MockEnteredPlacesUse(
						entersNearest: true,
						passes: true,
						leavesOut: leavesOut,
						findsNearestLeftOut: findsNearestLeftOut,
						leavesRepeatsOut: leavesOut && readsFieldBeforeNearest,
						readsFieldBeforeNearest: readsFieldBeforeNearest,
						sharesWalkKeys: readsFieldBeforeNearest,
						tellsConstructionsApart: readsFieldBeforeNearest,
						slotCount: 7,
						readsNearestOfType: true,
						mostPlacesOnPath: 9,
					)
					let long = MockEnteredSlot.mockEnteredPlacesDeclaration(
						form: form,
						entersNearest: use.entersNearest,
						passes: use.passes,
						leavesOut: use.leavesOut,
						findsNearestLeftOut: use.findsNearestLeftOut,
						leavesRepeatsOut: use.leavesRepeatsOut,
						readsFieldBeforeNearest: use.readsFieldBeforeNearest,
						sharesWalkKeys: use.sharesWalkKeys,
						tellsConstructionsApart: use.tellsConstructionsApart,
						slotCount: use.slotCount,
					)
					let short = MockEnteredSlot.mockEnteredShortPlacesDeclaration(form: form, use: use)
					let name = "Case\(comparisons.count)"
					program += Self.walker(named: "\(name)Long", declaration: long, use: use) + Self.walker(named: "\(name)Short", declaration: short, use: use)
					comparisons.append("print(differences(between: \(name)Long.start, and: \(name)Short.start))")
				}
			}
		}
		let printed = try await DifferentialValueOracle.output(
			of: DifferentialValuePath(fixtureFiles: ["Program.swift": program.joined(separator: "\n") + "\n"]),
			running: comparisons.joined(separator: "\n") + "\n",
			filesToDelete: &filesToDelete,
		)
		#expect(printed == nil || printed == String(repeating: "0 of 2000 walks differ\n", count: comparisons.count))
	}

	@Test(arguments: [(16, true), (17, false)])
	func takesShortForm_isTrueOnlyForFewPlaces_whenEveryMockWasCounted(places: Int, takesShortForm: Bool) throws {
		let small = Self.use(slotCount: 1, mostPlacesOnPath: 1)
		let use = try #require(MockEnteredPlacesUse(joining: [small, Self.use(slotCount: places - 1, mostPlacesOnPath: places)], form: .plain))
		#expect(use.takesShortForm == takesShortForm)
	}

	@Test
	func takesShortForm_isFalse_whenAMockWasNotCounted() throws {
		let use = try #require(MockEnteredPlacesUse(joining: [Self.use(slotCount: 1, mostPlacesOnPath: 1), Self.use(slotCount: 1, mostPlacesOnPath: nil)], form: .plain))
		#expect(!use.takesShortForm)
	}

	// MARK: Private

	private var filesToDelete: [URL]

	private static func use(slotCount: Int, mostPlacesOnPath: Int?) -> MockEnteredPlacesUse {
		MockEnteredPlacesUse(entersNearest: false, passes: false, leavesOut: false, readsFieldBeforeNearest: false, sharesWalkKeys: false, slotCount: slotCount, mostPlacesOnPath: mostPlacesOnPath)
	}

	/// What both forms are walked with: three configuration types, which log each time one is made, and 2,000 walks of 30
	/// random calls from a fixed seed. Slots 0 to 5 build the types in turn, so two slots build each type. A walk goes on
	/// from the value a call handed, and now and then again from an earlier one, as two builders of one function do.
	private static let comparison: [String] = [
		"nonisolated(unsafe) var log = [Int]()",
		"protocol Configuration: Sendable { var number: Int { get } }",
		"struct Configuration0: Configuration { let number: Int; init(_ number: Int) { log.append(number); self.number = number } }",
		"struct Configuration1: Configuration { let number: Int; init(_ number: Int) { log.append(number); self.number = number } }",
		"struct Configuration2: Configuration { let number: Int; init(_ number: Int) { log.append(number); self.number = number } }",
		"struct Call { let kind: Int; let slot: Int; let isCut: Bool; let from: Int; let number: Int }",
		"struct Handed { let read: () -> (Int, Bool); let call: (Call) -> Handed }",
		"struct Generator { var state: UInt64; mutating func next(_ bound: Int) -> Int { state = state &* 6364136223846793005 &+ 1442695040888963407; return Int((state >> 33) % UInt64(bound)) } }",
		"func reads(from start: Handed, calls: [Call]) -> [Int] {",
		"    log = []",
		"    var handed = [start]",
		"    for call in calls {",
		"        let next = handed[max(0, handed.count - 1 - call.from)].call(call)",
		"        if call.number % 3 > 0 {",
		"            let (number, isLeftOut) = next.read()",
		"            log += [-number, isLeftOut ? 1 : 0]",
		"        }",
		"        handed.append(next)",
		"    }",
		"    return log",
		"}",
		"func differences(between first: Handed, and second: Handed) -> String {",
		"    var generator = Generator(state: 20261225)",
		"    var differences = 0",
		"    for _ in 0..<2000 {",
		"        let calls = (1...30).map { Call(kind: generator.next(8), slot: generator.next(6), isCut: generator.next(4) == 0, from: generator.next(5) == 0 ? generator.next(4) : 0, number: $0) }",
		"        if reads(from: first, calls: calls) != reads(from: second, calls: calls) { differences += 1 }",
		"    }",
		"    return \"\\(differences) of 2000 walks differ\"",
		"}",
	]

	/// An enum that holds one form's declaration and makes a random call on it: one of each slot in five of eight, else one
	/// that enters the nearest place of a type or only passes. As a mock's calls do, slots 0 and 3 hand the number of the
	/// walk key they share, which follows the slots, and slots 1 and 4 each a number for the way they build their type. Where
	/// a place may ask for the nearest one left out, slots 1 and 4 do.
	private static func walker(named name: String, declaration: [String], use: MockEnteredPlacesUse) -> [String] {
		let held = use.leavesOut ? "(call.isCut ? entered.leavingOut : entered)" : "entered"
		let slots = (0..<6).map { slot -> String in
			let handed = "Configuration\(slot % 3)(call.number)"
			let withoutOverrides = use.leavesRepeatsOut ? ", withoutOverrides: Configuration\(slot % 3)(1000 + call.number)" : ""
			return use.readsFieldBeforeNearest
				? "        case (0...5, \(slot)): return handed(\(held).enteringFieldFirst(\(slot), \(handed), ownFieldLeftOut: call.isCut\(slot % 3 == 0 ? ", sharedWalkKey: 6\(withoutOverrides)" : "")\(slot % 3 == 1 ? ", builtAlike: \(slot / 3)" : "")))"
				: "        case (0...5, \(slot)): return handed(\(held).entering(\(slot), \(handed)\(slot % 3 == 2 ? "" : ", nearestOfType: true")\(use.findsNearestLeftOut && slot % 3 == 1 ? ", nearestLeftOut: true" : "")))"
		}
		var lines = ["enum \(name) {"]
		lines += declaration.dropLast().map { "    \($0)" }
		lines += [
			"    static var start: Handed { handed(__safeDI_Entered(configuration: Configuration0(0))) }",
			"    static func handed<Value: Configuration>(_ entered: __safeDI_Entered<Value>) -> Handed {",
			"        Handed(read: { (entered.configuration.number, \(use.leavesOut ? "entered.isLeftOut" : "false")) }, call: { next(entered, $0) })",
			"    }",
			"    static func next<Value: Configuration>(_ entered: __safeDI_Entered<Value>, _ call: Call) -> Handed {",
			"        switch (call.kind, call.slot) {",
		]
		lines += slots
		for type in 0..<3 {
			lines.append("        case (6, \(type)): return handed(\(held).enteringNearest(Configuration\(type)(call.number)))")
			lines.append("        case (7, \(type)): return handed(\(held).passing(Configuration\(type)(call.number)))")
		}
		lines += ["        default: return handed(entered)", "        }", "    }", "}"]
		return lines
	}
}
