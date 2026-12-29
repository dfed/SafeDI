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

/// `House`’s tree holds two loops, one inside the other. Each leads through a `Door`, a library type of another module, whose
/// place a `Passage` of `House`’s module fills, and both `Passage`s come back to one type. The `Window`, which only the app
/// builds, stands where the loops meet or on one of them, so every round of either has to be handed it.
struct SafeDIToolLibraryLoopInsideLoopTests: ~Copyable {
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

	/// Nothing here is `Sendable`, so no level may be asked for in a form that only a `Sendable` builder needs.
	@Test(arguments: Loops.Meeting.allCases.flatMap { meeting in
		[1, 2].map { Loops(meeting: meeting, numberOfLibraries: $0) }
	}, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundOfBothLoopsItsPlace_whenEveryBuilderIsPlain(loops: Loops, reversed: Bool) async throws {
		try await compareWithOneModule(loops.app, reversed: reversed)
	}

	@Test(arguments: [
		Loops(meeting: .atTypeOutsideWindow, numberOfLibraries: 1, typesOnFirstWay: 1),
		Loops(meeting: .atTypeOutsideWindow, numberOfLibraries: 2, typesOnSecondWay: 2),
		Loops(meeting: .atTypeWithWindow, numberOfLibraries: 2, typesOnFirstWay: 2, typesOnSecondWay: 1),
		Loops(meeting: .atTypeWithWindow, numberOfLibraries: 1, makerOfLamp: "Attic"),
		Loops(meeting: .atTypeOutsideWindow, numberOfLibraries: 2, makerOfLamp: "Shed"),
	], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundOfBothLoopsItsPlace_whenLoopsAreLongerOrHoldTheValueTheWindowReads(loops: Loops, reversed: Bool) async throws {
		try await compareWithOneModule(loops.app, reversed: reversed)
	}

	/// The `@Sendable` functions of the loops can’t capture a plain level, so what they hand on has to be published `Sendable`.
	@Test(arguments: [
		Loops(meeting: .atTypeOutsideWindow, numberOfLibraries: 2, sendableLoops: [.first]),
		Loops(meeting: .atTypeOutsideWindow, numberOfLibraries: 2, sendableLoops: [.first, .second]),
		Loops(meeting: .atTypeWithWindow, numberOfLibraries: 2, sendableLoops: [.first, .second]),
		Loops(meeting: .atTypeWithBothBuilders, numberOfLibraries: 1, sendableLoops: [.first]),
		Loops(meeting: .atTypeWithBothBuilders, numberOfLibraries: 1, sendableLoops: [.second]),
		Loops(meeting: .atTypeWithBothBuilders, numberOfLibraries: 1, sendableLoops: [.first, .second]),
	], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundOfBothLoopsItsPlace_whenBuilderOfOneLoopOrBothIsSendable(loops: Loops, reversed: Bool) async throws {
		try await compareWithOneModule(loops.app, reversed: reversed)
	}

	/// Generated code that hands an optional window nothing compiles, so only the values tell.
	@Test(arguments: Loops.Meeting.allCases.flatMap { meeting in
		[1, 2].map { Loops(meeting: meeting, numberOfLibraries: $0, isWindowOptional: true) }
	}, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundOfBothLoopsItsPlace_whenPlaceIsOptional(loops: Loops, reversed: Bool) async throws {
		try await compareWithOneModule(loops.app, reversed: reversed)
	}

	/// A `Mark` in a loop with a `Sendable` builder and a second way round through `Board`’s place. The app’s `RealMark` reads a
	/// value that stands outside the `@Sendable` function, so the function that builds the mark has to stay a plain one.
	@Test(arguments: Ring.all.flatMap { ring in
		(ring.isRefusedReversed ? [false] : [false, true]).map { (ring: ring, reversed: $0) }
	})
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsPlace_whenOnlyAPlainLevelHoldsTheValueThatTheFillReads(app: (ring: Ring, reversed: Bool)) async throws {
		try await compareWithOneModule(app.ring.app, reversed: app.reversed)
	}

	/// Every type of the loops is a library type of a module of its own, and the ways round share some of them. Each function
	/// hands the next a level that holds the function’s own, so a level that took it in once more on each round would never end.
	@Test(arguments: SharedTypes.all.flatMap { [($0, false), ($0, true)] }.map { (loops: $0, isWindowFilled: $1) }, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsPlace_whenLibraryTypesOfOtherModulesShareTwoLoops(app: (loops: SharedTypes, isWindowFilled: Bool), reversed: Bool) async throws {
		try await compareWithOneModule(app.loops.app(isWindowFilled: app.isWindowFilled), reversed: reversed)
	}

	/// `House` makes no level around another here: each function hands on the one it is handed.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsLevelOnUnchanged_whenLibraryTypesOfOtherModulesShareTwoLoops() async throws {
		let output = try await executeSafeDIToolMultiModuleTest(modules: SharedTypes.throughTwoTypes.app(isWindowFilled: true).modules(reversed: false), integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["Houses"]?.generatedFiles["Houses.swift"] == generatedFileHeader + """
		#if canImport(Attics)
		import Attics
		#endif
		#if canImport(Halls)
		import Halls
		#endif
		#if canImport(Protocols)
		import Protocols
		#endif
		#if canImport(Rooms)
		import Rooms
		#endif

		extension House {
		    nonisolated public enum SafeDIScope_WindowOptional {
		        nonisolated public struct hallBuilder_room_AnyRoomBuilder_Values {}

		        nonisolated public enum Room_Scope {
		            nonisolated public struct roomBuilder_attic_AnyAtticBuilder_Values: Sendable {}

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		                public let roomBuilder_attic_AnyAtticBuilder: (roomBuilder_attic_AnyAtticBuilder_Values) -> __safeDI_Rooms_Room.SafeDIScope_Attic_AnyAttic.__safeDI_Builder<__safeDI_Attics_Attic.__safeDI_WindowOptionalCarrier<__safeDI_Built>>

		                public init(roomBuilder_attic_AnyAtticBuilder: @escaping (roomBuilder_attic_AnyAtticBuilder_Values) -> __safeDI_Rooms_Room.SafeDIScope_Attic_AnyAttic.__safeDI_Builder<__safeDI_Attics_Attic.__safeDI_WindowOptionalCarrier<__safeDI_Built>>) {
		                    self.roomBuilder_attic_AnyAtticBuilder = roomBuilder_attic_AnyAtticBuilder
		                }
		            }
		        }

		        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		            public let hallBuilder_room_AnyRoomBuilder: (hallBuilder_room_AnyRoomBuilder_Values) -> __safeDI_Halls_Hall.__safeDI_Room_AnyRoomCarrier<SafeDIScope_WindowOptional.Room_Scope.__safeDI_Builder<__safeDI_Built>>

		            public init(hallBuilder_room_AnyRoomBuilder: @escaping (hallBuilder_room_AnyRoomBuilder_Values) -> __safeDI_Halls_Hall.__safeDI_Room_AnyRoomCarrier<SafeDIScope_WindowOptional.Room_Scope.__safeDI_Builder<__safeDI_Built>>) {
		                self.hallBuilder_room_AnyRoomBuilder = hallBuilder_room_AnyRoomBuilder
		            }
		        }
		    }

		    // SafeDI counts `Window` as `public`: no module it reads declares it narrower. If `Window` is `package` in a first-party module, run SafeDI on that module and list it among this module’s SafeDI dependencies.
		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
		    public convenience init(__safeDI_windowOptionalBuilder: SafeDIScope_WindowOptional.__safeDI_Builder<(any Window)?>) {
		        @inline(never) func __safeDI_room_AnyRoomBuilder(up: __safeDI_Halls_Hall.__safeDI_Room_AnyRoomCarrier<SafeDIScope_WindowOptional.Room_Scope.__safeDI_Builder<(any Window)?>>) -> __safeDI_Halls_Hall.__safeDI_Room_AnyRoomCarrier<any AnyRoom> {
		            .init(roomBuilder: { { [up_builder = up.roomBuilder()] _ in __safeDI_roomBuilder(up: up_builder(()).roomBuilder_attic_AnyAtticBuilder(SafeDIScope_WindowOptional.Room_Scope.roomBuilder_attic_AnyAtticBuilder_Values()), up_above: up) } })
		        }
		        @inline(never) func __safeDI_roomBuilder(up: __safeDI_Rooms_Room.SafeDIScope_Attic_AnyAttic.__safeDI_Builder<__safeDI_Attics_Attic.__safeDI_WindowOptionalCarrier<(any Window)?>>, up_above: __safeDI_Halls_Hall.__safeDI_Room_AnyRoomCarrier<SafeDIScope_WindowOptional.Room_Scope.__safeDI_Builder<(any Window)?>>) -> Room {
		            _ = Room.__safeDI_Room_5205B2EA5443DCD4.self // If this line does not compile, compile the code SafeDI generates for module Rooms into Rooms: under Bazel, add Rooms’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Room(__safeDI_attic_AnyAtticBuilder: __safeDI_attic_AnyAtticBuilder(up: up, up_above: up_above))
		        }
		        @inline(never) func __safeDI_attic_AnyAtticBuilder(up: __safeDI_Rooms_Room.SafeDIScope_Attic_AnyAttic.__safeDI_Builder<__safeDI_Attics_Attic.__safeDI_WindowOptionalCarrier<(any Window)?>>, up_above: __safeDI_Halls_Hall.__safeDI_Room_AnyRoomCarrier<SafeDIScope_WindowOptional.Room_Scope.__safeDI_Builder<(any Window)?>>) -> __safeDI_Rooms_Room.SafeDIScope_Attic_AnyAttic.__safeDI_Builder<any AnyAttic> {
		            .init(hallBuilder_room_AnyRoomBuilder: { values in __safeDI_hallBuilder_room_AnyRoomBuilder(up: up.hallBuilder_room_AnyRoomBuilder(values), up_above: up_above) }, atticBuilder: { values in { [up_builder = up.atticBuilder(values)] _ in __safeDI_atticBuilder(up: up_builder(()), up_above: up_above) } })
		        }
		        @inline(never) func __safeDI_hallBuilder_room_AnyRoomBuilder(up: __safeDI_Halls_Hall.__safeDI_Room_AnyRoomCarrier<__safeDI_Rooms_Room.SafeDIScope_Attic_AnyAttic.__safeDI_Builder<__safeDI_Attics_Attic.__safeDI_WindowOptionalCarrier<(any Window)?>>>, up_above: __safeDI_Halls_Hall.__safeDI_Room_AnyRoomCarrier<SafeDIScope_WindowOptional.Room_Scope.__safeDI_Builder<(any Window)?>>) -> __safeDI_Halls_Hall.__safeDI_Room_AnyRoomCarrier<__safeDI_Rooms_Room.SafeDIScope_Attic_AnyAttic.__safeDI_Builder<any AnyAttic>> {
		            .init(roomBuilder: { { [up_builder = up.roomBuilder()] _ in __safeDI_attic_AnyAtticBuilder(up: up_builder(()), up_above: up_above) } })
		        }
		        @inline(never) func __safeDI_atticBuilder(up: __safeDI_Attics_Attic.__safeDI_WindowOptionalCarrier<(any Window)?>, up_above: __safeDI_Halls_Hall.__safeDI_Room_AnyRoomCarrier<SafeDIScope_WindowOptional.Room_Scope.__safeDI_Builder<(any Window)?>>) -> Attic {
		            _ = Attic.__safeDI_Attic_6B563C67D0C77EE0.self // If this line does not compile, compile the code SafeDI generates for module Attics into Attics: under Bazel, add Attics’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Attic(__safeDI_room_AnyRoomBuilder: __safeDI_room_AnyRoomBuilder_(up: up_above), __safeDI_windowOptionalBuilder: up)
		        }
		        @inline(never) func __safeDI_room_AnyRoomBuilder_(up: __safeDI_Halls_Hall.__safeDI_Room_AnyRoomCarrier<SafeDIScope_WindowOptional.Room_Scope.__safeDI_Builder<(any Window)?>>) -> __safeDI_Attics_Attic.__safeDI_Room_AnyRoomCarrier<any AnyRoom> {
		            .init(hallBuilder: __safeDI_room_AnyRoomBuilder(up: up))
		        }
		        @inline(never) func __safeDI_hallBuilder(up: __safeDI_Halls_Hall.__safeDI_Room_AnyRoomCarrier<SafeDIScope_WindowOptional.Room_Scope.__safeDI_Builder<(any Window)?>>) -> Hall {
		            _ = Hall.__safeDI_Hall_D590331C8CCEC406.self // If this line does not compile, compile the code SafeDI generates for module Halls into Halls: under Bazel, add Halls’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Hall(__safeDI_room_AnyRoomBuilder: __safeDI_room_AnyRoomBuilder(up: up))
		        }
		        let hallBuilder = ErasedInstantiator<(), any AnyHall> {
		            __safeDI_hallBuilder(up: __safeDI_windowOptionalBuilder.hallBuilder_room_AnyRoomBuilder(SafeDIScope_WindowOptional.hallBuilder_room_AnyRoomBuilder_Values()))
		        }
		        self.init(hallBuilder: hallBuilder)
		    }

		    /// For code you write that gives no `windowOptionalBuilder`: every place that it builds is `nil`.
		    /// To give it, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`, and call the initializer that takes it.
		    public convenience init() {
		        @Sendable nonisolated func __safeDI_noScope_House_SafeDIScope_WindowOptional<__safeDI_Built>(_ __safeDI_builder: @escaping () -> __safeDI_Built) -> __safeDI_Houses_House.SafeDIScope_WindowOptional.__safeDI_Builder<__safeDI_Built> {
		            .init(hallBuilder_room_AnyRoomBuilder: { _ in __safeDI_noScope_Hall_SafeDICarrierScope_Room_AnyRoom({ __safeDI_noScope_House_SafeDIScope_WindowOptional_Room_Scope(__safeDI_builder) }) })
		        }
		        @Sendable nonisolated func __safeDI_noScope_Hall_SafeDICarrierScope_Room_AnyRoom<__safeDI_Built>(_ __safeDI_builder: @escaping () -> __safeDI_Built) -> __safeDI_Halls_Hall.__safeDI_Room_AnyRoomCarrier<__safeDI_Built> {
		            .init(roomBuilder: { { _ in __safeDI_builder() } })
		        }
		        @Sendable nonisolated func __safeDI_noScope_House_SafeDIScope_WindowOptional_Room_Scope<__safeDI_Built>(_ __safeDI_builder: @escaping () -> __safeDI_Built) -> __safeDI_Houses_House.SafeDIScope_WindowOptional.Room_Scope.__safeDI_Builder<__safeDI_Built> {
		            .init(roomBuilder_attic_AnyAtticBuilder: { _ in __safeDI_noScope_Room_SafeDIScope_Attic_AnyAttic({ __safeDI_noScope_Attic_SafeDICarrierScope_WindowOptional(__safeDI_builder) }) })
		        }
		        @Sendable nonisolated func __safeDI_noScope_Room_SafeDIScope_Attic_AnyAttic<__safeDI_Built>(_ __safeDI_builder: @escaping () -> __safeDI_Built) -> __safeDI_Rooms_Room.SafeDIScope_Attic_AnyAttic.__safeDI_Builder<__safeDI_Built> {
		            .init(hallBuilder_room_AnyRoomBuilder: { _ in __safeDI_noScope_Hall_SafeDICarrierScope_Room_AnyRoom({ __safeDI_noScope_Room_SafeDIScope_Attic_AnyAttic(__safeDI_builder) }) }, atticBuilder: { _ in { _ in __safeDI_builder() } })
		        }
		        @Sendable nonisolated func __safeDI_noScope_Attic_SafeDICarrierScope_WindowOptional<__safeDI_Built>(_ __safeDI_builder: @escaping () -> __safeDI_Built) -> __safeDI_Attics_Attic.__safeDI_WindowOptionalCarrier<__safeDI_Built> {
		            .init(window: { _ in __safeDI_builder() })
		        }
		        self.init(__safeDI_windowOptionalBuilder: __safeDI_noScope_House_SafeDIScope_WindowOptional({ nil }))
		    }
		}

		public typealias __safeDI_Houses_House = House

		extension House {
		    public enum __safeDI_House_46E8750F20963AD5 {}
		}
		""")
	}

	/// Were a level made for every way through the types, their number would multiply with each further type. A `Sendable` level
	/// holds no plain one here. The ways from level to level that `House`’s module reads, the tail of each among them, stay few too.
	@Test(arguments: [false, true])
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_makesFewLevels_whenEveryLibraryTypeOpensEveryOther(isSendable: Bool) async throws {
		let work = try await levelWork(of: (3...5).map { .allOpeningAll(count: $0, isSendable: isSendable) })
		#expect(work.levelsMade == (isSendable ? [0, 0, 0] : [6, 12, 20]))
		#expect(work.waysRead == (isSendable ? [41, 90, 167] : [60, 156, 325]))
	}

	/// Each type opens the next one, the last opens the first, and each has a place.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_readsLevelsInProportionToTypes_whenLibraryTypesOpenOneAnotherInRing() async throws {
		let work = try await levelWork(of: [4, 8, 16].map { .openingTheNext(count: $0) })
		#expect(work.levelsMade == [0, 0, 0])
		#expect(work.waysRead == [4, 8, 16])
	}

	/// Each of the types around `Hall` has a place for each of them, which `House`’s module fills, so one level is made for each
	/// two of them.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_makesLevelForEachTwoTypes_whenOneLibraryTypeOpensAllThatOpenIt() async throws {
		let work = try await levelWork(of: [2, 4, 8].map { .openingOneThatOpensAll(count: $0) })
		#expect(work.levelsMade == [2, 12, 56])
		#expect(work.waysRead == [17, 94, 428])
	}

	/// The levels made that hold others, and the ways from level to level read, for each of `shapes`.
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private mutating func levelWork(of shapes: [SharedTypes]) async throws -> (levelsMade: [Int], waysRead: [Int]) {
		var levelsMade = [Int]()
		var waysRead = [Int]()
		for shape in shapes {
			let work = GenerationWorkTotals()
			var files = [URL]()
			defer { filesToDelete += files }
			try await GenerationWork.$observer.withValue(work.observer) {
				_ = try await executeSafeDIToolMultiModuleTest(modules: shape.app(isWindowFilled: true).modules(reversed: false), integration: .moduleInfo, compileVerification: .skipped, checksEveryWorldReport: false, filesToDelete: &files)
			}
			levelsMade.append(work.recorded.reduce(0) { $0 + ($1.step == .makingLevelsHoldingOthers ? $1.elementCount : 0) })
			waysRead.append(work.recorded.reduce(0) { $0 + ($1.step == .answeringReadsFromAbove ? $1.elementCount : 0) })
		}
		return (levelsMade, waysRead)
	}

	// MARK: Library types that share loops

	/// Library types that open one another through builders of protocols. Each module sees only the modules it imports.
	enum SharedTypes {
		/// `Hall` opens `Room`, which opens `Hall` and `Attic`, which opens `Hall`.
		case throughTwoTypes
		/// `Hall` and `Room` open `Attic`, which opens `Shed`, which opens `Room` and `Hall`.
		case throughThreeTypes
		/// Four types, all but one of which open every other. A level that `Yard` makes holds what the way through `Room` returns.
		case throughFourTypes
		/// `Hall` forwards a value, and `Attic` opens it through a `SendableErasedInstantiator`.
		case throughSendableBuilder
		/// Each of `count` types opens every other.
		case allOpeningAll(count: Int, isSendable: Bool)
		/// Each of `count` types opens the next one, and the last opens the first.
		case openingTheNext(count: Int)
		/// `Hall` opens each of `count` types, and each of them opens `Hall`.
		case openingOneThatOpensAll(count: Int)

		static let all: [Self] = [.throughTwoTypes, .throughThreeTypes, .throughFourTypes, .throughSendableBuilder, .allOpeningAll(count: 3, isSendable: false), .allOpeningAll(count: 3, isSendable: true)]

		func app(isWindowFilled: Bool) -> LibraryOwnTreeApp {
			var app = LibraryOwnTreeApp(name: "loops-that-share-library-types", text: text(isWindowFilled: isWindowFilled), openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
			app.dependsOnlyOnImports = true
			return app
		}

		private struct SharedType {
			let name: String
			let opens: [String]
			var imports = [String]()
			var isOpenedBySendableBuilders = false
			var forwardsNumber = false

			var declarations: [String] {
				forwardsNumber ? ["@Forwarded let number: Int"] : []
			}

			var builder: String {
				"@Instantiated(fulfilledByType: \"\(name)\") let \(name.lowercased())Builder: \(isOpenedBySendableBuilders ? "Sendable" : "")ErasedInstantiator<\(forwardsNumber ? "Int" : "()"), any Any\(name)>"
			}
		}

		/// The library types, of which `House` opens the first.
		private var types: [SharedType] {
			switch self {
			case .throughTwoTypes:
				return [
					SharedType(name: "Hall", opens: ["Room"]),
					SharedType(name: "Room", opens: ["Hall", "Attic"], imports: ["Hall"]),
					SharedType(name: "Attic", opens: ["Hall"], imports: ["Hall"]),
				]
			case .throughThreeTypes:
				return [
					SharedType(name: "Hall", opens: ["Attic"]),
					SharedType(name: "Room", opens: ["Attic"]),
					SharedType(name: "Attic", opens: ["Shed"]),
					SharedType(name: "Shed", opens: ["Room", "Hall"], imports: ["Hall", "Attic"]),
				]
			case .throughFourTypes:
				return [
					SharedType(name: "Hall", opens: ["Room", "Attic"]),
					SharedType(name: "Room", opens: ["Attic", "Shed", "Hall"], imports: ["Hall"]),
					SharedType(name: "Attic", opens: ["Room", "Shed", "Hall"], imports: ["Hall"]),
					SharedType(name: "Shed", opens: ["Hall", "Room", "Attic"], imports: ["Hall", "Room"]),
				]
			case .throughSendableBuilder:
				return [
					SharedType(name: "Attic", opens: ["Room"], isOpenedBySendableBuilders: true),
					SharedType(name: "Room", opens: ["Attic"], imports: ["Attic"], forwardsNumber: true),
				]
			case let .allOpeningAll(count, isSendable):
				let names = ["Attic", "Barn", "Cellar", "Den", "Entry"].prefix(count)
				return names.map { name in
					SharedType(name: name, opens: names.filter { $0 != name }, isOpenedBySendableBuilders: isSendable)
				}
			case let .openingOneThatOpensAll(count):
				let names = (0..<count).map { "Floor\($0)" }
				return [SharedType(name: "Hall", opens: names)] + names.map { SharedType(name: $0, opens: ["Hall"], imports: ["Hall"]) }
			case let .openingTheNext(count):
				return (0..<count).map { SharedType(name: "Floor\($0)", opens: ["Floor\(($0 + 1) % count)"]) }
			}
		}

		private func text(isWindowFilled: Bool) -> String {
			let types = types
			return """
			// module: Protocols package: shop
			public protocol Window: AnyObject, Sendable {}
			\(types.map { "public protocol Any\($0.name): AnyObject, Sendable {}" }.joined(separator: "\n"))
			\(types.map { type in
				"""
				// module: \(type.name)s package: shop
				import Protocols
				\(type.imports.map { "import \($0)s\n" }.joined())\(Loops.type(type.name, isLibraryType: true, conformance: "Any\(type.name)", fulfilling: "Any\(type.name)", type.declarations + type.opens.flatMap { name in types.filter { $0.name == name }.map(\.builder) } + (type.name == "Attic" ? ["@Instantiated(onlyIfAvailable: true) let window: (any Window)?"] : [])))
				"""
			}.joined(separator: "\n"))
			// module: Houses package: shop
			import Protocols
			\(types.map { "import \($0.name)s" }.joined(separator: "\n"))
			\(Loops.type("House", isLibraryType: true, [types[0].builder]))
			// module: App package: shop
			import Protocols
			\(types.map { "import \($0.name)s" }.joined(separator: "\n"))
			import Houses
			\(isWindowFilled ? Loops.type("Pane", conformance: "Window", fulfilling: "Window", []) : "")
			\(Loops.type("Root", isRoot: true, ["@Instantiated let house: House"]))
			"""
		}
	}

	// MARK: Rings

	/// A loop of `Home`’s tree whose types also come back to it through `Board`, a library type of another module.
	struct Ring: CustomTestStringConvertible {
		let testDescription: String
		/// What `Board` declares beside its place, and the types of `Home`’s module, `Home` last.
		var board = [String]()
		let types: [(name: String, declarations: [String])]
		var readsTitleOnlyIfAvailable = true
		/// Whether `generate` refuses the app with every type’s properties in reverse, as the release before did.
		var isRefusedReversed = false

		static let all = [
			Ring(
				testDescription: "Sendable board at the second type",
				board: ["@Received let title: Title"],
				types: [
					("Ring0", ["@Instantiated let mark: any Mark", "@Received let title: Title", "@Instantiated let next: Ring1", "@Instantiated let open: Instantiator<Ring1>"]),
					("Ring1", ["@Received let title: Title", "@Instantiated let round: Instantiator<Ring0>", "@Instantiated let board: SendableInstantiator<Board>"]),
					("Page", ["@Instantiated let back: Instantiator<Ring0>"]),
					("Home", ["@Instantiated let ring: Instantiator<Ring0>", "@Instantiated let title: Title"]),
				],
			),
			Ring(
				testDescription: "Sendable builder beside the mark",
				types: [
					("Ring0", ["@Instantiated let mark: any Mark", "@Instantiated let next: Ring1", "@Instantiated let open: SendableInstantiator<Ring1>", "@Instantiated let board: Board"]),
					("Ring1", ["@Instantiated let next: Ring2"]),
					("Ring2", ["@Instantiated let title: Title", "@Instantiated let round: Instantiator<Ring0>"]),
					("Page", ["@Received let title: Title", "@Instantiated let back: LazilyInstantiated<Ring1>"]),
					("Home", ["@Instantiated let ring: LazilyInstantiated<Ring0>", "@Instantiated let title: Title"]),
				],
				isRefusedReversed: true,
			),
			Ring(
				testDescription: "Sendable builder where the loop is entered",
				types: [
					("Ring0", ["@Instantiated let title: Title", "@Instantiated let next: LazilyInstantiated<Ring1>", "@Instantiated let open: Instantiator<Ring1>"]),
					("Ring1", ["@Instantiated let mark: any Mark", "@Received let title: Title", "@Instantiated let next: LazilyInstantiated<Ring2>", "@Instantiated let board: Board"]),
					("Ring2", ["@Received let title: Title", "@Instantiated let round: SendableInstantiator<Ring0>"]),
					("Page", ["@Instantiated let back: Instantiator<Ring2>"]),
					("Home", ["@Instantiated let ring: LazilyInstantiated<Ring2>", "@Instantiated let title: Title"]),
				],
			),
			Ring(
				testDescription: "Sendable builder between the title and the mark",
				board: ["@Received let title: Title"],
				types: [
					("Ring0", ["@Instantiated let title: Title", "@Instantiated let next: LazilyInstantiated<Ring1>"]),
					("Ring1", ["@Received let title: Title", "@Instantiated let next: LazilyInstantiated<Ring2>", "@Instantiated let open: SendableInstantiator<Ring0>"]),
					("Ring2", ["@Instantiated let mark: any Mark", "@Received let title: Title", "@Instantiated let round: Instantiator<Ring0>", "@Instantiated let board: Board"]),
					("Page", ["@Received let title: Title", "@Instantiated let back: Instantiator<Ring2>"]),
					("Home", ["@Instantiated let ring: Ring0", "@Instantiated let title: Title"]),
				],
			),
			Ring(
				testDescription: "a mark that requires the title",
				board: ["@Received let title: Title"],
				types: [
					("Ring0", ["@Received let title: Title", "@Instantiated let next: LazilyInstantiated<Ring1>", "@Instantiated let open: LazilyInstantiated<Ring2>"]),
					("Ring1", ["@Instantiated let mark: any Mark", "@Received let title: Title", "@Instantiated let next: LazilyInstantiated<Ring2>", "@Instantiated let board: Instantiator<Board>"]),
					("Ring2", ["@Instantiated let title: Title", "@Instantiated let round: SendableInstantiator<Ring0>"]),
					("Page", ["@Received let title: Title", "@Instantiated let back: LazilyInstantiated<Ring0>"]),
					("Home", ["@Instantiated let ring: Ring2", "@Instantiated let title: Title"]),
				],
				readsTitleOnlyIfAvailable: false,
			),
			Ring(
				testDescription: "a mark beside the Sendable builder, on the type that every way leads to",
				board: ["@Received let title: Title"],
				types: [
					("Ring0", ["@Instantiated let title: Title", "@Instantiated let next: LazilyInstantiated<Ring1>", "@Instantiated let open: Instantiator<Ring1>"]),
					("Ring1", ["@Received let title: Title", "@Instantiated let next: LazilyInstantiated<Ring2>", "@Instantiated let board: Board"]),
					("Ring2", ["@Instantiated let mark: any Mark", "@Received let title: Title", "@Instantiated let round: SendableInstantiator<Ring0>"]),
					("Page", ["@Instantiated let back: Instantiator<Ring2>", "@Received let title: Title"]),
					("Home", ["@Instantiated let ring: LazilyInstantiated<Ring2>", "@Instantiated let title: Title"]),
				],
			),
			Ring(
				testDescription: "a mark that requires the title, above the Sendable builder",
				board: ["@Received let title: Title"],
				types: [
					("Ring0", ["@Instantiated let mark: any Mark", "@Received let title: Title", "@Instantiated let next: LazilyInstantiated<Ring1>", "@Instantiated let open: LazilyInstantiated<Ring2>"]),
					("Ring1", ["@Instantiated let next: LazilyInstantiated<Ring2>", "@Instantiated let board: Instantiator<Board>", "@Instantiated let title: Title"]),
					("Ring2", ["@Instantiated let title: Title", "@Instantiated let round: SendableInstantiator<Ring0>"]),
					("Page", ["@Instantiated let back: LazilyInstantiated<Ring0>", "@Received let title: Title"]),
					("Home", ["@Instantiated let ring: Ring2", "@Instantiated let title: Title"]),
				],
				readsTitleOnlyIfAvailable: false,
			),
		]

		var app: LibraryOwnTreeApp {
			LibraryOwnTreeApp(name: "ring-with-sendable-builder", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
		}

		private var text: String {
			"""
			// module: Boards package: shop
			public protocol Row: Sendable {}
			\(Loops.type("Title", []))
			\(Loops.type("Board", isLibraryType: true, board + ["@Instantiated let row: any Row"]))
			// module: Homes package: shop
			import Boards
			public protocol Mark: Sendable {}
			\(types.map { name, declarations in
				Loops.type(name, isLibraryType: name == "Home", conformance: name == "Page" ? "Row" : nil, fulfilling: name == "Page" ? "Row" : nil, declarations)
			}.joined(separator: "\n"))
			// module: App package: shop
			import Boards
			import Homes
			\(Loops.type("RealMark", conformance: "Mark", fulfilling: "Mark", [readsTitleOnlyIfAvailable ? "@Received(onlyIfAvailable: true) let title: Title?" : "@Received let title: Title"]))
			\(Loops.type("Root", isRoot: true, ["@Instantiated let home: Home"]))
			"""
		}
	}

	// MARK: Loops

	/// Two loops of `House`’s tree and what the app’s types hold.
	struct Loops: CustomTestStringConvertible {
		/// Where the two loops meet, and which type holds the window.
		enum Meeting: CaseIterable {
			/// At `Attic`, whose `Shed` holds the window and leads into the first loop, where `Attic` leads into the second.
			case atTypeOutsideWindow
			/// At `Attic`, which holds the window. `House` enters the first loop at another type.
			case atTypeWithWindow
			/// At `Room`, which holds the window and the builders of both loops. `House` enters the first loop at its `Passage`.
			case atTypeWithBothBuilders
		}

		enum Way: Int {
			case first = 1
			case second
		}

		let meeting: Meeting
		let numberOfLibraries: Int
		var typesOnFirstWay = 0
		var typesOnSecondWay = 0
		var sendableLoops = Set<Way>()
		/// The type that builds the `Lamp` the window reads, where it reads one.
		var makerOfLamp: String?
		/// Whether the window is instantiated only where the app declares a type for it.
		var isWindowOptional = false

		var testDescription: String {
			"\(meeting), \(numberOfLibraries) libraries, \(typesOnFirstWay) and \(typesOnSecondWay) types more, Sendable: \(sendableLoops.map(\.rawValue).sorted()), lamp: \(makerOfLamp ?? "none")\(isWindowOptional ? ", optional window" : "")"
		}

		var app: LibraryOwnTreeApp {
			LibraryOwnTreeApp(name: "loop-inside-loop", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
		}

		private func builder(_ way: Way) -> String {
			let door = numberOfLibraries == 1 ? "Door1" : "Door\(way.rawValue)"
			return "@Instantiated let door\(way.rawValue)Builder: \(sendableLoops.contains(way) ? "Sendable" : "")Instantiator<\(door)>"
		}

		/// The types from a `Passage` to where the loops meet.
		private func way(_ way: Way, typesBetween: Int, to target: String) -> [(name: String, declarations: [String])] {
			let names = ["Passage\(way.rawValue)"] + (0..<typesBetween).map { "Step\(way.rawValue)\($0)" } + [target]
			return zip(names, names.dropFirst()).map { ($0, ["@Instantiated let \($1.prefix(1).lowercased() + $1.dropFirst()): \($1)"]) }
		}

		private var text: String {
			let window = isWindowOptional ? "@Instantiated(onlyIfAvailable: true) let window: (any Window)?" : "@Instantiated let window: any Window"
			let (meetingType, entry, types): (String, String, [(name: String, declarations: [String])]) = switch meeting {
			case .atTypeOutsideWindow:
				("Attic", "Room", [
					("Room", ["@Instantiated let yard: Yard"]),
					("Yard", [builder(.first)]),
					("Shed", ["@Instantiated let yard: Yard", window]),
					("Attic", ["@Instantiated let shed: Shed", builder(.second)]),
				])
			case .atTypeWithWindow:
				("Attic", "Yard", [
					("Yard", [builder(.first)]),
					("Attic", ["@Instantiated let yard: Yard", builder(.second), window]),
				])
			case .atTypeWithBothBuilders:
				("Room", "Passage1", [
					("Room", [builder(.first), builder(.second), window]),
				])
			}
			let ways = way(.first, typesBetween: typesOnFirstWay, to: meetingType) + (numberOfLibraries == 2 ? way(.second, typesBetween: typesOnSecondWay, to: meetingType) : [])
			let homeTypes = (types + ways).map { name, declarations in
				let place = name.hasPrefix("Passage") ? "Hall\(name.suffix(1))" : nil
				return Self.type(name, conformance: place, fulfilling: place, (name == makerOfLamp ? ["@Instantiated let lamp: Lamp"] : []) + declarations)
			}
			let libraries = 1...numberOfLibraries
			return """
			\(libraries.map { number in
				"""
				// module: Doors\(number) package: shop
				public protocol Hall\(number): Sendable {}
				\(Self.type("Door\(number)", isLibraryType: true, ["@Instantiated let hall: any Hall\(number)"]))
				"""
			}.joined(separator: "\n"))
			// module: Houses package: shop
			\(libraries.map { "import Doors\($0)" }.joined(separator: "\n"))
			public protocol Window: Sendable {}
			\(Self.type("Lamp", []))
			\(homeTypes.joined(separator: "\n"))
			\(Self.type("House", isLibraryType: true, ["@Instantiated let \(entry.prefix(1).lowercased() + entry.dropFirst()): \(entry)"]))
			// module: App package: shop
			\(libraries.map { "import Doors\($0)" }.joined(separator: "\n"))
			import Houses
			\(Self.type("Pane", conformance: "Window", fulfilling: "Window", makerOfLamp == nil ? [] : ["@Received(onlyIfAvailable: true) let lamp: Lamp?"]))
			\(Self.type("Root", isRoot: true, ["@Instantiated let house: House"]))
			"""
		}

		static func type(_ name: String, isLibraryType: Bool = false, isRoot: Bool = false, conformance: String? = nil, fulfilling type: String? = nil, _ declarations: [String]) -> String {
			let arguments = (isLibraryType ? ["generateDependencyTree: true"] : []) + (isRoot ? ["isRoot: true"] : []) + (type.map { ["fulfillingAdditionalTypes: [\($0).self]"] } ?? [])
			let properties = declarations.map { $0.components(separatedBy: " let ")[1].components(separatedBy: ": ") }
			return """
			@Instantiable\(arguments.isEmpty ? "" : "(\(arguments.joined(separator: ", ")))")
			public final class \(name): Instantiable\(conformance.map { ", \($0)" } ?? ""), @unchecked Sendable {
				public init(\(properties.map { "\($0[0]): \($0[1])" }.joined(separator: ", "))) { \(properties.map { "self.\($0[0]) = \($0[0])" }.joined(separator: "; ")) }
			\(declarations.map { "\t\($0.replacingOccurrences(of: " let ", with: " public let "))" }.joined(separator: "\n"))
			}
			"""
		}
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// Compiles `app` in its modules and in one, and expects the same objects in every round.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func compareWithOneModule(_ app: LibraryOwnTreeApp, reversed: Bool) async throws {
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(
			name: app.name,
			modules: app.modules(reversed: reversed),
			oneModule: app.oneModule(reversed: reversed),
			probe: app.probe,
			limits: SafeDIToolLibraryOwnTreeAgainstOneModuleTests.limitsOfManyLoops,
			filesToDelete: &files,
		)
	}
}
