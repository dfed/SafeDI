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

/// Libraries whose types lead back to themselves: `Entry` opens the actor `Den`, whose `Study` receives the `Lamp` and holds an
/// `Attic`, which opens a `Den` again by a plain builder. The app’s `Root` holds the `Lamp`, which the functions around the loop
/// capture in a `LazilyInstantiated`, and the function that builds a `Den` takes it.
struct SafeDIToolSeamLazyValueInLoopOfActorTests: ~Copyable {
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

	/// `GraphFuzzerLazyValueInLoopOfActorDraw` counts the lamps made as the loop is opened, so that one made early shows.
	@Test(arguments: App.all, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsWhatOneModuleBuilds_whenActorInLoopTakesValueTheRootHolds(app: App, reversed: Bool) async throws {
		let app = app.libraryApp
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: app.oneModule(reversed: reversed), probe: app.probe, filesToDelete: &files)
	}

	/// Each `Den` is handed the wrapper that the `Root` has, so no `Lamp` is made before a `Study` takes it, and the functions keep
	/// the plain one: a `SendableLazilyInstantiated` would have to be made of the `Lamp` itself.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsTheRootsWrapperOn_whenActorInLoopOpensTheTypeThatReceivesTheValueLater() async throws {
		let output = try await executeSafeDIToolMultiModuleTest(modules: App(isLampLazy: true, opensStudyLater: true).libraryApp.modules(reversed: false), integration: .moduleInfo, filesToDelete: &filesToDelete)

		#expect(output.modules["Houses"]?.generatedFiles["Houses.swift"] == generatedFileHeader + """
		#if canImport(Base)
		import Base
		import class Base.Lamp
		#endif
		#if canImport(Roof)
		import Roof
		#endif
		#if canImport(Rooms)
		import Rooms
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		extension House {
		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
		    public convenience init(__safeDI_lamp: @autoclosure @escaping () -> Lamp) {
		        let lamp = LazilyInstantiated<Lamp>(__safeDI_lamp)
		        @inline(never) func __safeDI_gateBuilder() -> __safeDI_Base_Entry.__safeDI_GateCarrier<any Gate> {
		            .init(den: { __safeDI_den(lamp: { lamp }) })
		        }
		        @inline(never) func __safeDI_den(lamp: @escaping () -> LazilyInstantiated<Lamp>) -> Den {
		            _ = Den.__safeDI_Den_6115741EDDDE1A4F.self // If this line does not compile, compile the code SafeDI generates for module Rooms into Rooms: under Bazel, add Rooms’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Den(__safeDI_lamp: lamp().instance, __safeDI_archBuilder: __safeDI_archBuilder())
		        }
		        @inline(never) func __safeDI_archBuilder() -> __safeDI_Rooms_Den.__safeDI_ArchCarrier<any Arch> {
		            .init(studyBuilder: __safeDI_studyBuilder())
		        }
		        @inline(never) func __safeDI_studyBuilder() -> __safeDI_Rooms_Study.__safeDI_ArchCarrier<any Arch> {
		            .init(attic: { values_lamp in __safeDI_attic(lamp: values_lamp) })
		        }
		        @inline(never) func __safeDI_attic(lamp: Lamp) -> Attic {
		            _ = Attic.__safeDI_Attic_1D14F2D2FEB900C0.self // If this line does not compile, compile the code SafeDI generates for module Roof into Roof: under Bazel, add Roof’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Attic(__safeDI_den_GateBuilder: __safeDI_den_GateBuilder(lamp: lamp))
		        }
		        @inline(never) func __safeDI_den_GateBuilder(lamp: Lamp) -> __safeDI_Roof_Attic.__safeDI_Den_GateCarrier<any Gate> {
		            .init(denBuilder: { { _ in __safeDI_den(lamp: { LazilyInstantiated<Lamp> { lamp } }) } })
		        }
		        @inline(never) func __safeDI_entry() -> Entry {
		            _ = Entry.__safeDI_Entry_227CCD6EDF4F0AB7.self // If this line does not compile, compile the code SafeDI generates for module Base into Base: under Bazel, add Base’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Entry(__safeDI_gateBuilder: __safeDI_gateBuilder())
		        }
		        let entry: Entry = __safeDI_entry()
		        self.init(entry: entry)
		    }
		}

