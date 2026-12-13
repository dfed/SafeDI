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

/// The closer-hand-on draw (rows 34 and 45): a builder loop whose closer must hand the function it calls a label that the
/// function's own body reads only if available as another type, so reads `nil`, beneath a type of the loop that forwards
/// a label of that name. Two shapes, each a production graph lane 7's hunt found refused, which 2.4.5 generates:
/// - Row 34 (`Shape.row34`): `Root` builds `CloseT2`; `CloseT2` builds `CloseT5` and `CloseT1`; `CloseT1` builds
///   `CloseT4` and `CloseT3`; `CloseT3` builds `CloseT2` again, closing a loop, and receives `closeT2` only if available
///   as a `CloseT4?`, which no declaration gives; `CloseT4` forwards `closeT2`, a `CloseT2`, and builds `CloseT2` again;
///   `CloseT5` builds `CloseT1` again. `Root` holds `CloseT2` by value, lazily or through an `Instantiator`.
/// - Row 45 (`Shape.row45`): `Root` builds `CloseT2`, which forwards `closeT0`, a `CloseT0`, through an `Instantiator`
///   or an erased builder; `CloseT2` builds `CloseT3`; `CloseT3` builds `CloseT0` and `CloseT1`; `CloseT0` builds
///   `CloseT2` again, handing itself as `closeT0`, closing a loop; `CloseT1` builds itself again (under `Root`'s label
///   `closeT2Builder` where the builder is plain) and receives `closeT0` only if available as a `CloseT1?`, which no
///   declaration gives.
///
/// Each builder of the loop is drawn plain (`Instantiator`) or erased to a concrete existential (`ErasedInstantiator`,
/// whose first argument is the forwarded type where the built type forwards one); in one graph in three every type of
/// the loop is `Sendable` and each builder is its `Sendable` form. Each type's properties are declared in an order of its
/// own. The loop's types are in the feature module in most graphs and in the app module beside `Root` in the rest, in
/// one file or a file per type. Every type's name starts with `S<seed>_` (`typePrefix`), so that the comparator compiles
/// many seeds' graphs into one batch.
///
/// The tool runs on the modules as Bazel runs it (`.moduleInfo`) in half the graphs, and as the SwiftPM plugin does
/// (`.swiftPackagePlugin`) in the rest.
///
/// What the probe reads, as 2.4.5 reads it: in row 34, `closeT2` of a `CloseT3` reached four ways from `Root`'s
/// `CloseT2` (directly; beneath `CloseT4`'s forwarded `closeT2`; through `CloseT5`'s closer; through `CloseT3`'s own
/// closer) is `nil` each time, an `n`, and `CloseT4`'s `closeT2` is the `CloseT2` it was handed, an `f`: `nnnnf`. In row
/// 45, `closeT0` of a `CloseT1` reached three ways (beneath `Root`'s `CloseT2`; through its own builder; beneath the
/// `CloseT2` that `CloseT0`'s closer builds) is `nil` each time, and the `CloseT2` that `CloseT0` builds and the one
/// `Root` builds each hold the `CloseT0` they were handed: `nnnff`.
///
/// Cells not drawn, each with its reason:
/// - Declaration order: drawn, not left out: each loop type's properties come in an order of their own (both orders of
///   every type with two), and the loop's types are in one file or a file per type.
/// - Integration: drawn, not left out: Bazel's per-module `generate` (`.moduleInfo`) and the SwiftPM plugin's each run
///   half the graphs; Tuist's run differs from Bazel's only by omitting `--compiler-receives-input-paths-unchanged`
///   (`fuzzer-corpora.md`, "Multi-module partition"), which the closer's hand-on never reads.
/// - Optional: the reader's receive is drawn optional (only if available), as the fix needs; see the receive below for
///   the required and non-optional forms.
/// - The receive of the forwarded label's own type (`CloseT2?` in row 34, `CloseT0?` in row 45): it is then a real value
///   of the forwarded label, read as a value everywhere, not the read only as `nil` that the closer must look past.
/// - The receive required, or not optional: nothing declares a `CloseT4` named `closeT2` (or a `CloseT1` named
///   `closeT0`), so the tool rejects it as not instantiated, as 2.4.5 does.
/// - A lazy wrapper inside the loop: it builds one instance and calls the same function, and the closer's hand-on
///   (`escapingReadsOfBody`) does not look at the wrapper; `Root`'s lazy `CloseT2` is drawn in row 34. A type that
///   forwards a value (`CloseT4`, row 45's `CloseT2`) cannot be built lazily (`instantiableHasForwardedProperty`).
/// - Row 45's `Root` holding `CloseT2` by value or lazily: `CloseT2` forwards `closeT0`, so it can only be built through
///   a builder that takes it.
/// - A `Sendable` builder in a loop whose types are not `Sendable`, or a plain one beside `Sendable` ones: a `Sendable`
///   type cannot hold a builder that is not `Sendable`, and a `Sendable` builder needs a `Sendable` type, so the compiler
///   rejects the mix; both whole forms are drawn.
/// - The loop split across the two modules: its types refer to each other, so they share a module; `Root` in the other
///   module, or beside them, is drawn.
/// - `Optional<CloseT4>`, a typealias, a nested or a module-qualified name, or any other spelling of the received type:
///   the tool rejects it ("Did you mean …?"), as 2.4.5 does; a closure, tuple or generic type is not a type SafeDI builds.
/// - The forwarded label in another spelling (optional, an existential, a wrapper): the hand-on decides by the label and
///   by whether a read beneath the target is a value, never by the forwarded declaration's type.
/// - A call inside a fill, and mocks: the fix is in the production layout's closers; seams and mocks draw their own
///   shapes, and a mock tree refuses a read of `nil` below a declaration of another type of its label ("is hidden in
///   chain"), as 2.4.5 does.
/// - A type under two parents and an in-between type: row 34's `CloseT1` is built under `CloseT2` and `CloseT5`, and
///   `CloseT2` under `Root`, `CloseT3` and `CloseT4`; row 45's `CloseT1` under `CloseT3` and itself; one more type in
///   between only adds a step above the closer.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is its own
/// (`GraphFuzzerCloserNilLabelOracle`): what each probe reads follows from the draw alone.
enum GraphFuzzerCloserNilLabelDraw {
	/// "NilAbove" in ASCII.
	static let randomSeedMask: UInt64 = 0x4E696C41626F7665

