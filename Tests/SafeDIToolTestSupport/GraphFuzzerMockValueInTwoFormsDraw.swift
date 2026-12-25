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

/// A draw from the template (`GraphFuzzerTemplateDraw`) of a public mock that takes a value nothing builds, `Extra`, for a
/// type that the mock builds both in a plain and in a `Sendable` builder, the shape of a fault where the mock's code named a
/// form of the value's builder that it did not have, or the tool refused the graph.
///
/// `Home`, in `Feature`, has a public mock and builds `Page`; `Page` builds a `Section` through an instantiator and a
/// `Loader` by value. In a loop (`isInLoop`) `Section` and `Loader` each build `Page` again; in the other graphs `Home` also
/// holds a second builder of `Page`, the `Sendable` one. One of `Page`, `Section` and `Loader` (`Holder`) holds `Extra`,
/// which no type builds, so that `Home.mock()` takes a closure for it, in each form it builds `Extra` in. Every type's name starts with
/// `S<seed>_`, so that the comparator compiles many seeds' graphs into one batch.
///
/// What each probe reads: that every holder a walk of the builders reaches, in the first round and, in a loop, in the round
/// `Section` builds and the one `Loader` builds, holds an `Extra` that the test's closure made, another in each of them, and
/// `nil` where the value is only if available and the test hands over no closure.
///
/// The axes of the shape matrix the draw draws:
/// - Without a loop and with one: drawn.
/// - The forms of the builders: drawn for each builder of a loop, with at least one of each form.
/// - Which type holds the value: drawn.
/// - Only if available or required: drawn.
/// - Declaration order: drawn, each type's properties as listed or reversed.
/// - A second public mock of the module, which reaches the same types from `Loader`: drawn.
/// - A module above the public mocks: in every graph. `App` is generated beside `Feature`, and the probes, in a module of
///   their own, call `Home`’s mock.
/// - Integrations: both are drawn.
/// - A type under two parents: `Page`, which `Home` and, in a loop, `Section` and `Loader` build.
///
/// Cells not drawn, each with its reason:
/// - A value in one form alone: the public mock corpus draws it.
/// - A builder that forwards a value or an erased one: each changes the arguments of a builder, not the forms of `Extra`'s.
/// - The type's own property versus the tree's: one type holds `extra`, so there is no nearer declaration
///   to choose.
/// - Production: a root whose tree needs `Extra` is refused, and one only if available reads `nil`.
/// - Other spellings of `Extra`’s type: `GraphFuzzerSpellingDraw` writes a property in each spelling it lists at every place, and says
///   where the others are drawn.
/// - `Home`’s mock called by generated code of the app: `Root` holds nothing, so the probes alone call it. The public mock
///   corpus draws calls of one module’s mock from another’s.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template's
/// (`GraphFuzzerTemplateOracle`).
///
/// Cost: the ordinary suite judges 60 seeds (`SafeDIToolGraphFuzzerMockValueInTwoFormsDrawTests`), with its other
/// tests about 60 s of processor time in a debug build.
enum GraphFuzzerMockValueInTwoFormsDraw {
	/// "TwoForms" in ASCII.
	static let randomSeedMask: UInt64 = 0x54776F466F726D73

	/// The type that holds `Extra`.
	enum Holder: CaseIterable, Equatable {
		case page
		case section
		case loader
	}

	/// The builders of a loop, `true` for each that is `Sendable`.
	struct Forms: Equatable {
		let homePage: Bool
		let pageSection: Bool
		let sectionPage: Bool
		let loaderPage: Bool

		var all: [Bool] {
			[homePage, pageSection, sectionPage, loaderPage]
		}

		/// Whether a builder that closes the loop, or stands on its way, is `Sendable`.
		var loopHoldsSendable: Bool {
			pageSection || sectionPage || loaderPage
		}
	}

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let isInLoop: Bool
		let forms: Forms
		let holder: Holder
		let extraIsOnlyIfAvailable: Bool
		let hasSecondMock: Bool
		let propertiesAreReversed: Bool
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration

