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

/// The nil-closer draw: a loop closer that calls a function reading a label only as `nil`, below a type that forwards a
/// label of that name as another type. `Root` (app) builds `Hub` by value, lazily or through an `Instantiator`; `Hub`
/// builds `Reader` and `Mate`; `Mate` builds `Hub` again, closing a loop; `Reader` builds `Hub` again, closing another,
/// builds `Forwarder`, and receives `hub` only if available as a `Reader?`, which no declaration gives, so every
/// `Reader` is built with `nil`; `Forwarder` forwards `hub`, a `Hub` (in a drawn spelling), and builds `Reader` again.
/// A closer of a loop through `Reader` calls `Reader`'s function, whose only read of `hub` is that `nil`: it must hand
/// that function no `hub`. The line before the fix handed it `Forwarder`'s forwarded `hub` where one was above, and
/// refused the root ("production root tree (kind notLaidOut)"); 2.4.5 generates every graph of the shape.
///
/// Each of the five builders that forward nothing (`Hub`'s of `Reader` and of `Mate`, the closers `Reader`'s and
/// `Mate`'s of `Hub`, and `Forwarder`'s of `Reader`) is drawn plain (`Instantiator`) or erased to a concrete
/// existential (`ErasedInstantiator<(), AnyName>`), so that the reader is built both ways; in one graph in three every
/// type of the loop is `Sendable` and each builder is its `Sendable` form. Each type's properties are declared in an
/// order of their own (`Reader`'s closer before or after its builder of `Forwarder`, among others), and `Forwarder`
/// forwards `hub` as `Hub`, `Hub?` or `any Hubbing` (`ForwardedSpelling`). The loop's types are in the feature module
/// in most graphs and in the app module beside `Root` in the rest, in one file or a file per type. Every type's name
/// starts with `S<seed>_` (`typePrefix`), so that the comparator compiles many seeds' graphs into one batch.
///
/// The tool runs on the modules as Bazel runs it (`.moduleInfo`) in half the graphs, and as the SwiftPM plugin does
/// (`.swiftPackagePlugin`) in the rest.
///
/// What the probe reads, as 2.4.5 reads it: `hub` of a `Reader` reached five ways from `Root`'s `Hub` (directly; through
/// `Forwarder`, beneath its forwarded `hub`; through `Reader`'s closer; through `Mate`'s closer; and through `Forwarder`
/// and then `Reader`'s closer) is `nil` each time, an `n`; and `Forwarder`'s `hub` is the `Hub` it was handed, an `f`.
/// The probe reads `nnnnnf`.
///
/// Cells not drawn, each with its reason:
/// - `Reader`'s receive of `hub` of the type the forwarded label has (`Hub?`): it is then a real value of `Forwarder`'s
///   `hub`, not a read of `nil`, so the closer hands it on rightly; the fix is about a label read only as `nil`.
/// - `Reader`'s receive required, or of `Reader` without the optional: nothing declares a `Reader` named `hub`, so the tool
///   rejects it as not instantiated, as 2.4.5 does.
/// - A lazy wrapper inside the loop (`LazilyInstantiated<Reader>` and the like): it builds one instance and calls the
///   same function, and the closer filter (`escapingReadsOfBody`) does not look at the wrapper; `Root`'s lazy `Hub` is
///   drawn. `Forwarder` cannot be built lazily: it forwards `hub` (`instantiableHasForwardedProperty`).
/// - `Reader`'s builder of `Forwarder` erased: an erased builder of a type that forwards a value takes it as the erased
///   instantiator's argument, the same call as the plain one, and erasure is drawn on the five other builders.
/// - A plain builder in a `Sendable` type: a `Sendable` type cannot hold a builder that is not `Sendable` (a Swift error,
///   not a SafeDI input). A `Sendable` builder in a plain type compiles but is not drawn: the closer filter reads labels,
///   value reads and look-ups, never a builder's `Sendable` mark, and both whole forms are drawn.
/// - The loop split across the two modules: its types refer to each other, so they share a module; `Root` in the other
///   module, or beside them, is drawn.
/// - `Optional<Reader>`, a typealias, a nested or a module-qualified name, `(any P)?`, a generic, closure or tuple type, or
///   any other spelling of the received type: `Optional<Reader>` received only if available is a macro error; every other
///   spelling is still a receive only if available that nothing declares, so it reads `nil` as the drawn `Reader?` does,
///   and the closer filter decides by the label and whether its read is a value, never by the received type.
/// - `Forwarder`'s forwarded `hub` as `Hub?` and as `any Hubbing` is drawn beside the plain `Hub`. In a wrapper
///   (`Instantiator<Hub>`): a builder forwarded under the label `hub` is one more declaration of `hub` of another type than
///   `Reader?`, as the drawn spellings are, and the fix decides by whether the function's read of the label is a value,
///   never by the forwarded declaration's type, so it reads as the drawn cases do.
/// - Forwarded as a closure or a tuple: not a type SafeDI forwards to a built type and reads apart from its label in
///   this decision; as for a wrapper, the closer's filter looks at the label only, so it cannot change the fix.
/// - Forwarded as a typealias of `Hub`, a nested name or a module-qualified name (`Feature.Hub`): the same declaration of
///   `hub` under another spelling of its type; the closer filter compares no types, so it cannot change the fix.
/// - Forwarded as another module's type: the loop's types share a module (below), and a forwarded value of a type from a
///   module beneath it is a declaration of `hub` of another type than `Reader?`, as drawn; the fix is the same.
/// - A call inside a fill: the shape holds no seam and no `generateMock: .public` type, so no fill exists in it; a fix in a
///   fill draws the seam or public mock that makes one. A seam's own root is laid out as a production root is, so the
///   closer filter is the same code there; the seam corpora judge seams' shapes.
/// - Under an in-between type: `Reader` is drawn beneath `Forwarder`, a type between `Hub` and the read; one more type
///   between only adds a step above the closer, which still calls `Reader`'s function beneath the forwarded `hub`.
/// - A type under two parents: `Reader` is drawn under `Hub` and under `Forwarder`, and `Hub` under `Root`, `Reader` and
///   `Mate`.
/// - Received rather than instantiated: `Reader`'s `hub` is received (only if available), as drawn. A builder received
///   rather than instantiated (`Forwarder` receiving `readerBuilder`) is the builder declared above `Forwarder`, so it
///   builds `Reader` above the forwarded `hub` and no closer calls `Reader`'s function beneath it: the fix's shape is
///   gone. A received closer of `Hub` is the same: the loop is then closed by the declaration above.
/// - Declaration order: drawn, as the order of `Hub`'s, `Reader`'s and `Forwarder`'s properties (`hubOrder`,
///   `readerOrder`, `forwarderOrder`), which is the order the closer and the forwarding child's builder meet; the order
///   of the type declarations in a module, and their files, cannot change a read, and each type in a file of its own or
///   all in one is drawn.
/// - A type's instantiator of itself beneath a forwarded label it reads only as `nil` (8533113's shape), where the closer
///   targets a place of its own rather than a variant of the per-type plan: not drawn by this draw, whose loops close on
///   `Hub` through `Reader` or `Mate`; it is pinned whole, with its values compared with 2.4.5's, by
///   `SafeDIToolLoopCloserNilReadTests`' two 8533113 tests (each failing on d2b465b4d's filter, which lacked that case).
/// - Forwarded as a generic type (`Box<Hub>`): one more declaration of `hub` of another type than `Reader?`; the closer
///   filter compares labels, value reads and look-ups, never types, so it reads as the drawn spellings do.
/// - `Reader`'s receive renamed (`@Received(fulfilledByDependencyNamed: "hub", ofType: …, onlyIfAvailable: true)`): a
///   rename's fulfilling property counts as a value read (`readsOfBody`, the `.alias` case), so the label is a value read
///   and the closer hands it on as the line did; the nil-only withholding the fix adds never applies to it.
/// - The other declaration of `hub` received by a type above `Reader`: a received `hub` resolves to the declaration it
///   receives, `Root`'s instantiated `hub` (drawn), so the closer's look-up finds that declaration.
/// - The other declaration of `hub` an alias (a rename declaring `hub` as another type): a statement declaring `hub` of
///   another type than `Reader?`, as the drawn forwarded and instantiated ones are; the filter never reads its type.
/// - `Root`'s `Hub` held by a `Sendable`, erased or `Sendable` erased instantiator, or a `Sendable` lazy wrapper: `Root`
///   builds the loop's entry once, above every closer; a value, a lazy wrapper and a builder are drawn, and erasure and
///   `Sendable` forms, drawn on the loop's own builders, call the same function.
/// - A builder edge of the loop by value instead (`Hub`'s of `Reader` or `Mate`, `Reader`'s or `Mate`'s closer,
///   `Forwarder`'s of `Reader`): the type is then built in its holder's body rather than through a function the closers
///   share; the fix decides what a closer hands the function it calls, and by-value edges call none; at least one
///   builder must close the loop, and each builder edge is drawn plain and erased.
/// - A lazy closer of `Mate` or `Reader`: a lazy wrapper builds one instance through the same function a builder calls,
///   and the filter does not read the wrapper.
/// - `Reader`'s received `hub` held in a wrapper (`Instantiator<Reader>?`, erased, `Sendable`): still a receive only if
///   available that nothing declares, so it reads `nil` as drawn; the filter never reads the received type.
/// - The read outside a cycle: the fix changes only what a loop's closer hands the function it calls; a read that no
///   closer reaches meets none.
/// - A closer whose target has a place of its own whose look-up finds another declaration than the closer's: pinned by
///   `SafeDIToolLoopCloserNilReadTests.generate_passesNothingToAnInstantiatorOfAnotherPlace_whenItsCloserSeesAnotherDeclarationOfTheLabelThanItsPlace`
///   (whole output and values against 2.4.5).
/// - A closer whose call names no variant (`targetVariant == nil`): this draw's loops close on variants; it is pinned by
///   `SafeDIToolLoopCloserNilReadTests`' 8533113 tests, whose closers name none.
/// - A label read both as `nil` and as a value in one function: drawn (a temporary print in `readsOfBody` showed a
///   function reading `hub` both ways in each of the re-finding seeds 1, 9 and 11), and pinned by
///   `SafeDIToolLoopCloserNilReadTests.generate_passesTheForwardedDeclarationToALoop_whenAMemberReadsItAsAValueBesideANilReceiveOfIt`.
/// - A value read propagated from a callee: from a built child, pinned by that same test; a called function's reads
///   (`.function`) are added by the same `addReads(of:)` with the same `valueReads`, so the built child settles it.
/// - A cycle argument whose source is `nil`: listed as a read that is not a value, as a construction read of `nil` is
///   (drawn); the graphs found making one (the 11106722 family) are refused by the line and by this head alike.
/// - Renaming labels and types: `valueReads` is read only for membership, and the order of reads still comes from the
///   ordered list (`readsOfBody`), so no name or order reaches the output through it.
/// - Two runs of the tool: the same; nothing the fix adds is a `Set` or `Dictionary` order that reaches output.
/// - The oracle's branches this draw's graphs never reach (`.rejected`, a failed batch compiled graph by graph, a fixture
///   that does not compile on its own, a compile check that cannot run, a warning among several graphs, the comparator's
///   compile and probe stages, and its infrastructure errors): the oracle is the template's, unchanged but for its name;
///   the shared oracle's tests judge them, in the template's `SafeDIToolGraphFuzzerTemplateDrawTests`
///   (`outcomes_reject_whenALeafSpellsARequiredReceiveOtherThanItsDeclaration`,
///   `outcomes_sayGeneratedCodeDoesNotCompile_whenTheGeneratedCodeIsBroken`,
///   `outcomes_sayGeneratedCodeDrawsWarning_whenTheGeneratedCodeDropsAnAny`, `outcomes_sayNoProbes_whenAGraphHasNoProbe`,
///   `outcomes_sayValuesWereNotJudged_whenCompileVerificationIsDisabled`) and `DifferentialValueComparatorTests`.
/// - Mocks: the shape is production's and the fix is in the production layout; a mock tree refuses a read of `nil` below
///   a declaration of another type of its label ("is hidden in chain"), as 2.4.5 does.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is its own
/// (`GraphFuzzerNilCloserOracle`): what each probe reads follows from the draw alone.
enum GraphFuzzerNilCloserDraw {
	/// "NilReadC" in ASCII.
	static let randomSeedMask: UInt64 = 0x4E696C5265616443