	/// Which of the two hunt graphs the draw builds.
	enum Shape: CaseIterable, Equatable {
		case row34
		case row45
	}

	/// How `Root` holds `CloseT2`.
	enum RootForm: CaseIterable, Equatable {
		case value
		case lazy
		case instantiator
		case erasedInstantiator
	}

	/// How a type of the loop holds a builder.
	enum Wrapper: CaseIterable, Equatable {
		case instantiator
		case erasedInstantiator
	}

	/// One builder of the loop: the type that holds it, the type it builds, its label when plain, the type the built type
	/// forwards (if any), and its wrapper.
	struct Builder: Equatable {
		let holder: String
		let builtType: String
		let plainLabel: String
		let forwardedType: String?
		let wrapper: Wrapper

		/// The property's label in its holder.
		var label: String {
			switch wrapper {
			case .instantiator:
				plainLabel
			case .erasedInstantiator:
				"anyClose\(builtType.dropFirst("Close".count))Builder"
			}
		}
	}

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		/// Which hunt graph the draw builds.
		let shape: Shape
		/// How `Root` holds `CloseT2`: by value, lazily or through an `Instantiator` in row 34, through an `Instantiator` or an
		/// erased builder in row 45.
		let rootForm: RootForm
		/// The wrapper of each of the shape's builders, in the order of `builderSlots(of:)`.
		let wrappers: [Wrapper]
		/// Whether every type of the loop is `Sendable`, and each builder its `Sendable` form.
		let isSendable: Bool
		/// The order of each loop type's properties, by type name: indices into the type's properties as `modules(of:)`
		/// lists them.
		let orders: [String: [Int]]
		/// Whether the loop's types are declared in the feature module, rather than in the app module beside `Root`.
		let loopInFeatureModule: Bool
		/// Whether each type of the loop is in a file of its own, rather than all in one file.
		let declaresEachTypeInItsOwnFile: Bool
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration

		/// What starts the name of each of the graph's types.
		var typePrefix: String {
			"S\(seed)_"
		}

		/// The shape's builders, each with its drawn wrapper.
		var builders: [Builder] {
			zip(GraphFuzzerCloserNilLabelDraw.builderSlots(of: shape), wrappers).map { slot, wrapper in
				Builder(holder: slot.holder, builtType: slot.builtType, plainLabel: slot.plainLabel, forwardedType: slot.forwardedType, wrapper: wrapper)
			}
		}

		/// The builder `holder` holds of `builtType`.
		func builder(_ holder: String, _ builtType: String) -> Builder {
			builders.first { $0.holder == holder && $0.builtType == builtType } ?? Builder(holder: holder, builtType: builtType, plainLabel: "", forwardedType: nil, wrapper: .instantiator)
		}

