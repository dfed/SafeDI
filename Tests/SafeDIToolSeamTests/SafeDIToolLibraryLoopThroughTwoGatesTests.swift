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

/// Two library types, `Gate0` and `Gate1`, both hold a `Shed`, which leaves a place open. `Pole`, of the library above, fills it
/// and opens `Room0` again, which holds one `Gate` in a `SendableInstantiator` and the other in an `Instantiator`. The function
/// of a later round was handed the level of `Shed` where it takes the one beneath, which didn’t compile.
struct SafeDIToolLibraryLoopThroughTwoGatesTests: ~Copyable {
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

	@Test(arguments: Loop.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsWhatOneModuleBuilds_whenRoomHoldsGatesInBothKindsOfBuilder(loop: Loop, reversed: Bool) async throws {
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(
			name: loop.app.name,
			modules: loop.app.modules(reversed: reversed),
			oneModule: loop.app.oneModule(reversed: reversed),
			probe: loop.app.probe,
			limits: SafeDIToolLibraryOwnTreeAgainstOneModuleTests.limitsOfManyLoops,
			filesToDelete: &files,
		)
	}

	enum Loop: CaseIterable, CustomTestStringConvertible {
		/// `Shed` calls `Latch0`, which leaves a place open too, and one type fills both.
		case shedCallsLatch
		/// `Shed` leaves two places open, and a type of its own fills each.
		case shedLeavesTwoPlacesOpen
		/// `Gate0` holds a `Gate1` too, and `Room0` holds `Gate0` in both kinds of builder.
		case gateHoldsGate
		/// The open place stands on `Nook` beneath `Shed`, and the way back leads through `Lobby`.
		case placeBeneathShed
		/// `Room0` holds two library types by value, `Shed` and `Barn`, each with a place that `Pole` fills, and `Gate0` in a
		/// `SendableInstantiator` builds `Barn` again. A round was handed the carrier of one library where the other’s belongs.
		case roomHoldsShedAndBarn
		/// `Shed` stands at the end of a chain of library types that both gates hold, one step of which is a builder, and `Pole` opens
		/// the start of that chain beside `Room0`. The carrier handed to the gates’ function had the type of another one.
		case gatesHoldChainThatPoleOpens

		var testDescription: String {
			switch self {
			case .shedCallsLatch: "Shed calls a library type with a place of its own"
			case .shedLeavesTwoPlacesOpen: "Shed leaves two places open"
			case .gateHoldsGate: "Gate0 holds Gate1, and Room0 holds Gate0 twice"
			case .placeBeneathShed: "the place stands beneath Shed"
			case .roomHoldsShedAndBarn: "Room0 holds Shed and Barn, and Gate0 builds Barn again"
			case .gatesHoldChainThatPoleOpens: "both gates hold a chain that ends in Shed, and Pole opens the chain again"
			}
		}

		var app: LibraryOwnTreeApp {
			LibraryOwnTreeApp(name: "loop-through-two-gates", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
		}

		private var text: String {
			let type = SafeDIToolLibraryLoopInsideLoopTests.Loops.self
			return switch self {
			case .shedCallsLatch:
				"""
				// module: Porches package: shop
				public protocol Post: Sendable {}
				public protocol Bolt0: Sendable {}
				\(type.type("Latch0", isLibraryType: true, ["@Instantiated let bolt: any Bolt0"]))
				\(type.type("Shed", isLibraryType: true, ["@Instantiated let post: any Post", "@Instantiated let latch: Latch0"]))
				\(type.type("Gate0", isLibraryType: true, ["@Instantiated let shed: Shed"]))
				\(type.type("Gate1", isLibraryType: true, ["@Instantiated let shed: Shed"]))
				// module: Houses package: shop
				import Porches
				public protocol Window: Sendable {}
				\(type.type("Room0", ["@Instantiated let way0: Instantiator<Gate0>", "@Instantiated let way1: SendableInstantiator<Gate1>", "@Instantiated(onlyIfAvailable: true) let window: (any Window)?"]))
				\(type.type("Pole", conformance: "Post, Bolt0", fulfilling: "Post.self, Bolt0", ["@Instantiated let room0: Instantiator<Room0>"]))
				\(type.type("House", isLibraryType: true, ["@Instantiated let room0: Instantiator<Room0>", "@Instantiated let torch: Torch"]))
				\(type.type("Torch", []))
				\(type.type("Lodge0", isLibraryType: true, ["@Instantiated let room0: Instantiator<Room0>"]))
				\(type.type("Lodge1", isLibraryType: true, ["@Instantiated let torch: Torch"]))
				\(type.type("Lodge2", isLibraryType: true, ["@Instantiated let room0: Instantiator<Room0>"]))
				// module: App package: shop
				import Porches
				import Houses
				\(type.type("Root", isRoot: true, ["@Instantiated let house: House", "@Instantiated let lodge0: Lodge0", "@Instantiated let lodge1: Lodge1", "@Instantiated let lodge2: Lodge2"]))
				"""
			case .shedLeavesTwoPlacesOpen:
				"""
				// module: Porches package: shop
				public protocol Post: Sendable {}
				public protocol Side1: Sendable {}
				\(type.type("Shed", isLibraryType: true, ["@Instantiated let post: any Post", "@Instantiated let side1: any Side1"]))
				\(type.type("Gate0", isLibraryType: true, ["@Instantiated let shed: Shed"]))
				\(type.type("Gate1", isLibraryType: true, ["@Instantiated let shed: Shed"]))
				// module: Houses package: shop
				import Porches
				public protocol Window: Sendable {}
				\(type.type("Room0", ["@Instantiated let way0: Instantiator<Gate0>", "@Instantiated let way1: SendableInstantiator<Gate1>", "@Instantiated(onlyIfAvailable: true) let window: (any Window)?"]))
				\(type.type("Pole", conformance: "Post", fulfilling: "Post", ["@Instantiated let room0: Instantiator<Room0>", "@Received(onlyIfAvailable: true) let torch: Torch?"]))
				\(type.type("Rod0", conformance: "Side1", fulfilling: "Side1", ["@Instantiated let room0: Instantiator<Room0>"]))
				\(type.type("House", isLibraryType: true, ["@Instantiated let room0: Instantiator<Room0>"]))
				\(type.type("Torch", []))
				\(type.type("Lodge0", isLibraryType: true, ["@Instantiated let pole: Instantiator<Pole>"]))
				\(type.type("Lodge1", isLibraryType: true, ["@Instantiated let gate: Gate0"]))
				\(type.type("Lodge2", isLibraryType: true, ["@Instantiated let room0: Instantiator<Room0>"]))
				// module: App package: shop
				import Porches
				import Houses
				\(type.type("Root", isRoot: true, ["@Instantiated let house: House", "@Instantiated let lodge0: Lodge0", "@Instantiated let lodge1: Lodge1", "@Instantiated let lodge2: Lodge2"]))
				"""
			case .gateHoldsGate:
				"""
				// module: Porches package: shop
				public protocol Post: Sendable {}
				\(type.type("Shed", isLibraryType: true, ["@Instantiated let post: any Post"]))
				\(type.type("Gate0", isLibraryType: true, ["@Instantiated let shed: Shed", "@Instantiated let gate: Gate1"]))
				\(type.type("Gate1", isLibraryType: true, ["@Instantiated let shed: Shed"]))
				// module: Houses package: shop
				import Porches
				public protocol Window: Sendable {}
				\(type.type("Room0", ["@Instantiated let way0: Instantiator<Gate0>", "@Instantiated let way1: Instantiator<Gate1>", "@Instantiated let both: SendableInstantiator<Gate0>", "@Instantiated(onlyIfAvailable: true) let window: (any Window)?"]))
				\(type.type("Pole", conformance: "Post", fulfilling: "Post", ["@Instantiated let room0: Instantiator<Room0>"]))
				\(type.type("House", isLibraryType: true, ["@Instantiated let room0: Instantiator<Room0>", "@Instantiated let torch: Torch"]))
				\(type.type("Torch", []))
				\(type.type("Lodge0", isLibraryType: true, ["@Instantiated let pole: Instantiator<Pole>", "@Instantiated let torch: Torch"]))
				// module: App package: shop
				import Porches
				import Houses
				\(type.type("Root", isRoot: true, ["@Instantiated let house: House", "@Instantiated let lodge0: Lodge0"]))
				"""
			case .placeBeneathShed:
				"""
				// module: Porches package: shop
				public protocol Post: Sendable {}
				\(type.type("Nook", isLibraryType: true, ["@Instantiated(onlyIfAvailable: true) let post: (any Post)?"]))
				\(type.type("Shed", isLibraryType: true, ["@Instantiated let nook: Nook"]))
				\(type.type("Gate0", isLibraryType: true, ["@Instantiated let shed: Shed"]))
				\(type.type("Gate1", isLibraryType: true, ["@Instantiated let shed: Shed"]))
				// module: Houses package: shop
				import Porches
				public protocol Window: Sendable {}
				\(type.type("Room0", ["@Instantiated let way0: Instantiator<Gate0>", "@Instantiated let way1: SendableInstantiator<Gate1>", "@Instantiated(onlyIfAvailable: true) let window: (any Window)?", "@Received(onlyIfAvailable: true) let torch: Torch?"]))
				\(type.type("Lobby", ["@Instantiated let room0: Instantiator<Room0>"]))
				\(type.type("Pole", conformance: "Post", fulfilling: "Post", ["@Instantiated let lobby: Instantiator<Lobby>"]))
				\(type.type("House", isLibraryType: true, ["@Instantiated let room0: Room0", "@Instantiated let torch: Torch"]))
				\(type.type("Torch", []))
				\(type.type("Lodge0", isLibraryType: true, ["@Instantiated let room0: Instantiator<Room0>"]))
				\(type.type("Lodge1", isLibraryType: true, ["@Instantiated let torch: Torch"]))
				\(type.type("Lodge2", isLibraryType: true, ["@Instantiated let shed: Instantiator<Shed>"]))
				// module: App package: shop
				import Porches
				import Houses
				\(type.type("Root", isRoot: true, ["@Instantiated let house: House", "@Instantiated let lodge0: Lodge0", "@Instantiated let lodge1: Lodge1", "@Instantiated let lodge2: Lodge2"]))
				"""
			case .roomHoldsShedAndBarn:
				"""
				// module: Porches package: shop
				public protocol Post: Sendable {}
				public protocol Bar: Sendable {}
				\(type.type("Shed", isLibraryType: true, ["@Instantiated let post: any Post"]))
				\(type.type("Barn", isLibraryType: true, ["@Instantiated let bar: any Bar"]))
				\(type.type("Gate0", isLibraryType: true, ["@Instantiated let barn: Barn"]))
				// module: Houses package: shop
				import Porches
				public protocol Window: Sendable {}
				\(type.type("Room0", ["@Instantiated let barn: Barn", "@Instantiated let gate: SendableInstantiator<Gate0>", "@Instantiated let shed: Shed", "@Instantiated(onlyIfAvailable: true) let window: (any Window)?"]))
				\(type.type("Pole", conformance: "Post, Bar", fulfilling: "Post.self, Bar", ["@Instantiated let room0: Instantiator<Room0>"]))
				\(type.type("House", isLibraryType: true, ["@Instantiated let room0: Instantiator<Room0>"]))
				// module: App package: shop
				import Porches
				import Houses
				\(type.type("Glass", conformance: "Window", fulfilling: "Window", []))
				\(type.type("Root", isRoot: true, ["@Instantiated let house: House"]))
				"""
			case .gatesHoldChainThatPoleOpens:
				"""
				// module: Porches package: shop
				public protocol Post: Sendable {}
				\(type.type("Shed", isLibraryType: true, ["@Instantiated let post: any Post"]))
				\(type.type("Yard", isLibraryType: true, ["@Instantiated let shed: Shed"]))
				\(type.type("Court", isLibraryType: true, ["@Instantiated let yard: Instantiator<Yard>"]))
				\(type.type("Gate0", isLibraryType: true, ["@Instantiated let court: Court"]))
				\(type.type("Gate1", isLibraryType: true, ["@Instantiated let court: Court"]))
				// module: Houses package: shop
				import Porches
				public protocol Window: Sendable {}
				\(type.type("Room0", ["@Instantiated(onlyIfAvailable: true) let window: (any Window)?", "@Instantiated let gate0: Instantiator<Gate0>", "@Instantiated let gate1: SendableInstantiator<Gate1>"]))
				\(type.type("Pole", conformance: "Post", fulfilling: "Post", ["@Instantiated let court: Instantiator<Court>", "@Instantiated let room0: Instantiator<Room0>"]))
				\(type.type("House", isLibraryType: true, ["@Instantiated let room0: Instantiator<Room0>"]))
				// module: App package: shop
				import Porches
				import Houses
				\(type.type("Glass", conformance: "Window", fulfilling: "Window", []))
				\(type.type("Root", isRoot: true, ["@Instantiated let house: House"]))
				"""
			}
		}
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
