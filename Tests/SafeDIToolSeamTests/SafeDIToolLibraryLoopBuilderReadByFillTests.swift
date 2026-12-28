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

/// A loop of a library whose types never read the builder it closes on: only what an app's library type above it fills one
/// of its places with does, only if available, since nothing declares the builder before the loop's first round. That library
/// type leaves the library's second place open, so its levels hand the builder on, in the form every round has.
///
/// `Courier` and `Cache`, which holds `courierBuilder`, build each other, and `Courier` builds the `Editor` that opens the
/// library type `Loader`. `Mixer`, in a module above, builds `Courier` and fills `Loader`'s `providing` with `Monitor`, which
/// receives `courierBuilder`; the app above both fills `detecting`.
struct SafeDIToolLibraryLoopBuilderReadByFillTests: ~Copyable {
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

	@Test(arguments: LoaderDeclaration.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsFillTheBuilderFromTheSecondRoundOn_whenOnlyAFillReceivesTheBuilderALibrarysLoopClosesOn(loader: LoaderDeclaration, reversed: Bool) async throws {
		let app = Self.app(loader: loader)
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(
			name: app.name,
			modules: app.modules(reversed: reversed),
			oneModule: app.oneModule(reversed: reversed),
			probe: app.probe,
			filesToDelete: &filesToDelete,
		)
	}

	/// The app's type at the place `Mixer` leaves open reads the builder too, through `Loader`, which receives it: each round
	/// hands both places' types the builder that round holds, and the first round hands them none.
	@Test(arguments: LoaderDeclaration.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsTheSecondPlacesFillTheBuilderFromTheSecondRoundOn_whenTheLibraryTypeOfBothPlacesReceivesIt(loader: LoaderDeclaration, reversed: Bool) async throws {
		let app = Self.app(loader: loader, secondFillReadsBuilder: true)
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(
			name: app.name,
			modules: app.modules(reversed: reversed),
			oneModule: app.oneModule(reversed: reversed),
			probe: app.probe,
			filesToDelete: &filesToDelete,
		)
	}

	/// `Loader` doesn’t receive the builder, so `Mixer`, which passes `detecting` on from its own caller, can’t hand the app’s
	/// type at that place the builder of a round: an error, whichever order the properties stand in.
	@Test(arguments: LoaderDeclaration.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsValueDeclaredAfterSite_whenOnlyTheSecondPlacesFillAndNotItsLibraryTypeReceivesTheBuilder(loader: LoaderDeclaration, reversed: Bool) async throws {
		let modules = Self.app(loader: loader, secondFillReadsBuilder: true, loaderReadsBuilder: false).modules(reversed: reversed)
		var messages = [String]()
		do {
			_ = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		} catch let error as SafeDIToolMultiModuleTestError {
			// Each message without the place it points at, which holds the fixture’s directory.
			messages = "\(error.underlyingError)".split(separator: "\n").map { line in
				["error: ", "note: "].lazy.compactMap { line.range(of: $0) }.first.map { String(line[$0.lowerBound...]) } ?? String(line)
			}
		}
		#expect(messages == [
			"error: `Detector` receives `courierBuilder: Instantiator<Courier>?`, which `Cache` builds above `Mixer`’s call of `Loader`, but `Mixer` passes the builder for `Loader`’s `detecting: any Detecting` (`detecting` of `detectingBuilder`) on from its own caller, which cannot hand it that value. Declare `@Received(onlyIfAvailable: true) let courierBuilder: Instantiator<Courier>?` on `Loader`, so SafeDI hands it to the builder, or declare an @Instantiable type that fulfills `Detecting` in module `Middle` or a module it lists among its SafeDI dependencies, so `Mixer` fills the builder itself.",
			"note: `Cache` declares `courierBuilder: Instantiator<Courier>` here.",
		])
	}

	/// Every level of `Mixer`’s builder for the open place takes the builder as an optional, the first round’s too.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_takesTheBuilderAsAnOptionalAtEveryLevel_whenOnlyAFillReceivesTheBuilderALibrarysLoopClosesOn() async throws {
		let output = try await executeSafeDIToolMultiModuleTest(modules: Self.app(loader: .value).modules(reversed: false), integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["Middle"]?.generatedFiles == ["Middle.swift": generatedFileHeader + """
		#if canImport(Library)
		import Library
		#endif

		extension Mixer {
		    public typealias __safeDI_DetectingBuilt = any Detecting

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_DetectingCarrier<__safeDI_Built> {
		        public let courier: (Instantiator<Courier>?) -> __safeDI_DetectingCarrier_Courier<__safeDI_Built>

		        public init(courier: @escaping (Instantiator<Courier>?) -> __safeDI_DetectingCarrier_Courier<__safeDI_Built>) {
		            self.courier = courier
		        }
		    }

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_DetectingCarrier_Courier<__safeDI_Built> {
		        public let editor: (Instantiator<Courier>?) -> __safeDI_DetectingCarrier_Editor<__safeDI_Built>
		        public let cache: (Instantiator<Courier>?, Editor) -> __safeDI_DetectingCarrier_Cache<__safeDI_Built>

		        public init(editor: @escaping (Instantiator<Courier>?) -> __safeDI_DetectingCarrier_Editor<__safeDI_Built>, cache: @escaping (Instantiator<Courier>?, Editor) -> __safeDI_DetectingCarrier_Cache<__safeDI_Built>) {
		            self.editor = editor
		            self.cache = cache
		        }
		    }

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_DetectingCarrier_Editor<__safeDI_Built> {
		        public let loader: __safeDI_Library_Loader.__safeDI_DetectingCarrier<__safeDI_Built>

		        public init(loader: __safeDI_Library_Loader.__safeDI_DetectingCarrier<__safeDI_Built>) {
		            self.loader = loader
		        }
		    }

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_DetectingCarrier_Cache<__safeDI_Built> {
		        public let courierBuilder: () -> __safeDI_DetectingCarrier_Courier<__safeDI_Built>

		        public init(courierBuilder: @escaping () -> __safeDI_DetectingCarrier_Courier<__safeDI_Built>) {
		            self.courierBuilder = courierBuilder
		        }
		    }

		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
		    public init(__safeDI_courierBuilder courierBuilder: Instantiator<Courier>?, __safeDI_detectingBuilder: __safeDI_DetectingCarrier<__safeDI_DetectingBuilt>) {
		        @inline(never) func __safeDI_courier(courierBuilder: Instantiator<Courier>?, up: __safeDI_DetectingCarrier_Courier<any Detecting>) -> Courier {
		            let editor: Editor = __safeDI_editor(up: up.editor(courierBuilder), courierBuilder: courierBuilder)
		            let cache: Cache = __safeDI_cache(up: up.cache(courierBuilder, editor))
		            return Courier(editor: editor, cache: cache)
		        }
		        @inline(never) func __safeDI_cache(up: __safeDI_DetectingCarrier_Cache<any Detecting>) -> Cache {
		            @inline(never) func __safeDI_make_courierBuilder() -> Instantiator<Courier> {
		                Instantiator<Courier> {
		                    __safeDI_courier(courierBuilder: __safeDI_make_courierBuilder(), up: up.courierBuilder())
		                }
		            }
		            let courierBuilder = __safeDI_make_courierBuilder()
		            return Cache(courierBuilder: courierBuilder)
		        }
		        @inline(never) func __safeDI_editor(up: __safeDI_DetectingCarrier_Editor<any Detecting>, courierBuilder: Instantiator<Courier>?) -> Editor {
		            let loader: Loader = __safeDI_loader(up: up.loader, courierBuilder: courierBuilder)
		            return Editor(loader: loader)
		        }
		        @inline(never) func __safeDI_loader(up: __safeDI_Library_Loader.__safeDI_DetectingCarrier<any Detecting>, courierBuilder: Instantiator<Courier>?) -> Loader {
		            _ = Loader.__safeDI_Loader_874F284384A192F4.self // If this line does not compile, compile the code SafeDI generates for module Library into Library: under Bazel, add Library’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Loader(__safeDI_detectingBuilder: up, __safeDI_providingBuilder: __safeDI_providingBuilder(courierBuilder: courierBuilder))
		        }
		        @inline(never) func __safeDI_providingBuilder(courierBuilder: Instantiator<Courier>?) -> __safeDI_Library_Loader.__safeDI_ProvidingCarrier<__safeDI_Library_Loader.__safeDI_ProvidingBuilt> {
		            .init(providing: { Monitor(courierBuilder: courierBuilder) })
		        }
		        let courier: Courier = __safeDI_courier(courierBuilder: courierBuilder, up: __safeDI_detectingBuilder.courier(courierBuilder))
		        self.init(courier: courier)
		    }
		}

		public typealias __safeDI_Middle_Mixer = Mixer

		extension Mixer {
		    public enum __safeDI_Mixer_B9BC8073C7072A28 {}
		}
		"""])
	}