		/// Whether this is the shape of the fix: row 34, with `CloseT1` built through different wrappers by `CloseT2` and by
		/// `CloseT5`'s closer (one plain, one erased), so that the loop through `CloseT1` is closed by a builder of another
		/// form than the one that entered it. Every seed of the floor the line refuses is of this shape
		/// (`draw_drawsTheFixsShape_inEverySeedTheLineRefuses`); the line generates some graphs of it too, by their
		/// declaration orders and placement. Row 45 is never of it: the line generates every graph of row 45's shape, the
		/// hunt's own included, so the draw keeps it beside row 34 as its neighbour, judged by the same probe.
		var isTheFixShape: Bool {
			switch shape {
			case .row34:
				builder("CloseT2", "CloseT1").wrapper != builder("CloseT5", "CloseT1").wrapper
			case .row45:
				false
			}
		}
	}

	/// A builder of a shape before its wrapper is drawn.
	struct BuilderSlot: Equatable {
		let holder: String
		let builtType: String
		let plainLabel: String
		let forwardedType: String?
	}

	/// The builders of `shape`, in the order their wrappers are drawn.
	static func builderSlots(of shape: Shape) -> [BuilderSlot] {
		switch shape {
		case .row34:
			[
				BuilderSlot(holder: "CloseT2", builtType: "CloseT5", plainLabel: "closeT5Builder", forwardedType: nil),
				BuilderSlot(holder: "CloseT2", builtType: "CloseT1", plainLabel: "closeT1Builder", forwardedType: nil),
				BuilderSlot(holder: "CloseT1", builtType: "CloseT4", plainLabel: "closeT4Builder", forwardedType: "CloseT2"),
				BuilderSlot(holder: "CloseT1", builtType: "CloseT3", plainLabel: "closeT3Builder", forwardedType: nil),
				BuilderSlot(holder: "CloseT3", builtType: "CloseT2", plainLabel: "closeT2Builder", forwardedType: nil),
				BuilderSlot(holder: "CloseT4", builtType: "CloseT2", plainLabel: "closeT2Builder", forwardedType: nil),
				BuilderSlot(holder: "CloseT5", builtType: "CloseT1", plainLabel: "closeT1Builder", forwardedType: nil),
			]
		case .row45:
			[
				BuilderSlot(holder: "CloseT0", builtType: "CloseT2", plainLabel: "closeT2Builder", forwardedType: "CloseT0"),
				BuilderSlot(holder: "CloseT1", builtType: "CloseT1", plainLabel: "closeT2Builder", forwardedType: nil),
				BuilderSlot(holder: "CloseT2", builtType: "CloseT3", plainLabel: "closeT3Builder", forwardedType: nil),
				BuilderSlot(holder: "CloseT3", builtType: "CloseT0", plainLabel: "closeT0Builder", forwardedType: nil),
				BuilderSlot(holder: "CloseT3", builtType: "CloseT1", plainLabel: "closeT1Builder", forwardedType: nil),
			]
		}
	}

	/// The loop's types of `shape`, each with how many properties it declares.
	static func loopTypes(of shape: Shape) -> [(name: String, propertyCount: Int)] {
		switch shape {
		case .row34:
			[("CloseT1", 2), ("CloseT2", 2), ("CloseT3", 2), ("CloseT4", 2), ("CloseT5", 1)]
		case .row45:
			[("CloseT0", 1), ("CloseT1", 2), ("CloseT2", 2), ("CloseT3", 2)]
		}
	}

	/// A read of one probe: its name, its expression, and what it reads by the draw.
	struct ProbePath: Equatable {
		let name: String
		let expression: String
		let expected: String
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		func order(of count: Int) -> [Int] {
			var order = Array(0..<count)
			// Fisher–Yates, from the draw's own stream.
			for index in order.indices.reversed() where index > 0 {
				order.swapAt(index, random.integer(in: 0...index))
			}
			return order
		}
		let shape = random.element(of: Shape.allCases)
		let rootForm: RootForm = switch shape {
		case .row34:
			random.element(of: [.value, .lazy, .instantiator])
		case .row45:
			random.element(of: [.instantiator, .erasedInstantiator])
		}
		// The hunt's own erased edge is erased in three graphs in four, as it is in the hunt's graphs.
		let wrappers = builderSlots(of: shape).enumerated().map { index, _ in
			index == (shape == .row34 ? 1 : 0)
				? (random.percentChance(75) ? Wrapper.erasedInstantiator : .instantiator)
				: random.element(of: Wrapper.allCases)
		}
		var orders = [String: [Int]]()
		for type in loopTypes(of: shape) {
			orders[type.name] = order(of: type.propertyCount)
		}
		return Draw(
			seed: seed,
			shape: shape,
			rootForm: rootForm,
			wrappers: wrappers,
			isSendable: random.integer(in: 0...2) == 0,
			orders: orders,
			loopInFeatureModule: random.percentChance(75),
			declaresEachTypeInItsOwnFile: random.percentChance(40),
			integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
		)
	}

	/// The modules of `draw`: `Feature`, and `App`, which depends on it, each in a package of its own.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		let sendable = draw.isSendable ? ", Sendable" : ""
		var erasedTypes = [String]()
		func member(_ builder: Builder) -> Member {
			let builtType = prefix + builder.builtType
			switch builder.wrapper {
			case .instantiator:
				return Member(attribute: "@Instantiated", label: builder.label, type: (draw.isSendable ? "SendableInstantiator" : "Instantiator") + "<\(builtType)>")
			case .erasedInstantiator:
				if !erasedTypes.contains(builder.builtType) {
					erasedTypes.append(builder.builtType)
				}
				let argument = builder.forwardedType.map { prefix + $0 } ?? "()"
				return Member(attribute: "@Instantiated(fulfilledByType: \"\(builtType)\", erasedToConcreteExistential: true)", label: builder.label, type: (draw.isSendable ? "SendableErasedInstantiator" : "ErasedInstantiator") + "<\(argument), \(prefix)\(erasedName(of: builder.builtType))>")
			}
		}
		func builderMember(_ holder: String, _ builtType: String) -> Member {
			member(draw.builder(holder, builtType))
		}
		let membersByType: [String: [Member]] = switch draw.shape {
		case .row34:
			[
				"CloseT1": [builderMember("CloseT1", "CloseT4"), builderMember("CloseT1", "CloseT3")],
				"CloseT2": [builderMember("CloseT2", "CloseT5"), builderMember("CloseT2", "CloseT1")],
				"CloseT3": [builderMember("CloseT3", "CloseT2"), Member(attribute: "@Received(onlyIfAvailable: true)", label: "closeT2", type: "\(prefix)CloseT4?")],
				"CloseT4": [Member(attribute: "@Forwarded", label: "closeT2", type: "\(prefix)CloseT2"), builderMember("CloseT4", "CloseT2")],
				"CloseT5": [builderMember("CloseT5", "CloseT1")],
			]
		case .row45:
			[
				"CloseT0": [builderMember("CloseT0", "CloseT2")],
				"CloseT1": [builderMember("CloseT1", "CloseT1"), Member(attribute: "@Received(onlyIfAvailable: true)", label: "closeT0", type: "\(prefix)CloseT1?")],
				"CloseT2": [Member(attribute: "@Forwarded", label: "closeT0", type: "\(prefix)CloseT0"), builderMember("CloseT2", "CloseT3")],
				"CloseT3": [builderMember("CloseT3", "CloseT0"), builderMember("CloseT3", "CloseT1")],
			]
		}
		var loopTypes = Self.loopTypes(of: draw.shape).map { type in
			let members = membersByType[type.name] ?? []
			return (type.name, declaration(of: type.name, prefix: prefix, members: (draw.orders[type.name] ?? []).map { members[$0] }, conformances: sendable))
		}
		for type in erasedTypes {
			let name = erasedName(of: type)
			loopTypes.append((name, "public final class \(prefix)\(name)\(draw.isSendable ? ": Sendable" : "") {\n    public init(_ value: \(prefix)\(type)) {\n        self.value = value\n    }\n\n    public let value: \(prefix)\(type)\n}\n"))
		}
		var loopFiles = [String: String]()
		if draw.declaresEachTypeInItsOwnFile {
			for (name, source) in loopTypes {
				loopFiles["\(name).swift"] = "import SafeDI\n\n" + source
			}
		} else {
			loopFiles["Loop.swift"] = "import SafeDI\n\n" + loopTypes.map(\.1).joined(separator: "\n")
		}
		let rootMember = switch draw.rootForm {
		case .value:
			Member(attribute: "@Instantiated", label: "closeT2", type: "\(prefix)CloseT2")
		case .lazy:
			Member(attribute: "@Instantiated", label: "lazyCloseT2", type: "LazilyInstantiated<\(prefix)CloseT2>")
		case .instantiator:
			Member(attribute: "@Instantiated", label: "closeT2Builder", type: "Instantiator<\(prefix)CloseT2>")
		case .erasedInstantiator:
			Member(attribute: "@Instantiated(fulfilledByType: \"\(prefix)CloseT2\", erasedToConcreteExistential: true)", label: "anyCloseT2Builder", type: "ErasedInstantiator<\(prefix)CloseT0, \(prefix)CloseAnyT2>")
		}
		if draw.rootForm == .erasedInstantiator, !erasedTypes.contains("CloseT2") {
			let source = "public final class \(prefix)CloseAnyT2\(draw.isSendable ? ": Sendable" : "") {\n    public init(_ value: \(prefix)CloseT2) {\n        self.value = value\n    }\n\n    public let value: \(prefix)CloseT2\n}\n"
			if draw.declaresEachTypeInItsOwnFile {
				loopFiles["CloseAnyT2.swift"] = "import SafeDI\n\n" + source
			} else {
				loopFiles["Loop.swift", default: ""] += "\n" + source
			}
		}
		var featureFiles = ["Feature.swift": "import SafeDI\n"]
		var appFiles = ["App.swift": "import Feature\nimport SafeDI\n\n" + declaration(of: "Root", prefix: prefix, members: [rootMember], macro: "@Instantiable(isRoot: true)")]
		if draw.loopInFeatureModule {
			featureFiles.merge(loopFiles) { first, _ in first }
		} else {
			appFiles.merge(loopFiles.mapValues { "import Feature\n" + $0 }) { first, _ in first }
		}
		return [
			ModuleFixture(name: "Feature", packageName: "featurepkg", swiftFileContentByFilePath: featureFiles),
			ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: appFiles, dependencies: ["Feature"]),
		]
	}

	/// The name of the type an erased builder of `type` returns, which wraps it: `CloseAnyT1` for `CloseT1`.
	static func erasedName(of type: String) -> String {
		"CloseAny" + type.dropFirst("Close".count)
	}

	/// The probe of `draw`'s graph: the receive of each reader reached from `Root`, an `n` for each `nil` and a `v` for
	/// each value, then an `f` for each type that holds the forwarded value it was handed, an `o` otherwise.
	static func probePaths(of draw: Draw) -> [ProbePath] {
		let prefix = draw.typePrefix
		/// The instance `holder`'s builder of `builtType` builds, handed `argument` where the built type forwards a value.
		func built(_ holder: String, by builder: Builder, handing argument: String? = nil) -> String {
			let call = "\(holder).\(builder.label).instantiate(\(argument ?? ""))"
			switch builder.wrapper {
			case .instantiator:
				return call
			case .erasedInstantiator:
				return call + ".value"
			}
		}
		let statements: [String]
		let expected: String
		switch draw.shape {
		case .row34:
			let closeT2 = switch draw.rootForm {
			case .value:
				"root.closeT2"
			case .lazy:
				"root.lazyCloseT2.instance"
			case .instantiator, .erasedInstantiator:
				"root.closeT2Builder.instantiate()"
			}
			let oneOfT1 = draw.builder("CloseT2", "CloseT1")
			let threeOfT1 = draw.builder("CloseT1", "CloseT3")
			func reader(of closeT2: String) -> String {
				built(built(closeT2, by: oneOfT1), by: threeOfT1)
			}
			statements = [
				"let root = \(prefix)Root()",
				"let closeT2 = \(closeT2)",
				"let closeT1 = \(built("closeT2", by: oneOfT1))",
				"let reader = \(built("closeT1", by: threeOfT1))",
				// Another `CloseT2` than `Root`'s, so that `CloseT4`'s read of the one it is handed is told apart.
				"let forwarded = \(built("reader", by: draw.builder("CloseT3", "CloseT2")))",
				"let closeT4 = \(built("closeT1", by: draw.builder("CloseT1", "CloseT4"), handing: "forwarded"))",
				"let readerBelowForwarder = \(reader(of: built("closeT4", by: draw.builder("CloseT4", "CloseT2"))))",
				"let readerClosedByT5 = \(built(built(built("closeT2", by: draw.builder("CloseT2", "CloseT5")), by: draw.builder("CloseT5", "CloseT1")), by: threeOfT1))",
				"let readerClosedByT3 = \(reader(of: "forwarded"))",
				"let reads = [reader, readerBelowForwarder, readerClosedByT5, readerClosedByT3].map { $0.closeT2 == nil ? \"n\" : \"v\" }.joined()",
				"return reads + (closeT4.closeT2 === forwarded ? \"f\" : \"o\")",
			]
			expected = "nnnnf"
		case .row45:
			let ofT0 = draw.builder("CloseT0", "CloseT2")
			let neverCalled = switch (ofT0.wrapper, draw.isSendable) {
			case (.instantiator, false):
				"Instantiator<\(prefix)CloseT2> { _ in fatalError(\"never built\") }"
			case (.instantiator, true):
				"SendableInstantiator<\(prefix)CloseT2> { _ in fatalError(\"never built\") }"
			case (.erasedInstantiator, false):
				"ErasedInstantiator<\(prefix)CloseT0, \(prefix)CloseAnyT2> { _ in fatalError(\"never built\") }"
			case (.erasedInstantiator, true):
				"SendableErasedInstantiator<\(prefix)CloseT0, \(prefix)CloseAnyT2> { _ in fatalError(\"never built\") }"
			}
			let rootBuilder = Builder(holder: "Root", builtType: "CloseT2", plainLabel: "closeT2Builder", forwardedType: "CloseT0", wrapper: draw.rootForm == .erasedInstantiator ? .erasedInstantiator : .instantiator)
			let threeOfT2 = draw.builder("CloseT2", "CloseT3")
			let oneOfT3 = draw.builder("CloseT3", "CloseT1")
			statements = [
				"let root = \(prefix)Root()",
				// A `CloseT0` made by hand, so that `Root`'s builder of `CloseT2` is handed one; its builder is never called.
				"let handed = \(prefix)CloseT0(\(ofT0.label): \(neverCalled))",
				"let closeT2 = \(built("root", by: rootBuilder, handing: "handed"))",
				"let closeT3 = \(built("closeT2", by: threeOfT2))",
				"let reader = \(built("closeT3", by: oneOfT3))",
				"let readerOfItself = \(built("reader", by: draw.builder("CloseT1", "CloseT1")))",
				"let closeT0 = \(built("closeT3", by: draw.builder("CloseT3", "CloseT0")))",
				"let closedOnT0 = \(built("closeT0", by: ofT0, handing: "closeT0"))",
				"let readerBelowForwarder = \(built(built("closedOnT0", by: threeOfT2), by: oneOfT3))",
				"let reads = [reader, readerOfItself, readerBelowForwarder].map { $0.closeT0 == nil ? \"n\" : \"v\" }.joined()",
				"return reads + (closedOnT0.closeT0 === closeT0 ? \"f\" : \"o\") + (closeT2.closeT0 === handed ? \"f\" : \"o\")",
			]
			expected = "nnnff"
		}
		return [ProbePath(
			name: "Root reader",
			expression: "{ () -> String in " + statements.joined(separator: "; ") + " }()",
			expected: expected,
		)]
	}

	private struct Member {
		let attribute: String
		let label: String
		let type: String
	}

	private static func declaration(of type: String, prefix: String, members: [Member], macro: String = "@Instantiable", conformances: String = "") -> String {
		let parameters = members.map { "\($0.label): \($0.type)" }.joined(separator: ", ")
		var lines = [macro, "public final class \(prefix)\(type): Instantiable\(conformances) {", "    public init(\(parameters)) {"]
		lines += members.map { "        self.\($0.label) = \($0.label)" }
		lines += ["    }", ""]
		lines += members.map { "    \($0.attribute) public let \($0.label): \($0.type)" }
		lines += ["}", ""]
		return lines.joined(separator: "\n")
	}
}

