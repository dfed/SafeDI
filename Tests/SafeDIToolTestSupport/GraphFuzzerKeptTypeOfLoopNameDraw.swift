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

/// The "kept type of a loop's name" draw: a library, `Feature`, whose `Hub` builds a loop of two types, `A` and `B`, that
/// it keeps to itself, one of which holds a place, `api`; one or two libraries above it that each keep a type of the name
/// of one of the loop's types, on the way from their own `Upper` to `Hub`; and an app whose root builds `Hub`, each `Upper`,
/// or all of them, and fills the place. The loop declares `tag` again, so its functions take the label as a parameter, and in
/// most graphs a `Panel` of the app reads a lazy wrapper of the same label, which makes the app look at the types that take
/// it.
///
/// The app's calls of `Hub`'s library share the functions of its levels. A name decides nothing about that, so the app's
/// code is the same, but for the name itself, when the kept type has a name that no type of the loop has
/// (`GraphFuzzerKeptTypeOfLoopNameOracle`).
///
/// Two cells of the shape matrix that every draw answers for:
/// - Declaration order: drawn, the properties of the root, of the loop's `A` and `B`, and of `Panel` as listed or reversed.
///   Every other type has at most one property.
/// - A type reached beneath two parents: drawn. `A` is built by `Hub` and by `B`, and `Hub` by each library's kept type and,
///   in most graphs, by the root too. The kept type itself has one parent, its library's `Upper` or the kept type before it: a
///   second one in its module would add no call of `Hub`, and no other module can name it.
///
/// Cells not drawn, each with its reason:
/// - A fill that reads the lazy wrapper of the label: the app is refused (`unpassableCycleLabel`), and hand-written tests
///   compare that error under such names.
/// - A type of the app with the loop's name: the library's type is then spelled with its module, so the text follows the
///   name by design.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it.
///
/// Cost: the ordinary suite judges 60 seeds (`SafeDIToolGraphFuzzerKeptTypeOfLoopNameDrawTests`), with its other tests
/// about 65 s of processor time in a debug build.
enum GraphFuzzerKeptTypeOfLoopNameDraw {
	/// "KeptLoop" in ASCII.
	static let randomSeedMask: UInt64 = 0x4B6570744C6F6F70

	/// The name of a kept type that no type of the loop has.
	static let distinctName = "Shelf"

	/// How the app's fill of the place reads `tag`.
	enum FillRead: CaseIterable {
		case nothing
		case required
		case onlyIfAvailable

		fileprivate var declarations: [String] {
			switch self {
			case .nothing:
				[]
			case .required:
				["@Received public let tag: Tag"]
			case .onlyIfAvailable:
				["@Received(onlyIfAvailable: true) public let tag: Tag?"]
			}
		}
	}

	/// A type of the loop, whose name the libraries above `Feature` give a type of their own.
	enum LoopType: String, CaseIterable {
		case a = "A"
		case b = "B"
		case reader = "Reader"
	}

	/// A library above `Feature`.
	struct Library: Equatable {
		/// How many types the library keeps on the way from its `Upper` to `Hub`.
		let keptTypeCount: Int
		/// Which of them has the drawn name.
		let namedPosition: Int
	}

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let name: LoopType
		/// Whether each builder of the loop is `Sendable`: `Hub`'s of `A`, `A`'s of `B` and `B`'s of `A`.
		let isHubsBuilderSendable: Bool
		let isAsBuilderSendable: Bool
		let isBsBuilderSendable: Bool
		/// Whether `B` holds the place, rather than `A`.
		let isPlaceInB: Bool
		/// Whether `B` declares `tag` as a lazy wrapper.
		let isTagOfBLazy: Bool
		let libraries: [Library]
		/// Whether the root builds `Hub` itself too.
		let rootBuildsHub: Bool
		let fillRead: FillRead
		/// Whether a type of the app reads `tag` as a lazy wrapper.
		let appReadsWrapper: Bool
		let isReversed: Bool
		let integration: MultiModuleIntegration

		/// Whether two calls of the app reach `Hub`'s levels, at least one of them through a type of the drawn name, while the
		/// app looks at the types that take `tag`: only there can the name decide whether the calls share a function.
		var isTheFixShape: Bool {
			appReadsWrapper && libraries.count + (rootBuildsHub ? 1 : 0) > 1
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let libraries = (0..<random.integer(in: 1...2)).map { _ in
			let keptTypeCount = random.integer(in: 1...2)
			return Library(keptTypeCount: keptTypeCount, namedPosition: random.integer(in: 0...(keptTypeCount - 1)))
		}
		return Draw(
			seed: seed,
			name: random.element(of: LoopType.allCases),
			isHubsBuilderSendable: random.percentChance(50),
			isAsBuilderSendable: random.percentChance(50),
			isBsBuilderSendable: random.percentChance(50),
			isPlaceInB: random.percentChance(30),
			isTagOfBLazy: random.percentChance(50),
			libraries: libraries,
			rootBuildsHub: random.percentChance(75),
			fillRead: random.element(of: FillRead.allCases),
			appReadsWrapper: random.percentChance(80),
			isReversed: random.percentChance(50),
			integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
		)
	}

