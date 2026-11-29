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
@testable import SafeDIToolLibrary
@testable import SafeDIToolTestSupport

/// A seam's tree binds the struct each member call on the routes to its places returns under one name per level the call
/// builds (`SeamScopeEnumsByType.memberBindingNames(of:reservedNames:)`): `L0x0`, a seam in `Feature`, builds a lattice of
/// `layers` layers of `children` types each, every type holding `tracker: any Tracker`, which only `App` fulfills, and
/// building each type of the next layer under one of the same `children` labels at every layer, so each label is bound
/// again beneath itself on every route.
struct SafeDIToolSeamMemberBindingNameGrowthTests: ~Copyable {
	init() {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try! FileManager.default.removeItem(at: fileToDelete)
		}
	}

	@Test(arguments: [(children: 2, layers: [4, 6, 8, 10]), (children: 3, layers: [4, 5, 6])])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_bindsOneNamePerLevelThatGrowsLinearlyWithLayers_whenEveryLayerReusesChildrensLabels(children: Int, layers: [Int]) async throws {
		var nameCounts = [Int]()
		for layerCount in layers {
			let modules = Self.modules(children: children, layers: layerCount)
			let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
			let names = try Self.memberBindingNames(in: output)
			// No name is longer than its builder's label and case, the type its call builds, and no `_` at all: no two
			// levels here share a label, a case and a built type.
			let typeNames = Set((0..<layerCount).flatMap { layer in (0..<children).map { "L\(layer)x\($0)" } })
			for name in names {
				let rest = try #require(Self.labels.prefix(children).lazy.compactMap { name.hasPrefix("__safeDI_trackerBuilder_\($0)") ? name.dropFirst("__safeDI_trackerBuilder_\($0)".count) : nil }.first, "\(name)")
				#expect(rest.isEmpty || rest.first == "_" && typeNames.contains(String(rest.dropFirst())), "\(name)")
			}
			nameCounts.append(names.count)
		}
		// One name per label and built type beneath the first layer, apart from the first layer's own calls, each of which
		// keeps its label's base name: a count that grows by the same amount with each layer.
		#expect(nameCounts == layers.map { children * children * ($0 - 1) - children * (children - 1) })
	}

	@Test(arguments: [2, 3])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsTheValuesItsInlineTreeBuilds_whenEveryLayerReusesChildrensLabels(children: Int) async throws {
		let layers = 4
		let modules = Self.modules(children: children, layers: layers, probes: true)
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		let inlineModules = modules.map { module in
			ModuleFixture(name: module.name, packageName: module.packageName, swiftFileContent: inlineFixture(module.swiftFileContent), dependencies: module.dependencies)
		}
		let inlineOutput = try await executeSafeDIToolMultiModuleTest(modules: inlineModules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		let probe = DifferentialValueProbe("trackersAlongEachRoute()")
		let description = try await DifferentialValueOracle.describe(DifferentialValuePath(output: output, modules: modules), probes: [probe], filesToDelete: &filesToDelete)
		let inlineDescription = try await DifferentialValueOracle.describe(DifferentialValuePath(output: inlineOutput, modules: inlineModules), probes: [probe], filesToDelete: &filesToDelete)
		if compileVerificationIsEnabled {
			let routes = (0..<children).map { _ in Array(repeating: "LiveTracker", count: layers).joined(separator: " ") }
			#expect(description == "probe trackersAlongEachRoute()\nString \"\(routes.joined(separator: ", "))\"\n")
			#expect(inlineDescription == description)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_appendsUnderscoreToBuiltTypeSuffix_whenAnotherLevelsBaseNameTakesIt() async throws {
		// `Hub` builds `Leaf` under `child` and `Twig` under `child_Leaf`, and `Branch` builds `Leaf` under `child` again,
		// through an instantiator: a level of its own, whose base name `Hub`'s `child` takes first and whose suffixed name
		// `Hub`'s `child_Leaf` takes too.
		let feature = [
			"public protocol Tracker: AnyObject {}",
			seamFixtureType(named: "Leaf", declarations: ["@Instantiated public let tracker: any Tracker"]),
			seamFixtureType(named: "Twig", declarations: ["@Instantiated public let tracker: any Tracker"]),
			seamFixtureType(named: "Branch", declarations: ["@Instantiated public let child: Instantiator<Leaf>"]),
			seamFixtureType(named: "Hub", isSeam: true, declarations: ["@Instantiated public let child: Leaf", "@Instantiated public let child_Leaf: Twig", "@Instantiated public let branch: Branch"]),
		]
		let liveTracker = seamFixtureType(named: "LiveTracker", isFinalClass: true, declarations: [], conformances: ", Tracker")
			.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [(any Tracker).self])\n")
		let root = seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated public let hub: Hub"])
		let modules = [
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: feature),
			ModuleFixture(name: "App", packageName: "Other", swiftFileContent: [liveTracker, root].map { "import Feature\n\n" + $0 }, dependencies: ["Feature"]),
		]
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(try Self.memberBindingNames(in: output) == ["__safeDI_trackerBuilder_child", "__safeDI_trackerBuilder_child_Leaf", "__safeDI_trackerBuilder_child_Leaf_", "__safeDI_trackerBuilder_branch"])
	}

	// MARK: Private

	private static let labels = ["nextBuilder", "otherBuilder", "thirdBuilder"]

	/// `Feature`, whose seam `L0x0` builds the lattice, and `App`, which fulfills `Tracker` and roots the tree; with
	/// `probes`, `App` also declares `trackersAlongEachRoute()`, which follows each label's route down the lattice, turning
	/// to the next label at each layer, and spells the type of the tracker of each type it builds.
	private static func modules(children: Int, layers: Int, probes: Bool = false) -> [ModuleFixture] {
		var feature = ["public protocol Tracker: AnyObject {}"]
		for layer in 0..<layers {
			for position in 0..<children {
				var declarations = ["@Instantiated public let tracker: any Tracker"]
				if layer + 1 < layers {
					declarations += (0..<children).map { offset in "@Instantiated public let \(labels[offset]): Instantiator<L\(layer + 1)x\((position + offset) % children)>" }
				}
				feature.append(seamFixtureType(named: "L\(layer)x\(position)", isSeam: layer == 0 && position == 0, declarations: declarations))
			}
		}
		let liveTracker = seamFixtureType(named: "LiveTracker", isFinalClass: true, declarations: [], conformances: ", Tracker")
			.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [(any Tracker).self])\n")
		var app = [liveTracker, seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated public let home: L0x0"])]
		if probes {
			var lines = ["func trackersAlongEachRoute() -> String {", "    let home = Root().home", "    var routes = [String]()"]
			for route in 0..<children {
				lines.append("    do {")
				lines.append("        let level0 = home")
				for layer in 1..<layers {
					lines.append("        let level\(layer) = level\(layer - 1).\(labels[(route + layer - 1) % children]).instantiate()")
				}
				lines.append("        routes.append([\((0..<layers).map { "String(describing: type(of: level\($0).tracker))" }.joined(separator: ", "))].joined(separator: \" \"))")
				lines.append("    }")
			}
			lines += ["    return routes.joined(separator: \", \")", "}"]
			app.append(lines.joined(separator: "\n"))
		}
		return [
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: feature),
			ModuleFixture(name: "App", packageName: "Other", swiftFileContent: app.map { "import Feature\n\n" + $0 }, dependencies: ["Feature"]),
		]
	}

	/// The distinct names `Feature`'s generated code binds the struct of a member call on the routes to `tracker` under.
	private static func memberBindingNames(in output: MultiModuleTestOutput) throws -> Set<String> {
		let generated = try #require(output.modules["Feature"]).generatedFiles.values.joined(separator: "\n")
		let expression = try Regex(#"let (__safeDI_trackerBuilder_\w+) = __safeDI_trackerBuilder"#)
		return Set(generated.matches(of: expression).compactMap { $0.output[1].substring.map(String.init) })
	}

	private var filesToDelete: [URL]
}