/// The judge of a graph of `GraphFuzzerCloserNilLabelDraw`, built from the shared oracles alone. The tool generates each module
/// as Bazel does (`.moduleInfo`); the shared compile check (`verifyModulesCompile`) compiles each module with its
/// generated code, with `-package-name`, `ExistentialAny` enabled and the verifier's warning filter, so that generated
/// code that does not compile, or draws a warning its fixture does not, fails the graph
/// (`outcomes_sayGeneratedCodeDoesNotCompile_whenTheGeneratedCodeIsBroken` and
/// `outcomes_sayGeneratedCodeDrawsWarning_whenTheGeneratedCodeDropsAnAny` show each); and the shared value comparator
/// (`DifferentialValueOracle.compare(graphs:)`) runs every probe of every graph that compiled in one batch, each a pair of
/// the probe and the `String` the draw says it reads, so that a batch costs one compile of each module and one link.
@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
enum GraphFuzzerCloserNilLabelOracle {
	/// How a graph fared: accepted and judged sound, accepted and not judged, or the first way it failed.
	enum Outcome: Equatable {
		case passed
		/// The tool accepts the graph, and nothing compiled it or judged what it builds: compile verification is off.
		case valuesNotJudged
		case rejected(causeLine: String)
		case generatedCodeDoesNotCompile(causeLine: String)
		case generatedCodeDrawsWarning(causeLine: String)
		case probesDoNotRun(causeLine: String)
		case readsOtherValues(causeLine: String)
		/// The graph compiled and has no probe, so nothing judged what it builds: it neither passes nor counts toward a
		/// judged floor, and one such graph does not stop the rest of a draw.
		case noProbes