		/// The forms, `true` for the `Sendable` one, in which `Home.mock()` takes the closure that makes `Extra`, in the order
		/// of its parameters: 2.4.6's, which a test that calls the mock spells, so that another set is a break.
		var homesClosureForms: [Bool] {
			guard isInLoop else { return holder == .section && forms.pageSection ? [true] : [false, true] }
			return holder == .page && !forms.homePage && forms.sectionPage ? [false, true] : [true]
		}

		/// As `homesClosureForms`, of `Desk.mock()`, which holds a `Loader` and a `Section`.
		var desksClosureForms: [Bool] {
			guard isInLoop, forms.loopHoldsSendable else { return [false] }
			return holder == .section ? [false, true] : [true]
		}

		/// What starts the name of each of the graph's types.
		var typePrefix: String {
			"S\(seed)_"
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		// One of the fourteen ways to give four builders a form each that leave both forms among them.
		let formBits = random.element(of: Array(1..<15))
		return Draw(
			seed: seed,
			isInLoop: random.percentChance(75),
			forms: Forms(homePage: formBits & 1 != 0, pageSection: formBits & 2 != 0, sectionPage: formBits & 4 != 0, loaderPage: formBits & 8 != 0),
			holder: random.element(of: Holder.allCases),
			extraIsOnlyIfAvailable: random.percentChance(60),
			hasSecondMock: random.percentChance(40),
			propertiesAreReversed: random.percentChance(50),
			integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
		)
	}

