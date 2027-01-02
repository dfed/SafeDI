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

/// An app that opens library types through up to five library modules, of which its own list lacks some, as the list that a person writes for a
/// Tuist project or a custom build may. Its run is compared with the run of a list of every module.
///
/// `App`’s roots open `Floor0`, a library type of the module `Storey0`. `Floor0` holds the type of each storey it opens, which holds those that it
/// opens, and so on. Some hold a place of the library, which `App`’s `SaleBanner` fills. No module beneath `App` declares a type that fits a
/// place: where such a module is the one left out, its type isn’t named by anything that the run reads, and another type takes the place.
///
/// What SafeDI does with a graph (`Draw.answer`), which each seed is judged by:
/// - A list of every module builds the app: so does the list that lacks some, with the same code and the same `.safedi` file, and it warns of
///   exactly the modules that it reads for a place.
/// - `SaleBanner` receives a `Price` that nothing makes: both stop.
///
/// The axes:
/// - How many storeys there are, which opens which, and whether a storey’s type is a library type: drawn.
/// - Which modules the list lacks: drawn, one or more.
/// - Which storeys hold a place, and in which form (`Place`): drawn.
/// - Whether the type for the place receives a value, and whether a root makes it: drawn.
/// - The number of roots, whether a root has a mock, and the declaration order: drawn.
///
/// Cells not drawn, each with its reason:
/// - A module that only a copy names: `SafeDIToolModulesNotListedTests` tests it, and a drawn storey’s file always carries each storey beneath.
/// - Bazel’s lists: the rule hands a run every module beneath, so nothing is left out.
enum GraphFuzzerModulesNotListedDraw {
	/// "NotListd" in ASCII.
	static let randomSeedMask: UInt64 = 0x4E6F744C69737464

	/// How a storey holds the place.
	enum Place: CaseIterable, Equatable {
		case optional
		case required
		case builder

		var declaration: String {
			switch self {
			case .optional: "@Instantiated(onlyIfAvailable: true) let banner: (any Banner)?"
			case .required: "@Instantiated let banner: any Banner"
			case .builder: "@Instantiated(fulfilledByType: \"SaleBanner\") let bannerBuilder: ErasedInstantiator<(), any Banner>"
			}
		}
	}

	/// One library module.
	struct Storey: Equatable {
		let isLibraryType: Bool
		let place: Place?
		/// The storeys that it opens, each of a higher index.
		let opens: [Int]
	}

	struct Draw: Equatable {
		let seed: UInt64
		let storeys: [Storey]
		/// The storeys that the app’s list lacks. `Storey0` is never one: the app’s own code names its type.
		let notListed: Set<Int>
		let fillReceivesPrice: Bool
		let rootMakesPrice: Bool
		let rootCount: Int
		let rootHasMock: Bool
		let isReversed: Bool

		/// Whether the app builds with a list of every module.
		var answer: Answer {
			fillReceivesPrice && !rootMakesPrice ? .stops : .builds
		}
	}

	enum Answer: CaseIterable, Equatable {
		case builds
		case stops
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let count = random.element(of: [2, 3, 4, 5])
		// Each storey but the first is opened by one before it, and by a second one sometimes.
		var opens = [[Int]](repeating: [], count: count)
		for index in 1..<count {
			let opener = random.element(of: Array(0..<index))
			opens[opener].append(index)
			let second = random.element(of: Array(0..<index))
			if second != opener, random.element(of: [true, false, false]) {
				opens[second].append(index)
			}
		}
		// The last storey always holds a place, so that each graph has one behind a module.
		let storeys = (0..<count).map { index in
			Storey(
				isLibraryType: index == 0 || random.element(of: [true, false]),
				place: index == count - 1 || random.element(of: [true, false, false]) ? random.element(of: Place.allCases) : nil,
				opens: opens[index],
			)
		}
		var notListed = Set([random.element(of: Array(1..<count))])
		for index in 1..<count where random.element(of: [true, false, false]) {
			notListed.insert(index)
		}
		return Draw(
			seed: seed,
			storeys: storeys,
			notListed: notListed,
			fillReceivesPrice: random.element(of: [true, false]),
			rootMakesPrice: random.element(of: [true, true, false]),
			rootCount: random.element(of: [1, 1, 2]),
			rootHasMock: random.element(of: [true, false]),
			isReversed: random.element(of: [true, false]),
		)
	}

	/// The modules of `draw`, whose app lists every module where `listsEveryModule`.
	static func modules(of draw: Draw, listsEveryModule: Bool) -> [ModuleFixture] {
		func inOrder(_ declarations: [String]) -> [String] {
			draw.isReversed ? declarations.reversed() : declarations
		}
		let kit = ModuleFixture(name: "Kit", packageName: "Shop", swiftFileContent: ["public protocol Banner: AnyObject {}", seamFixtureType(named: "Price", isFinalClass: true, declarations: [])])
		let storeys = draw.storeys.enumerated().reversed().map { index, storey in
			// A library lists every module beneath it whose types its tree builds, and its file carries them.
			let moduleNames = ["Kit"] + indicesOfStoreys(beneath: index, in: draw).sorted().map { "Storey\($0)" }
			let declarations = storey.opens.map { "@Instantiated let floor\($0): Floor\($0)" } + (storey.place.map { [$0.declaration] } ?? [])
			return ModuleFixture(
				name: "Storey\(index)",
				packageName: "Shop",
				swiftFileContent: [moduleNames.map { "import \($0)\n" }.joined() + "\n" + seamFixtureType(named: "Floor\(index)", isSeam: storey.isLibraryType, isFinalClass: true, declarations: inOrder(declarations))],
				dependencies: moduleNames,
			)
		}
		let banner = seamFixtureType(named: "SaleBanner", isFinalClass: true, declarations: draw.fillReceivesPrice ? ["@Received let price: Price"] : [], conformances: ", Banner")
			.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [(any Banner).self])\n")
		let roots = (0..<draw.rootCount).map { index in
			seamFixtureType(named: "Root\(index)", isRoot: true, isFinalClass: true, declarations: inOrder((draw.rootMakesPrice ? ["@Instantiated let price: Price"] : []) + ["@Instantiated let floor0: Floor0"]))
				.replacingOccurrences(of: "(isRoot: true)", with: draw.rootHasMock ? "(isRoot: true, generateMock: true)" : "(isRoot: true)")
		}
		let app = ModuleFixture(
			name: "App",
			packageName: "Shop",
			swiftFileContent: ([banner] + roots).map { "import Kit\nimport Storey0\n\n" + $0 },
			dependencies: ["Kit"] + draw.storeys.indices.filter { listsEveryModule || !draw.notListed.contains($0) }.map { "Storey\($0)" },
		)
		return [kit] + storeys + [app]
	}

	/// The storeys that storey `index` of `draw` opens, and those that they open.
	private static func indicesOfStoreys(beneath index: Int, in draw: Draw) -> Set<Int> {
		draw.storeys[index].opens.reduce(into: []) { $0.formUnion(indicesOfStoreys(beneath: $1, in: draw).union([$1])) }
	}
}