		/// Whether the oracle compared what the graph builds with the draw.
		var isJudged: Bool {
			switch self {
			case .passed, .readsOtherValues:
				true
			case .valuesNotJudged, .rejected, .generatedCodeDoesNotCompile, .generatedCodeDrawsWarning, .probesDoNotRun, .noProbes:
				false
			}
		}
	}

	/// Whether the tool accepts `draw`'s graph, without compiling anything.
	static func isAccepted(_ draw: GraphFuzzerCloserNilLabelDraw.Draw) async throws -> Bool {
		try await generation(of: Graph(name: "closer nil label seed \(draw.seed)", modules: GraphFuzzerCloserNilLabelDraw.modules(of: draw), integration: draw.integration, probePaths: [])).isAccepted
	}

	/// One graph to judge: its name, its modules, and its probes with what each reads.
	struct Graph {
		let name: String
		let modules: [ModuleFixture]
		var integration: MultiModuleIntegration = .moduleInfo
		let probePaths: [GraphFuzzerCloserNilLabelDraw.ProbePath]
	}

	/// Judges each of `draws`' graphs, in the order of `draws`, by the probes `probePaths` gives. Where compile
	/// verification is disabled, a graph the tool accepts is `.valuesNotJudged`.
	/// - Parameters:
	///   - probePaths: The probes of a draw, by default the draw's own; the check that the value comparison can fail
	///     passes probes that expect what no graph reads.
	///   - editingGeneratedCode: An edit of each generated file before anything compiles it, by default none; the checks
	///     that the compile can fail pass one that breaks the code or adds a warning.
	static func outcomes(
		of draws: [GraphFuzzerCloserNilLabelDraw.Draw],
		probePaths: (GraphFuzzerCloserNilLabelDraw.Draw) -> [GraphFuzzerCloserNilLabelDraw.ProbePath] = GraphFuzzerCloserNilLabelDraw.probePaths(of:),
		editingGeneratedCode: @escaping @Sendable (String) -> String = { $0 },
	) async throws -> [Outcome] {
		try await outcomes(of: draws.map { Graph(name: "closer nil label seed \($0.seed)", modules: GraphFuzzerCloserNilLabelDraw.modules(of: $0), integration: $0.integration, probePaths: probePaths($0)) }, editingGeneratedCode: editingGeneratedCode)
	}