	/// The graph of `draw` for the template's oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(name: "mock value in two forms seed \(draw.seed)", modules: modules(of: draw), integration: draw.integration, probePaths: probePaths(of: draw))
	}

	/// The modules of `draw`: `Feature`, which holds the public mocks and all they build, and `App`, which depends on it, each
	/// in a package of its own.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		func builder(_ label: String, _ type: String, isSendable: Bool) -> Member {
			Member(attribute: "@Instantiated", label: label, type: "\(isSendable ? "Sendable" : "")Instantiator<\(prefix)\(type)>")
		}
		func extra(in holder: Holder) -> [Member] {
			guard draw.holder == holder else { return [] }
			return [draw.extraIsOnlyIfAvailable
				? Member(attribute: "@Instantiated(onlyIfAvailable: true)", label: "extra", type: "\(prefix)Extra?")
				: Member(attribute: "@Instantiated", label: "extra", type: "\(prefix)Extra")]
		}
		func declaration(of type: String, macro: String = "@Instantiable", _ members: [Member]) -> String {
			self.declaration(of: type, macro: macro, members: members, in: draw)
		}
		let publicMock = "@Instantiable(generateMock: .public)"
		let loader = Member(attribute: "@Instantiated", label: "loader", type: "\(prefix)Loader")
		// Appended one after another: long sums of arrays with ternaries inside can time out Swift 6.2's type checker.
		var homeMembers = [builder("pageBuilder", "Page", isSendable: draw.isInLoop && draw.forms.homePage)]
		var pageMembers = extra(in: .page)
		pageMembers.append(builder("sectionBuilder", "Section", isSendable: draw.forms.pageSection))
		pageMembers.append(loader)
		var sectionMembers = extra(in: .section)
		var loaderMembers = extra(in: .loader)
		if draw.isInLoop {
			sectionMembers.append(builder("pageBuilder", "Page", isSendable: draw.forms.sectionPage))
			loaderMembers.append(builder("loadedBuilder", "Page", isSendable: draw.forms.loaderPage))
		} else {
			homeMembers.append(builder("otherPageBuilder", "Page", isSendable: true))
		}
		var feature = [
			"import SafeDI\n",
			"""
			public final class \(prefix)Extra: Sendable {
			    public init(origin: String) {
			        self.origin = origin
			    }

			    public let origin: String
			}

			""",
			declaration(of: "Home", macro: publicMock, homeMembers),
			declaration(of: "Page", pageMembers),
			declaration(of: "Section", sectionMembers),
			declaration(of: "Loader", loaderMembers),
		]
		if draw.hasSecondMock {
			feature.append(declaration(of: "Desk", macro: publicMock, [loader, Member(attribute: "@Instantiated", label: "section", type: "\(prefix)Section")]))
		}
		// `App` holds a root of its own, so that the module above the public mocks is generated too.
		let app = ["import Feature\nimport SafeDI\n", declaration(of: "Root", macro: "@Instantiable(isRoot: true)", [])]
		return [
			ModuleFixture(name: "Feature", packageName: "featurepackage", swiftFileContentByFilePath: ["Feature.swift": feature.joined(separator: "\n")]),
			ModuleFixture(name: "App", packageName: "apppackage", swiftFileContentByFilePath: ["App.swift": app.joined(separator: "\n")], dependencies: ["Feature"]),
		]
	}

	/// The probes of `draw`'s graph: what each holder of `Extra` that a walk of the builders reaches holds.
	static func probePaths(of draw: Draw) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = draw.typePrefix
		/// The arguments of a mock that takes `Extra`'s closure in each of `forms`, `true` for the `Sendable` one.
		func arguments(_ forms: [Bool]) -> String {
			forms.map { isSendable in
				"s\(draw.seed)_Extra\(draw.extraIsOnlyIfAvailable ? "Optional" : "")\(isSendable ? "Sendable" : "")Builder: { \(prefix)Extra(origin: \"given\") }"
			}.joined(separator: ", ")
		}
		let holderSteps = switch draw.holder {
		case .page:
			""
		case .section:
			".sectionBuilder.instantiate()"
		case .loader:
			".loader"
		}
		var pages = [("first", "home.pageBuilder.instantiate()")]
		if draw.isInLoop {
			pages.append(("section's", "home.pageBuilder.instantiate().sectionBuilder.instantiate().pageBuilder.instantiate()"))
			pages.append(("loader's", "home.pageBuilder.instantiate().loader.loadedBuilder.instantiate()"))
			pages.append(("section's loader's", "home.pageBuilder.instantiate().sectionBuilder.instantiate().pageBuilder.instantiate().loader.loadedBuilder.instantiate()"))
		} else {
			pages.append(("other", "home.otherPageBuilder.instantiate()"))
		}
		let unwrap = draw.extraIsOnlyIfAvailable ? "?" : ""
		func probes(_ name: String, mocked: String, expected: String) -> [GraphFuzzerTemplateDraw.ProbePath] {
			pages.map { page, steps in
				GraphFuzzerTemplateDraw.ProbePath(
					name: "\(page) page \(name)",
					expression: "{ () -> String in let home = \(mocked); let first = \(steps)\(holderSteps).extra; let second = \(steps)\(holderSteps).extra; return withExtendedLifetime(home) { \(draw.extraIsOnlyIfAvailable ? "first == nil && second == nil ? \"nil\" : " : "")first === second ? \"shared\" : \"\\(first\(unwrap).origin\(draw.extraIsOnlyIfAvailable ? " ?? \"nil\"" : "")) \\(second\(unwrap).origin\(draw.extraIsOnlyIfAvailable ? " ?? \"nil\"" : ""))\" } }()",
					expected: expected,
				)
			}
		}
		var allProbes = probes("given a closure", mocked: "\(prefix)Home.mock(\(arguments(draw.homesClosureForms)))", expected: "given given")
		if draw.extraIsOnlyIfAvailable {
			allProbes += probes("given nothing", mocked: "\(prefix)Home.mock()", expected: "nil")
		}
		if draw.hasSecondMock, draw.holder != .page {
			allProbes.append(GraphFuzzerTemplateDraw.ProbePath(
				name: "second mock's holder",
				expression: "\(prefix)Desk.mock(\(arguments(draw.desksClosureForms))).\(draw.holder == .loader ? "loader" : "section").extra\(unwrap).origin\(draw.extraIsOnlyIfAvailable ? " ?? \"nil\"" : "")",
				expected: "given",
			))
		}
		return allProbes
	}

	private struct Member {
		let attribute: String
		let label: String
		let type: String
	}

	private static func declaration(of type: String, macro: String, members: [Member], in draw: Draw) -> String {
		let members = draw.propertiesAreReversed ? members.reversed() : members
		return """
		\(macro)
		public final class \(draw.typePrefix)\(type): Instantiable {
		    public init(\(members.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
		\(members.map { "        self.\($0.label) = \($0.label)\n" }.joined())    }

		\(members.map { "    \($0.attribute) public let \($0.label): \($0.type)\n" }.joined())}

		"""
	}
}
