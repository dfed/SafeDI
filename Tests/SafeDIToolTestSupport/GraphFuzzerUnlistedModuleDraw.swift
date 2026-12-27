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

/// A draw from the template (`GraphFuzzerTemplateDraw`) of a library's place in a module that the app's build does not list,
/// which Bazel and Tuist allow: the shape of a fault where SafeDI stopped a valid app and asked for an issue to be filed.
///
/// `Service`, in `Feature`, has a dependency tree of its own and holds `Profile`, in `Deep`, whose place `userService` only
/// the app can fill. The app fills it with `DefaultUserService`. An app whose build leaves `Deep` out does not learn of the
/// place, so a place that is only if available stays empty, and a required one is refused with the module's name. Where `Service`
/// has a place of the same label and type itself, the app fills both. The SwiftPM plugin lists every module beneath the app,
/// so nothing is left out there. Every type's name starts with `S<seed>_`, so
/// that the comparator compiles many seeds' graphs into one batch.
///
/// What each probe reads: the type that fills `Profile`'s place, or `nil`, and the same of `Service`'s own place, where it
/// has one, which is always filled.
///
/// The axes of the shape matrix the draw draws:
/// - Optional or only if available: the place is only if available or required, drawn.
/// - How `Service` holds `Profile`: by value, through either builder or lazily, drawn.
/// - Declaration order: drawn, `Service`'s properties as listed or reversed.
/// - Modules: `Deep` listed or left out, and a library between `Feature` and `App`, drawn.
/// - Integrations: both are drawn; only `.moduleInfo` can leave a module out.
/// - The type's own property versus the tree's: `Service`'s own place of the same type and label, drawn.
///
/// Cells not drawn, each with its reason:
/// - A builder or a lazy value only if available: the macro rejects both.
/// - A type under two parents: a second parent of `Profile` adds steps above the place, which stays in the same module.
/// - The app leaves out a module it imports itself: Bazel and Tuist don't compile it.
/// - Spellings of the place's type: `GraphFuzzerSpellingDraw` draws them at a library's place.
/// - A mock: `mock()` takes a library type’s places as parameters, so SafeDI generates no fill for them.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template's
/// (`GraphFuzzerTemplateOracle`).
///
/// Cost: the ordinary suite judges 60 seeds (`SafeDIToolGraphFuzzerUnlistedModuleDrawTests`), with its other tests in
/// less than 50 s of processor time in a debug build.
enum GraphFuzzerUnlistedModuleDraw {
	/// "Unlisted" in ASCII.
	static let randomSeedMask: UInt64 = 0x556E6C6973746564

	/// How `Profile` declares the place.
	enum PlaceForm: CaseIterable, Equatable {
		case onlyIfAvailable
		case required
	}

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let placeForm: PlaceForm
		/// How `Service` opens `Profile`, or `nil` where it holds it by value.
		let profile: GraphFuzzerDrawnType.Opening?
		let servicesOwnPlace: Bool
		let servicesPropertiesAreReversed: Bool
		let hasLibraryBetween: Bool
		let appListsDeep: Bool
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration

		/// Whether the tool runs for the app without `Deep`.
		var isUnlisted: Bool {
			switch integration {
			case .moduleInfo:
				!appListsDeep
			case .swiftPackagePlugin:
				false
			}
		}

		/// Whether the app does not learn of `Profile`'s place: from `Deep`, or from a place of the same label and type that
		/// `Service` has itself.
		var placeIsHidden: Bool {
			isUnlisted && !servicesOwnPlace
		}

		/// Whether the tool has to refuse the graph.
		var isRefused: Bool {
			placeIsHidden && placeForm == .required
		}

		/// What starts the name of each of the graph's types.
		var typePrefix: String {
			"S\(seed)_"
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		return Draw(
			seed: seed,
			placeForm: random.element(of: PlaceForm.allCases),
			profile: random.element(of: [nil] + GraphFuzzerDrawnType.Opening.allCases),
			servicesOwnPlace: random.percentChance(40),
			servicesPropertiesAreReversed: random.percentChance(50),
			hasLibraryBetween: random.percentChance(35),
			appListsDeep: random.percentChance(30),
			integration: random.percentChance(75) ? .moduleInfo : .swiftPackagePlugin,
		)
	}

	/// The graph of `draw` for the template's oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(name: "unlisted module seed \(draw.seed)", modules: modules(of: draw), integration: draw.integration, probePaths: probePaths(of: draw))
	}

	/// The modules of `draw`, each after those it depends on, each in a package of its own.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		let userService = "any \(prefix)UserService"
		let place: GraphFuzzerDrawnType.Property = switch draw.placeForm {
		case .onlyIfAvailable:
			.instantiatedOnlyIfAvailable("userService", "(\(userService))?")
		case .required:
			.instantiated("userService", userService)
		}
		let servicesProperties = [
			draw.profile?.property("profile", "\(prefix)Profile") ?? .instantiated("profile", "\(prefix)Profile"),
			draw.servicesOwnPlace ? .instantiatedOnlyIfAvailable("userService", "(\(userService))?") : nil,
		].compactMap(\.self)
		let service = GraphFuzzerDrawnType.Property.instantiated("service", "\(prefix)Service")
		return [
			GraphFuzzerDrawnType.module("Contracts", ["public protocol \(prefix)UserService: AnyObject, Sendable {}\n"]),
			GraphFuzzerDrawnType.module("Deep", [GraphFuzzerDrawnType(name: "\(prefix)Profile", properties: [place]).source], dependencies: ["Contracts"]),
			GraphFuzzerDrawnType.module("Feature", [
				GraphFuzzerDrawnType(name: "\(prefix)Service", role: .library, properties: draw.servicesPropertiesAreReversed ? servicesProperties.reversed() : servicesProperties).source,
			], dependencies: ["Contracts", "Deep"]),
			draw.hasLibraryBetween ? GraphFuzzerDrawnType.module("Middle", [
				GraphFuzzerDrawnType(name: "\(prefix)Shell", role: .library, properties: [service]).source,
			], dependencies: ["Contracts", "Deep", "Feature"]) : nil,
			GraphFuzzerDrawnType.module("App", [
				GraphFuzzerDrawnType(name: "\(prefix)DefaultUserService", fulfilled: "\(prefix)UserService").source,
				GraphFuzzerDrawnType(name: "\(prefix)Root", role: .root, properties: [draw.hasLibraryBetween ? .instantiated("shell", "\(prefix)Shell") : service]).source,
			], dependencies: ["Contracts", draw.appListsDeep ? "Deep" : nil, "Feature", draw.hasLibraryBetween ? "Middle" : nil].compactMap(\.self)),
		].compactMap(\.self)
	}

	/// The probes of `draw`'s graph: what each place holds.
	static func probePaths(of draw: Draw) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = draw.typePrefix
		let service = draw.hasLibraryBetween ? "root.shell.service" : "root.service"
		let filled = "\(prefix)DefaultUserService"
		let places = [("Profile’s place", "service\(draw.profile?.step("profile") ?? ".profile").userService", draw.placeIsHidden ? "nil" : filled)]
			+ (draw.servicesOwnPlace ? [("Service’s place", "service.userService", filled)] : [])
		return places.map { name, place, expected in
			GraphFuzzerTemplateDraw.ProbePath(
				name: name,
				expression: "{ () -> String in let root = \(prefix)Root(); let service = \(service); let place: (any \(prefix)UserService)? = \(place); return withExtendedLifetime((root, service)) { place.map { String(describing: type(of: $0)) } ?? \"nil\" } }()",
				expected: expected,
			)
		}
	}
}