	/// Judges each of `graphs`, in their order, as `outcomes(of:probePaths:editingGeneratedCode:)` judges a draw's.
	static func outcomes(of graphs: [Graph], editingGeneratedCode: @escaping @Sendable (String) -> String = { $0 }) async throws -> [Outcome] {
		let generations = try await GraphFuzzerOracle.valuesInOrder(of: graphs, concurrent: ProcessInfo.processInfo.activeProcessorCount) { graph in
			try await generation(of: graph, editingGeneratedCode: editingGeneratedCode)
		}
		var outcomes = [Outcome?](repeating: nil, count: graphs.count)
		var accepted = [(index: Int, modules: [GeneratedModule])]()
		for (index, generation) in generations.enumerated() {
			switch generation {
			case let .rejected(causeLine):
				outcomes[index] = .rejected(causeLine: causeLine)
			case let .accepted(modules):
				accepted.append((index, modules))
			}
		}
		guard compileVerificationIsEnabled else {
			return outcomes.map { $0 ?? .valuesNotJudged }
		}
		// One compile of each module for every graph of one layout; a graph's files carry its index (`g<index>_`).
		var compiled = [(index: Int, modules: [GeneratedModule])]()
		for batch in Dictionary(grouping: accepted, by: { $0.modules.map(\.layout) }).values.sorted(by: { $0[0].index < $1[0].index }) {
			for (index, outcome) in try await compileOutcomes(of: batch) {
				if let outcome {
					outcomes[index] = outcome
				} else if let graph = batch.first(where: { $0.index == index }) {
					compiled.append(graph)
				}
			}
		}
		compiled.sort { $0.index < $1.index }
		// A graph with no probe compiled, and nothing compares what it builds.
		for graph in compiled where graphs[graph.index].probePaths.isEmpty {
			outcomes[graph.index] = .noProbes
		}
		compiled.removeAll { graphs[$0.index].probePaths.isEmpty }
		let valueGraphs = compiled.map { graph in
			DifferentialValueGraph(
				name: graphs[graph.index].name,
				path: DifferentialValuePath(modules: graph.modules.map { $0.valueModule(prefix: "") }),
				probePairs: graphs[graph.index].probePaths.map { DifferentialValueProbePair(name: $0.name, featureExpression: $0.expression, knownRightExpression: "\"\($0.expected)\"") },
			)
		}
		var filesToDelete = [URL]()
		defer { deleting(filesToDelete) }
		let comparisons = try await DifferentialValueOracle.compare(graphs: valueGraphs, filesToDelete: &filesToDelete) ?? []
		for (graph, comparison) in zip(compiled, comparisons) {
			outcomes[graph.index] = try outcome(of: comparison.result, probePaths: graphs[graph.index].probePaths)
		}
		return outcomes.map { $0 ?? .valuesNotJudged }
	}

