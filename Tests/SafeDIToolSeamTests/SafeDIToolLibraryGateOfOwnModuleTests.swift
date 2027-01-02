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

/// `Block` leaves a home open, which `House` fills, and `House` opens the next `Block` through a `Sendable` door and leaves a
/// `Den` open. `Street` holds a `Gate`, a library type of its own module, which holds the first `Block`: so the level that a
/// later round takes is a member of `Gate`’s, and stands around a level of the called libraries.
struct SafeDIToolLibraryGateOfOwnModuleTests: ~Copyable {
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

	@Test(arguments: Town.all, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsWindow_whenLibraryTypeOfOwnModuleLeadsIntoTheLoop(town: Town, reversed: Bool) async throws {
		let app = town.app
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

	/// The whole code of the module whose `Gate` leads into the loop, for a `Street` that holds nothing else. `Gate`’s `Sendable` level
	/// has a member for `House`’s `Den`, and `House` hands what it returns on to the next round as it is, with no level made around it.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsOnWhatTheMemberReturns_whenLibraryTypeOfOwnModuleLeadsIntoTheLoop() async throws {
		let output = try await executeSafeDIToolMultiModuleTest(modules: Town.all[0].app.modules(reversed: false), integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["Streets"]?.generatedFiles["Streets.swift"] == generatedFileHeader + """
		#if canImport(Houses)
		import Houses
		#endif
		#if canImport(Plans)
		import Plans
		#endif

		extension Gate {
		    nonisolated public enum SafeDISendableScope_WindowOptional {
		        nonisolated public struct block_homeBuilder_Sendable_Values: Sendable { public init() {} }

		        nonisolated public enum House_Scope {
		            nonisolated public struct home_denBuilder_Values: Sendable { public init() {} }

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built>: Sendable {
		                public let home_denBuilder: @Sendable (home_denBuilder_Values) -> __safeDI_Houses_House.SafeDIScope_Den.__safeDI_Builder<__safeDI_Streets_Room.__safeDI_WindowOptionalCarrier<__safeDI_Built>>

		                public init(home_denBuilder: @escaping @Sendable (home_denBuilder_Values) -> __safeDI_Houses_House.SafeDIScope_Den.__safeDI_Builder<__safeDI_Streets_Room.__safeDI_WindowOptionalCarrier<__safeDI_Built>>) {
		                    self.home_denBuilder = home_denBuilder
		                }
		            }
		        }

		        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		        nonisolated public struct __safeDI_Builder<__safeDI_Built>: Sendable {
		            public let block_homeBuilder_Sendable: @Sendable (block_homeBuilder_Sendable_Values) -> SafeDISendableScope_WindowOptional.House_Scope.__safeDI_Builder<__safeDI_Built>

		            public init(block_homeBuilder_Sendable: @escaping @Sendable (block_homeBuilder_Sendable_Values) -> SafeDISendableScope_WindowOptional.House_Scope.__safeDI_Builder<__safeDI_Built>) {
		                self.block_homeBuilder_Sendable = block_homeBuilder_Sendable
		            }
		        }
		    }

		    // SafeDI counts `Window` as `public`: no module it reads declares it narrower. If `Window` is `package` in a first-party module, run SafeDI on that module and list it among this module’s SafeDI dependencies.
		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
		    public convenience init(__safeDI_windowOptionalSendableBuilder: SafeDISendableScope_WindowOptional.__safeDI_Builder<(any Window)?>) {
		        @inline(never) func __safeDI_homeBuilder(up: SafeDISendableScope_WindowOptional.House_Scope.__safeDI_Builder<(any Window)?>) -> __safeDI_Plans_Block.__safeDI_HomeCarrier<any Home> {
		            .init(home: { __safeDI_home(up: up.home_denBuilder(SafeDISendableScope_WindowOptional.House_Scope.home_denBuilder_Values()), up_above: { up.home_denBuilder(SafeDISendableScope_WindowOptional.House_Scope.home_denBuilder_Values()) }) })
		        }
		        @inline(never) func __safeDI_home(up: __safeDI_Houses_House.SafeDIScope_Den.__safeDI_Builder<__safeDI_Streets_Room.__safeDI_WindowOptionalCarrier<(any Window)?>>, up_above: @escaping @Sendable () -> __safeDI_Houses_House.SafeDIScope_Den.__safeDI_Builder<__safeDI_Streets_Room.__safeDI_WindowOptionalCarrier<(any Window)?>>) -> House {
		            _ = House.__safeDI_House_2E7128ABC1E7F94D.self // If this line does not compile, compile the code SafeDI generates for module Houses into Houses: under Bazel, add Houses’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return House(__safeDI_denBuilder: __safeDI_denBuilder(up: up), __safeDI_denSendableBuilder: __safeDI_denSendableBuilder(up: up_above))
		        }
		        @inline(never) func __safeDI_denBuilder(up: __safeDI_Houses_House.SafeDIScope_Den.__safeDI_Builder<__safeDI_Streets_Room.__safeDI_WindowOptionalCarrier<(any Window)?>>) -> __safeDI_Houses_House.SafeDIScope_Den.__safeDI_Builder<any Den> {
		            .init(den: { values in __safeDI_den(up: up.den(values)) })
		        }
		        @inline(never) func __safeDI_den(up: __safeDI_Streets_Room.__safeDI_WindowOptionalCarrier<(any Window)?>) -> Room {
		            _ = Room.__safeDI_Room_9CA740170F72134C.self
		            return Room(__safeDI_windowOptionalBuilder: up)
		        }
		        @inline(never) @Sendable nonisolated func __safeDI_denSendableBuilder(up: @escaping @Sendable () -> __safeDI_Houses_House.SafeDIScope_Den.__safeDI_Builder<__safeDI_Streets_Room.__safeDI_WindowOptionalCarrier<(any Window)?>>) -> __safeDI_Houses_House.SafeDISendableScope_Den.__safeDI_Builder<any Den> {
		            .init(block_homeBuilder: { _ in __safeDI_block_homeBuilder(up: up()) }, block_homeBuilder_Sendable: { _ in __safeDI_denSendableBuilder(up: up) })
		        }
		        @inline(never) @Sendable nonisolated func __safeDI_block_homeBuilder(up: __safeDI_Houses_House.SafeDIScope_Den.__safeDI_Builder<__safeDI_Streets_Room.__safeDI_WindowOptionalCarrier<(any Window)?>>) -> __safeDI_Plans_Block.__safeDI_HomeCarrier<__safeDI_Houses_House.SafeDIScope_Den.__safeDI_Builder<any Den>> {
		            .init(home: { __safeDI_home_(up: up) })
		        }
		        @inline(never) @Sendable nonisolated func __safeDI_home_(up: __safeDI_Houses_House.SafeDIScope_Den.__safeDI_Builder<__safeDI_Streets_Room.__safeDI_WindowOptionalCarrier<(any Window)?>>) -> __safeDI_Houses_House.SafeDIScope_Den.__safeDI_Builder<any Den> {
		            .init(den: { values in __safeDI_den_(up: up.den(values)) })
		        }
		        @inline(never) @Sendable nonisolated func __safeDI_den_(up: __safeDI_Streets_Room.__safeDI_WindowOptionalCarrier<(any Window)?>) -> Room {
		            _ = Room.__safeDI_Room_9CA740170F72134C.self
		            return Room(__safeDI_windowOptionalBuilder: up)
		        }
		        @inline(never) func __safeDI_block(up: SafeDISendableScope_WindowOptional.House_Scope.__safeDI_Builder<(any Window)?>) -> Block {
		            _ = Block.__safeDI_Block_17AC82CC1A3A501A.self // If this line does not compile, compile the code SafeDI generates for module Plans into Plans: under Bazel, add Plans’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Block(__safeDI_homeBuilder: __safeDI_homeBuilder(up: up))
		        }
		        let block: Block = __safeDI_block(up: __safeDI_windowOptionalSendableBuilder.block_homeBuilder_Sendable(SafeDISendableScope_WindowOptional.block_homeBuilder_Sendable_Values()))
		        self.init(block: block)
		    }

		    /// For code you write that gives no `windowOptionalSendableBuilder`: every place that it builds is `nil`.
		    /// To give it, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`, and call the initializer that takes it.
		    public convenience init() {
		        @Sendable nonisolated func __safeDI_noScope_Gate_SafeDISendableScope_WindowOptional<__safeDI_Built>(_ __safeDI_builder: @escaping @Sendable () -> __safeDI_Built) -> __safeDI_Streets_Gate.SafeDISendableScope_WindowOptional.__safeDI_Builder<__safeDI_Built> {
		            .init(block_homeBuilder_Sendable: { _ in __safeDI_noScope_Gate_SafeDISendableScope_WindowOptional_House_Scope(__safeDI_builder) })
		        }
		        @Sendable nonisolated func __safeDI_noScope_Gate_SafeDISendableScope_WindowOptional_House_Scope<__safeDI_Built>(_ __safeDI_builder: @escaping @Sendable () -> __safeDI_Built) -> __safeDI_Streets_Gate.SafeDISendableScope_WindowOptional.House_Scope.__safeDI_Builder<__safeDI_Built> {
		            .init(home_denBuilder: { _ in __safeDI_noScope_House_SafeDIScope_Den({ __safeDI_noScope_Room_SafeDICarrierScope_WindowOptional(__safeDI_builder) }) })
		        }
		        @Sendable nonisolated func __safeDI_noScope_House_SafeDIScope_Den<__safeDI_Built>(_ __safeDI_builder: @escaping () -> __safeDI_Built) -> __safeDI_Houses_House.SafeDIScope_Den.__safeDI_Builder<__safeDI_Built> {
		            .init(den: { _ in __safeDI_builder() })
		        }
		        @Sendable nonisolated func __safeDI_noScope_Room_SafeDICarrierScope_WindowOptional<__safeDI_Built>(_ __safeDI_builder: @escaping () -> __safeDI_Built) -> __safeDI_Streets_Room.__safeDI_WindowOptionalCarrier<__safeDI_Built> {
		            .init(window: { __safeDI_builder() })
		        }
		        self.init(__safeDI_windowOptionalSendableBuilder: __safeDI_noScope_Gate_SafeDISendableScope_WindowOptional({ nil }))
		    }
		}

		public typealias __safeDI_Streets_Gate = Gate

		extension Gate {
		    public enum __safeDI_Gate_4499FB3C2AD5695B {}
		}

		extension Room {
		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_WindowOptionalCarrier<__safeDI_Built> {
		        public let window: () -> __safeDI_Built

		        public init(window: @escaping () -> __safeDI_Built) {
		            self.window = window
		        }
		    }

		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
		    public convenience init(__safeDI_windowOptionalBuilder: __safeDI_WindowOptionalCarrier<(any Window)?>) {
		        let window: (any Window)? = __safeDI_windowOptionalBuilder.window()
		        self.init(window: window)
		    }
		}

		public typealias __safeDI_Streets_Room = Room

		extension Room {
		    public enum __safeDI_Room_9CA740170F72134C {}
		}

		extension Street {
		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_WindowOptionalSendableCarrier<__safeDI_Built>: Sendable {
		        public let gate_Sendable: __safeDI_Streets_Gate.SafeDISendableScope_WindowOptional.__safeDI_Builder<__safeDI_Built>

		        public init(gate_Sendable: __safeDI_Streets_Gate.SafeDISendableScope_WindowOptional.__safeDI_Builder<__safeDI_Built>) {
		            self.gate_Sendable = gate_Sendable
		        }
		    }

		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
		    public convenience init(__safeDI_windowOptionalSendableBuilder: __safeDI_WindowOptionalSendableCarrier<(any Window)?>) {
		        @inline(never) func __safeDI_gate(up: __safeDI_Streets_Gate.SafeDISendableScope_WindowOptional.__safeDI_Builder<(any Window)?>) -> Gate {
		            _ = Gate.__safeDI_Gate_4499FB3C2AD5695B.self
		            return Gate(__safeDI_windowOptionalSendableBuilder: up)
		        }
		        let gate: Gate = __safeDI_gate(up: __safeDI_windowOptionalSendableBuilder.gate_Sendable)
		        self.init(gate: gate)
		    }

		    /// For code you write that gives no `windowOptionalSendableBuilder`: every place that it builds is `nil`.
		    /// To give it, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`, and call the initializer that takes it.
		    public convenience init() {
		        @Sendable nonisolated func __safeDI_noScope_Street_SafeDISendableCarrierScope_WindowOptional<__safeDI_Built>(_ __safeDI_builder: @escaping @Sendable () -> __safeDI_Built) -> __safeDI_Streets_Street.__safeDI_WindowOptionalSendableCarrier<__safeDI_Built> {
		            .init(gate_Sendable: __safeDI_noScope_Gate_SafeDISendableScope_WindowOptional(__safeDI_builder))
		        }
		        @Sendable nonisolated func __safeDI_noScope_Gate_SafeDISendableScope_WindowOptional<__safeDI_Built>(_ __safeDI_builder: @escaping @Sendable () -> __safeDI_Built) -> __safeDI_Streets_Gate.SafeDISendableScope_WindowOptional.__safeDI_Builder<__safeDI_Built> {
		            .init(block_homeBuilder_Sendable: { _ in __safeDI_noScope_Gate_SafeDISendableScope_WindowOptional_House_Scope(__safeDI_builder) })
		        }
		        @Sendable nonisolated func __safeDI_noScope_Gate_SafeDISendableScope_WindowOptional_House_Scope<__safeDI_Built>(_ __safeDI_builder: @escaping @Sendable () -> __safeDI_Built) -> __safeDI_Streets_Gate.SafeDISendableScope_WindowOptional.House_Scope.__safeDI_Builder<__safeDI_Built> {
		            .init(home_denBuilder: { _ in __safeDI_noScope_House_SafeDIScope_Den({ __safeDI_noScope_Room_SafeDICarrierScope_WindowOptional(__safeDI_builder) }) })
		        }
		        @Sendable nonisolated func __safeDI_noScope_House_SafeDIScope_Den<__safeDI_Built>(_ __safeDI_builder: @escaping () -> __safeDI_Built) -> __safeDI_Houses_House.SafeDIScope_Den.__safeDI_Builder<__safeDI_Built> {
		            .init(den: { _ in __safeDI_builder() })
		        }
		        @Sendable nonisolated func __safeDI_noScope_Room_SafeDICarrierScope_WindowOptional<__safeDI_Built>(_ __safeDI_builder: @escaping () -> __safeDI_Built) -> __safeDI_Streets_Room.__safeDI_WindowOptionalCarrier<__safeDI_Built> {
		            .init(window: { __safeDI_builder() })
		        }
		        self.init(__safeDI_windowOptionalSendableBuilder: __safeDI_noScope_Street_SafeDISendableCarrierScope_WindowOptional({ nil }))
		    }
		}

		public typealias __safeDI_Streets_Street = Street

		extension Street {
		    public enum __safeDI_Street_F87027909BD75C74 {}
		}
		""")
	}

	/// `Room` fills a place that `Street` reaches through `House`, and opens the loop of `Block` and `House` again. `Street`’s own
	/// level has a member for `Room`’s `Block`, but none for the level of `Block` that the next `House` reads, so that one is made
	/// around what the member returns. SafeDI 2.4.6’s code for these apps doesn’t compile.
	@Test(arguments: Avenue.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsYard_whenFillOfTheModuleOpensTheLoopAgain(avenue: Avenue, reversed: Bool) async throws {
		let app = avenue.app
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

	/// Four library modules open one another in a ring: `Workshop`, `Attic` with a window, `Pantry` and `Loft`, which opens the next
	/// `Workshop`. `Pantry` also opens an `Attic` through a `Sendable` builder, whose windows a later round takes. `Street`’s code
	/// makes them where a `Pantry` hands them on, around what its own level returns, so no `Workshop` on the ring takes a closure
	/// for them from the entrance.
	@Test(arguments: ["@Instantiated(onlyIfAvailable: true) let window: (any Window)?", "@Instantiated let window: any Window"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsWindow_whenLibrariesOfRingOpenOneTypeInTwoForms(window: String, reversed: Bool) async throws {
		let app = Self.ring(window: window)
		var files = [URL]()
		defer { filesToDelete += files }
		let output = try await executeSafeDIToolMultiModuleTest(modules: app.modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &files)
		let code = output.modules["Streets"]?.generatedFiles.values.joined() ?? ""
		let parameterNames = code.matches(of: #/func __safeDI_stairBuilder\((.*)\) -> Workshop \{/#).map { $0.1.matches(of: #/(?:^|, )(\w+): /#).map(\.1) }
		#expect(parameterNames == [["up", "up_above"]])
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(
			name: app.name,
			modules: app.modules(reversed: reversed),
			oneModule: app.oneModule(reversed: reversed),
			probe: app.probe,
			limits: SafeDIToolLibraryOwnTreeAgainstOneModuleTests.limitsOfManyLoops,
			filesToDelete: &files,
		)
	}

	/// Each `Room` fills the `Den` of the one before, all inside `House`. The search for the member of `Gate`’s own level looks at
	/// the last two of the levels that such a level spells at most, however many rooms stand in one another.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_looksForMembersAsOften_whenLibraryTypesFillOneAnothersPlaces() async throws {
		var looks = [Int]()
		for roomCount in [2, 4, 8] {
			let work = GenerationWorkTotals()
			var files = [URL]()
			defer { filesToDelete += files }
			_ = try await GenerationWork.$observer.withValue(work.observer) {
				try await executeSafeDIToolMultiModuleTest(modules: Town.withRooms(roomCount).modules(reversed: false), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &files)
			}
			looks.append(work.recorded.reduce(0) { $1.step == .findingMembersOfFillersLevels ? $0 + $1.elementCount : $0 })
		}
		#expect(looks == [8, 8, 8])
	}

	// MARK: Town

	struct Town: CustomTestStringConvertible, Sendable {
		let testDescription: String
		/// How `Block` holds its home, `House` the next `Block`, and `House` its den.
		let home: String
		let block: String
		let den: String
		let streetHoldsHouse: Bool

		var app: LibraryOwnTreeApp {
			let type = SafeDIToolLibraryLoopInsideLoopTests.Loops.self
			let text = """
			// module: Plans package: town
			public protocol Home: Sendable {}
			public protocol Den: Sendable {}
			public protocol Window: Sendable {}
			\(type.type("Block", isLibraryType: true, [home]))
			// module: Houses package: town
			import Plans
			\(type.type("House", isLibraryType: true, conformance: "Home", fulfilling: "Home", [block, den]))
			// module: Streets package: town
			import Houses
			import Plans
			\(type.type("Gate", isLibraryType: true, ["@Instantiated let block: Block"]))
			\(type.type("Room", isLibraryType: true, conformance: "Den", fulfilling: "Den", ["@Instantiated(onlyIfAvailable: true) let window: (any Window)?"]))
			\(type.type("Street", isLibraryType: true, (streetHoldsHouse ? ["@Instantiated let house: House"] : []) + ["@Instantiated let gate: Gate"]))
			// module: App package: town
			import Houses
			import Plans
			import Streets
			\(type.type("Pane", conformance: "Window", fulfilling: "Window", []))
			\(type.type("Root", isRoot: true, ["@Instantiated let street: Street"]))
			"""
			return LibraryOwnTreeApp(name: "library-gate-of-own-module", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
		}

		/// The first town, where `roomCount` library types fill one another’s dens and the last holds the window.
		static func withRooms(_ roomCount: Int) -> LibraryOwnTreeApp {
			let type = SafeDIToolLibraryLoopInsideLoopTests.Loops.self
			let rooms = (0..<roomCount).map { index in
				type.type("Room\(index)", isLibraryType: true, conformance: "Den\(index)", fulfilling: "Den\(index)", [index + 1 < roomCount ? "@Instantiated let den: any Den\(index + 1)" : "@Instantiated(onlyIfAvailable: true) let window: (any Window)?"])
			}
			let text = """
			// module: Plans package: town
			public protocol Home: Sendable {}
			\((0..<roomCount).map { "public protocol Den\($0): Sendable {}" }.joined(separator: "\n"))
			public protocol Window: Sendable {}
			\(type.type("Block", isLibraryType: true, ["@Instantiated let home: LazilyInstantiated<any Home>"]))
			// module: Houses package: town
			import Plans
			\(type.type("House", isLibraryType: true, conformance: "Home", fulfilling: "Home", ["@Instantiated let block: SendableInstantiator<Block>", "@Instantiated let den: any Den0"]))
			// module: Streets package: town
			import Houses
			import Plans
			\(type.type("Gate", isLibraryType: true, ["@Instantiated let block: Block"]))
			\(rooms.joined(separator: "\n"))
			\(type.type("Street", isLibraryType: true, ["@Instantiated let gate: Gate"]))
			// module: App package: town
			import Houses
			import Plans
			import Streets
			\(type.type("Pane", conformance: "Window", fulfilling: "Window", []))
			\(type.type("Root", isRoot: true, ["@Instantiated let street: Street"]))
			"""
			return LibraryOwnTreeApp(name: "rooms-in-each-others-dens", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
		}

		static let all = [
			Town(
				testDescription: "a lazy home, and a Sendable builder for the next block",
				home: "@Instantiated let home: LazilyInstantiated<any Home>",
				block: "@Instantiated let block: SendableInstantiator<Block>",
				den: "@Instantiated let den: any Den",
				streetHoldsHouse: false,
			),
			Town(
				testDescription: "builders for home and den, a lazy next block, and a house on the street",
				home: "@Instantiated(fulfilledByType: \"House\") let houseBuilder: ErasedInstantiator<(), any Home>",
				block: "@Instantiated let block: SendableLazilyInstantiated<Block>",
				den: "@Instantiated(fulfilledByType: \"Room\") let denBuilder: ErasedInstantiator<(), any Den>",
				streetHoldsHouse: true,
			),
		]
	}

	// MARK: Avenue

	enum Avenue: String, CaseIterable, CustomTestStringConvertible {
		/// `Block` declares the place that `Room` fills, and `Room` declares the `Yard`.
		case yardOfTheRoom
		/// `House` declares both.
		case yardOfTheHouse

		var testDescription: String {
			rawValue
		}

		var app: LibraryOwnTreeApp {
			let type = SafeDIToolLibraryLoopInsideLoopTests.Loops.self
			let home = "@Instantiated(fulfilledByType: \"House\") let homeBuilder: ErasedInstantiator<(), any Home>"
			let (block, house, room, street): ([String], [String], [String], String) = switch self {
			case .yardOfTheRoom: (
					["@Instantiated(onlyIfAvailable: true) let den: (any Den)?", home],
					["@Instantiated let block: Block"],
					["@Instantiated(onlyIfAvailable: true) let yard: (any Yard)?", "@Instantiated let blockBuilder: SendableInstantiator<Block>"],
					"@Instantiated let house: LazilyInstantiated<House>",
				)
			case .yardOfTheHouse: (
					[home],
					["@Instantiated let yard: any Yard", "@Instantiated let den: LazilyInstantiated<any Den>", "@Instantiated let block: LazilyInstantiated<Block>"],
					["@Instantiated let block: Block"],
					"@Instantiated let houseBuilder: SendableInstantiator<House>",
				)
			}
			let text = """
			// module: Plans package: town
			public protocol Home: Sendable {}
			public protocol Den: Sendable {}
			public protocol Yard: Sendable {}
			\(type.type("Block", isLibraryType: true, block))
			// module: Houses package: town
			import Plans
			\(type.type("House", isLibraryType: true, conformance: "Home", fulfilling: "Home", house))
			// module: Streets package: town
			import Houses
			import Plans
			\(type.type("Room", conformance: "Den", fulfilling: "Den", room))
			\(type.type("Street", isLibraryType: true, [street]))
			// module: App package: town
			import Houses
			import Plans
			import Streets
			\(type.type("Lawn", conformance: "Yard", fulfilling: "Yard", []))
			\(type.type("Root", isRoot: true, ["@Instantiated let street: Street"]))
			"""
			return LibraryOwnTreeApp(name: "fill-opens-the-loop-again-\(rawValue)", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
		}
	}

	// MARK: Ring

	private static func ring(window: String) -> LibraryOwnTreeApp {
		let type = SafeDIToolLibraryLoopInsideLoopTests.Loops.self
		func builder(_ name: String, of type: String, asSendable isSendable: Bool = false, returning protocolName: String) -> String {
			"@Instantiated(fulfilledByType: \"\(type)\") let \(name): \(isSendable ? "SendableErasedInstantiator" : "ErasedInstantiator")<(), any \(protocolName)>"
		}
		let text = """
		// module: Plans package: town
		public protocol Stair: Sendable {}
		public protocol Latch: Sendable {}
		public protocol Arch: Sendable {}
		public protocol Door: Sendable {}
		public protocol Window: Sendable {}
		// module: Workshops package: town
		import Plans
		\(type.type("Workshop", isLibraryType: true, conformance: "Stair", fulfilling: "Stair", [builder("latchBuilder", of: "Attic", returning: "Latch")]))
		// module: Attics package: town
		import Plans
		\(type.type("Attic", isLibraryType: true, conformance: "Latch", fulfilling: "Latch", [window, builder("archBuilder", of: "Pantry", returning: "Arch")]))
		// module: Pantries package: town
		import Plans
		\(type.type("Pantry", isLibraryType: true, conformance: "Arch", fulfilling: "Arch", [
			builder("doorBuilder", of: "Loft", returning: "Door"),
			builder("latchBuilder", of: "Attic", asSendable: true, returning: "Latch"),
		]))
		// module: Lofts package: town
		import Attics
		import Plans
		\(type.type("Loft", isLibraryType: true, conformance: "Door", fulfilling: "Door", [builder("stairBuilder", of: "Workshop", returning: "Stair")]))
		// module: Streets package: town
		import Attics
		import Lofts
		import Pantries
		import Plans
		import Workshops
		\(type.type("Street", isLibraryType: true, [builder("stairBuilder", of: "Workshop", returning: "Stair")]))
		// module: App package: town
		import Attics
		import Lofts
		import Pantries
		import Plans
		import Streets
		import Workshops
		\(type.type("Pane", conformance: "Window", fulfilling: "Window", []))
		\(type.type("Root", isRoot: true, ["@Instantiated let street: Street"]))
		"""
		return LibraryOwnTreeApp(name: "ring-that-opens-one-type-in-two-forms", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil, dependsOnlyOnImports: true)
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