	/// How `Root` holds `Hub`.
	enum Form: CaseIterable, Equatable {
		case value
		case lazy
		case instantiator
	}

	/// How `Forwarder` spells the `hub` it forwards.
	enum ForwardedSpelling: CaseIterable, Equatable {
		/// `Hub`.
		case plain
		/// `Hub?`.
		case optional
		/// `any Hubbing`, a protocol `Hub` conforms to.
		case existential
	}

	/// How a type of the loop holds a builder of a type that forwards nothing.
	enum Wrapper: CaseIterable, Equatable {
		case instantiator
		case erasedInstantiator
	}

	/// One builder of the loop: the type it builds, its label, and whether it is erased.
	struct Builder: Equatable {
		let builtType: String
		let label: String
		let wrapper: Wrapper
	}

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		/// How `Root` holds `Hub`.
		let rootHubForm: Form
		/// `Hub`'s builder of `Reader`.
		let hubReaderWrapper: Wrapper
		/// `Hub`'s builder of `Mate`.
		let hubMateWrapper: Wrapper
		/// `Reader`'s builder of `Hub`, a closer.
		let readerCloserWrapper: Wrapper
		/// `Mate`'s builder of `Hub`, a closer.
		let mateCloserWrapper: Wrapper
		/// `Forwarder`'s builder of `Reader`.
		let forwarderReaderWrapper: Wrapper
		/// Whether every type of the loop is `Sendable`, and each builder its `Sendable` form.
		let isSendable: Bool
		/// The order of `Hub`'s properties: indices into [reader builder, mate builder].
		let hubOrder: [Int]
		/// The order of `Reader`'s properties: indices into [closer, builder of `Forwarder`, receive of `hub`].
		let readerOrder: [Int]
		/// The order of `Forwarder`'s properties: indices into [forwarded `hub`, builder of `Reader`].
		let forwarderOrder: [Int]
		/// Whether the loop's types are declared in the feature module, rather than in the app module beside `Root`.
		let loopInFeatureModule: Bool
		/// Whether each type of the loop is in a file of its own, rather than all in one file.
		let declaresEachTypeInItsOwnFile: Bool
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration
		/// How `Forwarder` spells the `hub` it forwards.
		let forwardedSpelling: ForwardedSpelling