	/// One module of an accepted graph: its fixture's files and the code generated for it, both by file name.
	private struct GeneratedModule: Sendable {
		let name: String
		let packageName: String
		let dependencies: [String]
		let fixtureFiles: [String: String]
		let generatedFiles: [String: String]

		/// What a batch of graphs must share to compile together: each module's name, package and dependencies.
		var layout: String {
			"\(name) \(packageName) \(dependencies.joined(separator: ","))"
		}

		/// The module for the value comparator, its files' names starting with `prefix`.
		func valueModule(prefix: String) -> DifferentialValueModule {
			DifferentialValueModule(
				name: name,
				packageName: packageName,
				dependencyModuleNames: dependencies,
				fixtureFiles: Dictionary(uniqueKeysWithValues: fixtureFiles.map { (prefix + $0.key, $0.value) }),
				generatedFiles: Dictionary(uniqueKeysWithValues: generatedFiles.map { (prefix + $0.key, $0.value) }),
			)
		}
	}

	/// What the tool made of one graph: the error it reported, or each module's files and generated code.
	private enum Generation: Sendable {
		case rejected(causeLine: String)
		case accepted([GeneratedModule])

		var isAccepted: Bool {
			switch self {
			case .rejected:
				false
			case .accepted:
				true
			}
		}
	}

	private static func generation(of graph: Graph, editingGeneratedCode: (String) -> String = { $0 }) async throws -> Generation {
		var filesToDelete = [URL]()
		defer { deleting(filesToDelete) }
		let output: MultiModuleTestOutput
		do {
			// The batched compile check below compiles the generated code as the tool's own would, and the edit of the checks
			// that it can fail applies before it.
			output = try await executeSafeDIToolMultiModuleTest(modules: graph.modules, integration: graph.integration, compileVerification: .skipped, filesToDelete: &filesToDelete)
		} catch let error as SafeDIToolMultiModuleTestError {
			return .rejected(causeLine: causeLine(of: error.description))
		}
		return try .accepted(graph.modules.map { module in
			let sourceDirectory = output.fixtureRoot.appendingPathComponent(module.packageName).appendingPathComponent("Sources").appendingPathComponent(module.name)
			var fixtureFiles = [String: String]()
			for fileName in try FileManager.default.contentsOfDirectory(atPath: sourceDirectory.path) where fileName.hasSuffix(".swift") {
				fixtureFiles[fileName] = try String(contentsOf: sourceDirectory.appendingPathComponent(fileName), encoding: .utf8)
			}
			return GeneratedModule(
				name: module.name,
				packageName: module.packageName,
				dependencies: module.dependencies,
				fixtureFiles: fixtureFiles,
				generatedFiles: (output.modules[module.name]?.generatedFiles ?? [:]).mapValues(editingGeneratedCode),
			)
		})
	}

