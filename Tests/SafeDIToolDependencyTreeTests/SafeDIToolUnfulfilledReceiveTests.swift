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
import SafeDICore
import Testing
@testable import SafeDIToolTestSupport

/// What `generate` accepts and refuses where a value a type receives reaches it on some routes and not on others, is still
/// being built, is hidden, or is renamed on the way, in the order a type declares its properties and in the reverse order.
/// The rule asks this of each type's reads and never of each route, so its work grows with the types.
struct SafeDIToolUnfulfilledReceiveTests: ~Copyable {
	// MARK: Initialization

	init() {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try! FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: Accepted Tests

	@Test(arguments: DeclarationOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_accepts_whenOneRouteHidesLabelAndAnotherProvidesIt(order: DeclarationOrder) async throws {
		// On the route through `Sidebar` the label is another type and nothing provides a `Token`, so `Reader` gets `nil`; on
		// the route through `Header` it gets one. Joining "may be hidden" of one route with "is provided" of the other
		// refuses this app.
		let refusal = try await refusal(of: [
			type("Root", ["@Instantiated let header: Header", "@Instantiated let sidebar: Sidebar"], isRoot: true, order),
			type("Header", ["@Instantiated let token: Token", "@Instantiated let reader: Reader"], order),
			type("Sidebar", ["@Instantiated let token: Badge", "@Instantiated let reader: Reader"], order),
			type("Reader", ["@Received(onlyIfAvailable: true) let token: Token?"], order),
			type("Token", [], order),
			type("Badge", [], order),
		])
		#expect(refusal == nil)
	}

	@Test(arguments: DeclarationOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_accepts_whenRenameOnlyIfAvailableHasNoSourceOnOneRoute(order: DeclarationOrder) async throws {
		// `Panel` renames `token` only if available, so its `renamed` is a value beneath `Header` and `nil` beneath `Sidebar`.
		let refusal = try await refusal(of: [
			type("Root", ["@Instantiated let header: Header", "@Instantiated let sidebar: Sidebar"], isRoot: true, order),
			type("Header", ["@Instantiated let token: Token", "@Instantiated let panel: Panel"], order),
			type("Sidebar", ["@Instantiated let panel: Panel"], order),
			type("Panel", ["@Received(fulfilledByDependencyNamed: \"token\", ofType: Token.self, onlyIfAvailable: true) let renamed: Token?", "@Instantiated let reader: Reader"], order),
			type("Reader", ["@Received(onlyIfAvailable: true) let renamed: Token?"], order),
			type("Token", [], order),
		])
		#expect(refusal == nil)
	}

	@Test(arguments: DeclarationOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_accepts_whenRenameOfRenameInAnotherTypeHasNoSourceOnOneRoute(order: DeclarationOrder) async throws {
		// `Card` renames what `Panel` renamed: each binding follows its source’s, so both are `nil` beneath `Sidebar`.
		let refusal = try await refusal(of: [
			type("Root", ["@Instantiated let header: Header", "@Instantiated let sidebar: Sidebar"], isRoot: true, order),
			type("Header", ["@Instantiated let token: Token", "@Instantiated let panel: Panel"], order),
			type("Sidebar", ["@Instantiated let panel: Panel"], order),
			type("Panel", ["@Received(fulfilledByDependencyNamed: \"token\", ofType: Token.self, onlyIfAvailable: true) let renamed: Token?", "@Instantiated let card: Card"], order),
			type("Card", ["@Received(fulfilledByDependencyNamed: \"renamed\", ofType: Token?.self, onlyIfAvailable: true) let renamedAgain: Token?", "@Instantiated let reader: Reader"], order),
			type("Reader", ["@Received(onlyIfAvailable: true) let renamedAgain: Token?"], order),
			type("Token", [], order),
		])
		#expect(refusal == nil)
	}

	@Test(arguments: DeclarationOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_accepts_whenValueStillBeingBuiltIsDeclaredAgainNearerToReader(order: DeclarationOrder) async throws {
		// `Reader` is beneath the `Session` that is still being built, and reads the finished one `Panel` declares.
		let refusal = try await refusal(of: [
			type("Root", ["@Instantiated let session: Session"], isRoot: true, order),
			type("Session", ["@Instantiated let panelBuilder: Instantiator<Panel>"], order),
			type("Panel", ["@Instantiated let session: Session", "@Instantiated let reader: Reader"], order),
			type("Reader", ["@Received let session: Session"], order),
		])
		#expect(refusal == nil)
	}

	@Test(arguments: DeclarationOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_accepts_whenLoopDeclaresValueAgainNearerToReaderThanTheOneStillBeingBuilt(order: DeclarationOrder) async throws {
		// `Session` opens the screen that built it again. In that second screen `Reader` reads the session the second screen
		// has finished, while the first one is still being built above it. Release 2.4.6 refuses this app in both orders:
		// once around a loop it looks for any unfinished value of the type and not for the nearest declaration.
		let refusal = try await refusal(of: [
			type("Root", ["@Instantiated let screenBuilder: Instantiator<Screen>"], isRoot: true, order),
			type("Screen", ["@Instantiated let session: Session", "@Instantiated let menuBuilder: Instantiator<Menu>"], order),
			type("Session", ["@Instantiated let nextScreenBuilder: Instantiator<Screen>"], order),
			type("Menu", ["@Instantiated let otherScreenBuilder: Instantiator<Screen>", "@Instantiated let readerBuilder: Instantiator<Reader>"], order),
			type("Reader", ["@Received let session: Session"], order),
		])
		withKnownIssue("The walk over every route calls the first screen’s session the one read") {
			#expect(refusal == nil)
		}
	}

	@Test(arguments: DeclarationOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_accepts_whenReceivedValueIsBuiltByTypeItsDeclarationNames(order: DeclarationOrder) async throws {
		// `Root` builds its `service` as a `PlainService`, which needs nothing. `LoggingService` could fulfill the protocol
		// too and needs `reader`, which needs `service`, but it is not the type built for `service`, so nothing waits for
		// itself. Release 2.4.6 follows `service` to `LoggingService` and refuses the app in one order only.
		let refusal = try await refusal(of: [
			"public protocol Service {}",
			type("Root", ["@Instantiated(fulfilledByType: \"PlainService\") let service: LazilyInstantiated<any Service>", "@Instantiated let reader: Reader", "@Instantiated let logging: LoggingService"], isRoot: true, order),
			type("PlainService", [], order, conformances: ", Service"),
			type("Reader", ["@Received let service: any Service"], order),
			type("LoggingService", ["@Received let reader: Reader", "@Received let service: any Service"], order, conformances: ", Service")
				.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [Service.self])\n"),
		])
		switch order {
		case .written:
			withKnownIssue("The walk over every route follows a receive to the type the module’s map names") {
				#expect(refusal == nil)
			}
		case .reversed:
			#expect(refusal == nil)
		}
	}

	@Test(arguments: DeclarationOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_accepts_whenTypeOfLoopRenamesValueUnderItsOwnLabel(order: DeclarationOrder) async throws {
		// `Card` receives `token` and hands it on under the same label as an optional. The card a card opens is built by the
		// same property, so by the same function, and reads what the first card read, never the first card’s own `token`,
		// which would not answer it. Written out without the loop (`Card1`, `Card2`, …) release 2.4.6 refuses the app as
		// hidden, so this expectation follows the loop and not the written-out tree.
		let refusal = try await refusal(of: [
			type("Root", ["@Instantiated let token: Token", "@Instantiated let cardBuilder: Instantiator<Card>"], isRoot: true, order),
			type("Card", ["@Received(fulfilledByDependencyNamed: \"token\", ofType: Token.self) let token: Token?", "@Instantiated let cardBuilder: Instantiator<Card>"], order),
			type("Token", [], order),
		])
		#expect(refusal == nil)
	}

	// MARK: Refused Tests

	@Test(arguments: DeclarationOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_refusesRequiredReceive_whenRenameOfRenameInAnotherTypeHasNoSourceOnOneRoute(order: DeclarationOrder) async throws {
		// Both renames are required, so the source must be there on every route, and beneath `Sidebar` it is not.
		let refusal = try await refusal(of: [
			type("Root", ["@Instantiated let header: Header", "@Instantiated let sidebar: Sidebar"], isRoot: true, order),
			type("Header", ["@Instantiated let token: Token", "@Instantiated let panel: Panel"], order),
			type("Sidebar", ["@Instantiated let panel: Panel"], order),
			type("Panel", ["@Received(fulfilledByDependencyNamed: \"token\", ofType: Token.self) let renamed: Token", "@Instantiated let card: Card"], order),
			type("Card", ["@Received(fulfilledByDependencyNamed: \"renamed\", ofType: Token.self) let renamedAgain: Token", "@Instantiated let reader: Reader"], order),
			type("Reader", ["@Received let renamedAgain: Token"], order),
			type("Token", [], order),
		])
		#expect(refusal == (order == .written ? """
		Panel.swift:8:5: error: @Received property `token: Token` is not @Instantiated or @Forwarded in chain: Root -> Sidebar -> Panel. Declare `@Instantiated let token: Token` on `Root` or on another type in the chain to fix.
		""" : """
		Panel.swift:9:5: error: @Received property `token: Token` is not @Instantiated or @Forwarded in chain: Root -> Sidebar -> Panel. Declare `@Instantiated let token: Token` on `Root` or on another type in the chain to fix.
		"""))
	}

	@Test(arguments: DeclarationOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_refusesHiddenReceive_whenRouteThatHidesLabelHasValueAboveIt(order: DeclarationOrder) async throws {
		// `Root` provides the token on both routes; `Sidebar` hides it with another type under the same label.
		let refusal = try await refusal(of: [
			type("Root", ["@Instantiated let token: Token", "@Instantiated let header: Header", "@Instantiated let sidebar: Sidebar"], isRoot: true, order),
			type("Header", ["@Instantiated let reader: Reader"], order),
			type("Sidebar", ["@Instantiated let token: Badge", "@Instantiated let reader: Reader"], order),
			type("Reader", ["@Received(onlyIfAvailable: true) let token: Token?"], order),
			type("Token", [], order),
			type("Badge", [], order),
		])
		#expect(refusal == (order == .written ? """
		Reader.swift:7:5: error: @Received property `token: Token?` is hidden in chain: Root -> Sidebar -> Reader. `Sidebar` declares `token: Badge` with the same label, so the types below `Sidebar` receive `token: Badge` instead. Give `token: Badge` on `Sidebar` a different label to fix.
		Sidebar.swift:8:5: note: `token: Badge` is declared here
		""" : """
		Reader.swift:7:5: error: @Received property `token: Token?` is hidden in chain: Root -> Sidebar -> Reader. `Sidebar` declares `token: Badge` with the same label, so the types below `Sidebar` receive `token: Badge` instead. Give `token: Badge` on `Sidebar` a different label to fix.
		Sidebar.swift:9:5: note: `token: Badge` is declared here
		"""))
	}

	@Test(arguments: DeclarationOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_refusesHiddenReceive_whenAnotherPropertyBuildsTypeThatRenamesValueUnderItsOwnLabel(order: DeclarationOrder) async throws {
		// Beside `generate_accepts_whenTypeOfLoopRenamesValueUnderItsOwnLabel`: `Root` builds its card by another property, so
		// the card that card opens is no turn of a loop yet, and the nearest `token` above it is the first card’s optional.
		// Written out without the loop release 2.4.6 refuses the app too. The two tests differ in the name of `Root`’s
		// property alone, so a check that lets one rename of a value read past another accepts this app, and this test then
		// expects no refusal.
		let refusal = try await refusal(of: [
			type("Root", ["@Instantiated let token: Token", "@Instantiated let firstCardBuilder: Instantiator<Card>"], isRoot: true, order),
			type("Card", ["@Received(fulfilledByDependencyNamed: \"token\", ofType: Token.self) let token: Token?", "@Instantiated let cardBuilder: Instantiator<Card>"], order),
			type("Token", [], order),
		])
		#expect(refusal == (order == .written ? """
		Card.swift:8:5: error: @Received property `token: Token` is hidden in chain: Root -> Instantiator<Card> -> Card. `Card` declares `token: Token?` with the same label, so the types below `Card` receive `token: Token?` instead. Give `token: Token?` on `Card` a different label to fix.
		Card.swift:8:5: note: `token: Token?` is declared here
		""" : """
		Card.swift:9:5: error: @Received property `token: Token` is hidden in chain: Root -> Instantiator<Card> -> Card. `Card` declares `token: Token?` with the same label, so the types below `Card` receive `token: Token?` instead. Give `token: Token?` on `Card` a different label to fix.
		Card.swift:9:5: note: `token: Token?` is declared here
		"""))
	}

	@Test(arguments: DeclarationOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_refusesReceiveOfValueStillBeingBuilt_whenAnotherRouteReadsNearerOne(order: DeclarationOrder) async throws {
		// Beneath `Panel` the reader reads `Panel`’s own session; beneath `Menu` it reads the one that waits for `Menu`.
		let refusal = try await refusal(of: [
			type("Root", ["@Instantiated let session: Session"], isRoot: true, order),
			type("Session", ["@Instantiated let panelBuilder: Instantiator<Panel>", "@Instantiated let menu: Menu"], order),
			type("Panel", ["@Instantiated let session: Session", "@Instantiated let reader: Reader"], order),
			type("Menu", ["@Instantiated let reader: Reader"], order),
			type("Reader", ["@Received let session: Session"], order),
		])
		#expect(refusal == """
		Reader.swift:7:5: error: Dependency cycle: `Session` -> `Menu` -> `Reader` -> `Session`. `Reader` receives `session: Session`, which is still being built when `Reader` is built. Remove this @Received property, or receive it with `onlyIfAvailable: true` and an optional type so that it is not required.
		Session.swift:1:1: note: `Session` is part of the cycle
		Menu.swift:1:1: note: `Menu` is part of the cycle
		Reader.swift:1:1: note: `Reader` is part of the cycle
		""")
	}

	@Test(arguments: DeclarationOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_refusesRealLoop_whenTwoTypesBuildEachOther(order: DeclarationOrder) async throws {
		// Each needs a finished other one, without end. A lazily instantiated value is built once and breaks no loop.
		let refusal = try await refusal(of: [
			type("Root", ["@Instantiated let ledger: Ledger"], isRoot: true, order),
			type("Ledger", ["@Instantiated let badge: Badge", "@Instantiated let index: LazilyInstantiated<Index>"], order),
			type("Index", ["@Instantiated let badge: Badge", "@Instantiated let ledger: Ledger"], order),
			type("Badge", [], order),
		])
		#expect(refusal == (order == .written ? """
		Index.swift:9:5: error: Dependency cycle: `Ledger` -> `Index` -> `Ledger`. SafeDI accepts a dependency cycle when one of the dependencies that instantiate along it is an @Instantiated instantiator, such as an `Instantiator` or `ErasedInstantiator`, which builds its type each time it is called. Change one of `ledger: Ledger`, `index: Index` to an instantiator. A lazily instantiated dependency is created once, so it cannot break a dependency cycle: `index: LazilyInstantiated<Index>` is validated as `index: Index`.
		Ledger.swift:1:1: note: `Ledger` is part of the cycle
		Index.swift:1:1: note: `Index` is part of the cycle
		""" : """
		Index.swift:8:5: error: Dependency cycle: `Ledger` -> `Index` -> `Ledger`. SafeDI accepts a dependency cycle when one of the dependencies that instantiate along it is an @Instantiated instantiator, such as an `Instantiator` or `ErasedInstantiator`, which builds its type each time it is called. Change one of `ledger: Ledger`, `index: Index` to an instantiator. A lazily instantiated dependency is created once, so it cannot break a dependency cycle: `index: LazilyInstantiated<Index>` is validated as `index: Index`.
		Ledger.swift:1:1: note: `Ledger` is part of the cycle
		Index.swift:1:1: note: `Index` is part of the cycle
		"""))
	}

	@Test(arguments: DeclarationOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_refusesRealLoop_whenTwoValuesRootBuildsReceiveEachOther(order: DeclarationOrder) async throws {
		// `Root` builds both, and neither can be first.
		let refusal = try await refusal(of: [
			type("Root", ["@Instantiated let ledger: Ledger", "@Instantiated let index: Index"], isRoot: true, order),
			type("Ledger", ["@Received let index: Index"], order),
			type("Index", ["@Received let ledger: Ledger"], order),
		])
		#expect(refusal == (order == .written ? """
		Index.swift:7:5: error: Dependency cycle: @Instantiated `ledger: Ledger` -> @Received `index: Index` -> @Received `ledger: Ledger`. `ledger: Ledger` is received while it is still being instantiated. Remove this @Received property, or receive it with `onlyIfAvailable: true` and an optional type so that it is not required.
		""" : """
		Ledger.swift:7:5: error: Dependency cycle: @Instantiated `index: Index` -> @Received `ledger: Ledger` -> @Received `index: Index`. `index: Index` is received while it is still being instantiated. Remove this @Received property, or receive it with `onlyIfAvailable: true` and an optional type so that it is not required.
		"""))
	}

	@Test(arguments: DeclarationOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_refusesRealLoop_whenEveryScreenOfLoopWaitsForItsOwnSession(order: DeclarationOrder) async throws {
		// Beside `generate_accepts_whenLoopDeclaresValueAgainNearerToReaderThanTheOneStillBeingBuilt`: here the session
		// itself builds the reader, in every screen the loop opens, so the nearest session is the unfinished one.
		let refusal = try await refusal(of: [
			type("Root", ["@Instantiated let screenBuilder: Instantiator<Screen>"], isRoot: true, order),
			type("Screen", ["@Instantiated let session: Session"], order),
			type("Session", ["@Instantiated let nextScreenBuilder: Instantiator<Screen>", "@Instantiated let reader: Reader"], order),
			type("Reader", ["@Received let session: Session"], order),
		])
		#expect(refusal == """
		Reader.swift:7:5: error: Dependency cycle: `Session` -> `Reader` -> `Session`. `Reader` receives `session: Session`, which is still being built when `Reader` is built. Remove this @Received property, or receive it with `onlyIfAvailable: true` and an optional type so that it is not required.
		Session.swift:1:1: note: `Session` is part of the cycle
		Reader.swift:1:1: note: `Reader` is part of the cycle
		""")
	}

	@Test(arguments: DeclarationOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_refusesRealLoop_whenTypeItsDeclarationNamesNeedsValueThatNeedsIt(order: DeclarationOrder) async throws {
		// Beside `generate_accepts_whenReceivedValueIsBuiltByTypeItsDeclarationNames`: here the type built for `service` is
		// the one that needs `reader`.
		let refusal = try await refusal(of: [
			"public protocol Service {}",
			type("Root", ["@Instantiated(fulfilledByType: \"LoggingService\") let service: any Service", "@Instantiated let reader: Reader"], isRoot: true, order),
			type("PlainService", [], order, conformances: ", Service")
				.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [Service.self])\n"),
			type("Reader", ["@Received let service: any Service"], order),
			type("LoggingService", ["@Received let reader: Reader"], order, conformances: ", Service"),
		])
		#expect(refusal == """
		Reader.swift:7:5: error: Dependency cycle: @Instantiated `service: any Service` -> @Received `reader: Reader` -> @Received `service: any Service`. `service: any Service` is received while it is still being instantiated. Remove this @Received property, or receive it with `onlyIfAvailable: true` and an optional type so that it is not required.
		""")
	}

	// MARK: Error Text Tests

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_reportsFirstRouteAndEachOtherTypeThatBuildsReaderWithoutValue_whenFewRoutesFail() async throws {
		let refusal = try await refusal(of: Self.panels(count: 3))
		withKnownIssue("The walk over every route reports one error for each route") {
			#expect(refusal == """
			Reader.swift:7:5: error: @Received property `token: Token` is not @Instantiated or @Forwarded in chain: Root -> Panel1 -> Reader. Declare `@Instantiated let token: Token` on `Root` or on another type in the chain to fix.
			Panel2.swift:7:5: note: `Panel2` also builds `Reader` without `token: Token`
			Panel3.swift:7:5: note: `Panel3` also builds `Reader` without `token: Token`
			""")
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_reportsFirstRouteAndEveryOtherType_whenFiveOtherTypesBuildReaderWithoutValue() async throws {
		let refusal = try await refusal(of: Self.panels(count: 6))
		withKnownIssue("The walk over every route reports one error for each route") {
			#expect(refusal == """
			Reader.swift:7:5: error: @Received property `token: Token` is not @Instantiated or @Forwarded in chain: Root -> Panel1 -> Reader. Declare `@Instantiated let token: Token` on `Root` or on another type in the chain to fix.
			Panel2.swift:7:5: note: `Panel2` also builds `Reader` without `token: Token`
			Panel3.swift:7:5: note: `Panel3` also builds `Reader` without `token: Token`
			Panel4.swift:7:5: note: `Panel4` also builds `Reader` without `token: Token`
			Panel5.swift:7:5: note: `Panel5` also builds `Reader` without `token: Token`
			Panel6.swift:7:5: note: `Panel6` also builds `Reader` without `token: Token`
			""")
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_reportsFirstRouteFiveOtherTypesAndOthers_whenMoreTypesBuildReaderWithoutValue() async throws {
		let refusal = try await refusal(of: Self.panels(count: 7))
		withKnownIssue("The walk over every route reports one error for each route") {
			#expect(refusal == """
			Reader.swift:7:5: error: @Received property `token: Token` is not @Instantiated or @Forwarded in chain: Root -> Panel1 -> Reader. Declare `@Instantiated let token: Token` on `Root` or on another type in the chain to fix.
			Panel2.swift:7:5: note: `Panel2` also builds `Reader` without `token: Token`
			Panel3.swift:7:5: note: `Panel3` also builds `Reader` without `token: Token`
			Panel4.swift:7:5: note: `Panel4` also builds `Reader` without `token: Token`
			Panel5.swift:7:5: note: `Panel5` also builds `Reader` without `token: Token`
			Panel6.swift:7:5: note: `Panel6` also builds `Reader` without `token: Token`, and so do others
			""")
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_reportsFirstRouteAlone_whenEveryFailingRouteReachesReaderThroughOneType() async throws {
		// Two routes reach `Panel`, and `Panel` alone builds the reader, so no other type is to be named.
		let refusal = try await refusal(of: [
			type("Root", ["@Instantiated let header: Header", "@Instantiated let sidebar: Sidebar"], isRoot: true),
			type("Header", ["@Instantiated let panel: Panel"]),
			type("Sidebar", ["@Instantiated let panel: Panel"]),
			type("Panel", ["@Instantiated let reader: Reader"]),
			type("Reader", ["@Received let token: Token"]),
			type("Token", []),
		])
		withKnownIssue("The walk over every route reports one error for each route") {
			#expect(refusal == """
			Reader.swift:7:5: error: @Received property `token: Token` is not @Instantiated or @Forwarded in chain: Root -> Header -> Panel -> Reader. Declare `@Instantiated let token: Token` on `Root` or on another type in the chain to fix.
			""")
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_doesNotNameTypeThatProvidesValue_whenOtherTypesBuildReaderWithoutIt() async throws {
		// `Header` builds the reader too, with a token.
		let refusal = try await refusal(of: [
			type("Root", ["@Instantiated let panel: Panel", "@Instantiated let header: Header", "@Instantiated let sidebar: Sidebar"], isRoot: true),
			type("Panel", ["@Instantiated let reader: Reader"]),
			type("Header", ["@Instantiated let token: Token", "@Instantiated let reader: Reader"]),
			type("Sidebar", ["@Instantiated let reader: Reader"]),
			type("Reader", ["@Received let token: Token"]),
			type("Token", []),
		])
		withKnownIssue("The walk over every route reports one error for each route") {
			#expect(refusal == """
			Reader.swift:7:5: error: @Received property `token: Token` is not @Instantiated or @Forwarded in chain: Root -> Panel -> Reader. Declare `@Instantiated let token: Token` on `Root` or on another type in the chain to fix.
			Sidebar.swift:7:5: note: `Sidebar` also builds `Reader` without `token: Token`
			""")
		}
	}

	// MARK: Growth Tests

	@Test(arguments: LoopFamily.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_judgesEachTypeOfLoopAsOftenInLargerLoop_whenLoopIsValid(family: LoopFamily) async throws {
		// A loop of 6 types and one of 8: linear work is 8/6 as much, and a tenth is left for what does not grow. The work
		// counted is the scopes the walk validates. The change that replaces the walk counts its own step here instead, and
		// takes loops of 10, 20 and 40 types, on which the walk does not end: it visits (k + 2) × 2^(k − 1) scopes of a loop
		// of k builders, 1,280 at 8 types and more than 11 million at 20.
		let small = try await validatedScopeCount(of: family.fixture(typeCount: 6))
		let large = try await validatedScopeCount(of: family.fixture(typeCount: 8))
		withKnownIssue("The walk over every route visits routes") {
			#expect(large * 6 * 10 <= small * 8 * 11)
		}
	}

	@Test(arguments: GrowingDimension.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_judgesEachLabelOfEachTypeAsOftenInLargerModule_whenOneDimensionGrows(dimension: GrowingDimension) async throws {
		// What a type keeps of one label it or a type beneath it reads is a fixed number of states, whatever grows. So the work
		// for each type and label is the same at 6 and at 8, with a tenth left for what does not grow. A state for each
		// combination of renames, or for each set of declarations a route has built, doubles with every one of them. The
		// change that replaces the walk counts the states it passes on here, and takes sizes of 10, 20 and 40. Until then the
		// count is the walk's: its routes, or nothing where the pass before it accepts the module.
		let small = try await validatedScopeCount(of: dimension.fixture(size: 6))
		let large = try await validatedScopeCount(of: dimension.fixture(size: 8))
		let smallReads = dimension.typesTimesLabels(size: 6)
		let largeReads = dimension.typesTimesLabels(size: 8)
		withKnownIssue("The walk over every route visits routes, and no state is counted") {
			#expect(small > 0 && large * smallReads * 10 <= small * largeReads * 11)
		} when: {
			// The walk is linear here, but a state that remembers which declarations a route has built is not.
			dimension != .declarationsOfOneLabel
		}
	}

	// MARK: Private

	/// Whether each type declares its properties as written or in the reverse order.
	enum DeclarationOrder: CaseIterable {
		case written
		case reversed
	}

	/// A valid loop of `Stop0` to `Stop<k - 1>`, each building the next in two ways and receiving the builder by which it was
	/// itself built, so every turn of the loop doubles the routes.
	enum LoopFamily: CaseIterable {
		/// Every type of the loop is built by an instantiator.
		case builders
		/// Every second type also declares again the label the type before it is read by.
		case labelDeclaredAgain
		/// Every type also builds a value that reads what the type received.
		case values

		func fixture(typeCount: Int) -> [String] {
			var files = [seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let second\(typeCount - 1): Instantiator<Stop0>"])]
			for index in 0..<typeCount {
				let next = (index + 1) % typeCount
				let previous = (index + typeCount - 1) % typeCount
				var declarations = [
					"@Instantiated let first\(index): Instantiator<Stop\(next)>",
					"@Instantiated let second\(index): Instantiator<Stop\(next)>",
					"@Received let second\(previous): Instantiator<Stop\(index)>",
				]
				switch self {
				case .builders:
					break
				case .labelDeclaredAgain:
					if index.isMultiple(of: 2) {
						declarations.append("@Instantiated let shared: Token")
					} else {
						declarations.append("@Received let shared: Token")
					}
				case .values:
					declarations.append("@Instantiated let reader\(index): Reader\(index)")
					files.append(seamFixtureType(named: "Reader\(index)", declarations: ["@Received let second\(previous): Instantiator<Stop\(index)>"]))
				}
				files.append(seamFixtureType(named: "Stop\(index)", declarations: declarations))
			}
			switch self {
			case .labelDeclaredAgain:
				files.append(seamFixtureType(named: "Token", declarations: []))
			case .builders, .values:
				break
			}
			return files
		}
	}

	/// Valid modules in which one thing grows, each in a loop of builders.
	enum GrowingDimension: CaseIterable {
		/// Labels that every type of a loop receives.
		case labels
		/// Reads only if available, some of whose labels a type of the loop declares again.
		case readsOnlyIfAvailable
		/// Renames only if available of a rename in the type above, each of whose sources is there on some routes only.
		case renamesInChain
		/// Types that declare one label, each as a builder of a type of its own that leads back into the loop.
		case declarationsOfOneLabel
		/// All of these in one loop.
		case everything

		/// The labels one type can keep a state of, times the types.
		func typesTimesLabels(size: Int) -> Int {
			switch self {
			case .labels, .readsOnlyIfAvailable:
				size * 4
			case .renamesInChain:
				size * size * 3
			case .declarationsOfOneLabel:
				size * 2
			case .everything:
				size * size * 5
			}
		}

		func fixture(size: Int) -> [String] {
			let types: [(name: String, declarations: [String])] = switch self {
			case .labels:
				Self.stops { _ in
					(0..<size).map { "@Received let label\($0): Token" }
				} + [("Root", ["@Instantiated let next: Instantiator<Stop0>"] + (0..<size).map { "@Instantiated let label\($0): Token" })]
			case .readsOnlyIfAvailable:
				Self.stops { stop in
					(0..<size).map { label in
						(stop + label).isMultiple(of: 4) ? "@Instantiated let label\(label): Token" : "@Received(onlyIfAvailable: true) let label\(label): Token?"
					}
				} + [("Root", ["@Instantiated let next: Instantiator<Stop0>"])]
			case .renamesInChain:
				Self.renames(count: size, end: []) + [("Root", ["@Instantiated let source: Instantiator<Source0>"])]
			case .declarationsOfOneLabel:
				Self.panels(count: size, hub: []) + [("Root", ["@Instantiated let hub: Instantiator<Hub>"])]
			case .everything:
				Self.renames(count: size, end: ["@Instantiated let hub: Instantiator<Hub>"] + (0..<size).filter { $0.isMultiple(of: 2) }.map { "@Instantiated let offered\($0): Token" })
					+ Self.panels(
						count: size,
						hub: ["@Instantiated let source: Instantiator<Source0>"]
							+ (0..<size).map { "@Received let label\($0): Token" }
							+ (0..<size).map { "@Received(onlyIfAvailable: true) let offered\($0): Token?" },
					)
					+ [("Root", ["@Instantiated let hub: Instantiator<Hub>"] + (0..<size).map { "@Instantiated let label\($0): Token" })]
			}
			return types.map { seamFixtureType(named: $0.name, isRoot: $0.name == "Root", declarations: $0.declarations) }
				+ [seamFixtureType(named: "Token", declarations: [])]
		}

		/// A loop of four types, each with the declarations `declarations` gives for its place.
		private static func stops(declarations: (Int) -> [String]) -> [(name: String, declarations: [String])] {
			(0..<4).map { ("Stop\($0)", declarations($0) + ["@Instantiated let next: Instantiator<Stop\(($0 + 1) % 4)>"]) }
		}

		/// `Source0` to `Source<count>`, each of which leads to the next with and without a type that declares a value, and
		/// beneath them `Rename0` to `Rename<count - 1>`, each of which renames the value the one above renamed.
		private static func renames(count: Int, end: [String]) -> [(name: String, declarations: [String])] {
			var types = [(name: String, declarations: [String])]()
			for index in 0...count {
				let next = index < count ? "@Instantiated let next: Instantiator<Source\(index + 1)>" : "@Instantiated let next: Instantiator<Rename0>"
				types.append(("Source\(index)", [next, "@Instantiated let provider: Instantiator<Provider\(index)>"]))
				types.append(("Provider\(index)", ["@Instantiated let value\(index): Token", next]))
				types.append(("Rename\(index)", index < count
						? [
							"@Received(fulfilledByDependencyNamed: \"value\(index)\", ofType: Token?.self, onlyIfAvailable: true) let value\(index + 1): Token?",
							"@Instantiated let next: Instantiator<Rename\(index + 1)>",
						]
						: ["@Received let value\(index): Token?"] + end))
			}
			return types
		}

		/// `Hub` builds `Panel0` to `Panel<count - 1>`, each of which declares the label `shared` as a builder of its own
		/// `Page`, which leads back to `Hub`, and `Reader`, which reads that label.
		private static func panels(count: Int, hub: [String]) -> [(name: String, declarations: [String])] {
			[
				("Hub", (0..<count).map { "@Instantiated let panel\($0): Instantiator<Panel\($0)>" } + ["@Instantiated let reader: Instantiator<Reader>"] + hub),
				("Reader", ["@Received(onlyIfAvailable: true) let shared: Instantiator<Token>?"]),
			] + (0..<count).flatMap { index in
				[
					("Panel\(index)", ["@Instantiated let shared: Instantiator<Page\(index)>"]),
					("Page\(index)", ["@Instantiated let hub: Instantiator<Hub>"]),
				]
			}
		}
	}

	private var filesToDelete: [URL]

	private func type(_ name: String, _ declarations: [String], isRoot: Bool = false, _ order: DeclarationOrder = .written, conformances: String = "") -> String {
		Self.type(name, declarations, isRoot: isRoot, order, conformances: conformances)
	}

	private static func type(_ name: String, _ declarations: [String], isRoot: Bool = false, _ order: DeclarationOrder = .written, conformances: String = "") -> String {
		switch order {
		case .written:
			seamFixtureType(named: name, isRoot: isRoot, declarations: declarations, conformances: conformances)
		case .reversed:
			seamFixtureType(named: name, isRoot: isRoot, declarations: declarations.reversed(), conformances: conformances)
		}
	}

	/// `Root` builds `Panel1` to `Panel<count>`, each of which builds a `Reader` that requires a token nothing provides.
	private static func panels(count: Int) -> [String] {
		[type("Root", (1...count).map { "@Instantiated let panel\($0): Panel\($0)" }, isRoot: true)]
			+ (1...count).map { type("Panel\($0)", ["@Instantiated let reader: Reader"]) }
			+ [type("Reader", ["@Received let token: Token"]), type("Token", [])]
	}

	/// What the tool reports for `fixture`, each location without its file’s directory, which every run names anew, or
	/// `nil` where it accepts it and what it generates compiles.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func refusal(of fixture: [String]) async throws -> String? {
		do {
			_ = try await executeSafeDIToolTest(swiftFileContent: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
			return nil
		} catch let error as SafeDIToolTestError {
			return "\(error.underlyingError)".split(separator: "\n", omittingEmptySubsequences: false).map { line in
				if let swiftRange = line.range(of: ".swift:"), let slash = line[..<swiftRange.lowerBound].lastIndex(of: "/") {
					String(line[line.index(after: slash)...])
				} else {
					String(line)
				}
			}.joined(separator: "\n")
		}
	}

	/// The scopes the walk validates where `generate` runs as the tool does.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func validatedScopeCount(of fixture: [String]) async throws -> Int {
		let (stream, continuation) = AsyncStream.makeStream(of: ValidationWalkObservation.self)
		_ = try await FulfillmentFoldChecks.$comparesFoldWithWalk.withValue(false) {
			try await ValidationWalkObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
				try await executeSafeDIToolTest(swiftFileContent: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete, skipCompileVerification: true)
			}
		}
		continuation.finish()
		var count = 0
		for await observation in stream {
			switch observation {
			case .validatedScope:
				count += 1
			case .skippedCleanSubtree, .collectedReceivedPropertiesOfScope, .keyedSubtree:
				break
			}
		}
		return count
	}
}
