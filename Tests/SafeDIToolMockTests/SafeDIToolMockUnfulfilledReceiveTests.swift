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
@testable import SafeDIToolTestSupport

/// What a mock accepts and refuses where a value a type of its tree receives reaches it on some routes and not on others, is
/// still being built, is hidden, or is renamed on the way, in the order a type declares its properties and in the reverse
/// order: the mock form of `SafeDIToolUnfulfilledReceiveTests`.
struct SafeDIToolMockUnfulfilledReceiveTests: ~Copyable {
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
	mutating func mock_accepts_whenRequiredReceiveIsProvidedByNothingInItsTree(order: DeclarationOrder) async throws {
		// A mock takes what its type’s tree requires and nothing in it provides as a parameter, so production’s error for a value
		// nothing provides has no counterpart here.
		let refusal = try await refusal(of: [
			type("Panel", ["@Instantiated let reader: Reader"], order, mocked: true),
			type("Reader", ["@Received let token: Token"], order),
			"public struct Token { public init() {} }",
		])
		#expect(refusal == nil)
	}

	@Test(arguments: DeclarationOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_accepts_whenRenameOfRenameInAnotherTypeHasNoSourceOnOneRoute(order: DeclarationOrder) async throws {
		// `Card` renames what `Panel` renamed; beneath `Sidebar` both are what the mock is handed for `token`, or `nil`.
		let refusal = try await refusal(of: [
			type("Root", ["@Instantiated let header: Header", "@Instantiated let sidebar: Sidebar"], order, mocked: true),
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
	mutating func mock_accepts_whenLoopDeclaresValueAgainNearerToReaderThanTheOneStillBeingBuilt(order: DeclarationOrder) async throws {
		// `Session` opens the screen that built it again. In that second screen `Reader` reads the session the second screen has
		// finished, while the first one is still being built above it.
		let refusal = try await refusal(of: [
			type("Root", ["@Instantiated let screenBuilder: Instantiator<Screen>"], order, mocked: true),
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
	mutating func mock_accepts_whenReceivedValueIsBuiltByTypeItsDeclarationNames(order: DeclarationOrder) async throws {
		// `Root` builds its `service` as a `PlainService`, which needs nothing. `LoggingService` could fulfill the protocol too
		// and needs `reader`, which needs `service`, but it is not the type built for `service`.
		let refusal = try await refusal(of: [
			"public protocol Service {}",
			type("Root", ["@Instantiated(fulfilledByType: \"PlainService\") let service: LazilyInstantiated<any Service>", "@Instantiated let reader: Reader", "@Instantiated let logging: LoggingService"], order, mocked: true),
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
	mutating func mock_accepts_whenTurnOfLoopBuildsValueInAnotherFormThanItsFirstDeclaration(order: DeclarationOrder) async throws {
		// `Root` holds its session lazily, and `Panel`, which a session opens, builds the next one as a plain value of the same
		// label. That next session is a turn of the loop, so its reader gets what the first session’s reader got: `nil`,
		// since the session it would read is still being built. The plain form `Panel` declares hides nothing from it.
		// Written out without the loop release 2.4.6 refuses the app as hidden, so this expectation follows the loop and not
		// the written-out tree.
		let refusal = try await refusal(of: [
			type("Root", ["@Instantiated let session: LazilyInstantiated<Session>"], order, mocked: true),
			type("Session", ["@Instantiated let panelBuilder: Instantiator<Panel>", "@Instantiated let readerBuilder: Instantiator<Reader>"], order),
			type("Panel", ["@Instantiated let session: Session"], order),
			type("Reader", ["@Received(onlyIfAvailable: true) let session: LazilyInstantiated<Session>?"], order),
		])
		#expect(refusal == nil)
	}

	// MARK: Refused Tests

	@Test(arguments: DeclarationOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_refusesHiddenReceive_whenOneRouteHidesLabelAndAnotherProvidesIt(order: DeclarationOrder) async throws {
		// Production accepts this app, since nothing provides a token on the route through `Sidebar`. A mock binds every value
		// its tree may receive, so there `Sidebar` hides the token the mock was handed.
		let refusal = try await refusal(of: [
			type("Root", ["@Instantiated let header: Header", "@Instantiated let sidebar: Sidebar"], order, mocked: true),
			type("Header", ["@Instantiated let token: Token", "@Instantiated let reader: Reader"], order),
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
	mutating func mock_refusesHiddenReceive_whenRouteThatHidesLabelHasValueAboveIt(order: DeclarationOrder) async throws {
		// `Root` provides the token on both routes; `Sidebar` hides it with another type under the same label.
		let refusal = try await refusal(of: [
			type("Root", ["@Instantiated let token: Token", "@Instantiated let header: Header", "@Instantiated let sidebar: Sidebar"], order, mocked: true),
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
	mutating func mock_refusesReceiveOfValueStillBeingBuilt_whenAnotherRouteReadsNearerOne(order: DeclarationOrder) async throws {
		// Beneath `Panel` the reader reads `Panel`’s own session; beneath `Menu` it reads the one that waits for `Menu`.
		let refusal = try await refusal(of: [
			type("Root", ["@Instantiated let session: Session"], order, mocked: true),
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
	mutating func mock_refusesRealLoop_whenTwoTypesBuildEachOther(order: DeclarationOrder) async throws {
		// Each needs a finished other one, without end.
		let refusal = try await refusal(of: [
			type("Root", ["@Instantiated let ledger: Ledger"], order, mocked: true),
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
	mutating func mock_refusesRealLoop_whenTwoValuesRootBuildsReceiveEachOther(order: DeclarationOrder) async throws {
		// `Root` builds both, and neither can be first.
		let refusal = try await refusal(of: [
			type("Root", ["@Instantiated let ledger: Ledger", "@Instantiated let index: Index"], order, mocked: true),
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
	mutating func mock_refusesRealLoop_whenTwoValuesNothingDeclaresReceiveEachOther(order: DeclarationOrder) async throws {
		// The mock would have to build both for its `Panel`, and neither can be first.
		let refusal = try await refusal(of: [
			type("Panel", ["@Received let ledger: Ledger"], order, mocked: true),
			type("Ledger", ["@Received let index: Index"], order),
			type("Index", ["@Received let ledger: Ledger"], order),
		])
		#expect(refusal == """
		Index.swift:7:5: error: Dependency cycle: @Instantiated `ledger: Ledger` -> @Received `index: Index` -> @Received `ledger: Ledger`. `ledger: Ledger` is received while it is still being instantiated. Remove this @Received property, or receive it with `onlyIfAvailable: true` and an optional type so that it is not required.
		""")
	}

	@Test(arguments: DeclarationOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_refusesRealLoop_whenEveryScreenOfLoopWaitsForItsOwnSession(order: DeclarationOrder) async throws {
		// Beside `mock_accepts_whenLoopDeclaresValueAgainNearerToReaderThanTheOneStillBeingBuilt`: here the session itself builds
		// the reader, in every screen the loop opens, so the nearest session is the unfinished one.
		let refusal = try await refusal(of: [
			type("Root", ["@Instantiated let screenBuilder: Instantiator<Screen>"], order, mocked: true),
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

	// MARK: Private

	/// Whether each type declares its properties as written or in the reverse order.
	enum DeclarationOrder: CaseIterable {
		case written
		case reversed
	}

	private var filesToDelete: [URL]

	private func type(_ name: String, _ declarations: [String], _ order: DeclarationOrder, mocked: Bool = false, conformances: String = "") -> String {
		let declaration = switch order {
		case .written:
			seamFixtureType(named: name, declarations: declarations, conformances: conformances)
		case .reversed:
			seamFixtureType(named: name, declarations: declarations.reversed(), conformances: conformances)
		}
		return mocked ? declaration.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(generateMock: true)\n") : declaration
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
}