	/// Compiles `batch`, graphs of one layout, with the shared compile check (`verifyModulesCompile`): each module of every
	/// graph in one compile, with `-package-name`, `ExistentialAny` and the verifier's warning filter. A warning is its
	/// graph's by the prefix of its file's name. When the batch does not compile, each graph is compiled alone, so that a
	/// failure is its own graph's.
	/// - Returns: Each graph's outcome by its index: `nil` for one that compiled without a warning in its generated code.
	private static func compileOutcomes(of batch: [(index: Int, modules: [GeneratedModule])]) async throws -> [(Int, Outcome?)] {
		var filesToDelete = [URL]()
		defer { deleting(filesToDelete) }
		let directory = TestTemporaryDirectory.root.appendingPathComponent("closer-nil-label-draw-\(UUID().uuidString)")
		try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
		filesToDelete.append(directory)
		var sources = [ModuleCompileSources]()
		for (moduleIndex, module) in batch[0].modules.enumerated() {
			var inputFiles = [URL]()
			var generatedFiles = [String: String]()
			for graph in batch {
				let prefixed = graph.modules[moduleIndex].valueModule(prefix: "g\(graph.index)_")
				for (fileName, content) in prefixed.fixtureFiles.sorted(by: { $0.key < $1.key }) {
					let file = directory.appendingPathComponent(module.name).appendingPathComponent(fileName)
					try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
					try content.write(to: file, atomically: true, encoding: .utf8)
					inputFiles.append(file)
				}
				generatedFiles.merge(prefixed.generatedFiles) { first, _ in first }
			}
			sources.append(ModuleCompileSources(
				moduleName: module.name,
				packageName: module.packageName,
				dependencyModuleNames: module.dependencies,
				inputSwiftFiles: inputFiles,
				generatedFiles: generatedFiles,
				activeCompilationConditions: [],
				mockConditionalCompilation: nil,
			))
		}
		guard let compilation = try await verifyModulesCompile(sources, recordsIssues: false, passedCheckCache: nil, filesToDelete: &filesToDelete) else {
			return batch.map { ($0.index, .valuesNotJudged) }
		}
		if let failure = compilation.failure {
			guard batch.count > 1 else {
				// Fixture source that does not compile on its own is the draw's error, not the generator's.
				if case let .inputsFailedOnTheirOwn(result) = failure.failure {
					throw GraphFuzzerInfrastructureError(description: "The fixture of graph \(batch[0].index) does not compile on its own: " + firstErrorLine(of: result.stderr + result.stdout))
				} else {
					return [(batch[0].index, .generatedCodeDoesNotCompile(causeLine: "\(failure.moduleName): " + causeLine(of: firstErrorLine(of: failure.result.stderr + failure.result.stdout))))]
				}
			}
			var outcomes = [(Int, Outcome?)]()
			for graph in batch {
				try await outcomes += compileOutcomes(of: [graph])
			}
			return outcomes
		} else {
			return batch.map { graph -> (Int, Outcome?) in
				let prefix = "g\(graph.index)_"
				let warningLine = compilation.modules.lazy.compactMap { module in
					module.generatedCodeWarnings.first { $0.contains("/" + prefix) || $0.hasPrefix(prefix) }.map { "\(module.moduleName): " + causeLine(of: $0) }
				}.first
				return (graph.index, warningLine.map { Outcome.generatedCodeDrawsWarning(causeLine: $0) })
			}
		}
	}

	/// The outcome of one graph's comparison, whose pairs are `probePaths`' probes beside what the draw says each reads.
	private static func outcome(of result: Result<DifferentialValueComparison, DifferentialValueOracleError>, probePaths: [GraphFuzzerCloserNilLabelDraw.ProbePath]) throws -> Outcome {
		switch result {
		case let .success(comparison):
			guard let difference = comparison.differences.first else { return .passed }
			let expected = probePaths.first { $0.name == difference.probe }?.expected ?? "(no probe)"
			return .readsOtherValues(causeLine: "\(difference.probe): reads \(difference.feature) where the draw reads \(expected)")
		case let .failure(error):
			switch error.stage {
			case let .compilingModule(moduleName):
				return .generatedCodeDoesNotCompile(causeLine: "\(moduleName): " + causeLine(of: firstErrorLine(of: error.description)))
			case .compilingProbes, .runningProbes:
				return .probesDoNotRun(causeLine: causeLine(of: firstErrorLine(of: error.description)))
			case .locatingBuildArtifacts, .compilingRuntime:
				throw error
			}
		}
	}

	/// The first line of `details`, with every path cut to its file name, so that it names no directory of one run.
	static func causeLine(of details: String) -> String {
		String(details.prefix { $0 != "\n" })
			.replacingOccurrences(of: #"\S*/([^/\s]+\.swift)"#, with: "$1", options: .regularExpression)
			// The batched compile's names of one graph's files (`g<index>_`).
			.replacingOccurrences(of: #"(^|[\s_/])g[0-9]+_"#, with: "$1", options: .regularExpression)
	}

	/// The first line of `output` that reports an error, or its first line where none does.
	private static func firstErrorLine(of output: String) -> String {
		let lines = output.components(separatedBy: "\n")
		return lines.first { $0.contains("error:") } ?? lines.first { !$0.isEmpty } ?? ""
	}

	private static func deleting(_ files: [URL]) {
		for file in files {
			try? FileManager.default.removeItem(at: file)
		}
	}
}