	/// How `Editor` declares the library type `Loader`.
	enum LoaderDeclaration: CaseIterable {
		case value
		case instantiator
	}

	// MARK: Private

	private var filesToDelete: [URL]

	private static func app(loader: LoaderDeclaration, secondFillReadsBuilder: Bool = false, loaderReadsBuilder: Bool? = nil) -> LibraryOwnTreeApp {
		let (declaration, opened) = switch loader {
		case .value:
			("@Instantiated public let loader: Loader", "loader")
		case .instantiator:
			("@Instantiated public let loaderBuilder: Instantiator<Loader>", "loaderBuilder.instantiate()")
		}
		let read = "@Received(onlyIfAvailable: true) public let courierBuilder: Instantiator<Courier>?"
		// Where both fills hold the builder, a comparison of the objects would open it at every step of every way, so the probe
		// reads what each fill was handed, and what the fill of the next round is where the app's type opens the builder.
		let returned = if secondFillReadsBuilder {
			"""
			let opened = detectors.compactMap { $0.courierBuilder?.instantiate() }.map { $0.editor.\(opened).detecting as! Detector }
				return [monitors.map { $0.courierBuilder == nil }, detectors.map { $0.courierBuilder == nil }, opened.map { $0.courierBuilder == nil }]
			"""
		} else {
			"return (monitors, monitors.map { $0.courierBuilder == nil }, detectors)"
		}
		let readOfSecondFill = secondFillReadsBuilder ? [read] : []
		let modules = [
			"// module: Library package: Shop\npublic protocol Detecting: Sendable {}\npublic protocol Providing {}",
			seamFixtureType(named: "Loader", isSeam: true, declarations: ["@Instantiated public let providing: any Providing", "@Instantiated public let detecting: any Detecting"] + (loaderReadsBuilder ?? secondFillReadsBuilder ? [read] : [])),
			seamFixtureType(named: "Editor", isFinalClass: true, declarations: [declaration]),
			seamFixtureType(named: "Courier", isFinalClass: true, declarations: ["@Instantiated public let editor: Editor", "@Instantiated public let cache: Cache"]),
			seamFixtureType(named: "Cache", isFinalClass: true, declarations: ["@Instantiated public let courierBuilder: Instantiator<Courier>"]),
			"// module: Middle package: Shop\nimport Library",
			seamFixtureType(named: "Mixer", isSeam: true, declarations: ["@Instantiated public let courier: Courier"]),
			fulfillingType(named: "Monitor", fulfilling: "Providing", declarations: [read]),
			"// module: App package: Shop\nimport Library\nimport Middle",
			seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated public let mixer: Mixer"]),
			fulfillingType(named: "Detector", fulfilling: "Detecting", declarations: readOfSecondFill),
		]
		return LibraryOwnTreeApp(
			name: "library-loop-builder-read-by-\(secondFillReadsBuilder ? "both-fills" : "fill")-\(loader)",
			text: modules.joined(separator: "\n\n"),
			openAsWrittenUntil: nil,
			openReversedUntil: nil,
			rejection: nil,
			reversedRejection: nil,
			openedValues: """
			{
				let first = Root().mixer.courier
				let second = first.cache.courierBuilder.instantiate()
				let third = second.cache.courierBuilder.instantiate()
				let loaders = [first, second, third].map { $0.editor.\(opened) }
				let monitors = loaders.map { $0.providing as! Monitor }
				let detectors = loaders.map { $0.detecting as! Detector }
				\(returned)
			}()
			""",
		)
	}

	private static func fulfillingType(named name: String, fulfilling fulfilledType: String, declarations: [String]) -> String {
		seamFixtureType(named: name, isFinalClass: true, declarations: declarations, conformances: ", \(fulfilledType), @unchecked Sendable")
			.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [\(fulfilledType).self])\n")
	}
}