	/// The modules of `draw`, whose libraries above `Feature` name their kept type `keptName`.
	static func modules(of draw: Draw, keptName: String) -> [ModuleFixture] {
		let place = "@Instantiated let api: any Api"
		let uppers = draw.libraries.indices.map { "Upper\($0)" }
		let feature = module("Feature", [
			"public protocol Api: AnyObject, Sendable {}",
			type("Tag"),
			keptType("Reader", ["@Received let tag: Tag"]),
			keptType("A", (draw.isPlaceInB ? [] : [place]) + ["@Instantiated let reader: Reader", "@Instantiated let bBuilder: \(builder(of: "B", isSendable: draw.isAsBuilderSendable))"], isReversed: draw.isReversed),
			keptType("B", (draw.isPlaceInB ? [place] : []) + ["@Instantiated let tag: \(draw.isTagOfBLazy ? "SendableLazilyInstantiated<Tag>" : "Tag")", "@Instantiated let aBuilder: \(builder(of: "A", isSendable: draw.isBsBuilderSendable))"], isReversed: draw.isReversed),
			libraryType("Hub", ["@Instantiated let aBuilder: \(builder(of: "A", isSendable: draw.isHubsBuilderSendable))"]),
		])
		let libraries = draw.libraries.enumerated().map { index, library in
			let names = (0..<library.keptTypeCount).map { $0 == library.namedPosition ? keptName : "Step\(index)" }
			return module("Library\(index)", names.enumerated().map { position, name in
				keptType(name, [position + 1 < names.count ? "@Instantiated let next: \(names[position + 1])" : "@Instantiated let hub: Hub"])
			} + [libraryType(uppers[index], ["@Instantiated let kept: \(names[0])"])], importing: ["Feature"])
		}
		let root = ["@Instantiated public let tag: Tag"]
			+ (draw.rootBuildsHub ? ["@Instantiated public let hub: Hub"] : [])
			+ uppers.enumerated().map { "@Instantiated public let upper\($0.offset): \($0.element)" }
			+ (draw.appReadsWrapper ? ["@Instantiated public let panel: Panel"] : [])
		let app = module("App", [
			type("LiveApi", draw.fillRead.declarations, conformances: ", Api").replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [Api.self])\n"),
			seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: draw.isReversed ? root.reversed() : root, conformances: sendable),
		] + (draw.appReadsWrapper ? [
			type("Panel", ["@Instantiated public let tag: SendableLazilyInstantiated<Tag>", "@Instantiated public let page: Page"], isReversed: draw.isReversed),
			type("Page", ["@Received public let tag: SendableLazilyInstantiated<Tag>"]),
		] : []), importing: ["Feature"] + libraries.map(\.name))
		return [feature] + libraries + [app]
	}

	// MARK: Private

	private static let sendable = ", @unchecked Sendable"

	private static func builder(of type: String, isSendable: Bool) -> String {
		"\(isSendable ? "SendableInstantiator" : "Instantiator")<\(type)>"
	}

	private static func type(_ name: String, _ declarations: [String] = [], isReversed: Bool = false, conformances: String = "") -> String {
		seamFixtureType(named: name, isFinalClass: true, declarations: isReversed ? declarations.reversed() : declarations, conformances: conformances + sendable)
	}

	/// A type that only its own module names.
	private static func keptType(_ name: String, _ declarations: [String], isReversed: Bool = false) -> String {
		type(name, declarations, isReversed: isReversed).replacingOccurrences(of: "public ", with: "")
	}

	/// A library type that holds types its module keeps to itself.
	private static func libraryType(_ name: String, _ declarations: [String]) -> String {
		seamFixtureType(named: name, isSeam: true, isFinalClass: true, declarations: declarations, conformances: sendable).replacingOccurrences(of: "public init(", with: "init(")
	}

	private static func module(_ name: String, _ types: [String], importing dependencies: [String] = []) -> ModuleFixture {
		let imports = dependencies.map { "import \($0)\n" }.joined()
		return ModuleFixture(name: name, packageName: "Shop", swiftFileContent: types.map { imports.isEmpty ? $0 : "\(imports)\n\($0)" }, dependencies: dependencies)
	}
}

/// Judges `GraphFuzzerKeptTypeOfLoopNameDraw`'s graphs: the app's code with a kept type of a loop type's name is its code
/// with one of a name of its own, but for the name and the hashes made of it.
@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
enum GraphFuzzerKeptTypeOfLoopNameOracle {
	enum Outcome: Equatable {
		case passed
		/// The tool refuses the graph with either name.
		case rejected
		/// The app's code, or whether the tool accepts the graph, follows the name.
		case followsTheName
	}

	static func outcome(of draw: GraphFuzzerKeptTypeOfLoopNameDraw.Draw, compileVerification: MultiModuleCompileVerification = .skipped) async throws -> Outcome {
		let named = try await appCode(of: draw, keptName: draw.name.rawValue, compileVerification: compileVerification)
		let distinct = try await appCode(of: draw, keptName: GraphFuzzerKeptTypeOfLoopNameDraw.distinctName, compileVerification: compileVerification)
		guard named == distinct else { return .followsTheName }
		return named == nil ? .rejected : .passed
	}

	/// The app's code without the hashes in its names, and with the kept type under the drawn name; `nil` where the tool
	/// refuses the graph.
	private static func appCode(of draw: GraphFuzzerKeptTypeOfLoopNameDraw.Draw, keptName: String, compileVerification: MultiModuleCompileVerification) async throws -> [String: String]? {
		var filesToDelete = [URL]()
		defer {
			for file in filesToDelete {
				try? FileManager.default.removeItem(at: file)
			}
		}
		do {
			let output = try await executeSafeDIToolMultiModuleTest(modules: GraphFuzzerKeptTypeOfLoopNameDraw.modules(of: draw, keptName: keptName), integration: draw.integration, compileVerification: compileVerification, filesToDelete: &filesToDelete)
			return try #require(output.modules["App"]).generatedFiles.mapValues { code in
				code.replacing(#/_[0-9A-F]{16}(?![0-9A-Za-z])/#, with: "").replacing(GraphFuzzerKeptTypeOfLoopNameDraw.distinctName, with: draw.name.rawValue)
			}
		} catch is SafeDIToolMultiModuleTestError {
			return nil
		}
	}
}