		extension House {
		    public enum __safeDI_House_DA10415770CE2060 {}
		}
		""", "Unexpected output \(output.modules["Houses"]?.generatedFiles["Houses.swift"] ?? "")")
	}

	/// The `Den` takes the `Lamp` itself, so the functions beneath it take the `Lamp` too, and Swift 6 finds no wrapper that they would
	/// share with the `Den`. A `Lamp` that no `Den` has asked for yet isn’t made.
	@Test(arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsWhatOneModuleBuildsInSwift6_whenActorInLoopTakesTheSendableLampItself(isEntryBuilder: Bool, reversed: Bool) async throws {
		for opensStudyLater in [false, true] {
			let app = App(isLampLazy: true, opensStudyLater: opensStudyLater, isEntryBuilder: isEntryBuilder, doesDenTakeLamp: true).libraryApp
			var files = [URL]()
			defer { filesToDelete += files }
			try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: app.oneModule(reversed: reversed), probe: app.probe, filesToDelete: &files)
		}
	}

	/// The same `Lamp` without `Sendable`: the `Den` would share it with the `Root`, and Swift says so.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesCodeSwiftRefuses_whenActorInLoopTakesLampThatIsNotSendable(reversed: Bool) async throws {
		let output = try await executeSafeDIToolMultiModuleTest(modules: App(isLampLazy: true, doesDenTakeLamp: true, isLampSendable: false).libraryApp.modules(reversed: reversed), integration: .moduleInfo, compileVerification: .returningOutcomeOnly, filesToDelete: &filesToDelete)

		guard compileVerificationIsEnabled else { return }
		let failure = try #require(output.compilation?.failure)
		#expect(failure.moduleName == "Houses")
		#expect(failure.standardError.contains("sending value of non-Sendable type 'Lamp' risks causing data races"), "Unexpected compiler output \(failure.standardError)")
	}

	/// The wrapper is one that the `House`’s generated initializer makes, so the comment names no declaration to change.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_asksOnlyForSendableType_whenActorInLoopKeepsWrapperTheLibraryMade(isLampLazy: Bool) async throws {
		let output = try await executeSafeDIToolMultiModuleTest(modules: App(isLampLazy: isLampLazy, isLoftBetween: true).libraryApp.modules(reversed: false), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)

		let code = try #require(output.modules["Houses"]?.generatedFiles["Houses.swift"])
		#expect(code.split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }.filter { $0.contains(" keeps this ") } == [
			"// The actor `Loft` keeps this `Attic`. If Swift reports that a value read here risks causing data races, have `Attic` instantiate its own, or make the value’s type `Sendable`.",
			"// The actor `Loft` keeps this `Attic`. If Swift reports that a value read here risks causing data races, have `Attic` instantiate its own, or make the value’s type `Sendable`.",
		])
	}

	/// `size` loops, or `size` classes between the `Study` and the `Attic` of one loop: each call is looked at as often as in a
	/// smaller app.
	@Test(arguments: [false, true], [false, true])
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_growsWithTheApp_whenMoreOrLongerLoopsTakeTheRootsLazyValue(isLonger: Bool, doesDenTakeLamp: Bool) async throws {
		var work = [Int]()
		for size in [10, 20, 40] {
			let totals = GenerationWorkTotals()
			var files = [URL]()
			defer { filesToDelete += files }
			try await GenerationWork.$observer.withValue(totals.observer) {
				_ = try await executeSafeDIToolMultiModuleTest(modules: (isLonger ? App(classesInLoop: size, doesDenTakeLamp: doesDenTakeLamp) : App(loops: size, doesDenTakeLamp: doesDenTakeLamp)).libraryApp.modules(reversed: false), integration: .moduleInfo, compileVerification: .skipped, checksEveryWorldReport: false, filesToDelete: &files)
			}
			work.append(totals.recorded.reduce(0) { $0 + ($1.step == .settlingReadsOfRoot ? $1.elementCount : 0) })
		}
		#expect(work[0] > 0)
		#expect(work[2] - work[1] == 2 * (work[1] - work[0]), "\(work)")
	}

	// MARK: App

	struct App: CustomTestStringConvertible {
		/// Whether the `Root` holds the `Lamp` in a `LazilyInstantiated`, so that no one makes it before a `Study` receives it.
		var isLampLazy = false
		/// Whether the `Den` opens its `Study` by a builder, after it is built itself.
		var opensStudyLater = false
		/// Whether the `Entry` opens the `Den` by a plain builder in place of a `LazilyInstantiated`.
		var isEntryBuilder = false
		/// Whether the `Study` receives the `Lamp` only if available.
		var mayLampBeMissing = false
		/// Whether an `actor` stands between the `Study` and the `Attic`, and the `House` opens a second `Entry`.
		var isLoftBetween = false
		var loops = 1
		/// How many classes stand between the `Study` and the `Attic`.
		var classesInLoop = 0
		/// Whether the `Den` receives the `Lamp` in place of the `Study`, which then holds the `Attic` alone.
		var doesDenTakeLamp = false
		var isLampSendable = true

		static let all = [
			App(),
			App(isLampLazy: true),
			App(isLampLazy: true, opensStudyLater: true),
			App(isLampLazy: true, opensStudyLater: true, isEntryBuilder: true),
			App(isEntryBuilder: true),
			App(mayLampBeMissing: true),
			App(isLampLazy: true, mayLampBeMissing: true),
		]

		var testDescription: String {
			"\(isLampLazy ? "lazy" : "held") lamp, \(opensStudyLater ? "built" : "held") study, \(isEntryBuilder ? "builder" : "lazy") entry\(mayLampBeMissing ? ", only if available" : "")\(doesDenTakeLamp ? ", taken by the den" : "")"
		}

		var libraryApp: LibraryOwnTreeApp {
			func type(_ name: String, _ properties: [String], attribute: String = "@Instantiable(generateDependencyTree: true)", kind: String = "public final class", conformances: String = "") -> String {
				let declared = properties.map { $0.components(separatedBy: "let ")[1] }
				let labels = declared.map { $0.prefix { $0 != ":" } }
				return """
				\(attribute)
				\(kind) \(name): Instantiable\(conformances) {
					public init(\(declared.joined(separator: ", "))) { \(labels.map { "self.\($0) = \($0)" }.joined(separator: "; ")) }
				\(properties.map { "\t\($0)" }.joined(separator: "\n"))
				}
				"""
			}
			func fills(_ protocolName: String) -> String {
				"@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any \(protocolName)).self])"
			}
			let suffixes = loops == 1 ? [""] : (0..<loops).map { "\($0)" }
			var modules = [String]()
			modules.append((["// module: Base package: Shop\nimport SafeDI", type("Lamp", [], attribute: "@Instantiable", conformances: isLampSendable ? ", @unchecked Sendable" : "")] + suffixes.flatMap { suffix in
				[
					"public protocol Gate\(suffix): AnyObject, Sendable {}\npublic protocol Arch\(suffix): AnyObject, Sendable {}",
					type("Entry\(suffix)", [isEntryBuilder ? "@Instantiated(fulfilledByType: \"Den\(suffix)\") public let den: ErasedInstantiator<(), any Gate\(suffix)>" : "@Instantiated public let den: LazilyInstantiated<any Gate\(suffix)>"], conformances: ", @unchecked Sendable"),
				]
			}).joined(separator: "\n"))
			func wayBack(_ suffix: String) -> String {
				classesInLoop == 0 ? "@Instantiated public let attic: any Arch\(suffix)" : "@Instantiated public let stair0: Stair0"
			}
			let lampRead = mayLampBeMissing ? "@Received(onlyIfAvailable: true) public let lamp: Lamp?" : "@Received public let lamp: Lamp"
			let loft: [String] = isLoftBetween ? [type("Loft", ["@Instantiated public let attic: any Arch"], kind: "public actor")] : []
			let stairs: [String] = (0..<classesInLoop).map { index in
				type("Stair\(index)", [index + 1 == classesInLoop ? "@Instantiated public let attic: any Arch" : "@Instantiated public let stair\(index + 1): Stair\(index + 1)"], conformances: ", @unchecked Sendable")
			}
			modules.append((["// module: Rooms package: Shop\nimport Base\nimport SafeDI"] + suffixes.flatMap { suffix in
				[
					type("Den\(suffix)", (doesDenTakeLamp ? [lampRead] : []) + [opensStudyLater ? "@Instantiated public let studyBuilder: Instantiator<Study\(suffix)>" : "@Instantiated public let study: Study\(suffix)"], attribute: fills("Gate\(suffix)"), kind: "public actor", conformances: ", Gate\(suffix)"),
					type("Study\(suffix)", (doesDenTakeLamp ? [] : [lampRead]) + [
						isLoftBetween ? "@Instantiated public let loft: Loft" : wayBack(suffix),
					], conformances: ", @unchecked Sendable"),
				]
			} + loft + stairs).joined(separator: "\n"))
			modules.append((["// module: Roof package: Shop\nimport Base\nimport SafeDI"] + suffixes.map { suffix in
				type("Attic\(suffix)", ["@Instantiated(fulfilledByType: \"Den\(suffix)\") public let denBuilder: ErasedInstantiator<(), any Gate\(suffix)>"], attribute: fills("Arch\(suffix)"), conformances: ", Arch\(suffix), @unchecked Sendable")
			}).joined(separator: "\n"))
			let imports = "import Base\nimport Roof\nimport Rooms\nimport SafeDI"
			let secondEntry: [String] = isLoftBetween ? ["@Instantiated public let entryBuilder: Instantiator<Entry>"] : []
			modules.append("// module: Houses package: Shop\n\(imports)\n" + type("House", suffixes.map { "@Instantiated public let entry\($0): Entry\($0)" } + secondEntry, conformances: ", @unchecked Sendable"))
			modules.append("// module: App package: App\nimport Houses\n\(imports)\n" + type("Root", ["@Instantiated public let lamp: \(isLampLazy ? "LazilyInstantiated<Lamp>" : "Lamp")", "@Instantiated public let house: House"], attribute: "@Instantiable(isRoot: true)", conformances: ", @unchecked Sendable"))
			var app = LibraryOwnTreeApp(name: testDescription, text: modules.joined(separator: "\n"), openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
			// `Roof` doesn’t see `Rooms`, so nothing says there that `Den` is an actor.
			app.dependsOnlyOnImports = true
			app.swiftLanguageMode = doesDenTakeLamp ? "6" : "5"
			return app
		}
	}

	private var filesToDelete: [URL]
}
