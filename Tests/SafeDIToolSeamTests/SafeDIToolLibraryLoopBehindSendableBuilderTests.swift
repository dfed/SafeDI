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

/// The library type `Ship` builds a `Cabin`, which holds the library type `Deck` of another module behind a `Sendable` builder.
/// A `Sailor` fills the place of that `Deck` and holds the next `Cabin`. The `Flag` of a `Cabin` is built only if available, and
/// only the app has a type for it. SafeDI 2.4.6 gave the first `Cabin` its `Flag` and every later one `nil`. Where a `Cabin` is
/// built in plain code in each round, `Ship` asks the app for a builder that a `@Sendable` function can read too, so every
/// `Cabin` gets its `Flag`. Where a `Sailor` makes the next `Cabin` in a `@Sendable` function, that function can’t read what the
/// app builds, and SafeDI reports the app’s type instead.
struct SafeDIToolLibraryLoopBehindSendableBuilderTests: ~Copyable {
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

	@Test(arguments: [LoopForm.value, .lazy].flatMap { form in FlagPlace.allCases.map { (form, $0) } }, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsPlaceInEachRound_whenAppFillsPlaceOfLoopThatBuildsCabinInPlainCode(formAndPlace: (form: LoopForm, place: FlagPlace), reversed: Bool) async throws {
		try await expectFlagInEachRound(of: Self.app(form: formAndPlace.form, flagPlace: formAndPlace.place), form: formAndPlace.form, flagPlace: formAndPlace.place, reversed: reversed)
	}

	@Test(arguments: [false, true])
	mutating func generate_throwsLeftNilOnCycleReentry_whenLoopBuildsCabinInSendableFunction(reversed: Bool) async {
		await expectFlagIsReported(flagPlace: .cabin, reversed: reversed)
	}

	/// The `Flag` belongs to the `Mast` of a `Cabin`.
	@Test(arguments: [false, true])
	mutating func generate_throwsLeftNilOnCycleReentry_whenPlaceIsBeneathLoopThatBuildsCabinInSendableFunction(reversed: Bool) async {
		await expectFlagIsReported(flagPlace: .mast, reversed: reversed)
	}

	/// The `Flag` belongs to the library type `Bridge`, whose place `Ship` passes on to the app.
	@Test(arguments: [false, true])
	mutating func generate_throwsLeftNilOnCycleReentry_whenLoopThatBuildsCabinInSendableFunctionPassesOnPlaceOfLibraryType(reversed: Bool) async {
		await expectFlagIsReported(flagPlace: .bridge, reversed: reversed)
	}

	/// What the error asks for: the library’s module declares `Pennant`, so its own code builds each `Cabin`’s `Flag`.
	@Test(arguments: LoopForm.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsPlaceInEachRound_whenLibraryDeclaresTypeThatTheErrorAsksFor(form: LoopForm, reversed: Bool) async throws {
		try await expectFlagInEachRound(of: Self.app(form: form, pennantModule: .library), form: form, flagPlace: .cabin, reversed: reversed)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_namesPlaceThatIsNil_whenLoopComesBackBehindSendableBuilder() async throws {
		let output = try await executeSafeDIToolMultiModuleTest(modules: Self.app(form: .sendableLazy, pennantModule: nil).modules(reversed: false), integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["Ships"]?.generatedFiles["Ships.swift"] == generatedFileHeader + """
		#if canImport(Plans)
		import Plans
		#endif

		extension Ship {
		    nonisolated public enum SafeDIScope_FlagOptional {
		        nonisolated public struct cabin_Values {}

		        nonisolated public enum Cabin_Scope {
		            nonisolated public struct flag_Values {
		                public let deckBuilder: SendableInstantiator<Deck>
		            }

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		                public let flag: (flag_Values) -> __safeDI_Built

		                public init(flag: @escaping (flag_Values) -> __safeDI_Built) {
		                    self.flag = flag
		                }
		            }
		        }

		        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		            public let cabin: (cabin_Values) -> SafeDIScope_FlagOptional.Cabin_Scope.__safeDI_Builder<__safeDI_Built>

		            public init(cabin: @escaping (cabin_Values) -> SafeDIScope_FlagOptional.Cabin_Scope.__safeDI_Builder<__safeDI_Built>) {
		                self.cabin = cabin
		            }
		        }
		    }

		    // SafeDI counts `Flag` as `public`: no module it reads declares it narrower. If `Flag` is `package` in a first-party module, run SafeDI on that module and list it among this module’s SafeDI dependencies.
		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
		    public convenience init(__safeDI_flagOptionalBuilder: SafeDIScope_FlagOptional.__safeDI_Builder<(any Flag)?>) {
		        @inline(never) @Sendable nonisolated func __safeDI_deckBuilder(up: @escaping @Sendable () -> SafeDIScope_FlagOptional.Cabin_Scope.__safeDI_Builder<(any Flag)?>) -> Deck {
		            _ = Deck.__safeDI_Deck_41E8E4B0021D2114.self // If this line does not compile, compile the code SafeDI generates for module Plans into Plans: under Bazel, add Plans’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Deck(__safeDI_crewSendableBuilder: __safeDI_crewSendableBuilder(up: up))
		        }
		        @inline(never) @Sendable nonisolated func __safeDI_crewSendableBuilder(up: @escaping @Sendable () -> SafeDIScope_FlagOptional.Cabin_Scope.__safeDI_Builder<(any Flag)?>) -> __safeDI_Plans_Deck.__safeDI_CrewSendableCarrier<any Crew> {
		            .init(crew: { __safeDI_crew(up: up) })
		        }
		        @inline(never) @Sendable nonisolated func __safeDI_crew(up: @escaping @Sendable () -> SafeDIScope_FlagOptional.Cabin_Scope.__safeDI_Builder<(any Flag)?>) -> Sailor {
		            let cabin = SendableLazilyInstantiated<Cabin> {
		                __safeDI_cabin_(up: up(), up_above: up)
		            }
		            return Sailor(cabin: cabin)
		        }
		        @inline(never) @Sendable nonisolated func __safeDI_cabin_(up: SafeDIScope_FlagOptional.Cabin_Scope.__safeDI_Builder<(any Flag)?>, up_above: @escaping @Sendable () -> SafeDIScope_FlagOptional.Cabin_Scope.__safeDI_Builder<(any Flag)?>) -> Cabin {
		            let deckBuilder = SendableInstantiator<Deck> {
		                __safeDI_deckBuilder(up: up_above)
		            }
		            let flag: (any Flag)? = up.flag(SafeDIScope_FlagOptional.Cabin_Scope.flag_Values(deckBuilder: deckBuilder))
		            return Cabin(deckBuilder: deckBuilder, flag: flag)
		        }
		        @inline(never) func __safeDI_cabin(up: SafeDIScope_FlagOptional.Cabin_Scope.__safeDI_Builder<(any Flag)?>, up_above: @escaping @Sendable () -> SafeDIScope_FlagOptional.Cabin_Scope.__safeDI_Builder<(any Flag)?>) -> Cabin {
		            let deckBuilder = SendableInstantiator<Deck> {
		                __safeDI_deckBuilder(up: up_above)
		            }
		            let flag: (any Flag)? = up.flag(SafeDIScope_FlagOptional.Cabin_Scope.flag_Values(deckBuilder: deckBuilder))
		            return Cabin(deckBuilder: deckBuilder, flag: flag)
		        }
		        let cabin: Cabin = __safeDI_cabin(up: __safeDI_flagOptionalBuilder.cabin(SafeDIScope_FlagOptional.cabin_Values()), up_above: { {
		                @Sendable nonisolated func __safeDI_noScope_Ship_SafeDIScope_FlagOptional_Cabin_Scope<__safeDI_Built>(_ __safeDI_builder: @escaping () -> __safeDI_Built) -> __safeDI_Ships_Ship.SafeDIScope_FlagOptional.Cabin_Scope.__safeDI_Builder<__safeDI_Built> {
		                    .init(flag: { _ in __safeDI_builder() })
		                }
		                // `Cabin`’s tree gets `nil` for each `Flag` that the caller of `Ship` builds, as no builder for it can be handed on to here.
		                return __safeDI_noScope_Ship_SafeDIScope_FlagOptional_Cabin_Scope({ nil })
		            }() })
		        self.init(cabin: cabin)
		    }
		}

		public typealias __safeDI_Ships_Ship = Ship

		extension Ship {
		    public enum __safeDI_Ship_9E379C027C777338 {}
		}
		""")
	}

	/// SafeDI 2.4.6 generated code that doesn’t compile for this app.
	@Test(arguments: [false, true])
	mutating func generate_throwsUnreachableOpenPlace_whenPlaceOfLoopThatBuildsCabinInSendableFunctionIsRequired(reversed: Bool) async {
		let modules = Self.app(form: .sendableLazy, flagPlace: .requiredInCabin).modules(reversed: reversed)
		await assertThrowsMultiModuleError(inModule: "Ships", diagnostics: { fixtures in
			"""
			\(fixtures["Ships"]!["Ships.swift"]):\(reversed ? 10 : 11):2: error: SafeDI cannot hand every `Cabin` in `Ship`’s dependency tree what the caller of `Ship` builds for `flag: any Flag`: the tree builds `Cabin` again inside a `@Sendable` function, which cannot read it. To fix this, declare an @Instantiable type that fulfills `Flag` in module `Ships` or a module it lists among its SafeDI dependencies, so `Ship`’s tree builds it.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// The library leaves the optional place of each of its types `nil`, so its tree makes a level around `nil` for each: all of
	/// one type of place, or each of its own.
	@Test(arguments: [false, true])
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_readsEachLevelsBuilderOnce_whenLibraryLeavesMorePlacesNil(sharesFlag: Bool) async throws {
		var work = [Int]()
		for size in [4, 8, 16] {
			let totals = GenerationWorkTotals()
			var files = [URL]()
			defer { filesToDelete += files }
			let output = try await GenerationWork.$observer.withValue(totals.observer) {
				try await executeSafeDIToolMultiModuleTest(
					modules: Self.modulesOfShip(cabins: size, sharesFlag: sharesFlag),
					integration: .moduleInfo,
					compileVerification: .skipped,
					checksEveryWorldReport: false,
					filesToDelete: &files,
				)
			}
			let code = output.modules["Ships"]?.generatedFiles["Ships.swift"] ?? ""
			#expect(code.components(separatedBy: " gets `nil` for each ").count - 1 == size)
			work.append(totals.recorded.reduce(0) { $0 + ($1.step == .declaringLevelsOfHoleTypes ? $1.elementCount : 0) })
		}
		#expect(work[0] > 0)
		#expect(work[2] - work[1] == 2 * (work[1] - work[0]), "\(work)")
	}

	/// `Town` opens each `Hut`, whose library type’s post a `Pole` holds, which leads back to that `Hut`: the library type is handed a
	/// level of its own around one of `Town`’s. Twice the library types may be twice the work, whether each has a post of a type of
	/// its own or one `Pole` stands for all of them.
	@Test(arguments: [false, true])
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_readsEachLibrarysLevelsOnce_whenMoreLibrariesAreHandedLevelsAroundTheCallers(sharesPost: Bool) async throws {
		var work = [Int]()
		for size in [4, 8, 16] {
			let totals = GenerationWorkTotals()
			var files = [URL]()
			defer { filesToDelete += files }
			let output = try await GenerationWork.$observer.withValue(totals.observer) {
				try await executeSafeDIToolMultiModuleTest(
					modules: Self.modulesOfTown(rooms: size, sharesPost: sharesPost),
					integration: .moduleInfo,
					compileVerification: .skipped,
					checksEveryWorldReport: false,
					filesToDelete: &files,
				)
			}
			let code = output.modules["Towns"]?.generatedFiles["Towns.swift"] ?? ""
			#expect(code.components(separatedBy: "return __safeDI_noScope_").count - 1 == size)
			work.append(totals.recorded.reduce(0) { $0 + ($1.step == .declaringLevelsOfHoleTypes ? $1.elementCount : 0) })
		}
		#expect(work == (sharesPost ? [185, 337, 641] : [251, 491, 971]))
		#expect(work[2] - work[1] == 2 * (work[1] - work[0]), "\(work)")
	}

	// MARK: Apps

	/// How `Deck` holds its `Crew`, and a `Sailor` its `Cabin`.
	enum LoopForm: String, CaseIterable, CustomTestStringConvertible {
		case value
		case lazy
		/// The place is one of `Deck`’s `Sendable` builder, and the next `Cabin` is made in a `@Sendable` function.
		case sendableLazy

		var testDescription: String {
			rawValue
		}

		func spelling(of type: String) -> String {
			switch self {
			case .value: type
			case .lazy: "LazilyInstantiated<\(type)>"
			case .sendableLazy: "SendableLazilyInstantiated<\(type)>"
			}
		}

		var opening: String {
			switch self {
			case .value: ""
			case .lazy, .sendableLazy: ".instance"
			}
		}
	}

	/// The type whose `Flag` the app builds.
	enum FlagPlace: String, CaseIterable {
		case cabin
		case requiredInCabin
		/// The `Flag` belongs to the `Mast` of a `Cabin`.
		case mast
		/// The `Flag` belongs to the `Bridge` of a `Cabin`, a library type of the module that declares `Deck`.
		case bridge

		/// The type that declares the `Flag`, its module, and the way to the `Flag` from a `Cabin`.
		var owner: (type: String, module: String, way: String) {
			switch self {
			case .cabin, .requiredInCabin: ("Cabin", "Ships", "flag")
			case .mast: ("Mast", "Ships", "mast.flag")
			case .bridge: ("Bridge", "Plans", "bridge.flag")
			}
		}

		/// How `Cabin` declares what leads it to the `Flag`, which `flag` declares.
		func declarationOfCabin(flag: String) -> String {
			switch self {
			case .cabin, .requiredInCabin: flag
			case .mast: "@Instantiated public let mast: Mast"
			case .bridge: "@Instantiated public let bridge: Bridge"
			}
		}
	}

	/// The module that declares `Pennant`, which fulfills `Flag`.
	enum PennantModule {
		case library
		case app
	}

	/// Compiles `app` in its modules and in one, and expects a `Pennant` in every round.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectFlagInEachRound(of app: LibraryOwnTreeApp, form: LoopForm, flagPlace: FlagPlace, reversed: Bool) async throws {
		var files = [URL]()
		defer { filesToDelete += files }
		let cabins = (0..<3).reduce(into: ["Root().ship.cabin"]) { cabins, _ in
			cabins.append("(\(cabins[cabins.count - 1]).deckBuilder.instantiate().crew\(form.opening) as! Sailor).cabin\(form.opening)")
		}
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: app.oneModule(reversed: reversed), probe: "[\(cabins.map { "\($0).\(flagPlace.owner.way) is Pennant" }.joined(separator: ", "))]", filesToDelete: &files)
	}

	/// Expects an error at `Pennant`, which each later `Cabin` would have been without.
	private mutating func expectFlagIsReported(flagPlace: FlagPlace, reversed: Bool) async {
		let modules = Self.app(form: .sendableLazy, flagPlace: flagPlace).modules(reversed: reversed)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):3:1: error: SafeDI cannot call the builder for `\(flagPlace.owner.type)`’s `flag: (any Flag)?` (`flag` of `flagOptionalBuilder`) everywhere: a cycle builds `Cabin` again inside a `@Sendable` function, which cannot read it, so its value, `Pennant`, would be `nil` there. Declare an @Instantiable type that fulfills `Flag` in module `\(flagPlace.owner.module)` or a module it lists among its SafeDI dependencies.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	private static func app(form: LoopForm, flagPlace: FlagPlace = .cabin, pennantModule: PennantModule? = .app) -> LibraryOwnTreeApp {
		let flag = flagPlace == .requiredInCabin ? "@Instantiated public let flag: any Flag" : "@Instantiated(onlyIfAvailable: true) public let flag: (any Flag)?"
		let pennant = type("Pennant", "(fulfillingAdditionalTypes: [(any Flag).self])", conformances: ", Flag", [])
		let text = """
		// module: Plans package: Port
		public protocol Crew: Sendable {}
		public protocol Flag: Sendable {}
		\(type("Deck", "(generateDependencyTree: true)", ["@Instantiated public let crew: \(form.spelling(of: "any Crew"))"]))
		\(flagPlace == .bridge ? type("Bridge", "(generateDependencyTree: true)", [flag]) : "")
		// module: Ships package: Port
		import Plans
		\(type("Sailor", "(fulfillingAdditionalTypes: [(any Crew).self])", conformances: ", Crew", ["@Instantiated public let cabin: \(form.spelling(of: "Cabin"))"]))
		\(type("Cabin", "", ["@Instantiated public let deckBuilder: SendableInstantiator<Deck>", flagPlace.declarationOfCabin(flag: flag)]))
		\(flagPlace == .mast ? type("Mast", "", [flag]) : "")
		\(type("Ship", "(generateDependencyTree: true)", ["@Instantiated public let cabin: Cabin"]))
		\(pennantModule == .library ? pennant : "")
		// module: App package: Port
		import Plans
		import Ships
		\(pennantModule == .app ? pennant : "")
		\(type("Root", "(isRoot: true)", ["@Instantiated public let ship: Ship"]))
		"""
		return LibraryOwnTreeApp(name: "loop-behind-sendable-builder-\(form.rawValue)", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
	}

	private static func type(_ name: String, _ arguments: String = "", conformances: String = "", _ declarations: [String]) -> String {
		let properties = declarations.map { $0.components(separatedBy: " let ")[1].components(separatedBy: ": ") }
		return """
		@Instantiable\(arguments)
		public final class \(name): Instantiable\(conformances), @unchecked Sendable {
			public init(\(properties.map { "\($0[0]): \($0[1])" }.joined(separator: ", "))) { \(properties.map { "self.\($0[0]) = \($0[0])" }.joined(separator: "; ")) }
		\(declarations.map { "\t\($0)" }.joined(separator: "\n"))
		}
		"""
	}

	/// `size` cabins of the library type `Ship`, each in a loop of its own behind a `Sendable` builder, so each `Flag` is `nil` and
	/// the library’s tree makes a level around `nil` for it. The forms of the levels’ builders are read once for the library, not
	/// once for each of those levels.
	private static func modulesOfShip(cabins size: Int, sharesFlag: Bool) -> [ModuleFixture] {
		func flag(_ index: Int) -> String {
			sharesFlag ? "Flag" : "Flag\(index)"
		}
		let plans = (0..<size).flatMap { index in
			[
				"public protocol Crew\(index): Sendable {}",
				type("Deck\(index)", "(generateDependencyTree: true)", ["@Instantiated public let crew: SendableLazilyInstantiated<any Crew\(index)>"]),
			]
		}
		let flags = sharesFlag ? ["public protocol Flag: Sendable {}"] : (0..<size).map { "public protocol \(flag($0)): Sendable {}" }
		let cabins = (0..<size).flatMap { index in
			[
				type("Sailor\(index)", "(fulfillingAdditionalTypes: [(any Crew\(index)).self])", conformances: ", Crew\(index)", ["@Instantiated public let cabin\(index): SendableLazilyInstantiated<Cabin\(index)>"]),
				type("Cabin\(index)", "", ["@Instantiated public let deckBuilder: SendableInstantiator<Deck\(index)>", "@Instantiated(onlyIfAvailable: true) public let flag: (any \(flag(index)))?"]),
			]
		}
		let ship = type("Ship", "(generateDependencyTree: true)", (0..<size).map { "@Instantiated public let cabin\($0): Cabin\($0)" })
		return [
			ModuleFixture(name: "Plans", packageName: "Port", swiftFileContent: [(flags + plans).joined(separator: "\n")]),
			ModuleFixture(name: "Ships", packageName: "Port", swiftFileContent: [(["import Plans"] + cabins + [ship]).joined(separator: "\n")], dependencies: ["Plans"]),
		]
	}

	/// `size` library types `Room`, each with an open `Lamp` and a post that `Town` fills with a `Pole`, of a type each or of one, which
	/// opens the `Hut` that holds the room again, or the `Hall` that holds them all.
	private static func modulesOfTown(rooms size: Int, sharesPost: Bool) -> [ModuleFixture] {
		func post(_ index: Int) -> String {
			sharesPost ? "Post" : "Post\(index)"
		}
		let posts = sharesPost ? ["public protocol Post: Sendable {}"] : (0..<size).map { "public protocol \(post($0)): Sendable {}" }
		let rooms = (0..<size).map { type("Room\($0)", "(generateDependencyTree: true)", ["@Instantiated public let post: any \(post($0))", "@Instantiated(onlyIfAvailable: true) public let lamp: (any Lamp)?"]) }
		let huts = sharesPost
			? [
				type("Hall", "", (0..<size).map { "@Instantiated public let room\($0): Room\($0)" }),
				type("Pole", "(fulfillingAdditionalTypes: [(any Post).self])", conformances: ", Post", ["@Instantiated public let hall: Instantiator<Hall>"]),
				type("Town", "(generateDependencyTree: true)", ["@Instantiated public let hall: Instantiator<Hall>"]),
			]
			: (0..<size).flatMap { index in
				[
					type("Hut\(index)", "", ["@Instantiated public let room: Room\(index)"]),
					type("Pole\(index)", "(fulfillingAdditionalTypes: [(any \(post(index))).self])", conformances: ", \(post(index))", ["@Instantiated public let hut\(index): Instantiator<Hut\(index)>"]),
				]
			} + [type("Town", "(generateDependencyTree: true)", (0..<size).map { "@Instantiated public let hut\($0): Instantiator<Hut\($0)>" })]
		return [
			ModuleFixture(name: "Rooms", packageName: "Land", swiftFileContent: [(["public protocol Lamp: Sendable {}"] + posts + rooms).joined(separator: "\n")]),
			ModuleFixture(name: "Towns", packageName: "Land", swiftFileContent: [(["import Rooms"] + huts).joined(separator: "\n")], dependencies: ["Rooms"]),
		]
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