		/// What starts the name of each of the graph's types.
		var typePrefix: String {
			"S\(seed)_"
		}

		/// Whether `Reader` declares its closer before its builder of `Forwarder`.
		var readerDeclaresCloserFirst: Bool {
			readerOrder.firstIndex(of: 0) ?? 0 < readerOrder.firstIndex(of: 1) ?? 0
		}

		/// The loop's builders that forward nothing, each drawn plain or erased.
		var builders: [Builder] {
			[
				Builder(builtType: "Reader", label: "reader", wrapper: hubReaderWrapper),
				Builder(builtType: "Mate", label: "mate", wrapper: hubMateWrapper),
				Builder(builtType: "Hub", label: "hub", wrapper: readerCloserWrapper),
				Builder(builtType: "Hub", label: "hub", wrapper: mateCloserWrapper),
				Builder(builtType: "Reader", label: "reader", wrapper: forwarderReaderWrapper),
			]
		}

		/// Whether this is the shape of the fix: `Hub` and `Forwarder` build `Reader` through different wrappers (one plain,
		/// one erased). Every seed of the floor the line refuses is of this shape
		/// (`draw_drawsTheFixsShape_inEverySeedTheLineRefuses`).
		var isTheFixShape: Bool {
			hubReaderWrapper != forwarderReaderWrapper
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
		return Draw(
			seed: seed,
			rootHubForm: random.element(of: Form.allCases),
			hubReaderWrapper: random.element(of: Wrapper.allCases),
			hubMateWrapper: random.element(of: Wrapper.allCases),
			readerCloserWrapper: random.element(of: Wrapper.allCases),
			mateCloserWrapper: random.element(of: Wrapper.allCases),
			forwarderReaderWrapper: random.element(of: Wrapper.allCases),
			isSendable: random.integer(in: 0...2) == 0,
			hubOrder: order(of: 2),
			readerOrder: order(of: 3),
			forwarderOrder: order(of: 2),
			loopInFeatureModule: random.percentChance(75),
			declaresEachTypeInItsOwnFile: random.percentChance(40),
			integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
			// Drawn last, so that every other field of a seed is drawn as before it.
			forwardedSpelling: random.percentChance(50) ? .plain : random.element(of: [.optional, .existential]),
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
				return Member(attribute: "@Instantiated", label: "\(builder.label)Builder", type: (draw.isSendable ? "SendableInstantiator" : "Instantiator") + "<\(builtType)>")
			case .erasedInstantiator:
				if !erasedTypes.contains(builder.builtType) {
					erasedTypes.append(builder.builtType)
				}
				return Member(attribute: "@Instantiated(fulfilledByType: \"\(builtType)\", erasedToConcreteExistential: true)", label: "any\(builder.builtType)Builder", type: (draw.isSendable ? "SendableErasedInstantiator" : "ErasedInstantiator") + "<(), \(prefix)Any\(builder.builtType)>")
			}
		}
		let builders = draw.builders.map(member)
		let hubMembers = [builders[0], builders[1]]
		let readerMembers = [
			builders[2],
			Member(attribute: "@Instantiated", label: "forwarderBuilder", type: (draw.isSendable ? "SendableInstantiator" : "Instantiator") + "<\(prefix)Forwarder>"),
			Member(attribute: "@Received(onlyIfAvailable: true)", label: "hub", type: "\(prefix)Reader?"),
		]
		let forwardedType = switch draw.forwardedSpelling {
		case .plain:
			"\(prefix)Hub"
		case .optional:
			"\(prefix)Hub?"
		case .existential:
			"any \(prefix)Hubbing"
		}
		let forwarderMembers = [
			Member(attribute: "@Forwarded", label: "hub", type: forwardedType),
			builders[4],
		]
		var loopTypes = [
			("Hub", declaration(of: "Hub", prefix: prefix, members: draw.hubOrder.map { hubMembers[$0] }, conformances: sendable + (draw.forwardedSpelling == .existential ? ", \(prefix)Hubbing" : ""))),
			("Mate", declaration(of: "Mate", prefix: prefix, members: [builders[3]], conformances: sendable)),
			("Reader", declaration(of: "Reader", prefix: prefix, members: draw.readerOrder.map { readerMembers[$0] }, conformances: sendable)),
			("Forwarder", declaration(of: "Forwarder", prefix: prefix, members: draw.forwarderOrder.map { forwarderMembers[$0] }, conformances: sendable)),
		]
		if draw.forwardedSpelling == .existential {
			loopTypes.append(("Hubbing", "public protocol \(prefix)Hubbing: AnyObject\(sendable) {}\n"))
		}
		for type in erasedTypes {
			loopTypes.append(("Any\(type)", "public final class \(prefix)Any\(type)\(draw.isSendable ? ": Sendable" : "") {\n    public init(_ value: \(prefix)\(type)) {\n        self.value = value\n    }\n\n    public let value: \(prefix)\(type)\n}\n"))
		}
		var loopFiles = [String: String]()
		if draw.declaresEachTypeInItsOwnFile {
			for (name, source) in loopTypes {
				loopFiles["\(name).swift"] = "import SafeDI\n\n" + source
			}
		} else {
			loopFiles["Loop.swift"] = "import SafeDI\n\n" + loopTypes.map(\.1).joined(separator: "\n")
		}
		let rootMember = switch draw.rootHubForm {
		case .value:
			Member(attribute: "@Instantiated", label: "hub", type: "\(prefix)Hub")
		case .lazy:
			Member(attribute: "@Instantiated", label: "lazyHub", type: "LazilyInstantiated<\(prefix)Hub>")
		case .instantiator:
			Member(attribute: "@Instantiated", label: "hubBuilder", type: "Instantiator<\(prefix)Hub>")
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

	/// The probe of `draw`'s graph: `hub` of a `Reader` reached five ways from `Root`'s `Hub`, an `n` for each `nil` and a
	/// `v` for each value, then an `f` where `Forwarder`'s `hub` is the `Hub` it was handed, an `o` otherwise.
	static func probePaths(of draw: Draw) -> [ProbePath] {
		let prefix = draw.typePrefix
		func built(_ holder: String, by wrapper: Wrapper, of type: String, label: String) -> String {
			switch wrapper {
			case .instantiator:
				"\(holder).\(label)Builder.instantiate()"
			case .erasedInstantiator:
				"\(holder).any\(type)Builder.instantiate().value"
			}
		}
		let hub = switch draw.rootHubForm {
		case .value:
			"root.hub"
		case .lazy:
			"root.lazyHub.instance"
		case .instantiator:
			"root.hubBuilder.instantiate()"
		}
		func reader(of hub: String) -> String {
			built(hub, by: draw.hubReaderWrapper, of: "Reader", label: "reader")
		}
		let statements = [
			"let root = \(prefix)Root()",
			"let hub = \(hub)",
			"let reader = \(reader(of: "hub"))",
			// Another `Hub` than `Root`'s, so that `Forwarder`'s read of the one it is handed is told apart: a `Forwarder` handed
			// `Root`'s `hub` instead reads `o`, which `outcomes_readOtherValues_whenTheForwarderIsHandedAnotherHub` shows.
			"let forwarded = \(built("reader", by: draw.readerCloserWrapper, of: "Hub", label: "hub"))",
			"let forwarder = reader.forwarderBuilder.instantiate(forwarded)",
			"let readerBelowForwarder = \(built("forwarder", by: draw.forwarderReaderWrapper, of: "Reader", label: "reader"))",
			"let readerClosedByReader = \(reader(of: "forwarded"))",
			"let mate = \(built("hub", by: draw.hubMateWrapper, of: "Mate", label: "mate"))",
			"let readerClosedByMate = \(reader(of: built("mate", by: draw.mateCloserWrapper, of: "Hub", label: "hub")))",
			"let readerClosedBelowForwarder = \(reader(of: built("readerBelowForwarder", by: draw.readerCloserWrapper, of: "Hub", label: "hub")))",
			"let reads = [reader, readerBelowForwarder, readerClosedByReader, readerClosedByMate, readerClosedBelowForwarder].map { $0.hub == nil ? \"n\" : \"v\" }.joined()",
			"return reads + (forwarder.hub === forwarded ? \"f\" : \"o\")",
		]
		return [ProbePath(
			name: "Root reader hub",
			expression: "{ () -> String in " + statements.joined(separator: "; ") + " }()",
			expected: "nnnnnf",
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

/// The judge of a graph of `GraphFuzzerNilCloserDraw`, built from the shared oracles alone. The tool generates each module
/// as Bazel does (`.moduleInfo`); the shared compile check (`verifyModulesCompile`) compiles each module with its
/// generated code, with `-package-name`, `ExistentialAny` enabled and the verifier's warning filter, so that generated
/// code that does not compile, or draws a warning its fixture does not, fails the graph
/// (`outcomes_sayGeneratedCodeDoesNotCompile_whenTheGeneratedCodeIsBroken` and
/// `outcomes_sayGeneratedCodeDrawsWarning_whenTheGeneratedCodeDropsAnAny` show each); and the shared value comparator
/// (`DifferentialValueOracle.compare(graphs:)`) runs every probe of every graph that compiled in one batch, each a pair of
/// the probe and the `String` the draw says it reads, so that a batch costs one compile of each module and one link.
@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
enum GraphFuzzerNilCloserOracle {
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
	static func isAccepted(_ draw: GraphFuzzerNilCloserDraw.Draw) async throws -> Bool {
		try await generation(of: Graph(name: "nil closer seed \(draw.seed)", modules: GraphFuzzerNilCloserDraw.modules(of: draw), integration: draw.integration, probePaths: [])).isAccepted
	}

	/// One graph to judge: its name, its modules, and its probes with what each reads.
	struct Graph {
		let name: String
		let modules: [ModuleFixture]
		var integration: MultiModuleIntegration = .moduleInfo
		let probePaths: [GraphFuzzerNilCloserDraw.ProbePath]
	}

	/// Judges each of `draws`' graphs, in the order of `draws`, by the probes `probePaths` gives. Where compile
	/// verification is disabled, a graph the tool accepts is `.valuesNotJudged`.
	/// - Parameters:
	///   - probePaths: The probes of a draw, by default the draw's own; the check that the value comparison can fail
	///     passes probes that expect what no graph reads.
	///   - editingGeneratedCode: An edit of each generated file before anything compiles it, by default none; the checks
	///     that the compile can fail pass one that breaks the code or adds a warning.
	static func outcomes(
		of draws: [GraphFuzzerNilCloserDraw.Draw],
		probePaths: (GraphFuzzerNilCloserDraw.Draw) -> [GraphFuzzerNilCloserDraw.ProbePath] = GraphFuzzerNilCloserDraw.probePaths(of:),
		editingGeneratedCode: @escaping @Sendable (String) -> String = { $0 },
	) async throws -> [Outcome] {
		try await outcomes(of: draws.map { Graph(name: "nil closer seed \($0.seed)", modules: GraphFuzzerNilCloserDraw.modules(of: $0), integration: $0.integration, probePaths: probePaths($0)) }, editingGeneratedCode: editingGeneratedCode)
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
		let directory = TestTemporaryDirectory.root.appendingPathComponent("nil-closer-draw-\(UUID().uuidString)")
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
	private static func outcome(of result: Result<DifferentialValueComparison, DifferentialValueOracleError>, probePaths: [GraphFuzzerNilCloserDraw.ProbePath]) throws -> Outcome {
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
