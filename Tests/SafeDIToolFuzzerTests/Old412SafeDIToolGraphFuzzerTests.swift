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

/// Random dependency graphs, run through SafeDITool and the compiler. See "Graph fuzzer" in CLAUDE.md.
struct Old412SafeDIToolGraphFuzzerTests {
	// MARK: Smoke batch

	/// Seed 454's runs, with one renamed outcome: the graph's own generated code, one file of which `edit` changes (`nil`
	/// when `edit` finds nothing to change, or the tool rejects the graph).
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static func seed454Runs(withRenamedCodeEditedBy edit: ([String: String]) -> (fileName: String, code: String)?) async throws -> GraphFuzzerToolRuns? {
		let runs = try await GraphFuzzerOracle.toolRuns(of: GraphFuzzerGenerator.fixture(forSeed: 454, features: [.generateDependencyTree]), renamings: [])
		guard case let .accepted(generatedFiles, warnings) = runs.firstOutcome, let (fileName, editedCode) = edit(generatedFiles) else { return nil }
		var renamedFiles = generatedFiles
		renamedFiles[fileName] = editedCode
		return GraphFuzzerToolRuns(
			fixture: runs.fixture,
			firstOutcome: runs.firstOutcome,
			secondOutcome: runs.secondOutcome,
			renamedOutcomes: [(movingTypeNames, .accepted(generatedFiles: renamedFiles, warnings: warnings))],
			inlineOutcome: runs.inlineOutcome,
			visibleOutcome: runs.visibleOutcome,
		)
	}

	/// The first generated file, by name, with a one-line `let` statement swapped with the one-line statement after it at
	/// its indentation that reads the value it declares, and that file's name; or `nil` when no file has such a pair.
	private static func codeReadingValueBeforeItsDeclaration(in generatedFiles: [String: String]) -> (fileName: String, code: String)? {
		for (fileName, code) in generatedFiles.sorted(by: { $0.key < $1.key }) {
			var lines = code.components(separatedBy: "\n")
			for index in lines.indices.dropLast() {
				let line = lines[index]
				let next = lines[index + 1]
				let indentation = line.prefix { $0 == " " }
				let statement = line.dropFirst(indentation.count)
				let name = statement.dropFirst("let ".count).prefix { $0.isLetter || $0.isNumber || $0 == "_" }
				func isIdentifierCharacter(_ character: Character) -> Bool {
					character.isLetter || character.isNumber || character == "_"
				}
				guard statement.hasPrefix("let "), !name.isEmpty, statement.contains(" = "),
				      next.prefix(while: { $0 == " " }) == indentation,
				      next.split(whereSeparator: { !isIdentifierCharacter($0) }).contains(name),
				      [line, next].allSatisfy({ $0.filter { "({[".contains($0) }.count == $0.filter { ")}]".contains($0) }.count })
				else { continue }
				lines.swapAt(index, index + 1)
				return (fileName, lines.joined(separator: "\n"))
			}
		}
		return nil
	}

	/// Seed 163's readable initializer, an excerpt of its generated `HoleSeam` file.
	private static let builderOrderCode = """
	    public convenience init(s163_HoleGadgetServiceBuilder: @escaping () -> any S163_HoleGadgetService, s163_HoleHandedBuilder: @escaping () -> S163_HoleHanded, s163_HoleServiceBuilder: @escaping () -> any S163_HoleService, s163_HoleTicketImpl_S163_HoleTicketServiceBuilder: @escaping ErasedInstantiator<Int, any S163_HoleTicketService>.Builder) {
	        self.init(__safeDI_s163_HoleGadgetServiceBuilder: .init(__safeDI_noScope: s163_HoleGadgetServiceBuilder), __safeDI_s163_HoleHandedBuilder: .init(__safeDI_noScope: s163_HoleHandedBuilder))
	    }

	"""

	/// Seed 163's call of `HoleSeam` from its kept outer seam `HoleOuter`, whose builder structs span several lines.
	private static let multiLineBuildersCode = """
	            return S163_HoleSeam(__safeDI_s163_HoleGadgetServiceBuilder: .init(
	                holeGadgetOwner: { __safeDI_holeGadgetOwnerValues in
	                    .init(holeGadget: { __safeDI_holeGadgetValues in __safeDI_s163_HoleGadgetServiceBuilder(.holeSeam(.holeGadgetOwner(__safeDI_holeGadgetOwnerValues, .holeGadget(__safeDI_holeGadgetValues)))) })
	                }
	            ), __safeDI_s163_HoleHandedBuilder: .init(
	                holeHandedHolder: { __safeDI_holeHandedHolderValues in
	                    .init(holeHandedBuilder: { __safeDI_holeHandedBuilderValues in { forwarded in __safeDI_s163_HoleHandedBuilder(.holeSeam(.holeHandedHolder(__safeDI_holeHandedHolderValues, .holeHandedBuilder(__safeDI_holeHandedBuilderValues, forwarded)))) } })
	                },
	                holeHandedErased: { __safeDI_holeHandedErasedValues in { forwarded in __safeDI_s163_HoleHandedBuilder(.holeSeam(.holeHandedErased(__safeDI_holeHandedErasedValues, forwarded))) } },
	                holeHandedValue: { __safeDI_holeHandedValueValues in __safeDI_s163_HoleHandedBuilder(.holeSeam(.holeHandedValue(__safeDI_holeHandedValueValues))) },
	                holeHandedLater: { __safeDI_holeHandedLaterValues in { _ in __safeDI_s163_HoleHandedBuilder(.holeSeam(.holeHandedLater(__safeDI_holeHandedLaterValues))) } }
	            ), __safeDI_s163_HoleServiceBuilder: .init(holeService: { __safeDI_holeServiceValues in __safeDI_s163_HoleServiceBuilder(.holeSeam(.holeService(__safeDI_holeServiceValues))) }, holeServiceLazy: { __safeDI_holeServiceLazyValues in __safeDI_s163_HoleServiceBuilder(.holeSeam(.holeServiceLazy(__safeDI_holeServiceLazyValues))) }), __safeDI_s163_HoleTicketImpl_S163_HoleTicketServiceBuilder: .init(
	                holeTicketBuilder: { __safeDI_holeTicketBuilderValues in { forwarded in __safeDI_s163_HoleTicketImpl_S163_HoleTicketServiceBuilder(.holeSeam(.holeTicketBuilder(__safeDI_holeTicketBuilderValues, forwarded))) } },
	                holeTicketHolder: { __safeDI_holeTicketHolderValues in
	                    .init(holeTicketOther: { __safeDI_holeTicketOtherValues in { forwarded in __safeDI_s163_HoleTicketImpl_S163_HoleTicketServiceBuilder(.holeSeam(.holeTicketHolder(__safeDI_holeTicketHolderValues, .holeTicketOther(__safeDI_holeTicketOtherValues, forwarded)))) } })
	                }
	            ))

	"""

	/// `multiLineBuildersCode` with its builders in the order the move of type names gives them.
	private static let multiLineBuildersReorderedCode = """
	            return S163_HoleSeam(__safeDI_s163_HoleGadgetServiceBuilder: .init(
	                holeGadgetOwner: { __safeDI_holeGadgetOwnerValues in
	                    .init(holeGadget: { __safeDI_holeGadgetValues in __safeDI_s163_HoleGadgetServiceBuilder(.holeSeam(.holeGadgetOwner(__safeDI_holeGadgetOwnerValues, .holeGadget(__safeDI_holeGadgetValues)))) })
	                }
	            ), __safeDI_s163_HoleTicketImpl_S163_HoleTicketServiceBuilder: .init(
	                holeTicketBuilder: { __safeDI_holeTicketBuilderValues in { forwarded in __safeDI_s163_HoleTicketImpl_S163_HoleTicketServiceBuilder(.holeSeam(.holeTicketBuilder(__safeDI_holeTicketBuilderValues, forwarded))) } },
	                holeTicketHolder: { __safeDI_holeTicketHolderValues in
	                    .init(holeTicketOther: { __safeDI_holeTicketOtherValues in { forwarded in __safeDI_s163_HoleTicketImpl_S163_HoleTicketServiceBuilder(.holeSeam(.holeTicketHolder(__safeDI_holeTicketHolderValues, .holeTicketOther(__safeDI_holeTicketOtherValues, forwarded)))) } })
	                }
	            ), __safeDI_s163_HoleHandedBuilder: .init(
	                holeHandedHolder: { __safeDI_holeHandedHolderValues in
	                    .init(holeHandedBuilder: { __safeDI_holeHandedBuilderValues in { forwarded in __safeDI_s163_HoleHandedBuilder(.holeSeam(.holeHandedHolder(__safeDI_holeHandedHolderValues, .holeHandedBuilder(__safeDI_holeHandedBuilderValues, forwarded)))) } })
	                },
	                holeHandedErased: { __safeDI_holeHandedErasedValues in { forwarded in __safeDI_s163_HoleHandedBuilder(.holeSeam(.holeHandedErased(__safeDI_holeHandedErasedValues, forwarded))) } },
	                holeHandedValue: { __safeDI_holeHandedValueValues in __safeDI_s163_HoleHandedBuilder(.holeSeam(.holeHandedValue(__safeDI_holeHandedValueValues))) },
	                holeHandedLater: { __safeDI_holeHandedLaterValues in { _ in __safeDI_s163_HoleHandedBuilder(.holeSeam(.holeHandedLater(__safeDI_holeHandedLaterValues))) } }
	            ), __safeDI_s163_HoleServiceBuilder: .init(holeService: { __safeDI_holeServiceValues in __safeDI_s163_HoleServiceBuilder(.holeSeam(.holeService(__safeDI_holeServiceValues))) }, holeServiceLazy: { __safeDI_holeServiceLazyValues in __safeDI_s163_HoleServiceBuilder(.holeSeam(.holeServiceLazy(__safeDI_holeServiceLazyValues))) }))

	"""

	/// `builderOrderCode` with its builders in another order, as a renaming that reorders their labels gives it.
	private static let builderOrderReorderedCode = """
	    public convenience init(s163_HoleHandedBuilder: @escaping () -> S163_HoleHanded, s163_HoleTicketImpl_S163_HoleTicketServiceBuilder: @escaping ErasedInstantiator<Int, any S163_HoleTicketService>.Builder, s163_HoleGadgetServiceBuilder: @escaping () -> any S163_HoleGadgetService, s163_HoleServiceBuilder: @escaping () -> any S163_HoleService) {
	        self.init(__safeDI_s163_HoleHandedBuilder: .init(__safeDI_noScope: s163_HoleHandedBuilder), __safeDI_s163_HoleGadgetServiceBuilder: .init(__safeDI_noScope: s163_HoleGadgetServiceBuilder))
	    }

	"""

	private static let reversingLabels = GraphFuzzerRenaming(reversesTypeNames: false, reversesLabels: true, reversesFileNames: false, movesTypeNamesAcrossWrapperNames: false)
	private static let movingTypeNames = GraphFuzzerRenaming(reversesTypeNames: false, reversesLabels: false, reversesFileNames: false, movesTypeNamesAcrossWrapperNames: true)

	private static let reversingFileNames = GraphFuzzerRenaming(reversesTypeNames: false, reversesLabels: false, reversesFileNames: true)

	/// The differences of a seam's dependency tree file whose code is `code` in one outcome and `otherCode` in the other.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static func treeDifferences(code: String, otherCode: String, renaming: GraphFuzzerRenaming) -> [GraphFuzzerOutcomeDifference] {
		GraphFuzzerToolOutcome.differences(
			between: .accepted(generatedFiles: ["FuzzFeature/S1_HoleSeam+SafeDI.swift": code], warnings: []),
			and: .accepted(generatedFiles: ["FuzzFeature/S1_HoleSeam+SafeDI.swift": otherCode], warnings: []),
			renaming: renaming,
		)
	}

	private static func renamedGraphFailure(seed: UInt64, aspect: GraphFuzzerOutcomeDifference.Aspect) -> GraphFuzzerFailure {
		GraphFuzzerFailure(seed: seed, kind: .renamedGraphDiffers, details: "Moving its type names across wrapper names changes \(aspect.rawValue), in FuzzFeature/S\(seed)_HoleSeam+SafeDI.swift.\nThis graph:\n…", renamedGraphDifference: aspect)
	}

	private static func acceptedResult(seed: UInt64, failingWith failures: [GraphFuzzerFailure]) -> GraphFuzzerResult {
		GraphFuzzerResult(
			fixture: GraphFuzzerFixture(seed: seed, swiftFileContent: []),
			outcome: .accepted(generatedFiles: [:], warnings: []),
			failure: failures.first,
			laterFailures: Array(failures.dropFirst()),
			renamedGraphFailures: failures,
		)
	}

	/// A file of `module` declaring `S7_<name>` with `arguments`, whose property `label: type` has `attribute`, written as
	/// the fuzzer writes a type; `initializerModifier` spells its initializer's access, `nil` for none.
	private static func chainFile(module: GraphFuzzerModule, name: String, arguments: String, label: String, type: String, attribute: String = "@Instantiated", initializerModifier: String? = "public") -> String {
		let header = ([GraphFuzzerModule.marker + module.name] + module.dependencies.map { "import \($0.name)" }).joined(separator: "\n") + "\n\n"
		let attributeArguments = arguments.isEmpty ? "" : "(\(arguments))"
		let initializer = "\(initializerModifier.map { $0 + " " } ?? "")init(\(label): \(type)) {\n\t\tself.\(label) = \(label)\n\t}"
		return header + "@Instantiable\(attributeArguments)\npublic final class S7_\(name): Instantiable {\n\t\(initializer)\n\n\t\(attribute) let \(label): \(type)\n}\n"
	}

	/// The chain `GraphFuzzerSeamDependencyDraw.chainPercent` draws, beneath `S7_Screen` of the seam's module, declared with
	/// `screenArguments`: `S7_ChainLink` and `S7_ChainBase`, seams unless `chainIsPublicMocks` makes each a public mock with
	/// an `internal` initializer, as the public mock corpus draws them, and `S7_ChainLeaf`, each in the module beneath the
	/// one above, where the leaf receives `S7_ChainToken` only if available. `S7_Screen` instantiates `S7_ChainLink`, or with
	/// `screenReceivesBase` receives `S7_ChainBase`. `callerArguments`, when given, declares `S7_Caller` in the
	/// same-package caller's module, which instantiates `S7_Screen`.
	private static func chainFixture(screenArguments: String, screenReceivesBase: Bool = false, chainIsPublicMocks: Bool = false, callerArguments: String? = nil) -> GraphFuzzerFixture {
		let chainArguments = chainIsPublicMocks ? "generateMock: .public" : "generateDependencyTree: true"
		let chainInitializerModifier: String? = chainIsPublicMocks ? nil : "public"
		var files = [
			chainFile(module: .seamDependencyLeaf, name: "ChainLeaf", arguments: "", label: "chainToken", type: "S7_ChainToken?", attribute: "@Received(onlyIfAvailable: true)")
				+ "\npublic final class S7_ChainToken: Sendable {\n\tpublic init() {}\n}\n",
			chainFile(module: .seamDependencyBase, name: "ChainBase", arguments: chainArguments, label: "chainLeaf", type: "S7_ChainLeaf", initializerModifier: chainInitializerModifier),
			chainFile(module: .seamDependency, name: "ChainLink", arguments: chainArguments, label: "chainBase", type: "S7_ChainBase", initializerModifier: chainInitializerModifier),
			screenReceivesBase
				? chainFile(module: .seamModule, name: "Screen", arguments: screenArguments, label: "chainBase", type: "S7_ChainBase", attribute: "@Received")
				: chainFile(module: .seamModule, name: "Screen", arguments: screenArguments, label: "chainLink", type: "S7_ChainLink"),
		]
		if let callerArguments {
			files.append(chainFile(module: .samePackageCaller, name: "Caller", arguments: callerArguments, label: "screen", type: "S7_Screen"))
		}
		return GraphFuzzerFixture(seed: 7, swiftFileContent: files)
	}

	/// What each module of the chain lists under the module-info flow when no mock reaches beneath what it imports.
	private static let chainModulesImported: [GraphFuzzerModule: [GraphFuzzerModule]] = [
		.seamDependencyLeaf: [],
		.seamDependencyBase: [.seamDependencyLeaf],
		.seamDependency: [.seamDependencyBase],
		.seamModule: [.seamDependency],
	]

	/// `chainFixture`'s chain beneath a seam, `S7_Screen`, with `S7_Caller` in the same-package caller's module and
	/// `S7_OtherCaller` in the other package's, each instantiating `S7_Screen`, and, when `drawRootName` names one,
	/// `S7_<drawRootName>`, a root of a draw beneath the seam's module, declared in `drawRootModule`.
	private static func chainFixtureWithBothCallers(drawRootName: String?, drawRootModule: GraphFuzzerModule = .samePackageCaller) -> GraphFuzzerFixture {
		var files = chainFixture(screenArguments: "generateDependencyTree: true", callerArguments: "").swiftFileContent
		files.append(chainFile(module: .otherPackageCaller, name: "OtherCaller", arguments: "", label: "screen", type: "S7_Screen"))
		if let drawRootName {
			files.append(chainFile(module: drawRootModule, name: drawRootName, arguments: "isRoot: true", label: "screen", type: "S7_Screen"))
		}
		return GraphFuzzerFixture(seed: 7, swiftFileContent: files)
	}

	/// What each module of `chainFixtureWithBothCallers` lists when it lists every module beneath it.
	private static let chainModulesBeneath: [GraphFuzzerModule: [GraphFuzzerModule]] = [
		.seamDependencyLeaf: [],
		.seamDependencyBase: [.seamDependencyLeaf],
		.seamDependency: [.seamDependencyLeaf, .seamDependencyBase],
		.seamModule: [.seamDependencyLeaf, .seamDependencyBase, .seamDependency],
		.samePackageCaller: [.seamDependencyLeaf, .seamDependencyBase, .seamDependency, .seamModule],
		.otherPackageCaller: [.seamDependencyLeaf, .seamDependencyBase, .seamDependency, .seamModule],
	]

	/// A function a module declares once at file scope, as generated code writes one for a library's level.
	private static let functionDeclaredOnce = "nonisolated func __safeDI_level_S31_Nest_1() -> S31_Nest {\n    .init()\n}"

	/// The runs of seam smoke seed 31's graph, split across modules with every package name given, with `moduleInfoOutcome`
	/// as Bazel runs the tool and `pluginOutcome` as the SwiftPM plugin runs it.
	private static func integrationRuns(moduleInfoOutcome: GraphFuzzerToolOutcome, pluginOutcome: GraphFuzzerToolOutcome?) -> GraphFuzzerToolRuns {
		GraphFuzzerToolRuns(fixture: GraphFuzzerGenerator.fixture(forSeed: 31, features: [.generateDependencyTree]), firstOutcome: moduleInfoOutcome, secondOutcome: moduleInfoOutcome, pluginOutcome: pluginOutcome)
	}

	/// A root's generated file in the module of a split graph that calls a seam: its import and `rootExtension`.
	private static let rootInitializer = "import FuzzFeature\n\n\(rootExtension)\n"

	/// The extension declaring that root's generated initializer.
	private static let rootExtension = """
	extension S31_Root {
	    public convenience init() {
	        let token = S31_Secret()
	        let authToken: S31_Secret = token
	        func __safeDI_screen() -> S31_Screen {
	            _ = S31_Screen.__safeDI_S31_Screen_0123456789ABCDEF.self
	            return S31_Screen(__safeDI_token: token)
	        }
	        let screen: S31_Screen = __safeDI_screen()
	        self.init(authToken: authToken, screen: screen)
	    }
	}
	"""

	/// An error at the root of that module.
	private static let rootError = "/x/<fixture-directory>/shop/Sources/FuzzApp/S31_Root.swift:1:1: error: e"

	// MARK: Read twin

	/// The seam corpus's or the public mock corpus's graphs that draw a value of a type no declaration SafeDI reads
	/// declares (`unreadParameterType`), or those that do not.
	private static func corpusFixtures(drawingUnreadValue: Bool) -> [GraphFuzzerFixture] {
		let seamFixtures = (0..<UInt64(seamCorpusSeedCount)).map { GraphFuzzerGenerator.fixture(forSeed: $0, features: [.generateDependencyTree]) }
			.filter { GraphFuzzerFeature.seamDrawFeatures(of: $0).contains(.unreadParameterType) == drawingUnreadValue }
		let publicMockFixtures = (0..<UInt64(publicMockCorpusSeedCount)).map { GraphFuzzerGenerator.fixture(forSeed: $0, features: [.generateMockPublic]) }
			.filter { GraphFuzzerPublicMockDraw.drawFeatures(of: $0).contains(.unreadParameterType) == drawingUnreadValue }
		return seamFixtures + publicMockFixtures
	}

	/// The first seam corpus graph whose seam's module receives a `StaticString`, and no other type no declaration SafeDI
	/// reads declares, that a host in its callers' module forwards.
	private static func readTwinFixture() throws -> GraphFuzzerFixture {
		try #require((0..<UInt64(seamCorpusSeedCount)).lazy.map { GraphFuzzerGenerator.fixture(forSeed: $0, features: [.generateDependencyTree]) }.first { fixture in
			let drawFeatures = GraphFuzzerFeature.seamDrawFeatures(of: fixture)
			return drawFeatures.contains(.unreadParameterType) && drawFeatures.contains(.unreadAcrossModules)
				&& fixture.description.contains("StaticString") && !fixture.description.contains("CustomStringConvertible") && !fixture.description.contains("Unicode")
		})
	}

	/// The runs of `fixture` with `outcome` and `pluginOutcome` as the two flows gave them, and its read twin's, with the
	/// twin's rename undone.
	private static func readTwinRuns(
		of fixture: GraphFuzzerFixture,
		outcome: GraphFuzzerToolOutcome,
		readTwinOutcome: GraphFuzzerToolOutcome,
		pluginOutcome: GraphFuzzerToolOutcome? = nil,
		readTwinPluginOutcome: GraphFuzzerToolOutcome? = nil,
	) -> GraphFuzzerToolRuns {
		GraphFuzzerToolRuns(fixture: fixture, firstOutcome: outcome, secondOutcome: outcome, pluginOutcome: pluginOutcome, readTwinOutcome: readTwinOutcome, readTwinPluginOutcome: readTwinPluginOutcome)
	}

	/// Generated files of `fixture`'s modules: the seam's initializer on `tier`, which takes the `StaticString`, in
	/// FuzzFeature, and a public initializer that takes it in FuzzApp, each below the comment naming the given types, one
	/// or two, when there are any.
	private static func readTwinFiles(of fixture: GraphFuzzerFixture, tier: String = "public", featureCommentNames: [String]?, appCommentNames: [String]? = nil) -> [String: String] {
		let prefix = fixture.typeNamePrefix
		func comment(naming names: [String]?) -> String {
			guard let names else { return "" }
			let quotedNames = names.map { "`\($0)`" }
			return quotedNames.count == 1
				? "    // SafeDI counts \(quotedNames[0]) as `public`: no module it reads declares it narrower. If \(quotedNames[0]) is `package` in a first-party module, run SafeDI on that module and list it among this module’s SafeDI dependencies.\n"
				: "    // SafeDI counts \(quotedNames.joined(separator: " and ")) as `public`: no module it reads declares them narrower. If one is `package` in a first-party module, run SafeDI on that module and list it among this module’s SafeDI dependencies.\n"
		}
		return [
			"FuzzFeature/\(prefix)UnreadSeam+SafeDI.swift": "extension \(prefix)UnreadSeam {\n\(comment(naming: featureCommentNames))    \(tier) convenience init(unreadValue: StaticString) {\n        self.init(unreadChild: \(prefix)UnreadChild(unreadValue: unreadValue))\n    }\n}\n",
			"FuzzApp/\(prefix)UnreadOuter+SafeDI.swift": "extension \(prefix)UnreadOuter {\n\(comment(naming: appCommentNames))    public convenience init(unreadValue: StaticString) {\n        self.init(unreadSeam: \(prefix)UnreadSeam(unreadValue: unreadValue))\n    }\n}\n",
		]
	}

	/// A seam's generated file whose plain enum holds `cases`, each `case <name>(<name>_Values)`, and whose initializer
	/// takes `builderLabel` over it, as a module that does not set `generatePlainDependencyTreeInitializers` generates it:
	/// only the initializer generated code calls, with its labels prefixed.
	private static func holeSeamFile(builderLabel: String, cases: [String]) -> String {
		"""
		extension S8_Feature {
		    @frozen public enum SafeDIScope_S8_Service {
		\(cases.map { "        case \($0)(\($0)_Values)\n\n        public struct \($0)_Values {\n            public let analytics: S8_Analytics\n        }" }.joined(separator: "\n\n"))
		    }

		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
		    public init(__safeDI_\(builderLabel): @escaping (SafeDIScope_S8_Service) -> any S8_Service) {
		        let service: any S8_Service = __safeDI_\(builderLabel)(.\(cases[0])(SafeDIScope_S8_Service.\(cases[0])_Values(analytics: S8_Analytics())))
		        self.init(service: service)
		    }
		}

		"""
	}

	/// The runs of a graph split across modules whose `S1_ProofBadge`, in the seam's tree, receives `proofTheme` only
	/// if available, with the inline build of the caller in another package passing it `argument`.
	private static func omittedValueRuns(seamOutcome: GraphFuzzerToolOutcome, inlinePassing argument: String) -> GraphFuzzerToolRuns {
		let fixture = GraphFuzzerFixture(seed: 1, swiftFileContent: [
			"// module: FuzzFeature\n\n@Instantiable\npublic final class S1_ProofBadge: Instantiable {\n\tpackage init(proofTheme: S1_ProofTheme?) {\n\t\tself.proofTheme = proofTheme\n\t}\n\n\t@Received(onlyIfAvailable: true) let proofTheme: S1_ProofTheme?\n}\n",
		])
		let inline = GraphFuzzerToolOutcome.accepted(generatedFiles: [
			"FuzzOther/S1_ProofOtherRoot+SafeDI.swift": "extension S1_ProofOtherRoot {\n    public convenience init() {\n        let proofBadge = S1_ProofBadge(proofTheme: \(argument))\n        self.init(proofSeam: S1_ProofSeam(proofBadge: proofBadge))\n    }\n}\n",
		], warnings: [])
		return GraphFuzzerToolRuns(fixture: fixture, firstOutcome: seamOutcome, secondOutcome: seamOutcome, inlineOutcome: inline)
	}

	/// A seam's tiers and a call of its public tier from a caller in another package.
	private static let omittingCall = [
		"FuzzFeature/S1_ProofSeam+SafeDI.swift": "extension S1_ProofSeam {\n    public convenience init() {\n        self.init(__safeDI_proofTheme: nil)\n    }\n\n    package convenience init(__safeDI_proofTheme proofTheme: S1_ProofTheme?) {\n        self.init(proofBadge: S1_ProofBadge(proofTheme: proofTheme))\n    }\n}\n\nextension S1_ProofSeam {\n    public enum __safeDI_S1_ProofSeam_0123456789ABCDEF {}\n}\n",
		"FuzzOther/S1_ProofOtherRoot+SafeDI.swift": "extension S1_ProofOtherRoot {\n    public convenience init() {\n        func __safeDI_proofSeam() -> S1_ProofSeam {\n            _ = S1_ProofSeam.__safeDI_S1_ProofSeam_0123456789ABCDEF.self\n            return S1_ProofSeam()\n        }\n        self.init(proofSeam: __safeDI_proofSeam())\n    }\n}\n",
	]

	/// Two mock files, of `S47_T0` and `S47_T1`, the one `homeIn` names also holding the home of `S47_T5`, which has no mock
	/// of its own, whose body is `homeBody`; neither file holds it where `homeIn` is `nil`.
	private static func hostedHomeOutcome(homeIn host: String?, homeBody: String) -> GraphFuzzerToolOutcome {
		let home = """

		#if DEBUG
		extension S47_T5 {
		    static func __safeDI_mockBuilder(safeDIOverrides: S47_T5.SafeDIMockConfiguration) -> S47_T5 {
		        \(homeBody)
		    }
		}
		#endif
		"""
		func file(of type: String) -> String {
			"""
			#if DEBUG
			extension \(type) {
			    static func mock() -> \(type) {
			        S47_T5.__safeDI_mockBuilder(safeDIOverrides: .init())
			    }
			}
			#endif
			""" + (type == host ? home : "")
		}
		return .accepted(generatedFiles: ["S47_T0+SafeDIMock.swift": file(of: "S47_T0"), "S47_T1+SafeDIMock.swift": file(of: "S47_T1")], warnings: [])
	}

	// MARK: Known issues

	// MARK: Oracle sensitivity

	/// A graph of one small type whose fixture also declares `fixtureDeclarations`, which the tool accepted with
	/// `generatedCode` as its one generated file.
	private static func probeGraph(seed: UInt64, fixtureDeclarations: String = "", generatedCode: String) -> GraphFuzzerToolRuns {
		let prefix = GraphFuzzerFixture.typeNamePrefix(forSeed: seed)
		let fixture = GraphFuzzerFixture(seed: seed, swiftFileContent: [
			"@Instantiable\npublic final class \(prefix)Probe: Instantiable {\n\tpublic init() {}\n}\n" + fixtureDeclarations,
		])
		let outcome = GraphFuzzerToolOutcome.accepted(generatedFiles: ["\(prefix)Broken.swift": generatedCode], warnings: [])
		return GraphFuzzerToolRuns(fixture: fixture, firstOutcome: outcome, secondOutcome: outcome)
	}

	/// The runs of a graph of one mocked type, `S1_Probe`, that declares `property`, beside the types `besideTypes`
	/// declares, whose generated mock takes `mockParameters`.
	private static func mockedProbe(declaring property: String, besideTypes: [String], mockParameters: [String]) -> GraphFuzzerToolRuns {
		let fixture = GraphFuzzerFixture(seed: 1, swiftFileContent: [
			"@Instantiable(generateMock: true)\npublic final class S1_Probe: Instantiable {\n\t\(property)\n}\n",
		] + besideTypes)
		let parameters = mockParameters.map { "        \($0),\n" }.joined()
		let outcome = GraphFuzzerToolOutcome.accepted(
			generatedFiles: ["S1_Probe+SafeDIMock.swift": "extension S1_Probe {\n    static func mock(\n\(parameters)        safeDIOverrides: SafeDIOverrides = .init()\n    ) -> S1_Probe {}\n}\n"],
			warnings: [],
		)
		return GraphFuzzerToolRuns(fixture: fixture, firstOutcome: outcome, secondOutcome: outcome)
	}

	/// The runs of a graph of one mocked type, `S1_Probe`, that declares `property`, whose generated mock takes
	/// `mockParameter`.
	private static func mockedProbe(declaring property: String, mockParameter: String) -> GraphFuzzerToolRuns {
		mockedProbe(declaring: property, besideTypes: [], mockParameters: [mockParameter])
	}

	// MARK: Rename invariance

	@Test(arguments: [UInt64(56), 88])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func toolRuns_rejectBothBuildsWithDeclarationBoundOnPathToReenteringCall_whenFillReadsValueOnlyOneRouteHoldsUnremedied(seed: UInt64) async throws {
		// `ReenteredGadgetImpl`, which fills a place `ReenteredHost` passes up, reads `reenteredMark` only if available, which
		// `ReenteredFirstImpl` binds before its call that builds `ReenteredSubB` again, so only that route holds it; seed
		// 88's `ReenteredHost` also binds the label above its call of `ReenteredTop`, which lifts nothing. The build
		// that fills the place from the roots' module and the visible build, which fills it in the seam's module, both reject
		// the read with `declarationBoundOnPathToReenteringCall`, naming the same reader and declaring type.
		let fixture = GraphFuzzerGenerator.fixture(forSeed: seed, features: [.generateDependencyTree])
		let drawFeatures = GraphFuzzerFeature.seamDrawFeatures(of: fixture)
		#expect(drawFeatures.contains(.reenteredFillReadsValueOfOneRoute) || drawFeatures.contains(.reenteredFillReadsValueOfOneRouteBoundAboveCall))
		let runs = try await GraphFuzzerOracle.toolRuns(of: fixture, renamings: [])
		let prefix = fixture.typeNamePrefix
		let finding = "`\(prefix)ReenteredGadgetImpl` receives `reenteredMark: \(prefix)ReenteredMark?`, which `\(prefix)ReenteredFirstImpl` declares on the path from the builder for"
		for (build, outcome) in [("hole", Optional(runs.firstOutcome)), ("visible", runs.visibleOutcome)] {
			guard case let .rejected(diagnostics)? = outcome else {
				Issue.record("Seed \(seed)’s \(build) build is not rejected")
				continue
			}
			#expect(diagnostics.contains(finding), "Seed \(seed)’s \(build) build:\n\(diagnostics)")
		}
	}

	@Test(arguments: [UInt64(80), 279, 306])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func toolRuns_rejectBothBuildsWithFieldOfReenteringPlace_whenCallerFillsPlaceInsideFillBuiltAgainUnremedied(seed: UInt64) async throws {
		// `ReenteredSubA` binds `reenteredTag` before `reenteredFirst`, whose fill `ReenteredFirstImpl` builds `ReenteredSubB`
		// again – in seed 279 through `ReenteredRelay`, a seam that builds `ReenteredSubB` and passes its place up – and
		// `ReenteredGadgetImpl`, which fills from the roots' module a place inside the fill of `reenteredSecond` that
		// `ReenteredHost` passes up, reads it, so only the place whose fill builds the seam again carries it: only if available
		// in seed 279, also beside `ReenteredHost`'s binding of the label above its call of `ReenteredTop` in seed 306, and
		// required in seed 80. None declares `HoleSeam`, whose graphs draw the remedy in place of these reads. The build that
		// fills the place from the roots' module, which reads what `ReenteredHost`'s module records on the place, and the
		// visible build, which fills it in the seam's module, both reject the read with `fieldOfReenteringPlace`, in the same
		// words, naming the call as written and offering the receive on `ReenteredSubB`, the seam built again: a receive on
		// `ReenteredRelay` would not reach the place it passes up.
		let fixture = GraphFuzzerGenerator.fixture(forSeed: seed, features: [.generateDependencyTree])
		let drawFeatures = GraphFuzzerFeature.seamDrawFeatures(of: fixture)
		#expect(!drawFeatures.isDisjoint(with: [.reenteredFillReadsPlaceField, .reenteredFillReadsPlaceFieldBoundAboveCall, .reenteredFillRequiresPlaceField]))
		#expect(!drawFeatures.contains(.hole))
		let callsThroughRelay = drawFeatures.contains(.reenteredFillCallThroughSeamPassingPlaceUp)
		#expect(callsThroughRelay == (seed == 279))
		let runs = try await GraphFuzzerOracle.toolRuns(of: fixture, renamings: [])
		let prefix = fixture.typeNamePrefix
		// Each error about the reader's receive of `reenteredTag`, without its location: the reader's file is in another
		// module in each build.
		func findings(in diagnostics: String) -> [String] {
			diagnostics.split(separator: "\n").compactMap { line in
				guard line.contains("`\(prefix)ReenteredGadgetImpl` receives `reenteredTag: "), let range = line.range(of: ": error: ") else { return nil }
				return String(line[range.upperBound...])
			}
		}
		let call = callsThroughRelay
			? "that builder’s fill instantiates `\(prefix)ReenteredRelay` (`"
			: "that builder’s fill instantiates `\(prefix)ReenteredSubB` again (`"
		var findingsByBuild = [String: [String]]()
		for (build, outcome) in [("hole", Optional(runs.firstOutcome)), ("visible", runs.visibleOutcome)] {
			guard case let .rejected(diagnostics)? = outcome else {
				Issue.record("Seed \(seed)’s \(build) build is not rejected")
				continue
			}
			let buildFindings = findings(in: diagnostics)
			findingsByBuild[build] = buildFindings
			#expect(buildFindings.contains { $0.contains("carries from `\(prefix)ReenteredSubA`, and \(call)") }, "Seed \(seed)’s \(build) build:\n\(diagnostics)")
			#expect(buildFindings.contains { $0.contains("inside that `\(prefix)ReenteredSubB`, but") && $0.contains("` on `\(prefix)ReenteredSubB`, so SafeDI hands it to the builder") }, "Seed \(seed)’s \(build) build:\n\(diagnostics)")
			#expect(!buildFindings.contains { $0.contains("` on `\(prefix)ReenteredRelay`") }, "Seed \(seed)’s \(build) build:\n\(diagnostics)")
		}
		#expect(findingsByBuild["hole"] == findingsByBuild["visible"])
	}

	/// Runs the oracle over `fixture` and the fixture with its labels reversed, with every fixture directory under a
	/// directory named as a macOS runner's temporary directory is, and expects the two to agree.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static func expectNoRenamedGraphFailureUnderPathHoldingALabel(of fixture: GraphFuzzerFixture, sourceLocation: SourceLocation = #_sourceLocation) async throws {
		let parentDirectory = TestTemporaryDirectory.root.appendingPathComponent("t85nd63d71x27_8gl5gw3l_w0000gn-\(UUID().uuidString)")
		try FileManager.default.createDirectory(at: parentDirectory, withIntermediateDirectories: true)
		defer {
			try? FileManager.default.removeItem(at: parentDirectory)
		}
		let labelReversal = GraphFuzzerRenaming(reversesTypeNames: false, reversesLabels: true, reversesFileNames: false)
		let toolRuns = try await TestFixtureLocation.$parentDirectory.withValue(parentDirectory) {
			try await GraphFuzzerOracle.toolRuns(of: fixture, renamings: [labelReversal], multiModuleRenamings: [])
		}

		guard case let .accepted(_, warnings) = toolRuns.firstOutcome else {
			Issue.record("The tool rejected seed \(fixture.seed):\n\(toolRuns.firstOutcome.description)", sourceLocation: sourceLocation)
			return
		}
		#expect(warnings.contains { $0.contains("<fixture-directory>/") }, "No warning of seed \(fixture.seed) names a fixture file", sourceLocation: sourceLocation)
		#expect(toolRuns.renamedGraphFailures.map(\.details) == [], sourceLocation: sourceLocation)
	}

	// MARK: Sibling alias chains

	// MARK: Mock passed a label above an alias cycle

	/// Expects `seed`'s graph, drawn with `features`, to pass every oracle but its corpus's known issues of the seed, as
	/// the long run judges it: a roll of a shape stage D1's lowering of mocks once generated otherwise than the mock
	/// emitter it replaced.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static func expectRollPasses(forSeed seed: UInt64, features: Set<GraphFuzzerGeneratorFeature> = []) async throws {
		let knownIssue = corpus(for: features).knownIssues.first { $0.seeds.contains(seed) }
		for result in try await GraphFuzzerOracle.results(forSeeds: [seed], features: features) {
			for finding in GraphFuzzerFinding.findings(failure: result.failure, laterFailures: result.laterFailures, knownIssue: knownIssue, retentionIsJudged: result.isJudgedForRetention) {
				record(finding, fixture: result.fixture)
			}
		}
	}

	/// The properties the type named `typeName` declares in `fixture`, each as `<attribute> let <label>: <type>`.
	private static func propertyDeclarations(of typeName: String, in fixture: GraphFuzzerFixture) -> [String] {
		var currentTypeName = ""
		return fixture.swiftFileContent.flatMap(GraphFuzzerSourceLine.lines(of:)).compactMap { line in
			switch line {
			case let .typeDeclaration(name):
				currentTypeName = name
				return nil
			case let .property(attribute, label, type):
				return currentTypeName == typeName ? "\(attribute) let \(label): \(type)" : nil
			case .instantiableAttribute, .instantiateMethod, .other:
				return nil
			}
		}
	}

	/// The files the tool generated, with each path to a fixture file reduced to the file's name, which is the same on
	/// every machine.
	private static func generatedFiles(of outcome: GraphFuzzerToolOutcome) -> [String: String] {
		switch outcome {
		case let .accepted(generatedFiles, _):
			generatedFiles.mapValues(GraphFuzzerRenaming.reducingFixturePathsToFileNames(in:))
		case .rejected:
			[:]
		}
	}

	/// The tool's diagnostics, with each path to a fixture file reduced to the file's name.
	private static func diagnostics(of outcome: GraphFuzzerToolOutcome) -> String? {
		switch outcome {
		case .accepted:
			nil
		case let .rejected(diagnostics):
			GraphFuzzerRenaming.reducingFixturePathsToFileNames(in: diagnostics)
		}
	}

	/// What the fuzzer concludes about a renamed graph that generates `otherCode` where the graph generates `code`.
	private static func findings(betweenCode code: String, and otherCode: String, knownIssue: GraphFuzzerKnownIssue?) -> [GraphFuzzerFinding] {
		let outcome = GraphFuzzerToolOutcome.accepted(generatedFiles: ["SafeDIMockConfiguration.swift": code], warnings: [])
		let renamedOutcome = GraphFuzzerToolOutcome.accepted(generatedFiles: ["SafeDIMockConfiguration.swift": otherCode], warnings: [])
		let failures = GraphFuzzerToolRuns(fixture: GraphFuzzerFixture(seed: 12, swiftFileContent: []), firstOutcome: outcome, secondOutcome: outcome, renamedOutcomes: [(GraphFuzzerRenaming.all[0], renamedOutcome)]).renamedGraphFailures
		return GraphFuzzerFinding.findings(failure: failures.first, laterFailures: Array(failures.dropFirst()), knownIssue: knownIssue)
	}

	/// The aspects in which a renamed graph that generates `otherCode` differs from a graph that generates `code`.
	private static func renamedGraphDifferences(betweenCode code: String, and otherCode: String) -> [GraphFuzzerOutcomeDifference.Aspect?] {
		let outcome = GraphFuzzerToolOutcome.accepted(generatedFiles: ["SafeDIMockConfiguration.swift": code], warnings: [])
		let renamedOutcome = GraphFuzzerToolOutcome.accepted(generatedFiles: ["SafeDIMockConfiguration.swift": otherCode], warnings: [])
		return GraphFuzzerToolRuns(fixture: GraphFuzzerFixture(seed: 12, swiftFileContent: []), firstOutcome: outcome, secondOutcome: outcome, renamedOutcomes: [(GraphFuzzerRenaming.all[0], renamedOutcome)])
			.renamedGraphFailures.map(\.renamedGraphDifference)
	}

	/// How a read twin that generates `twinCode` differs from a graph that generates `code`, or `nil` when it does not.
	private static func readTwinDifference(betweenCode code: String, and twinCode: String) -> String? {
		GraphFuzzerReadTwin(fixture: GraphFuzzerFixture(seed: 12, swiftFileContent: []), declaringModule: nil, unreadTypes: []).difference(
			between: .accepted(generatedFiles: ["SafeDIMockConfiguration.swift": code], warnings: []),
			and: .accepted(generatedFiles: ["SafeDIMockConfiguration.swift": twinCode], warnings: []),
		)
	}

	/// A type prefix that names no corpus graph, for the fixtures of the tests of a renamed graph's mock difference.
	private static let mockDifferencePrefix = GraphFuzzerFixture.typeNamePrefix(forSeed: 1_000_000_011)

	private static func mockedType(_ name: String, instantiating dependencies: [(label: String, type: String)], receivingOnlyIfAvailable receives: [(label: String, type: String)] = []) -> String {
		let parameters = (dependencies + receives).map { "\($0.label): \($0.type)" }.joined(separator: ", ")
		let assignments = (dependencies + receives).map { "\t\tself.\($0.label) = \($0.label)\n" }.joined()
		let instantiated = dependencies.map { "\t@Instantiated let \($0.label): \($0.type)\n" }.joined()
		let received = receives.map { "\t@Received(onlyIfAvailable: true) let \($0.label): \($0.type)\n" }.joined()
		return "@Instantiable(generateMock: true)\npublic final class \(mockDifferencePrefix)\(name): Instantiable {\n\tpublic init(\(parameters)) {\n\(assignments)\t}\n\(instantiated)\(received)}\n"
	}

	private static func plainType(_ name: String) -> String {
		"@Instantiable\npublic final class \(mockDifferencePrefix)\(name): Instantiable {\n\tpublic init() {}\n}\n"
	}

	/// A mocked type whose mock takes two values only if available, in the order of their labels.
	private static var mockWithTwoLabelsFixture: GraphFuzzerFixture {
		GraphFuzzerFixture(seed: 1_000_000_011, swiftFileContent: [
			mockedType("T3", instantiating: [], receivingOnlyIfAvailable: [("t4", "\(mockDifferencePrefix)T4?"), ("t5", "\(mockDifferencePrefix)T5?")]),
			plainType("T4"),
			plainType("T5"),
		])
	}

	/// A lazy cycle of two mocked types, whose mocks each drop the back-edge's override, chosen by type name.
	private static var lazyCycleFixture: GraphFuzzerFixture {
		GraphFuzzerFixture(seed: 1_000_000_011, swiftFileContent: [
			mockedType("T7", instantiating: [("t8Builder", "Instantiator<\(mockDifferencePrefix)T8>")]),
			mockedType("T8", instantiating: [("t7Builder", "Instantiator<\(mockDifferencePrefix)T7>")]),
		])
	}

	/// A lazy cycle whose first mocked type also takes two values only if available, in the order of their labels.
	private static var lazyCycleWithTwoLabelsFixture: GraphFuzzerFixture {
		GraphFuzzerFixture(seed: 1_000_000_011, swiftFileContent: [
			mockedType("T7", instantiating: [("t8Builder", "Instantiator<\(mockDifferencePrefix)T8>")], receivingOnlyIfAvailable: [("t4", "\(mockDifferencePrefix)T4?"), ("t5", "\(mockDifferencePrefix)T5?")]),
			mockedType("T8", instantiating: [("t7Builder", "Instantiator<\(mockDifferencePrefix)T7>")]),
			plainType("T4"),
			plainType("T5"),
		])
	}

	/// A lazy cycle `T2` → `T3` → `T4` → `T2` whose `T2` and `T4` each also build themselves as an erased existential, so the
	/// mock enters their places field first: the edge the configurations leave out, chosen by type name, is either `T3`’s
	/// `t4Builder` or `T4`’s `anyT2Builder`, and `T4`’s own `anyT4Builder`, entered with its own field left out, reads the
	/// nearest `T4` configuration, which only the `t4Builder` field hands.
	private static var lazyCycleEnteredFieldFirstFixture: GraphFuzzerFixture {
		let prefix = mockDifferencePrefix
		return GraphFuzzerFixture(seed: 1_000_000_011, swiftFileContent: [
			"@Instantiable(generateMock: true)\npublic final class \(prefix)T2: Instantiable {\n\tpublic init(anyT2Builder: ErasedInstantiator<(), \(prefix)AnyT2>, t3Builder: Instantiator<\(prefix)T3>) {\n\t\tself.anyT2Builder = anyT2Builder\n\t\tself.t3Builder = t3Builder\n\t}\n\t@Instantiated(fulfilledByType: \"\(prefix)T2\", erasedToConcreteExistential: true) let anyT2Builder: ErasedInstantiator<(), \(prefix)AnyT2>\n\t@Instantiated let t3Builder: Instantiator<\(prefix)T3>\n}\n",
			"@Instantiable\npublic final class \(prefix)T3: Instantiable {\n\tpublic init(t4Builder: Instantiator<\(prefix)T4>) {\n\t\tself.t4Builder = t4Builder\n\t}\n\t@Instantiated let t4Builder: Instantiator<\(prefix)T4>\n}\n",
			"@Instantiable\npublic final class \(prefix)T4: Instantiable {\n\tpublic init(anyT4Builder: ErasedInstantiator<(), \(prefix)AnyT4>, anyT2Builder: ErasedInstantiator<(), \(prefix)AnyT2>) {\n\t\tself.anyT4Builder = anyT4Builder\n\t\tself.anyT2Builder = anyT2Builder\n\t}\n\t@Instantiated(fulfilledByType: \"\(prefix)T4\", erasedToConcreteExistential: true) let anyT4Builder: ErasedInstantiator<(), \(prefix)AnyT4>\n\t@Instantiated(fulfilledByType: \"\(prefix)T2\", erasedToConcreteExistential: true) let anyT2Builder: ErasedInstantiator<(), \(prefix)AnyT2>\n}\n",
			"public final class \(prefix)AnyT2 {\n\tpublic init(_ value: \(prefix)T2) {\n\t\tself.value = value\n\t}\n\tpublic let value: \(prefix)T2\n}\n",
			"public final class \(prefix)AnyT4 {\n\tpublic init(_ value: \(prefix)T4) {\n\t\tself.value = value\n\t}\n\tpublic let value: \(prefix)T4\n}\n",
		])
	}

	/// `lazyCycleEnteredFieldFirstFixture` with `T4` building `T2` under a `Sendable` builder: the two builders of `T2`
	/// are two cycles of one walk key, so each call that enters either hands the other's slot
	/// (`sharingWalkKeyWith: <slot>`), also where the configurations drop its field (base corpus seed 3196's shape).
	private static var lazyCycleSharingWalkKeyFixture: GraphFuzzerFixture {
		let prefix = mockDifferencePrefix
		return GraphFuzzerFixture(seed: 1_000_000_011, swiftFileContent: [
			"@Instantiable(generateMock: true)\npublic final class \(prefix)T2: Instantiable, @unchecked Sendable {\n\tpublic init(anyT2Builder: ErasedInstantiator<(), \(prefix)AnyT2>, t3Builder: SendableInstantiator<\(prefix)T3>) {\n\t\tself.anyT2Builder = anyT2Builder\n\t\tself.t3Builder = t3Builder\n\t}\n\t@Instantiated(fulfilledByType: \"\(prefix)T2\", erasedToConcreteExistential: true) let anyT2Builder: ErasedInstantiator<(), \(prefix)AnyT2>\n\t@Instantiated let t3Builder: SendableInstantiator<\(prefix)T3>\n}\n",
			"@Instantiable\npublic final class \(prefix)T3: Instantiable, @unchecked Sendable {\n\tpublic init(t4Builder: Instantiator<\(prefix)T4>) {\n\t\tself.t4Builder = t4Builder\n\t}\n\t@Instantiated let t4Builder: Instantiator<\(prefix)T4>\n}\n",
			"@Instantiable\npublic final class \(prefix)T4: Instantiable, @unchecked Sendable {\n\tpublic init(anyT4Builder: SendableErasedInstantiator<(), \(prefix)AnyT4>, anyT2Builder: SendableErasedInstantiator<(), \(prefix)AnyT2>) {\n\t\tself.anyT4Builder = anyT4Builder\n\t\tself.anyT2Builder = anyT2Builder\n\t}\n\t@Instantiated(fulfilledByType: \"\(prefix)T4\", erasedToConcreteExistential: true) let anyT4Builder: SendableErasedInstantiator<(), \(prefix)AnyT4>\n\t@Instantiated(fulfilledByType: \"\(prefix)T2\", erasedToConcreteExistential: true) let anyT2Builder: SendableErasedInstantiator<(), \(prefix)AnyT2>\n}\n",
			"public final class \(prefix)AnyT2: Sendable {\n\tpublic init(_ value: \(prefix)T2) {\n\t\tself.value = value\n\t}\n\tpublic let value: \(prefix)T2\n}\n",
			"public final class \(prefix)AnyT4: Sendable {\n\tpublic init(_ value: \(prefix)T4) {\n\t\tself.value = value\n\t}\n\tpublic let value: \(prefix)T4\n}\n",
		])
	}

	/// A tree of mocked types with no cycle: `T0` instantiates `T1` and `T2`, each of which instantiates `T3`.
	private static var plainTreeFixture: GraphFuzzerFixture {
		GraphFuzzerFixture(seed: 1_000_000_011, swiftFileContent: [
			mockedType("T0", instantiating: [("t1", "\(mockDifferencePrefix)T1"), ("t2", "\(mockDifferencePrefix)T2")]),
			mockedType("T1", instantiating: [("t3", "\(mockDifferencePrefix)T3")]),
			mockedType("T2", instantiating: [("t3", "\(mockDifferencePrefix)T3")]),
			mockedType("T3", instantiating: []),
		])
	}

	/// A mocked type whose mock takes a forwarded value before its overrides.
	private static var mockWithForwardedValueFixture: GraphFuzzerFixture {
		GraphFuzzerFixture(seed: 1_000_000_011, swiftFileContent: [
			"@Instantiable(generateMock: true)\npublic final class \(mockDifferencePrefix)T6: Instantiable {\n\tpublic init(name: String, t1: \(mockDifferencePrefix)T1) {\n\t\tself.name = name\n\t\tself.t1 = t1\n\t}\n\t@Forwarded let name: String\n\t@Instantiated let t1: \(mockDifferencePrefix)T1\n}\n",
			mockedType("T1", instantiating: [("t3", "\(mockDifferencePrefix)T3")]),
			mockedType("T3", instantiating: []),
		])
	}

	/// A renaming that reorders everything a known reason of a mock's difference depends on, so that it rules neither out.
	private static let reversalOfEveryOrder = GraphFuzzerRenaming(reversesTypeNames: true, reversesLabels: true, reversesFileNames: true)

	/// The differences between `outcome` and the code `edit` makes of its file named `fileName`, as if `renaming` had made them.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static func differences(of outcome: GraphFuzzerToolOutcome, editingFileNamed fileName: String, under renaming: GraphFuzzerRenaming = reversalOfEveryOrder, by edit: (String) -> String) -> [GraphFuzzerOutcomeDifference] {
		guard case let .accepted(generatedFiles, warnings) = outcome else {
			Issue.record("The fixture's graph is rejected: \(outcome.description)")
			return []
		}
		var editedFiles = generatedFiles
		editedFiles[fileName] = edit(generatedFiles[fileName, default: ""])
		return GraphFuzzerToolOutcome.differences(between: outcome, and: .accepted(generatedFiles: editedFiles, warnings: warnings), comparingCode: .inAnyOrderOfExtensions, renaming: renaming)
	}

	/// `code` with each `if let safeDIBuilder = <read>… { … } else { <construction> }` replaced by its construction.
	private static func constructingWithoutOverridesRead(by read: String, in code: String) -> String {
		code.split(separator: "\n", omittingEmptySubsequences: false).map { line -> String in
			guard let condition = line.range(of: "if let safeDIBuilder = \(read)"),
			      let elseBranch = line.range(of: " } else { ", range: condition.upperBound..<line.endIndex)
			else { return String(line) }
			return "\(line[..<condition.lowerBound])\(line[elseBranch.upperBound...].dropLast(2))"
		}.joined(separator: "\n")
	}

	/// `code` with its text from the declaration of its `SafeDIMockConfiguration` on edited by `edit`.
	private static func editingConfigurationStruct(in code: String, by edit: (String) -> String) -> String {
		guard let declaration = code.range(of: "struct SafeDIMockConfiguration") else {
			Issue.record("The code declares no configuration struct: \(code)")
			return code
		}
		return "\(code[..<declaration.lowerBound])\(edit(String(code[declaration.lowerBound...])))"
	}

	/// Public mock seed 566's runs, whose cycle through `ShareService` and `ShareTicker` drops a field by type name.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *) private static let sharedConstructionCycleRuns = SharedTestWork {
		try await GraphFuzzerOracle.toolRuns(of: GraphFuzzerGenerator.fixture(forSeed: 566, features: [.generateMockPublic]))
	}

	/// The differences between `first`, seed 566's own outcome by default, and each renamed outcome of `toolRuns`.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static func sharedConstructionCycleDifferences(_ toolRuns: GraphFuzzerToolRuns, first: GraphFuzzerToolOutcome? = nil) -> [GraphFuzzerOutcomeDifference] {
		toolRuns.renamedOutcomes.flatMap { renaming, outcome in
			GraphFuzzerToolOutcome.differences(between: first ?? toolRuns.firstOutcome, and: outcome, comparingCode: .inAnyOrderOfExtensions, renaming: renaming, of: toolRuns.fixture)
		}
	}

	/// The oracle's runs of `fixture` with every mock root laid out from node records, with each mock root's report.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static func toolRunsLayingOutMockRoots(of fixture: GraphFuzzerFixture) async throws -> (toolRuns: GraphFuzzerToolRuns, mockRootReports: [NodeRecordsReport]) {
		let (stream, continuation) = AsyncStream.makeStream(of: NodeRecordsReport.self)
		let toolRuns = try await NodeRecordsObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
			try await GraphFuzzerOracle.toolRuns(of: fixture, multiModuleRenamings: [])
		}
		continuation.finish()
		var reports = [NodeRecordsReport]()
		for await report in stream where report.isMockRoot {
			reports.append(report)
		}
		return (toolRuns, reports)
	}

	/// The differences between the first outcome of `toolRuns` and its outcome under the reversal of type names alone, each
	/// with its file named `fileName` edited: `editOutcome` edits the first outcome's and `editRenamedOutcome` the other's.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static func differencesUnderReversalOfTypeNames(
		of toolRuns: GraphFuzzerToolRuns,
		editingFileNamed fileName: String,
		outcomeBy editOutcome: (String) -> String,
		renamedOutcomeBy editRenamedOutcome: (String) -> String,
	) throws -> [GraphFuzzerOutcomeDifference] {
		let reversalOfTypeNames = try #require(toolRuns.renamedOutcomes.first { $0.renaming.reversesTypeNames && !$0.renaming.reversesLabels && !$0.renaming.reversesFileNames })
		guard case let .accepted(files, warnings) = toolRuns.firstOutcome, case let .accepted(renamedFiles, renamedWarnings) = reversalOfTypeNames.outcome else {
			Issue.record("The fixture's graph is rejected.")
			return []
		}
		var editedFiles = files
		editedFiles[fileName] = editOutcome(files[fileName, default: ""])
		var editedRenamedFiles = renamedFiles
		editedRenamedFiles[fileName] = editRenamedOutcome(renamedFiles[fileName, default: ""])
		return GraphFuzzerToolOutcome.differences(
			between: .accepted(generatedFiles: editedFiles, warnings: warnings),
			and: .accepted(generatedFiles: editedRenamedFiles, warnings: renamedWarnings),
			comparingCode: .inAnyOrderOfExtensions,
			renaming: reversalOfTypeNames.renaming,
		)
	}

	/// The differences between the first outcome of `toolRuns`, its file named `fileName` edited by `editOutcome`, and its
	/// outcome under the move of type names across wrapper names alone.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static func differencesUnderMoveOfTypeNames(
		of toolRuns: GraphFuzzerToolRuns,
		fixture: GraphFuzzerFixture,
		editingFileNamed fileName: String,
		outcomeBy editOutcome: (String) -> String,
	) throws -> [GraphFuzzerOutcomeDifference] {
		let move = try #require(toolRuns.renamedOutcomes.first { $0.renaming.movesTypeNamesAcrossWrapperNames })
		guard case let .accepted(files, warnings) = toolRuns.firstOutcome else {
			Issue.record("The fixture's graph is rejected.")
			return []
		}
		var editedFiles = files
		editedFiles[fileName] = editOutcome(files[fileName, default: ""])
		return GraphFuzzerToolOutcome.differences(
			between: .accepted(generatedFiles: editedFiles, warnings: warnings),
			and: move.outcome,
			comparingCode: .inAnyOrderOfExtensions,
			renaming: move.renaming,
			of: fixture,
		)
	}

	/// The aspects of the difference in `T7`'s mock between the graph of `lazyCycleWithTwoLabelsFixture` and its reversal of
	/// type names, with the body of the reversal's override of the field the graph drops replaced by `body`.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static func aspectsOfT7sMockWithDroppedOverride(editedTo body: String) async throws -> [GraphFuzzerOutcomeDifference.Aspect] {
		let toolRuns = try await GraphFuzzerOracle.toolRuns(of: lazyCycleWithTwoLabelsFixture, multiModuleRenamings: [])
		let reversalOfTypeNames = try #require(toolRuns.renamedOutcomes.first { $0.renaming.reversesTypeNames && !$0.renaming.reversesLabels && !$0.renaming.reversesFileNames })
		guard case let .accepted(renamedFiles, renamedWarnings) = reversalOfTypeNames.outcome else {
			Issue.record("The fixture's graph is rejected.")
			return []
		}
		let fileName = "\(mockDifferencePrefix)T7+SafeDIMock.swift"
		let builderCall = "{ safeDIBuilder(t8Builder, t4, t5) }"
		var editedFiles = renamedFiles
		#expect(renamedFiles[fileName]?.contains(builderCall) == true)
		editedFiles[fileName] = renamedFiles[fileName]?.replacingOccurrences(of: builderCall, with: body)
		return GraphFuzzerToolOutcome.differences(between: toolRuns.firstOutcome, and: .accepted(generatedFiles: editedFiles, warnings: renamedWarnings), comparingCode: .inAnyOrderOfExtensions, renaming: reversalOfTypeNames.renaming)
			.filter { $0.fileName == fileName }
			.map(\.aspect)
	}

	/// The runs of `mockWithTwoLabelsFixture`, given as `toolRuns`, as if `renaming` had swapped the parameters of `T3`'s overrides.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static func runsSwappingParametersOfOverrides(of toolRuns: GraphFuzzerToolRuns, under renaming: GraphFuzzerRenaming) -> GraphFuzzerToolRuns {
		guard case let .accepted(generatedFiles, warnings) = toolRuns.firstOutcome else {
			Issue.record("The fixture's graph is rejected.")
			return toolRuns
		}
		let fileName = "\(mockDifferencePrefix)T3+SafeDIMock.swift"
		let t4 = "t4: \(mockDifferencePrefix)T4? = nil"
		let t5 = "t5: \(mockDifferencePrefix)T5? = nil"
		var editedFiles = generatedFiles
		#expect(generatedFiles[fileName]?.contains("\(t4),\n            \(t5)\n") == true)
		editedFiles[fileName] = generatedFiles[fileName]?.replacingOccurrences(of: "\(t4),\n            \(t5)\n", with: "\(t5),\n            \(t4)\n")
		return GraphFuzzerToolRuns(fixture: toolRuns.fixture, firstOutcome: toolRuns.firstOutcome, secondOutcome: toolRuns.firstOutcome, renamedOutcomes: [(renaming, .accepted(generatedFiles: editedFiles, warnings: warnings))])
	}

	// MARK: What each reason of a renamed graph's mock difference has to show

	private static let reversalOfLabels = GraphFuzzerRenaming(reversesTypeNames: false, reversesLabels: true, reversesFileNames: false)
	private static let reversalOfTypeNames = GraphFuzzerRenaming(reversesTypeNames: true, reversesLabels: false, reversesFileNames: false)
	private static let moveOfTypeNames = GraphFuzzerRenaming(reversesTypeNames: false, reversesLabels: false, reversesFileNames: false, movesTypeNamesAcrossWrapperNames: true)

	/// The file of the mock of the type named `name` in the fixtures of these tests.
	private static func mockFileName(of name: String) -> String {
		"\(mockDifferencePrefix)\(name)+SafeDIMock.swift"
	}

	/// `code` with `original` replaced by `replacement`, which the test expects the code to hold.
	private static func replacing(_ original: String, with replacement: String, in code: String?) -> String {
		#expect(code?.contains(original) == true, "\(original) is not in \(code ?? "nil")")
		return (code ?? "").replacingOccurrences(of: original, with: replacement)
	}

	/// What differs between the outcome of `fixture` and its outcome under `renaming`, each after its own edit of the
	/// generated files.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static func differences(
		of fixture: GraphFuzzerFixture,
		under renaming: GraphFuzzerRenaming,
		editingOutcome editOutcome: (inout [String: String]) -> Void = { _ in },
		editingRenamedOutcome editRenamedOutcome: (inout [String: String]) -> Void = { _ in },
	) async throws -> [GraphFuzzerOutcomeDifference] {
		let toolRuns = try await GraphFuzzerOracle.toolRuns(of: fixture, renamings: [renaming], multiModuleRenamings: [])
		var files = generatedFiles(of: toolRuns.firstOutcome)
		var renamedFiles = try generatedFiles(of: #require(toolRuns.renamedOutcomes.first).outcome)
		editOutcome(&files)
		editRenamedOutcome(&renamedFiles)
		return GraphFuzzerToolOutcome.differences(between: .accepted(generatedFiles: files, warnings: []), and: .accepted(generatedFiles: renamedFiles, warnings: []), comparingCode: .inAnyOrderOfExtensions, renaming: renaming, of: fixture)
	}

	/// The names `T0` to `T9`, in order, with the first letter each takes under `moveOfTypeNames`.
	private static var lettersOfMovedTypeNames: [(name: String, letter: Character?)] {
		(0...9).map { index in
			let name = "T\(index)"
			return (name, moveOfTypeNames.rename("\(mockDifferencePrefix)\(name)", typeNamePrefix: mockDifferencePrefix).first)
		}
	}

	/// The first names among `T0` to `T9`, in their order, that take `letters` under `moveOfTypeNames`.
	private static func typeNames(takingLetters letters: [Character]) throws -> [String] {
		var names = [String]()
		for (name, letter) in lettersOfMovedTypeNames where names.count < letters.count && letter == letters[names.count] {
			names.append(name)
		}
		return try #require(names.count == letters.count ? names : nil)
	}

	/// A mock with three values only if available, in the order of their labels.
	private static var mockWithThreeLabelsFixture: GraphFuzzerFixture {
		GraphFuzzerFixture(seed: 1_000_000_011, swiftFileContent: [
			mockedType("T3", instantiating: [], receivingOnlyIfAvailable: [("t2", "\(mockDifferencePrefix)T4?"), ("t4", "\(mockDifferencePrefix)T5?"), ("t6", "\(mockDifferencePrefix)T6?")]),
			plainType("T4"),
			plainType("T5"),
			plainType("T6"),
		])
	}

	private static func overrideParameters(labeled labels: [String]) -> String {
		let typeByLabel = ["t2": "\(mockDifferencePrefix)T4", "t4": "\(mockDifferencePrefix)T5", "t6": "\(mockDifferencePrefix)T6"]
		return labels.map { "            \($0): \(typeByLabel[$0, default: ""])? = nil" }.joined(separator: ",\n")
	}

	/// A chain of three mocked types closed into a cycle, with a chord from the first to the third.
	private static var lazyCycleWithChordFixture: GraphFuzzerFixture {
		let prefix = mockDifferencePrefix
		return GraphFuzzerFixture(seed: 1_000_000_011, swiftFileContent: [
			mockedType("T7", instantiating: [("t8Builder", "Instantiator<\(prefix)T8>"), ("t9Builder", "Instantiator<\(prefix)T9>")]),
			mockedType("T8", instantiating: [("t9Builder", "Instantiator<\(prefix)T9>")]),
			mockedType("T9", instantiating: [("t7Builder", "Instantiator<\(prefix)T7>")]),
		])
	}

	/// A lazy cycle whose first mocked type also instantiates two values of one type, and has two default-valued parameters.
	private static var lazyCycleWithTwoLeavesAndDefaultsFixture: GraphFuzzerFixture {
		let prefix = mockDifferencePrefix
		return GraphFuzzerFixture(seed: 1_000_000_011, swiftFileContent: [
			"@Instantiable(generateMock: true)\npublic final class \(prefix)T7: Instantiable {\n\tpublic init(t8Builder: Instantiator<\(prefix)T8>, t4: \(prefix)T3, t5: \(prefix)T3, theme: Int = 1, size: Int = 2) {\n\t\tself.t8Builder = t8Builder\n\t\tself.t4 = t4\n\t\tself.t5 = t5\n\t}\n\t@Instantiated let t8Builder: Instantiator<\(prefix)T8>\n\t@Instantiated let t4: \(prefix)T3\n\t@Instantiated let t5: \(prefix)T3\n}\n",
			mockedType("T8", instantiating: [("t7Builder", "Instantiator<\(prefix)T7>")]),
			plainType("T3"),
		])
	}

	/// The aspects of the difference in `T7`'s mock between the graph of `lazyCycleWithTwoLeavesAndDefaultsFixture` and its
	/// reversal of type names, with the reversal's mock edited by `edit`.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static func aspectsOfT7sMockWithDroppedReads(editedBy edit: (String?) -> String) async throws -> [GraphFuzzerOutcomeDifference.Aspect] {
		try await differences(of: lazyCycleWithTwoLeavesAndDefaultsFixture, under: reversalOfTypeNames, editingRenamedOutcome: { files in
			let fileName = Self.mockFileName(of: "T7")
			files[fileName] = edit(files[fileName])
		}).filter { $0.fileName == mockFileName(of: "T7") }.map(\.aspect)
	}

	/// The aspects of the difference in `T7`'s laid-out mock between the graph of `lazyCycleWithTwoLeavesAndDefaultsFixture`
	/// and its reversal of type names, with the reversal's mock edited by `edit`. Under the reversal the first outcome's mock
	/// leaves no place out while the reversal's does, and the function the reversal enters through its dropped field passes
	/// its default-valued fields, which the first outcome's leaves to their defaults.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static func aspectsOfT7sLaidOutMockWithDroppedField(editedBy edit: (String?) -> String) async throws -> [GraphFuzzerOutcomeDifference.Aspect] {
		try await differences(of: lazyCycleWithTwoLeavesAndDefaultsFixture, under: reversalOfTypeNames, editingRenamedOutcome: { files in
			let fileName = Self.mockFileName(of: "T7")
			files[fileName] = edit(files[fileName])
		}).filter { $0.fileName == mockFileName(of: "T7") }.map(\.aspect)
	}

	/// A lazy cycle through `@Sendable` builders whose types each have default-valued parameters.
	private static var lazyCycleOfSendableBuildersWithDefaultsFixture: GraphFuzzerFixture {
		let prefix = mockDifferencePrefix
		return GraphFuzzerFixture(seed: 1_000_000_011, swiftFileContent: [
			"@Instantiable(generateMock: true)\npublic final class \(prefix)T7: Instantiable, Sendable {\n\tpublic init(t8Builder: SendableInstantiator<\(prefix)T8>, theme: Int = 1) {\n\t\tself.t8Builder = t8Builder\n\t}\n\t@Instantiated let t8Builder: SendableInstantiator<\(prefix)T8>\n}\n",
			"@Instantiable(generateMock: true)\npublic final class \(prefix)T8: Instantiable, Sendable {\n\tpublic init(t7Builder: SendableInstantiator<\(prefix)T7>, count: Int = 2, size: Int = 3) {\n\t\tself.t7Builder = t7Builder\n\t}\n\t@Instantiated let t7Builder: SendableInstantiator<\(prefix)T7>\n}\n",
		])
	}

	// MARK: Multi-module partition

	/// The source of a `final class` `@Instantiable` type, as the generator emits one, with its helper types when asked.
	private static func typeSource(named name: String, arguments: String? = nil, properties: [String], declaresHelperTypes: Bool = false) -> String {
		var lines = [arguments.map { "@Instantiable(\($0))" } ?? "@Instantiable", "public final class \(name): Instantiable {"]
		if properties.isEmpty {
			lines.append("\tpublic init() {}")
		} else {
			let parameters = properties.map { $0.components(separatedBy: " let ")[1] }
			lines.append("\tpublic init(\(parameters.joined(separator: ", "))) {")
			lines += parameters.map { "\t\tself.\($0.prefix { $0 != ":" }) = \($0.prefix { $0 != ":" })" }
			lines.append("\t}")
			lines.append("")
			lines += properties.map { "\t\($0)" }
		}
		lines.append("}")
		if declaresHelperTypes {
			let erasedName = name.replacingOccurrences(of: "_T", with: "_AnyT")
			lines += ["", "public protocol \(name)Protocol: AnyObject {}", "", "public final class \(erasedName) {", "\tpublic init(_ value: \(name)) {", "\t\tself.value = value", "\t}", "", "\tpublic let value: \(name)", "}"]
		}
		return lines.joined(separator: "\n") + "\n"
	}

	private static func generatedModule(units: [String: String], importsByFileName: [String: [String]] = [:], warnings: [String] = []) -> GraphFuzzerGeneratedModule {
		GraphFuzzerGeneratedModule(units: units, importsByFileName: importsByFileName, warnings: warnings)
	}

	/// The names of the units each module's generated code holds, for a module the integration generated.
	private static func unitNamesByModuleName(of outcome: GraphFuzzerMultiModuleOutcome) -> [String: [String]] {
		Dictionary(uniqueKeysWithValues: outcome.verdicts.compactMap { verdict in
			switch verdict.kind {
			case let .accepted(module):
				(verdict.moduleName, module.units.keys.sorted())
			case .skipped, .rejected:
				nil
			}
		})
	}

	/// Modules `Alpha`, `Beta`, … with the given dependencies, each a closure over the modules before it.
	private static func chainOfModules(dependencies: [[String]]) -> [GraphFuzzerPartition.Module] {
		dependencies.enumerated().map { index, dependencies in
			GraphFuzzerPartition.Module(name: GraphFuzzerPartition.moduleNames[index], fileIndices: [index], referencedModuleNames: dependencies, dependencies: dependencies)
		}
	}

	// MARK: Reproducibility

	// MARK: Long run

	/// Binds the long run's sharing and homes switches around `body`. Swift 6.2.4's release builds on Linux abort in
	/// `swift_task_dealloc` ("freed pointer was not the last allocation") when these two nested async `withValue` calls
	/// are inlined into the long run's frame (graph-fuzzer.yml run 46279045661, every slice), so they stay out of line
	/// and unoptimized here.
	@inline(never) @_optimize(none)
	private static func bindingMockWorldSwitches(_ body: () async throws -> Void) async throws {
		try await NodeRecordsObservation.$sharesMockWorlds.withValue(NodeRecordsObservation.sharesMockWorlds || Old412GraphFuzzerLongRunConfiguration.sharesMockWorlds) {
			try await MockBuilderHomesObservation.$writesHomes.withValue(MockBuilderHomesObservation.writesHomes || Old412GraphFuzzerLongRunConfiguration.writesHomes) {
				// Where the mocks call their homes, each module's layout of its mock worlds is observed, and its oracle's
				// differences (`MockWorldsLayoutReport.differences`: the rows, the homes, and each root's candidacy from facts
				// against its names) fail the run. The bound switch decides, so the oracle runs wherever homes are written,
				// by their default as well as by the environment.
				guard MockBuilderHomesObservation.writesHomes else { return try await body() }
				let (layoutStream, layoutContinuation) = AsyncStream.makeStream(of: [String].self)
				try await MockWorldsLayoutObservation.$observer.withValue(TaskLocalFunction { layoutContinuation.yield($0.differences) }) {
					try await body()
				}
				layoutContinuation.finish()
				var layoutDifferences = [String]()
				for await differences in layoutStream {
					layoutDifferences += differences
				}
				#expect(layoutDifferences == [], "The layout oracle of the mock worlds differs")
			}
		}
	}

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private func longRun() async throws {
		let configuration = try #require(Old412GraphFuzzerLongRunConfiguration.current)
		let report = Old412GraphFuzzerReport(path: configuration.reportPath)
		func reportProblem(_ problem: String) {
			report.append("problem \(problem)")
			Issue.record(Comment(rawValue: problem))
		}
		guard compileVerificationIsEnabled else {
			reportProblem("The graph fuzzer checks generated code by compiling it. Unset SAFEDI_SKIP_COMPILE_CHECK.")
			return
		}
		guard let features = configuration.features else {
			reportProblem("SAFEDI_GRAPH_FUZZER_FEATURES must name generator features: \(GraphFuzzerGeneratorFeature.allCases.map(\.rawValue).joined(separator: ", ")).")
			return
		}
		guard configuration.iterations > 0 else {
			reportProblem(configuration.noSeedsProblem)
			return
		}
		let corpus = Self.corpus(for: features)
		let knownIssueListProblems = Self.knownIssueListProblems(corpus.knownIssues, corpusSeedCount: corpus.seedCount)
		guard knownIssueListProblems.isEmpty else {
			knownIssueListProblems.forEach(reportProblem)
			return
		}
		let knownIssuesBySeed = Dictionary(uniqueKeysWithValues: corpus.knownIssues.flatMap { knownIssue in
			knownIssue.seeds.map { ($0, knownIssue) }
		})

		// Pin the whole corpus the long run covers, which the ordinary suite's hash covers only a sample of, and the
		// partition of every graph of it across modules, and check that no graph uses a label beginning with
		// `__safeDI_`, which the generated builder functions use.
		var generatedCorpusHash = GraphFuzzerHash()
		// The partition is pinned for the base corpus, whose graphs declare no seam and no public mock: the graphs
		// `GraphFuzzerOracle.toolRuns(of:renamings:multiModuleRenamings:)` splits.
		let isPartitioned = corpus.features.isEmpty
		var partitionedCorpusHash = GraphFuzzerHash()
		var graphCountByModuleCount = [Int](repeating: 0, count: GraphFuzzerPartition.moduleNames.count + 1)
		// The graphs whose two integrations combine declarations in different orders: see `GraphFuzzerPartition.moduleNames`.
		var deltaDependsOnGammaCount = 0
		// A run of listed seeds draws and checks only those seeds, so that a named seed runs while a change has moved the
		// corpus's hashes: the run of the whole corpus, or of any range of it, reports the hashes that moved.
		if configuration.drawsWholeCorpus {
			for seed in 0..<UInt64(corpus.seedCount) {
				let fixture = GraphFuzzerGenerator.fixture(forSeed: seed, features: corpus.features)
				generatedCorpusHash.combine(fixture.description)
				if isPartitioned {
					let partition = GraphFuzzerPartition.partition(of: fixture)
					partitionedCorpusHash.combine(partition.description)
					graphCountByModuleCount[partition.modules.count] += 1
					if partition.modules.last?.name == "Delta", partition.modules.last?.dependencies.contains("Gamma") == true {
						deltaDependsOnGammaCount += 1
					}
				}
				let reservedLabels = fixture.swiftFileContent.flatMap(GraphFuzzerSourceLine.lines(of:)).compactMap { line -> String? in
					guard case let .property(_, label, _) = line, label.hasPrefix("__safeDI_") else { return nil }
					return label
				}
				if !reservedLabels.isEmpty {
					reportProblem("Seed \(seed)'s graph uses \(reservedLabels), which begin with `__safeDI_`, the prefix of generated builder functions.")
				}
			}
			if generatedCorpusHash.value != corpus.fixtureHash {
				reportProblem("The generator's graphs for seeds 0..<\(corpus.seedCount) of the \(corpus.name) corpus changed (fixture hash \(Self.hexadecimal(generatedCorpusHash.value)), pinned \(Self.hexadecimal(corpus.fixtureHash))). Re-derive the known issues, smoke seeds, and pinned values.")
			}
			if isPartitioned {
				if partitionedCorpusHash.value != Self.corpusPartitionHash {
					reportProblem("The partition of the graphs for seeds 0..<\(corpus.seedCount) across modules changed (partition hash \(Self.hexadecimal(partitionedCorpusHash.value)), pinned \(Self.hexadecimal(Self.corpusPartitionHash))). Re-derive the known issues and the pinned partition hashes.")
				}
				report.append("partitions " + graphCountByModuleCount.indices.dropFirst().map { "\($0):\(graphCountByModuleCount[$0])" }.joined(separator: " ") + " delta-depends-on-gamma:\(deltaDependsOnGammaCount)")
			}
		}

		var graphCount = 0
		var acceptedCount = 0
		var acceptedSeedsSum = GraphFuzzerSeedSetSum()
		var acceptedFeatureCounts = [GraphFuzzerFeature: Int]()
		var valueOracleInspectedCount = 0
		var valueOracleComparedCount = 0
		var retentionCounts = GraphFuzzerRetentionCounts()
		var levelFunctionCaptureCounts = GraphFuzzerLevelFunctionCaptureCounts()
		// The graphs of each gating draw that the oracles after acceptance judged, by the draw's name.
		var gatingDrawJudgedCounts = [String: Int]()
		var readTwinGraphCount = 0
		var cleanSubtreeSkipOffGraphCount = 0
		var builderSurfaceCounts = [String: Int]()
		var acceptedSpellingDrawFeatures = Set<GraphFuzzerSeamDrawFeature>()
		var omittedValueGraphCount = 0
		var cannotYetGenerateSeeds = [UInt64]()
		var publicMockOutputFeatureCounts = [GraphFuzzerPublicMockOutputFeature: Int]()
		// The accepted graphs whose seam's own internal mock takes a builder as a closure that takes nothing.
		var seamOwnMockBuilderGraphCount = 0
		var errorGraphCounts = [String: Int]()
		var acceptedDrawFeatureCounts = [GraphFuzzerSeamDrawFeature: Int]()
		var acceptedPublicMockDrawFeatureCounts = [GraphFuzzerPublicMockDrawFeature: Int]()
		var valueOracleCounts = GraphFuzzerValueOracleCounts()
		// The remedies the remedy oracle applied, and those that left an error at their site, by kind, and the sites of a
		// family it reads that it applied none to.
		var remedyCounts = [GraphFuzzerRemedyKind: (judged: Int, failed: Int)]()
		var unremediedSiteCount = 0
		var acceptedRemedyCount = 0
		var knownIssueCount = 0
		var failureCount = 0
		// Batches run concurrently, one per core, but their findings are recorded in the run's seed order, so the report and
		// the issues are the same on every run. A batch's seeds are all finished when its results arrive.
		let batchStarts = Array(stride(from: 0, to: configuration.iterations, by: Self.longRunBatchSize))
		let concurrentBatchCount = max(1, ProcessInfo.processInfo.activeProcessorCount)
		// What each phase of the oracle cost, which the report's `cpu` line gives with the run's wall time and the CPU
		// time of the test process and of its child processes.
		let phaseAccount = GraphFuzzerPhaseAccount()
		let phaseContext = GraphFuzzerPhaseAccount.Context(account: phaseAccount, phase: nil)
		let startNanoseconds = DispatchTime.now().uptimeNanoseconds
		let startProcessCPUSeconds = GraphFuzzerPhaseAccount.processCPUSeconds()
		let startChildProcessCPUSeconds = GraphFuzzerPhaseAccount.childProcessCPUSeconds()
		do {
			try await withThrowingTaskGroup(of: (Int, [GraphFuzzerResult]).self) { group in
				var nextBatchIndex = 0
				func addNextBatch() {
					guard nextBatchIndex < batchStarts.count else { return }
					let batchIndex = nextBatchIndex
					let batchStart = batchStarts[batchIndex]
					let seeds = (batchStart..<min(batchStart + Self.longRunBatchSize, configuration.iterations))
						.map(configuration.seed(at:))
					nextBatchIndex += 1
					group.addTask { try await GraphFuzzerPhaseAccount.$current.withValue(phaseContext) {
						var results = try await GraphFuzzerOracle.results(forSeeds: seeds, features: corpus.features, isolatingValueGraphsOf: corpus.isolatedValueGraphSeeds, concurrentToolRuns: 1) { seed in
							report.append("seed \(seed)")
						}
						for index in results.indices where results[index].passesBesidesBuilderSurface
							&& results[index].fixture.seed % Self.crossProcessSampleInterval == 0
						{
							let fixture = results[index].fixture
							let crossProcessFailure = try await GraphFuzzerPhaseAccount.measuring(.crossProcess) {
								try await GraphFuzzerOracle.crossProcessFailure(of: fixture)
							}
							results[index] = GraphFuzzerResult(
								fixture: results[index].fixture,
								outcome: results[index].outcome,
								failure: crossProcessFailure ?? results[index].failure,
								laterFailures: crossProcessFailure == nil ? results[index].laterFailures : [results[index].failure].compactMap(\.self) + results[index].laterFailures,
								renamedGraphFailures: results[index].renamedGraphFailures,
								multiModuleRuns: results[index].multiModuleRuns,
								isInspectedByValueOracle: results[index].isInspectedByValueOracle,
								isComparedByValueOracle: results[index].isComparedByValueOracle,
								isComparedAcrossIntegrations: results[index].isComparedAcrossIntegrations,
								isComparedWithRecomputedSignatures: results[index].isComparedWithRecomputedSignatures,
								isComparedWithReadTwin: results[index].isComparedWithReadTwin,
								isComparedWithCleanSubtreeSkipOff: results[index].isComparedWithCleanSubtreeSkipOff,
								retentionCounts: results[index].retentionCounts,
								valueOracle: results[index].valueOracle,
								remedyRuns: results[index].remedyRuns,
								builderSurfaceFloorKinds: results[index].builderSurfaceFloorKinds,
								levelFunctionCaptures: results[index].levelFunctionCaptures,
							)
						}
						for result in results {
							report.append("finished \(result.fixture.seed)")
						}
						return (batchIndex, results)
					} }
				}
				for _ in 0..<concurrentBatchCount {
					addNextBatch()
				}
				var finishedBatches = [Int: [GraphFuzzerResult]]()
				var nextBatchToRecord = 0
				while let (batchIndex, results) = try await group.next() {
					finishedBatches[batchIndex] = results
					addNextBatch()
					while let results = finishedBatches.removeValue(forKey: nextBatchToRecord) {
						nextBatchToRecord += 1
						for result in results {
							let seed = result.fixture.seed
							graphCount += 1
							if result.isAccepted {
								acceptedCount += 1
								acceptedSeedsSum.add(seed)
								// Counted whether or not the graph fails, as the accepted-seed pins are, so fixing a
								// known issue changes no count.
								for feature in GraphFuzzerFeature.features(of: result.fixture, outcome: result.outcome) {
									acceptedFeatureCounts[feature, default: 0] += 1
								}
								if corpus.features.contains(.generateMockPublic), case let .accepted(generatedFiles, _) = result.outcome {
									for feature in GraphFuzzerPublicMockDraw.outputFeatures(of: result.fixture, generatedFiles: generatedFiles) {
										publicMockOutputFeatureCounts[feature, default: 0] += 1
									}
								}
								if corpus.features.contains(.generateDependencyTree), case let .accepted(generatedFiles, _) = result.outcome,
								   GraphFuzzerFeature.seamOutputFeatures(of: result.fixture, generatedFiles: generatedFiles).contains(.seamOwnMockBuilder)
								{
									seamOwnMockBuilderGraphCount += 1
								}
								if !corpus.drawFeaturesCountedWhenAccepted.isEmpty {
									for feature in GraphFuzzerFeature.seamDrawFeatures(of: result.fixture).intersection(corpus.drawFeaturesCountedWhenAccepted) {
										acceptedDrawFeatureCounts[feature, default: 0] += 1
									}
								}
								if !corpus.publicMockDrawFeaturesCountedWhenAccepted.isEmpty {
									for feature in GraphFuzzerPublicMockDraw.drawFeatures(of: result.fixture).intersection(corpus.publicMockDrawFeaturesCountedWhenAccepted) {
										acceptedPublicMockDrawFeatureCounts[feature, default: 0] += 1
									}
								}
								// As the seam smoke batch counts its shapes: a renamed graph that differs by the builder label sort its
								// entry lists still draws its spellings.
								if result.passes(butForRetentionDocumentedBy: knownIssuesBySeed[seed], butForBuilderOrderDocumentedBy: Self.seamBuilderOrderShape(listedBy: knownIssuesBySeed[seed])) {
									acceptedSpellingDrawFeatures.formUnion(GraphFuzzerFeature.seamDrawFeatures(of: result.fixture).intersection(corpus.spellingDrawFeatures))
								}
							} else {
								// The shipped mock proof names the seed and has none of its graphs to prove.
								try GraphFuzzerAcceptedFixtures.writeRejected(seed: seed)
							}
							if result.isInspectedByValueOracle {
								valueOracleInspectedCount += 1
							}
							if case let .rejected(diagnostics) = result.outcome, diagnostics.split(separator: "\n").contains(where: GraphFuzzerOracle.isOmittedValueError) {
								omittedValueGraphCount += 1
							}
							// A graph the tool refuses because it cannot yet generate its code is judged by no oracle, so the run
							// names it: a run of such a seed that reports no failure says nothing about the seed.
							if case let .rejected(diagnostics) = result.outcome, diagnostics.contains(Self.cannotYetGenerateMarker) {
								cannotYetGenerateSeeds.append(seed)
							}
							// The graphs each error the corpus pins rejects: a public mock's own errors, or the errors of a cycle's
							// label in a seam's tree.
							if case let .rejected(diagnostics) = result.outcome {
								for marker in corpus.errorMarkers where diagnostics.contains(marker) {
									errorGraphCounts[marker, default: 0] += 1
								}
							}
							if result.isComparedByValueOracle {
								valueOracleComparedCount += 1
							}
							retentionCounts.add(result.retentionCounts)
							levelFunctionCaptureCounts.add(result.levelFunctionCaptureCounts)
							for draw in corpus.gatingDrawsJudged(by: result, knownIssue: knownIssuesBySeed[seed]) {
								gatingDrawJudgedCounts[draw, default: 0] += 1
							}
							for kind in result.builderSurfaceFloorKinds {
								builderSurfaceCounts[kind, default: 0] += 1
							}
							if result.isComparedWithReadTwin {
								readTwinGraphCount += 1
							}
							if result.isComparedWithCleanSubtreeSkipOff {
								cleanSubtreeSkipOffGraphCount += 1
							}
							if let valueOracle = result.valueOracle {
								valueOracleCounts.add(valueOracle, isCompared: result.isComparedByValueOracle)
							}
							for remedyRun in result.remedyRuns {
								remedyCounts[remedyRun.remedy.kind, default: (0, 0)].judged += 1
								if remedyRun.failureLine != nil {
									remedyCounts[remedyRun.remedy.kind, default: (0, 0)].failed += 1
								}
								if case .accepted = remedyRun.outcome {
									acceptedRemedyCount += 1
								}
							}
							if case let .rejected(diagnostics) = result.outcome {
								unremediedSiteCount += GraphFuzzerRemedies.unremediedSiteCount(of: result.fixture, diagnostics: diagnostics)
							}
							// Counted whether or not the graph also fails another way.
							for renamedGraphFailure in result.renamedGraphFailures {
								report.append("renamed \(seed) \(renamedGraphFailure.details.prefix { $0 != "\n" })")
							}
							for multiModuleFailure in result.multiModuleFailures {
								report.append("multimodule \(seed) \(multiModuleFailure.details.prefix { $0 != "\n" })")
							}
							for finding in GraphFuzzerFinding.findings(failure: result.failure, laterFailures: result.laterFailures, knownIssue: knownIssuesBySeed[seed], retentionIsJudged: result.isJudgedForRetention) {
								if let reportLine = finding.reportLine(seed: seed) {
									// A stale line carries the remedy, chosen by the stale issue's shape, for the summary.
									if case let .staleKnownIssue(knownIssue) = finding {
										report.append("\(reportLine); \(corpus.staleSeedRemedy(knownIssue, seed))")
									} else {
										report.append(reportLine)
									}
								}
								switch finding {
								case .knownIssue:
									knownIssueCount += 1
								case .failure:
									failureCount += 1
								case .passed, .staleKnownIssue, .staleRenamedGraphDifference, .staleBuilderSurfaceSignature, .staleLeakEntry:
									break
								}
								Self.record(finding, fixture: result.fixture)
							}
						}
					}
				}
			}
		} catch {
			reportProblem("The long run stopped after \(graphCount) graphs: \(error)")
			return
		}

		// The oracle accepts any error the tool reports, so pin which graphs the tool accepts: a change that makes
		// it reject valid graphs changes this. A shard of the corpus reports its part, which ci.yml's combine job
		// adds up, and a run of the whole corpus checks the pins itself; a run of listed seeds reports a `seeds` line.
		report.append("\(configuration.seedsReportFields) \(acceptedCount) \(Self.hexadecimal(acceptedSeedsSum.value)) \(corpus.name)")
		report.append("corpus \(corpus.seedCount) \(corpus.acceptedSeedCount) \(Self.hexadecimal(corpus.acceptedSeedsSum)) \(corpus.name)")
		// The accepted graphs that show each feature, with the pinned counts, which ci.yml's combine job adds up and
		// checks for a corpus that pins them.
		let featureCounts = GraphFuzzerFeature.allCases.map { "\($0.rawValue)=\(acceptedFeatureCounts[$0, default: 0])" }.joined(separator: ",")
		let featurePins = GraphFuzzerFeature.allCases.compactMap { feature in corpus.acceptedFeatureCounts[feature].map { "\(feature.rawValue)=\($0)" } }.joined(separator: ",")
		report.append("features \(corpus.name) \(featureCounts) \(featurePins)")
		// The value oracle's inspected graphs and the spellings drawn in accepted graphs, which ci.yml's combine job adds
		// up across shards: a draw that stops landing in accepted graphs, or an oracle that stops inspecting, fails it.
		report.append("inspected \(valueOracleInspectedCount) \(corpus.valueOracleInspectedGraphCount) \(corpus.name)")
		// The graphs the comparator compared, which a compilation failure (a known warning among them) keeps below the
		// inspected count: read from the report rather than derived.
		report.append("compared \(valueOracleComparedCount) \(corpus.name)")
		// What the retention oracle judged, with the corpus's pins, which ci.yml's combine job adds up: a change that judges
		// fewer graphs, or pairs fewer experiments, fails them.
		report.append("retention \(corpus.name) \(retentionCounts.reportField) \(corpus.retentionCounts.reportField)")
		// What the level function capture check judged, with the corpus's pins, which ci.yml's combine job adds up: a change
		// that judges fewer graphs, or stops reaching fill functions, fails them.
		report.append("level-captures \(corpus.name) \(levelFunctionCaptureCounts.reportField) \(corpus.levelFunctionCaptureCounts.reportField)")
		// The graphs of each gating draw that the oracles after acceptance judged, with the floor, which ci.yml's combine
		// job adds up: a draw gates nothing while fewer of its graphs are judged. The shapes each draw rolls are reported
		// too, against no floor: a shape the draw rolls in few graphs shows how thinly the oracles judge it.
		let gatingDraws = corpus.flooredGatingDrawNames.map { "\($0)=\(gatingDrawJudgedCounts[$0, default: 0])" }.joined(separator: ",")
		report.append("gating \(corpus.name) \(gatingDraws) \(Self.gatingDrawJudgedGraphFloor)")
		let gatingShapes = corpus.gatingDrawNames.filter { !corpus.flooredGatingDrawNames.contains($0) }.map { "\($0)=\(gatingDrawJudgedCounts[$0, default: 0])" }.joined(separator: ",")
		report.append("gating-shapes \(corpus.name) \(gatingShapes)")
		// The graphs the oracle compared with their read twin, with the pin, which ci.yml's combine job adds up: an oracle
		// that stops running the twins fails it.
		report.append("read-twins \(readTwinGraphCount) \(corpus.readTwinGraphCount) \(corpus.name)")
		// The graphs the oracle ran again with no skip of a clean subtree in the validation walk, against no pin: a run of the
		// whole corpus checks the floor below.
		report.append("clean-subtree-skips \(cleanSubtreeSkipOffGraphCount) \(corpus.name)")
		// The accepted graphs whose seam's own internal mock takes a builder as a closure that takes nothing, which ci.yml's
		// combine job adds up and checks against a floor of ten: the only count of that shape the corpus draws.
		if corpus.features.contains(.generateDependencyTree) {
			report.append("seam-mock-builders \(seamOwnMockBuilderGraphCount) \(corpus.name)")
		}
		// The graphs the builder surface judges, by kind, with the kinds whose floor the corpus must reach, which ci.yml's
		// combine job adds up and checks: a draw or an edit that stops landing in accepted graphs fails it.
		// Every corpus writes it, the base corpus, which has no holes, with no floored kind.
		let builderSurfaceCountsField = GraphFuzzerBuilderSurface.floorKinds.map { "\($0)=\(builderSurfaceCounts[$0, default: 0])" }.joined(separator: ",")
		report.append("builder-surface \(corpus.name) \(builderSurfaceCountsField) \(corpus.builderSurfaceFlooredKinds.joined(separator: ","))")
		// The graphs the tool rejects because a caller holds a value its tier omits, which ci.yml's combine job adds up.
		report.append("omitted-values \(omittedValueGraphCount) \(corpus.omittedValueGraphCount) \(corpus.name)")
		// The graphs the tool refuses because it cannot yet generate their code, against no pin. A run of a corpus or of
		// one of its shards reports them, for the count of the whole corpus to be read from; any other run fails on them,
		// since the seeds it was asked to judge were not judged.
		let cannotYetGenerateSeedList = cannotYetGenerateSeeds.sorted().map(String.init).joined(separator: ",")
		report.append("cannot-yet-generate \(corpus.name) \(cannotYetGenerateSeeds.count) \(cannotYetGenerateSeedList)")
		if !cannotYetGenerateSeeds.isEmpty {
			let summary = "SafeDI cannot yet generate code for \(cannotYetGenerateSeeds.count) of the \(configuration.iterations) graphs of this run of the \(corpus.name) corpus (seeds \(cannotYetGenerateSeedList)). No oracle judged them: the run says nothing about those seeds."
			if configuration.coversCorpus(ofSeedCount: corpus.seedCount) || configuration.isShard {
				print("CANNOT YET GENERATE: \(summary)")
			} else {
				reportProblem(summary)
			}
		}
		report.append("spellings \(corpus.name) \(corpus.spellingDrawFeatures.map(\.rawValue).sorted().joined(separator: ",")) \(acceptedSpellingDrawFeatures.map(\.rawValue).sorted().joined(separator: ","))")
		// The accepted graphs that show each draw the corpus counts there, with the pinned counts, and the graphs each error
		// the corpus pins rejects, with the pins, which ci.yml's combine job adds up and checks: a draw that stops landing
		// in accepted graphs, or a change that rejects more of them, names the shape.
		let drawFeatureCounts = (corpus.drawFeaturesCountedWhenAccepted.sorted().map { "\($0.rawValue)=\(acceptedDrawFeatureCounts[$0, default: 0])" }
			+ corpus.publicMockDrawFeaturesCountedWhenAccepted.sorted().map { "\($0.rawValue)=\(acceptedPublicMockDrawFeatureCounts[$0, default: 0])" }).joined(separator: ",")
		let drawFeaturePins = (corpus.acceptedDrawFeatureCounts.sorted { $0.key < $1.key }.map { "\($0.key.rawValue)=\($0.value)" }
			+ corpus.acceptedPublicMockDrawFeatureCounts.sorted { $0.key < $1.key }.map { "\($0.key.rawValue)=\($0.value)" }).joined(separator: ",")
		report.append("draws \(corpus.name) \(drawFeatureCounts) \(drawFeaturePins)")
		let errorCounts = corpus.errorMarkers.map { errorGraphCounts[$0, default: 0] }
		report.append("errors \(corpus.name) \(errorCounts.map(String.init).joined(separator: ",")) \(corpus.errorGraphCounts.map(String.init).joined(separator: ","))")
		// The output features of the accepted graphs, whether or not they fail, with each pinned minimum share as a
		// percentage of the corpus's accepted graphs, which ci.yml's combine job adds up and checks.
		if corpus.features.contains(.generateMockPublic) {
			let counts = GraphFuzzerPublicMockOutputFeature.allCases.map { "\($0.rawValue)=\(publicMockOutputFeatureCounts[$0, default: 0])" }.joined(separator: ",")
			let minimums = corpus.outputFeatureMinimumShares.sorted { $0.key < $1.key }.map { "\($0.key.rawValue)=\($0.value)" }.joined(separator: ",")
			report.append("outputs \(corpus.name) \(counts) \(minimums)")
		}
		// What the base corpus's value oracle compared and skipped, with the pins, which ci.yml's combine job adds up.
		if let pinnedValueOracleCounts = corpus.valueOracleCounts {
			report.append("value-oracle \(corpus.name) \(valueOracleCounts.reportField) \(pinnedValueOracleCounts.reportField)")
		}
		// The remedy oracle's judgments by kind, as `judged/failed`, the sites it applied no remedy to, and the remedied graphs
		// the tool accepts, whose code the run compiles, which no pin checks: the remedy oracle's unit tests hold a
		// representative of each kind. It reads base and seam corpus graphs, in one module or split.
		if corpus.features.isEmpty || corpus.features == [.generateDependencyTree] {
			let counts = GraphFuzzerRemedyKind.allCases.map { "\($0.rawValue)=\(remedyCounts[$0]?.judged ?? 0)/\(remedyCounts[$0]?.failed ?? 0)" }.joined(separator: ",")
			report.append("remedies \(corpus.name) \(counts) unremedied=\(unremediedSiteCount) accepted=\(acceptedRemedyCount)")
		}
		// What the run cost: its wall seconds, the CPU seconds of the test process and of its child processes, and for each
		// phase the seconds batches spent in it, the CPU seconds of the processes it ran, and their number, which ci.yml's
		// combine job adds up per corpus.
		let wallSeconds = Double(DispatchTime.now().uptimeNanoseconds - startNanoseconds) / 1e9
		let processCPUSeconds = GraphFuzzerPhaseAccount.processCPUSeconds() - startProcessCPUSeconds
		let childProcessCPUSeconds = GraphFuzzerPhaseAccount.childProcessCPUSeconds() - startChildProcessCPUSeconds
		await report.append("cpu \(corpus.name) \(GraphFuzzerPhaseAccount.formatted(wallSeconds)) \(GraphFuzzerPhaseAccount.formatted(processCPUSeconds)) \(GraphFuzzerPhaseAccount.formatted(childProcessCPUSeconds)) \(phaseAccount.reportField)")
		// Every corpus that exists, so the combine job can tell a corpus whose shards left no report from none.
		report.append("corpora \(([Self.baseCorpus] + GraphFuzzerGeneratorFeature.allCases.map { Self.corpus(for: [$0]) }).map(\.name).joined(separator: " "))")
		if configuration.coversCorpus(ofSeedCount: corpus.seedCount),
		   acceptedCount != corpus.acceptedSeedCount || acceptedSeedsSum.value != corpus.acceptedSeedsSum
		{
			reportProblem("The tool accepted \(acceptedCount) of seeds 0..<\(corpus.seedCount) of the \(corpus.name) corpus (sum \(Self.hexadecimal(acceptedSeedsSum.value))), but \(corpus.acceptedSeedCount) are pinned (sum \(Self.hexadecimal(corpus.acceptedSeedsSum))). A tool change that rejects or accepts different graphs must update the pinned values deliberately.")
		}
		if configuration.coversCorpus(ofSeedCount: corpus.seedCount) {
			if !corpus.acceptedFeatureCounts.isEmpty {
				let mismatches = GraphFuzzerFeature.allCases.compactMap { feature -> String? in
					let count = acceptedFeatureCounts[feature, default: 0]
					guard let pinnedCount = corpus.acceptedFeatureCounts[feature] else {
						return "\(feature.rawValue) \(count) (no pin)"
					}
					return count == pinnedCount ? nil : "\(feature.rawValue) \(count) (pinned \(pinnedCount))"
				}
				if !mismatches.isEmpty {
					reportProblem("The accepted graphs of the \(corpus.name) corpus show these features in other numbers than pinned: \(mismatches.joined(separator: ", ")). A generator or tool change that draws or accepts other graphs must update the per-feature pins deliberately, with the hashes and the accepted-seed pins.")
				}
			}
			if valueOracleInspectedCount != corpus.valueOracleInspectedGraphCount {
				reportProblem("The value oracle inspected \(valueOracleInspectedCount) graphs of the \(corpus.name) corpus, but \(corpus.valueOracleInspectedGraphCount) are pinned.")
			}
			if let pinnedValueOracleCounts = corpus.valueOracleCounts, valueOracleCounts != pinnedValueOracleCounts {
				reportProblem("The value oracle compared and skipped, over the \(corpus.name) corpus, \(valueOracleCounts.reportField), but \(pinnedValueOracleCounts.reportField) is pinned (`corpusValueOracleCounts`).")
			}
			if cleanSubtreeSkipOffGraphCount < Self.cleanSubtreeSkipOffGraphFloor {
				reportProblem("The oracle ran \(cleanSubtreeSkipOffGraphCount) graphs of the \(corpus.name) corpus again with no skip of a clean subtree in the validation walk, fewer than \(Self.cleanSubtreeSkipOffGraphFloor): the oracle that compares the two runs judges too few graphs to stand in for unit tests.")
			}
			if readTwinGraphCount != corpus.readTwinGraphCount {
				reportProblem("The oracle compared \(readTwinGraphCount) graphs of the \(corpus.name) corpus with their read twin, but \(corpus.readTwinGraphCount) are pinned.")
			}
			if retentionCounts != corpus.retentionCounts {
				reportProblem("The retention oracle judged, over the \(corpus.name) corpus, \(retentionCounts.reportField), but \(corpus.retentionCounts.reportField) is pinned (`retentionCounts`).")
			}
			if levelFunctionCaptureCounts != corpus.levelFunctionCaptureCounts {
				reportProblem("The level function capture oracle judged, over the \(corpus.name) corpus, \(levelFunctionCaptureCounts.reportField), but \(corpus.levelFunctionCaptureCounts.reportField) is pinned (`levelFunctionCaptureCounts`).")
			}
			let thinGatingDraws = corpus.flooredGatingDrawNames.filter { gatingDrawJudgedCounts[$0, default: 0] < Self.gatingDrawJudgedGraphFloor }
			if !thinGatingDraws.isEmpty {
				reportProblem("The oracles judged fewer than \(Self.gatingDrawJudgedGraphFloor) graphs of the \(corpus.name) corpus that draw \(thinGatingDraws.map { "\($0) (\(gatingDrawJudgedCounts[$0, default: 0]))" }.joined(separator: ", ")): such a draw gates nothing.")
			}
			for kind in corpus.builderSurfaceFlooredKinds where builderSurfaceCounts[kind, default: 0] < Self.builderSurfaceFloor {
				reportProblem("The builder surface judged \(builderSurfaceCounts[kind, default: 0]) graphs of the \(corpus.name) corpus as \(kind), below its floor of \(Self.builderSurfaceFloor).")
			}
			if omittedValueGraphCount != corpus.omittedValueGraphCount {
				reportProblem("The tool rejected \(omittedValueGraphCount) graphs of the \(corpus.name) corpus because a caller holds a value its tier omits, but \(corpus.omittedValueGraphCount) are pinned.")
			}
			let missingSpellings = corpus.spellingDrawFeatures.subtracting(acceptedSpellingDrawFeatures)
			if !missingSpellings.isEmpty {
				reportProblem("No accepted graph of the \(corpus.name) corpus draws \(missingSpellings.map(\.rawValue).sorted().joined(separator: ", ")).")
			}
			if errorCounts != corpus.errorGraphCounts {
				reportProblem("The tool rejected \(errorCounts) graphs of the \(corpus.name) corpus with each error it pins (`errorMarkers`), but \(corpus.errorGraphCounts) are pinned.")
			}
			let drawMismatches = corpus.drawFeaturesCountedWhenAccepted.union(corpus.acceptedDrawFeatureCounts.keys).sorted().compactMap { feature -> String? in
				let count = acceptedDrawFeatureCounts[feature, default: 0]
				guard let pinnedCount = corpus.acceptedDrawFeatureCounts[feature] else {
					return "\(feature.rawValue) \(count) (no pin)"
				}
				return count == pinnedCount ? nil : "\(feature.rawValue) \(count) (pinned \(pinnedCount))"
			} + corpus.publicMockDrawFeaturesCountedWhenAccepted.union(corpus.acceptedPublicMockDrawFeatureCounts.keys).sorted().compactMap { feature -> String? in
				let count = acceptedPublicMockDrawFeatureCounts[feature, default: 0]
				guard let pinnedCount = corpus.acceptedPublicMockDrawFeatureCounts[feature] else {
					return "\(feature.rawValue) \(count) (no pin)"
				}
				return count == pinnedCount ? nil : "\(feature.rawValue) \(count) (pinned \(pinnedCount))"
			}
			if !drawMismatches.isEmpty {
				reportProblem("The accepted graphs of the \(corpus.name) corpus show these draws in other numbers than pinned (`acceptedDrawFeatureCounts`): \(drawMismatches.joined(separator: ", ")).")
			}
			for (feature, minimumShare) in corpus.outputFeatureMinimumShares.sorted(by: { $0.key < $1.key }) where publicMockOutputFeatureCounts[feature, default: 0] * 100 < minimumShare * acceptedCount {
				reportProblem("The generated code of \(publicMockOutputFeatureCounts[feature, default: 0]) of the \(acceptedCount) graphs of the \(corpus.name) corpus the tool accepts shows \(feature.rawValue), fewer than the pinned \(minimumShare) percent.")
			}
		}
		report.append("completed \(graphCount) graphs, \(acceptedCount) accepted, \(knownIssueCount) known issues, \(failureCount) unknown failures")
		#expect(graphCount == configuration.iterations)
	}

	// MARK: Seeds

	/// The ordinary suite's batch: seeds 12, 25, 30, 62, 99, 212, 267, 304, 582, 691, 705, 731, 930, 2314, 2420, 2611, and 3360, whose graphs
	/// the tool accepts, with the same results under every `GraphFuzzerRenaming`, and which between them exercise every feature
	/// (seed 2314's graph has a required erased rename of an optional alias, which a type its host instantiates receives only
	/// if available; seed 25's
	/// graph has a chain of aliases through an `onlyIfAvailable` alias; seed 731's has a chain through an
	/// `onlyIfAvailable` alias of a sibling's optional form; seed 2420's has such a chain through a child scope; the graphs of
	/// seeds 582 and 705 receive a constant of a type that is not `@Instantiable` beneath the type that instantiates it;
	/// the mocked owner of such a constant in seed 2611 receives a type that receives it as a `LazilyInstantiated`, and
	/// in seed 12 lazily instantiates it as one wrapper while the type it receives receives the other kind), and
	/// seeds 14, 40, 4224, and 4516, whose graphs it rejects (seed 4224's with the dependency cycle through a chain through a
	/// child scope, because the sibling's type receives the other sibling; seed 4516's because a declaration in the tree
	/// of a dependency a mock builds beside the mocked type hides a receive beneath it; seed 40's for an unfulfillable
	/// receive, which keeps the rejected share at the quarter, rounded down, that
	/// `smokeSeeds_includeAcceptedAndRejectedGraphs_whenRunThroughTool` requires). Seeds 99, 304 and 3360 complete what
	/// the base corpus's value oracle must show in passing graphs: a label declared at two depths of a root's tree above
	/// a receiver of it (99), an `onlyIfAvailable` alias of a dependency a mock promotes (304), and a promoted wrapper
	/// whose label the tree also receives by value, as the mocked type does (3360). Seeds 18, 59, 97, 133 and 161 complete the
	/// elements a forwarded tuple spells. Seeds 30, 97, 212 and 267 show the loops through received instantiators:
	/// `Sendable` instantiators that receive one another (97), a `Sendable` loop with a member whose builder function
	/// takes cycle parameters (30), the same member with wrappers that are not `Sendable` (267), and an instantiator
	/// received inside the tree it builds, with each kind of wrapper (212). Seeds 5889 and 6388, beyond the corpus, have
	/// a builder whose own type receives it beside a receive only if available that the order leaves `nil` because the
	/// builder it receives waits on the first through a value: its builder function must still wrap itself again, and
	/// without that the generated code does not compile. Seed 94's type receives that builder only if available, and gets it
	/// (`builderReceivedInsideItsTreeBesideBuilderLeftNil`). Seeds 4, 5, 7 and 70, which the tool rejects, keep the
	/// rejected share at that quarter. Seed 98, rejected too, draws a hand-written mock's parameter whose dependency an
	/// inactive `#if` clause declares (`addingGuardedMockParameterShapes`), so the batch applies that error's two remedies.
	/// Seeds 99, 378 and 466 draw a mock passed a label that a scope its tree builds declares again above an alias of it
	/// (`addingMockPassedLabelAboveAliasCycle`): the trackers of 378 and 466 receive the alias's owner, a cycle the mock
	/// reports (378's alias, spelled with the tracker's optional form, is the graph 2.2.0 accepted and generated a mock
	/// for that did not compile), and 99's does not, so the mock binds the alias to the scope's tracker. Seed 520 has a
	/// constant that closes a cycle an instantiator defers (`constantCycleCloser`), since 466's graph, which had one, is
	/// now rejected. Seed 327 draws screens that open one another, beneath which a screen receives only if available what a
	/// mock binds at its root (`addingReceiveThroughCycleWalkedEarlier`); without the walk's fix its mock passes the screen
	/// built again `nil`, leaving its binding of the override unread, which draws a warning.
	/// Seed 4002's type-key root shares a builder function that takes an optional lazily instantiated value and reads its
	/// instance as `lazyT3?.instance`, which the query suppliers oracle reads through the optional chaining.
	/// It is small because compiling generated code is what the fuzzer costs; ci.yml fuzzes the whole corpus on
	/// every pull request. Compiling the batch is one `swiftc` invocation when nothing fails, and comparing its values
	/// one compile and one link.
	static let smokeSeeds: [UInt64] = [4, 5, 12, 18, 25, 30, 40, 53, 59, 62, 70, 86, 94, 97, 98, 99, 133, 161, 212, 267, 304, 327, 378, 466, 520, 582, 691, 705, 731, 930, 2_186, 2_314, 2_420, 2_449, 2_611, 3_360, 4_002, 4_224, 4_516, 5_889, 6_388]

	static let smokeAndKnownIssueFixtureHash: UInt64 = 0xDAE32970D76EE0DA

	/// The remedies the remedy oracle applies in the smoke batch's rejected graphs. `SafeDIToolGraphFuzzerRemedyTests`
	/// holds a representative of every kind.
	static let smokeRemedyKinds: [GraphFuzzerRemedyKind] = [.decorateType, .defaultMockParameter, .instantiateOnRoot, .instantiateOnRootAndReceiveOnlyIfAvailable, .moveMockIntoClause, .receiveOptionallyIfAvailable, .receiveSuggestedProperty, .relabelHidingDeclaration, .removeReceive]

	/// The `GraphFuzzerPartition` of the smoke and known-issue seeds' graphs, as `partitionHash(forSeeds:)` hashes
	/// them; `corpusPartitionHash` pins the whole corpus's. The partition draws nothing from the seed, so changing it
	/// changes neither the graphs nor the pins on them: these pins make a change to the partition deliberate. They
	/// move with the generator and, this one, with the smoke and known-issue seeds too, as the fixture hashes do.
	static let smokeAndKnownIssuePartitionHash: UInt64 = 0xCAECF789440C17F4

	/// The corpus, seeds `0..<corpusSeedCount`, which ci.yml fuzzes on every pull request and push to main and
	/// `SAFEDI_GRAPH_FUZZER_ITERATIONS=corpus` selects. `knownIssues` lists every one that fails.
	static let corpusSeedCount = 5_000

	static let corpusFixtureHash: UInt64 = 0x9F1A905F5EF82963

	static let corpusPartitionHash: UInt64 = 0xD180073595472003

	/// How many of the corpus's graphs the tool accepts, and which ones, as a `GraphFuzzerSeedSetSum`, which
	/// shards of the corpus can add up.
	static let corpusAcceptedSeedCount = 2_679
	static let corpusAcceptedSeedsSum: UInt64 = 0xDD1ED42C6F079C76

	/// How many of the corpus's graphs the tool accepts show each `GraphFuzzerFeature`, read from their source as the
	/// smoke batch reads them, which shards of the corpus add up. Unit tests leave the siblings of a shape to the
	/// corpus, so a generator change that stops drawing a feature, or a tool change that stops accepting the graphs that
	/// draw it, changes these and must update them deliberately, with the hashes and the accepted-seed pins.
	static let corpusAcceptedFeatureCounts: [GraphFuzzerFeature: Int] = [
		.constantProperty: 2_641,
		.erasedConstantProperty: 560,
		.instantiatorProperty: 2_218,
		.sendableInstantiatorProperty: 933,
		.erasedInstantiatorProperty: 1_487,
		.sendableErasedInstantiatorProperty: 524,
		.lazilyInstantiatedProperty: 990,
		.sendableLazilyInstantiatedProperty: 222,
		.erasedLazilyInstantiatedProperty: 216,
		.forwardedLazilyInstantiatedProperty: 328,
		.receivedLazilyInstantiatedInstance: 400,
		.forwardedProperty: 1_714,
		.optionalForwardedProperty: 889,
		.requiredReceive: 2_554,
		.requiredOptionalReceive: 371,
		.onlyIfAvailableReceive: 2_362,
		.requiredAlias: 1_446,
		.onlyIfAvailableAlias: 1_033,
		.aliasOfOnlyIfAvailableAlias: 78,
		.aliasOfOptionalFormOfProperty: 83,
		.onlyIfAvailableAliasBeneathLabelAMockIsPassed: 104,
		.receiveThroughCycleWalkedEarlier: 142,
		.erasedAlias: 228,
		.erasedRenameOfOptionalDependency: 37,
		.forwardedTupleOptionalElement: 82,
		.forwardedTupleNestedTypeElement: 89,
		.forwardedTupleGenericElementSpelledWithAngleBrackets: 83,
		.forwardedTupleGenericElement: 80,
		.forwardedTupleArrayElement: 97,
		.forwardedTupleDictionaryElement: 88,
		.forwardedTupleClosureElement: 89,
		.forwardedTupleSendableClosureElement: 96,
		.forwardedTupleOptionalClosureElement: 87,
		.forwardedTupleExistentialElement: 94,
		.forwardedTupleOptionalExistentialElement: 87,
		.forwardedTupleTupleElement: 98,
		.forwardedTupleTypedThrowsClosureElement: 93,
		.forwardedTupleVariadicClosureElement: 77,
		.forwardedTupleConventionClosureElement: 91,
		.forwardedTupleIsolatedAnyClosureElement: 97,
		.forwardedTupleQualifiedGlobalActorClosureElement: 75,
		.forwardedTupleNonisolatedNonsendingClosureElement: 86,
		.forwardedTupleKeywordLabel: 173,
		.forwardedPropertiesTypealiasArgument: 156,
		.forwardedTupleBuilderReceivedByMockedType: 137,
		.multipleRoots: 2_134,
		.generateMock: 2_556,
		.lazyCycle: 1_524,
		.constantCycleCloser: 366,
		.builderReceivedInsideItsTree: 179,
		.sendableBuilderReceivedInsideItsTree: 68,
		.builderReceivedInsideItsTreeBesideBuilderLeftNil: 40,
		.buildersReceivingEachOther: 246,
		.sendableBuildersReceivingEachOther: 80,
		.receivedLoopMemberWithCycleParameters: 21,
		.sendableReceivedLoopMemberWithCycleParameters: 14,
		.sameLabelWithDifferentTypes: 1_405,
		.labelSpelledAsGeneratedName: 699,
		.dependencyMockCannotBuild: 1_579,
		.dependencyMockCannotBuildReceivedBeneathItsOwner: 267,
		.dependencyMockCannotBuildReceivedLazilyBesideItsMockedOwner: 68,
		.dependencyMockCannotBuildLazilyInstantiatedReceivedAsOtherKindBesideItsMockedOwner: 9,
		.sendableAndNonSendableWrappers: 592,
		.mockedTypeOnLazyCycle: 704,
		.typesReceivingEachOtherOnlyIfAvailable: 298,
		.labelReceivedAsInstanceAndAsInstantiator: 244,
		.sameLabelReceivedAsDifferentUnbuildableWrappers: 134,
		.receivedErasedInstantiator: 895,
		.forwardedErasedInstantiator: 171,
		.defaultValuedInstantiateParameter: 643,
		.nonSendableValuesInsideSendableBuilder: 152,
		.handWrittenMockUnderMockCondition: 749,
		.customMockNameBesideGeneratedMock: 894,
		.mockOnlyExtensionOfReceivedType: 1_095,
		.instantiableStruct: 544,
		.additionalMockToGenerate: 653,
		.generateDependencyTree: 0,
		.twinsOverSharedScreen: 98,
		.twinsOverSharedScreenValueFirst: 52,
		.twinsOverSharedScreenWrapperFirst: 46,
		.twinsOverSharedScreenSendableWrapper: 20,
		.twinsOverSharedScreenScreenReceivesOnlyIfAvailable: 36,
		.twinsOverSharedScreenScreenBuildsPanel: 32,
		.twinsOverSharedScreenFirstThroughInstantiator: 46,
		.twinsOverSharedScreenTopOpensSecond: 44,
		.twinsOverSharedScreenThemeInSameForm: 37,
		.twinsOverSharedScreenThemeInMixedForms: 29,
		.twinsOverSharedScreenThemeInMixedFormsInsideSendableBuilder: 16,
	]

	/// The graphs of seeds `0..<seedCount` drawn with `features`, and what is pinned about them. Each generator
	/// feature has a corpus of its own, so that turning a feature on changes no graph of the corpus drawn without it.
	struct Corpus {
		/// The name the long run's report lines carry, which ci.yml's combine job groups shards by.
		let name: String
		let features: Set<GraphFuzzerGeneratorFeature>
		let seedCount: Int
		let fixtureHash: UInt64
		let acceptedSeedCount: Int
		let acceptedSeedsSum: UInt64
		/// How many of the graphs the tool accepts show each `GraphFuzzerFeature`, read from their source as the smoke
		/// batch reads them, for a corpus that pins them; empty for a corpus that does not.
		var acceptedFeatureCounts = [GraphFuzzerFeature: Int]()
		let knownIssues: [GraphFuzzerKnownIssue]
		/// The name of the list `knownIssues` is read from, which a stale entry's message names.
		let knownIssuesName: String
		/// What to edit when a seed of `knownIssues` no longer fails in this corpus, by the shape it was listed under
		/// and the list that put the seed there.
		let staleSeedRemedy: @Sendable (GraphFuzzerKnownIssue, UInt64) -> String
		/// How many graphs the value oracle compares with their inline build: those the tool accepts with a seam and
		/// without it.
		let valueOracleInspectedGraphCount: Int
		/// The spellings each of which some graph the tool accepts must draw.
		let spellingDrawFeatures: Set<GraphFuzzerSeamDrawFeature>
		/// How many graphs the tool rejects with an error that a caller in another module holds a value the seam tier it
		/// calls omits, which the omitted-value oracle judges against the inline build.
		let omittedValueGraphCount: Int
		/// The least share, in percent of the graphs the tool accepts, of the graphs whose generated code shows each public
		/// mock output feature, for the features that have one.
		var outputFeatureMinimumShares = [GraphFuzzerPublicMockOutputFeature: Int]()
		/// Text that each of the errors whose rejections the corpus pins contains: a public mock's own errors
		/// (`GraphFuzzerOracle.publicMockOnlyErrorMarkers`), or the errors of a cycle's label in a seam's tree.
		var errorMarkers = [String]()
		/// How many graphs the tool rejects with each error of `errorMarkers`, in its order.
		var errorGraphCounts = [Int]()
		/// The draws whose graphs the tool accepts the corpus counts, so that a draw the tool always rejects fails a pin.
		var drawFeaturesCountedWhenAccepted = Set<GraphFuzzerSeamDrawFeature>()
		/// How many of the graphs the tool accepts show each draw of `drawFeaturesCountedWhenAccepted`, counted whether or
		/// not the graph fails, as the accepted-seed pins are.
		var acceptedDrawFeatureCounts = [GraphFuzzerSeamDrawFeature: Int]()
		/// The public mock draws whose graphs the tool accepts the corpus counts, as `drawFeaturesCountedWhenAccepted` does
		/// for the seam draws.
		var publicMockDrawFeaturesCountedWhenAccepted = Set<GraphFuzzerPublicMockDrawFeature>()
		/// How many of the graphs the tool accepts show each draw of `publicMockDrawFeaturesCountedWhenAccepted`.
		var acceptedPublicMockDrawFeatureCounts = [GraphFuzzerPublicMockDrawFeature: Int]()
		/// What the base corpus's value oracle compares and skips over the whole corpus, or `nil` for a corpus that has
		/// no such oracle.
		var valueOracleCounts: GraphFuzzerValueOracleCounts?
		/// How many graphs name a type no declaration SafeDI reads declares, which the oracle runs again as their read
		/// twin (`GraphFuzzerFixture.readTwin`) and compares with the graph: none for a corpus that draws no such type.
		var readTwinGraphCount = 0
		/// What the retention oracle judges over the whole corpus (`retention` in the report), pinned: graphs with a hole it
		/// judged, those of them that draw its own shape, those whose hand-written builder's probe it judged, and the
		/// experiments only one path ran.
		var retentionCounts = GraphFuzzerRetentionCounts()
		/// What the level function capture check judges over the whole corpus (`level-captures` in the report), pinned: the
		/// graphs with a level function, those of them with a member closure that names its parameter, those member
		/// closures, the conversion functions and the fill functions.
		var levelFunctionCaptureCounts = GraphFuzzerLevelFunctionCaptureCounts()
		/// The gating draws of the seam corpus (`isForwardedLabelAcrossSeamCallShape`, `isRetentionShape`), whose judged
		/// graphs must reach `gatingDrawJudgedGraphFloor`.
		var gatingSeamDrawFeatures = Set<GraphFuzzerSeamDrawFeature>()
		/// The gating draws of the public mock corpus (`isCountedWhenAccepted`), as `gatingSeamDrawFeatures`.
		var gatingPublicMockDrawFeatures = Set<GraphFuzzerPublicMockDrawFeature>()

		/// The names of the corpus's gating draws and the shapes they roll, sorted.
		var gatingDrawNames: [String] {
			gatingSeamDrawFeatures.sorted().map(\.rawValue) + gatingPublicMockDrawFeatures.sorted().map(\.rawValue)
		}

		/// The names of the corpus's gating draws, each on a stream of its own, whose judged graphs must reach
		/// `gatingDrawJudgedGraphFloor`: those of `gatingDrawNames` that no other begins, since a shape a draw rolls is
		/// named after the draw, and every shape of a place held in an instantiator, its rolls included
		/// (`GraphFuzzerSeamDrawFeature.isForwardingPlaceShape`), each of which an accepted count alone would not show judged.
		var flooredGatingDrawNames: [String] {
			let names = gatingDrawNames
			return names.filter { name in
				GraphFuzzerSeamDrawFeature(rawValue: name)?.isForwardingPlaceShape == true || !names.contains { $0 != name && name.hasPrefix($0) }
			}
		}

		/// The gating draws of `result`'s graph that the oracles after acceptance judged: the graph is accepted, a known
		/// issue listing it masks no later failure (`GraphFuzzerKnownIssue.masksNoLaterFailure`), and the retention oracle
		/// judged it, for a retention draw, or the value comparator compared it, for any other.
		func gatingDrawsJudged(by result: GraphFuzzerResult, knownIssue: GraphFuzzerKnownIssue?) -> [String] {
			guard result.isAccepted, knownIssue?.masksNoLaterFailure ?? true else { return [] }
			let seamDraws = gatingSeamDrawFeatures.isEmpty ? [] : GraphFuzzerFeature.seamDrawFeatures(of: result.fixture).intersection(gatingSeamDrawFeatures).filter { feature in
				feature.isRetentionShape ? result.isJudgedForRetention : result.isComparedByValueOracle
			}
			let publicMockDraws = gatingPublicMockDrawFeatures.isEmpty ? [] : GraphFuzzerPublicMockDraw.drawFeatures(of: result.fixture).intersection(gatingPublicMockDrawFeatures).filter { feature in
				feature.isRetentionShape ? result.isJudgedForRetention : result.isComparedByValueOracle
			}
			return seamDraws.map(\.rawValue) + publicMockDraws.map(\.rawValue)
		}

		/// The builder surface's kinds (`GraphFuzzerBuilderSurface.floorKinds`) whose judged graphs must reach
		/// `builderSurfaceFloor` over the corpus, which ci.yml's combine job adds up and checks: every kind the corpus draws,
		/// none for a corpus without holes. A kind the corpus never draws is left out: the seam corpus draws no edit of a
		/// place's wrapper, no second call of a public mock and no new builder of an existing filling type but its second
		/// erasure, and the public mock corpus no inner seam and no second erasure.
		var builderSurfaceFlooredKinds = [String]()
		/// The seeds whose value graphs' probes traverse more wrappers than `DifferentialValueLimits()` allows, each listed
		/// by name so that only its graphs get `DifferentialValueLimits.isolatedFuzzerGraph`'s budget.
		var seedsTraversingPastTheBatchBudget = Set<UInt64>()
		/// The seeds whose value graphs' probes meet the instantiators of a root's loops of builders at every lap, so that
		/// describing each meeting anew spends even 100,000 traversals, each listed by name so that only its graphs are
		/// compared with `DifferentialValueLimits.loopsOfBuildersFuzzerGraph`, which calls each builder once beneath the
		/// same last calls.
		var seedsWithLoopsOfBuilders = Set<UInt64>()

		/// The seeds whose value graphs the value oracle compares each on its own, with their limits:
		/// `DifferentialValueLimits.isolatedFuzzerGraph` for those whose value-oracle fixture is known not to compile and
		/// `seedsTraversingPastTheBatchBudget`, and `loopsOfBuildersFuzzerGraph` for
		/// `seedsWithLoopsOfBuilders`.
		var isolatedValueGraphSeeds: [UInt64: DifferentialValueLimits] {
			Dictionary(uniqueKeysWithValues: Old412SafeDIToolGraphFuzzerTests.isolatedValueOracleSeeds(of: knownIssues).union(seedsTraversingPastTheBatchBudget).map { ($0, DifferentialValueLimits.isolatedFuzzerGraph) })
				.merging(seedsWithLoopsOfBuilders.map { ($0, DifferentialValueLimits.loopsOfBuildersFuzzerGraph) }) { isolated, _ in isolated }
		}
	}

	static let baseCorpus = Corpus(
		name: "base",
		features: [],
		seedCount: corpusSeedCount,
		fixtureHash: corpusFixtureHash,
		acceptedSeedCount: corpusAcceptedSeedCount,
		acceptedSeedsSum: corpusAcceptedSeedsSum,
		acceptedFeatureCounts: corpusAcceptedFeatureCounts,
		knownIssues: knownIssues,
		knownIssuesName: "knownIssues",
		staleSeedRemedy: { _, _ in "remove it from `knownIssuesBesideReportedIssueShapes`, or from `repeatedAncestorLazyCycleSeeds` or `receiveThroughCycleWalkedEarlierLazyCycleSeeds` for a reported issue’s shape, and from `seamCorpusSeedsOfOtherShapes` when it is listed there" },
		valueOracleInspectedGraphCount: corpusValueOracleInspectedGraphCount,
		spellingDrawFeatures: [],
		omittedValueGraphCount: 0,
		errorMarkers: [GraphFuzzerOracle.guardedMockParameterErrorMarker],
		errorGraphCounts: corpusErrorGraphCounts,
		valueOracleCounts: corpusValueOracleCounts,
		seedsWithLoopsOfBuilders: corpusSeedsWithLoopsOfBuilders,
	)

	/// Seeds whose root's mock meets the instantiators of its loops of builders at every lap: described anew at each
	/// meeting, 1677 spends 100,000 traversals in 407 s and 2675 grows past 8 GB.
	static let corpusSeedsWithLoopsOfBuilders: Set<UInt64> = [1_677, 2_675]

	/// How many of the corpus's graphs the tool rejects with the error of a hand-written mock's parameter whose
	/// dependency an inactive `#if` clause declares (`GraphFuzzerOracle.guardedMockParameterErrorMarker`): every graph
	/// that draws the shape (`addingGuardedMockParameterShapes`).
	static let corpusErrorGraphCounts = [66]

	/// How many of the corpus's graphs the base corpus's value oracle inspects: every graph the tool accepts.
	static let corpusValueOracleInspectedGraphCount = corpusAcceptedSeedCount

	/// What the base corpus's value oracle compares and skips over the whole corpus (`GraphFuzzerValueOracleCounts`).
	static let corpusValueOracleCounts = GraphFuzzerValueOracleCounts(
		rootPairCount: 6_441,
		rootPairsSum: GraphFuzzerSeedSetSum(value: 0xA1002BC9DE105045),
		mirroredPairCount: 7_179,
		mirroredPairsSum: GraphFuzzerSeedSetSum(value: 0x6C4077393AA8D662),
		skipCounts: [
			.requiredParameter: 1_666,
			.twoFormsOfOneLabel: 360,
			.requiredOptionalReceiveOfNonOptionalDeclaration: 49,
			.requiredReceiveOfUncreatedAlias: 40,
			.mainActorBuilderDraw: 322,
		],
		shapeCounts: [
			.rootTreePropertyReceivedByTwoOrMoreTypes: 1_915,
			.rootTreeLabelDeclaredAtTwoDepthsAboveReceiver: 285,
			.promotedDependencyReceivedByTwoOrMoreTypes: 565,
			.onlyIfAvailableAliasOfPromotedDependency: 122,
			.requiredAliasOfPromotedDependency: 402,
			.promotedWrapperReceivedInAnotherForm: 66,
			.instanceOfPromotedWrapperPassedToMockedType: 4,
			.onlyIfAvailableReceiveInMockedTypesTreeLeftUnbuilt: 1_077,
		],
		drawnMocksMatchingOnlyAfterNormalizationCount: 953,
		drawnMocksMatchingOnlyAfterMergingHomesCount: 4,
		mirroredPairsTakingSamplesCount: 972,
		forwardedPropertiesSampleCount: 2_818,
		overridePairCount: 9_260,
		overridePairsSum: GraphFuzzerSeedSetSum(value: 0x0E62F19177F82261),
		overrideFieldKindCounts: [
			.builder: 5_689,
			.configuration: 3_571,
		],
		// Not pinned yet: the corpus run that first judges the every-depth override oracle writes these seven.
		everyDepthOverridePairCount: 7_987,
		everyDepthOverridePairsSum: GraphFuzzerSeedSetSum(value: 0x29339E79F9273573),
		everyDepthOverrideFieldCount: 28_781,
		everyDepthOverrideNestedFieldCount: 9_642,
		everyDepthOverrideInstantiatedFieldCount: 13_435,
		everyDepthOverrideEveryLapFieldCount: 6_017,
		everyDepthOverrideLeafPairCount: 4_552,
		pinnedPlacePairCount: 105,
		nestedCyclePairCount: 92,
	)

	/// The seeds of `knownIssues` whose value-oracle fixture is known not to compile.
	static func isolatedValueOracleSeeds(of knownIssues: [GraphFuzzerKnownIssue]) -> Set<UInt64> {
		Set(knownIssues.filter { knownIssue in
			knownIssue.signatures.contains { signature in
				if case .valueOracleFixtureDoesNotCompile = signature {
					true
				} else {
					false
				}
			}
		}.flatMap(\.seeds))
	}

	/// The corpus drawn with the `generateDependencyTree` feature: seeds `0..<seamCorpusSeedCount`, each graph with
	/// one type a root reaches declared as a seam. Smaller than the base corpus while the feature settles.
	static let seamCorpus = Corpus(
		name: GraphFuzzerGeneratorFeature.generateDependencyTree.rawValue,
		features: [.generateDependencyTree],
		seedCount: seamCorpusSeedCount,
		fixtureHash: seamCorpusFixtureHash,
		acceptedSeedCount: seamCorpusAcceptedSeedCount,
		acceptedSeedsSum: seamCorpusAcceptedSeedsSum,
		knownIssues: seamKnownIssues,
		knownIssuesName: "seamKnownIssues",
		// A label-sorted seed leaves its own list; an inherited seed leaves `knownIssues` when the base corpus reports
		// it stale too, and is otherwise one the seam's draw changed.
		staleSeedRemedy: { knownIssue, seed in
			if knownIssue.reason == labelSortedPassThroughReason {
				"remove it from `labelSortedPassThroughSeeds`"
			} else if knownIssue.reason == labelSortedPassThroughAndMockParametersReason {
				"remove it from `labelSortedPassThroughSeedsWhoseMockParametersAlsoChange`"
			} else if seamCorpusSeedsAddedToInheritedShapes[knownIssue.reason]?.contains(seed) == true {
				"remove it from `seamCorpusSeedsAddedToInheritedShapes`"
			} else {
				"remove it from `knownIssuesBesideReportedIssueShapes` if the base corpus reports it stale too, else add it to `seamCorpusSeedsOfOtherShapes`"
			}
		},
		valueOracleInspectedGraphCount: seamCorpusValueOracleInspectedGraphCount,
		spellingDrawFeatures: Set(GraphFuzzerSpelling.allCases.map(\.drawFeature)),
		omittedValueGraphCount: seamCorpusOmittedValueGraphCount,
		errorMarkers: seamCorpusErrorMarkers,
		errorGraphCounts: seamCorpusErrorGraphCounts,
		drawFeaturesCountedWhenAccepted: Set(GraphFuzzerSeamDrawFeature.allCases.filter { $0.isTwinShape || $0.isAliasSpellingRollShape || $0.isCycleParameterShape || $0.isForwardedLabelAcrossSeamCallShape || $0.isRetentionShape || $0.isErasurePlaceShape || $0.isForwardingPlaceShape || $0.isPassedUpPlaceReadingPassingSeamsValueShape || $0.isFixedSeamCallDefectShape || $0.isOptionalPlaceShape || $0.isReadThroughViewShape || $0.isSeamCallReachedOnTwoPathsShape || $0.isSendableFillKeptInItsCallShape || $0.isRootDispatcherHandingCallersValueShape || $0.isSharedFillBodyShape || $0.isScreenPlaceShape || $0.isLazyRouteShape }),
		acceptedDrawFeatureCounts: seamCorpusAcceptedDrawFeatureCounts,
		readTwinGraphCount: seamCorpusReadTwinGraphCount,
		retentionCounts: seamCorpusRetentionCounts,
		levelFunctionCaptureCounts: seamCorpusLevelFunctionCaptureCounts,
		gatingSeamDrawFeatures: Set(GraphFuzzerSeamDrawFeature.allCases.filter { $0.isForwardedLabelAcrossSeamCallShape || $0.isRetentionShape || $0.isForwardingPlaceShape || $0.isPassedUpPlaceReadingPassingSeamsValueShape || $0.isFixedSeamCallDefectShape || $0.isOptionalPlaceShape }),
		builderSurfaceFlooredKinds: [
			"base-plain",
			"base-lazy",
			"base-forwarding",
			"base-sendable",
			"secondPlaceInAnotherType",
			"secondPlaceInInnerSeamOfAnotherModule",
			"holderMovedToInnerSeamOfAnotherModule",
			"placeBehindLazilyInstantiated",
			"placeOfNewBuilderInInnerSeamOfAnotherModule",
			"placeOfHoleTypeNamedAfterSendableLabel",
			"placeForwardingOtherValues",
			"placeForwardingOtherValuesRemedied",
			"placeForwardingOtherValuesInInnerSeamOfAnotherModule",
			"placeForwardingOtherValuesInInnerSeamOfAnotherModuleRemedied",
			"lazilyInstantiatedPlaceMovedBack",
			"secondErasureOfFillingType",
			"remedyKeepsDrawnBuilders",
			"instantiatorPlaceMovedToPlainPlace",
			"instantiatorChangedToErasedInstantiator",
			"sendableInstantiatorPlaceMovedToPlainPlace",
			"sendableInstantiatorChangedToSendableErasedInstantiator",
			"plainPlaceMovedToInstantiator",
			"erasedInstantiatorChangedToInstantiator",
			"plainPlaceMovedToSendableInstantiator",
			"sendableErasedInstantiatorChangedToSendableInstantiator",
			GraphFuzzerBuilderSurface.wrapperBuilderCallKind,
		],
		seedsTraversingPastTheBatchBudget: seamCorpusSeedsTraversingPastTheBatchBudget,
	)

	/// The fewest graphs of each gating draw (`Corpus.flooredGatingDrawNames`) that the oracles after acceptance judge
	/// (`Corpus.gatingDrawsJudged(by:knownIssue:)`), and the fewest graphs the retention oracle judges of each count
	/// `retentionCounts` pins but the unpaired experiments, that a corpus must hold for the check to gate: ten graphs per
	/// draw.
	static let gatingDrawJudgedGraphFloor = 10

	/// The fewest graphs of a corpus the oracle must run again with no skip of a clean subtree in the validation walk
	/// (`GraphFuzzerToolRuns.cleanSubtreeSkipFailure`) for that comparison to stand in for unit tests.
	static let cleanSubtreeSkipOffGraphFloor = 10

	/// What the retention oracle judges over the seam corpus (`Corpus.retentionCounts`). Pins: derived on CI.
	static let seamCorpusRetentionCounts = GraphFuzzerRetentionCounts(judged: 114, judgedDrawingRetentionShape: 110, judgedThroughHandWrittenBuilder: 70, unpairedExperiments: 0, judgedHoldingForwardingWrapper: ["ErasedInstantiator": 78, "SendableErasedInstantiator": 22, "Instantiator": 75, "SendableInstantiator": 21])

	/// What the level function capture check judges over the seam corpus (`Corpus.levelFunctionCaptureCounts`). Pins:
	/// derived on CI.
	static let seamCorpusLevelFunctionCaptureCounts = GraphFuzzerLevelFunctionCaptureCounts(judged: 249, judgedWithNamed: 216, named: 2_411, conversions: 0, fills: 389)

	/// What the level function capture check judges over the public mock corpus (`Corpus.levelFunctionCaptureCounts`).
	/// Pins: derived on CI.
	static let publicMockCorpusLevelFunctionCaptureCounts = GraphFuzzerLevelFunctionCaptureCounts(judged: 650, judgedWithNamed: 399, named: 1_075, conversions: 0, fills: 504)

	/// What the retention oracle judges over the public mock corpus (`Corpus.retentionCounts`). Pins: derived on CI.
	static let publicMockCorpusRetentionCounts = GraphFuzzerRetentionCounts(judged: 731, judgedDrawingRetentionShape: 131, judgedThroughHandWrittenBuilder: 92, unpairedExperiments: 0)

	static let seamCorpusSeedCount = 2_000
	static let seamCorpusFixtureHash: UInt64 = 0xA2DFC61CD88A5D0C
	static let seamCorpusAcceptedSeedCount = 612
	static let seamCorpusAcceptedSeedsSum: UInt64 = 0xD198A3C7E47BEAB1
	/// How many of the seam corpus's graphs the tool accepts with their seams and without them, which the value
	/// oracle compares.
	static let seamCorpusValueOracleInspectedGraphCount = 479
	/// How many of the seam corpus's graphs the tool rejects because a caller holds a value the tier it calls omits.
	static let seamCorpusOmittedValueGraphCount = 0
	/// The errors of a cycle's label in a seam's tree whose rejections the seam corpus pins, which
	/// `addingCycleParameterShapes` draws by design: a fill that reads a label a cycle declares again with no cycle
	/// parameter to carry it (`declarationBoundOnCycleReentry`), forms of a label one cycle parameter cannot carry
	/// (`unpassableCycleLabel`), a fill that requires what its scope carries only optionally (`fieldHeldOnlyOptionally`),
	/// and a plain wrapper captured inside a `Sendable` one (`nonSendableWrapperCaptures`). The third marker is the part of
	/// `fieldHeldOnlyOptionally`'s message both of its causes share: the seam's tree receiving the label only if available,
	/// and a builder function a lazy cycle closes on taking it as a parameter. The last two are a fill that builds its seam
	/// again and reads a value only the place it fills carries (`fieldOfReenteringPlace`), which `addingHoleShapes` draws in
	/// a screen: a read only if available, then a required read, counted apart.
	static let seamCorpusErrorMarkers = [
		"the same values at every level of that cycle",
		"which one value cannot carry together",
		"only as `",
		"cannot be received inside a `@Sendable` function in chain",
		"would get `nil` or another value.",
		"would get another value.",
	]
	/// How many of the seam corpus's graphs the tool rejects with each error of `seamCorpusErrorMarkers`, in its order.
	static let seamCorpusErrorGraphCounts = [17, 15, 7, 53, 31, 8]
	/// How many of the seam corpus's graphs the tool accepts show each of `addingCycleParameterShapes`' draws, so that a
	/// draw the tool rejects every time, or a change that rejects more of them, names the shape. Four draws the tool rejects
	/// by design are pinned at none: an instantiator declaration between beside by-value ones, which hides the reads beneath
	/// it, a fill's read of a label no cycle parameter carries (`declarationBoundOnCycleReentry`, among
	/// `seamCorpusErrorMarkers`), and a screen's fill that builds its seam again and reads, only if available or as
	/// required, a value only the place it fills carries (`fieldOfReenteringPlace`, the last two of `seamCorpusErrorMarkers`).
	static let seamCorpusAcceptedDrawFeatureCounts: [GraphFuzzerSeamDrawFeature: Int] = [
		.cycleParameterDeclaredAfterCloser: 27,
		.cycleParameterDeclaredAsAlias: 19,
		.cycleParameterDeclaredAsHidingInstantiator: 1,
		.cycleParameterDeclaredAsInstantiators: 31,
		.cycleParameterDeclaredBySeam: 95,
		.cycleParameterDeclaredLazily: 36,
		.cycleParameterDeferredFromCaller: 45,
		.cycleParameterDeferredNote: 47,
		.cycleParameterFillReadsLabel: 85,
		.cycleParameterFillReadsLabelNoParameterCarries: 0,
		.cycleParameterFillReadsNote: 52,
		.cycleParameterHoleAtOrBeneathDeclaration: 53,
		.cycleParameterHoleBetween: 59,
		.cycleParameterHoleOnClosedOnType: 52,
		.cycleParameterHoleOnReader: 14,
		.cycleParameterHoleOnSeam: 19,
		.cycleParameterMixedWrapperKinds: 6,
		.cycleParameterMocked: 33,
		.cycleParameterNestedCycle: 20,
		.cycleParameterNoteDeclaredAgain: 15,
		.cycleParameterNoteReceivedAfterLabel: 28,
		.cycleParameterOpenedByInstantiator: 64,
		.cycleParameterOpenedByValue: 20,
		.cycleParameterOpenedLazily: 60,
		.cycleParameterReaderBetween: 26,
		.cycleParameterReaderReceivesInstantiator: 25,
		.cycleParameterReaderReceivesOnlyIfAvailable: 33,
		.cycleParameterReaderReceivesWrapperOnlyIfAvailable: 3,
		.cycleParameterReaderRequiresValue: 48,
		.cycleParameterReaderRequiresWrapper: 5,
		.cycleParameterSeam: 144,
		.cycleParameterSendableWrappers: 34,
		.cycleParameterSideReceivesInstantiator: 9,
		.cycleParameterSideReceivesValue: 45,
		.cycleParameterSideReceivesWrapper: 5,
		.cycleParameterTwoLevelsDeep: 59,
		.cycleParameterUndeclaredAbove: 4,
		.cycleParameterWithoutReader: 16,
		.forwardedLabelAcrossSeamCall: 170,
		.forwardedLabelAcrossSeamCallCallerInsideSeam: 58,
		.forwardedLabelAcrossSeamCallFillReadsLabel: 76,
		.forwardedLabelAcrossSeamCallInnerOptional: 21,
		.forwardedLabelAcrossSeamCallOtherTypes: 49,
		.forwardedLabelAcrossSeamCallOuterDefers: 29,
		.forwardedLabelAcrossSeamCallPlaceBeneath: 51,
		.forwardedLabelAcrossSeamCallSameClassType: 38,
		.forwardedLabelAcrossSeamCallSameValueType: 33,
		.forwardedLabelAcrossSeamCallSendable: 46,
		.retentionLoopOfBuilders: 131,
		.retentionLoopOfBuildersBeneathSeam: 52,
		.retentionLoopOfBuildersFourMembers: 46,
		.retentionLoopOfBuildersSendable: 30,
		.retentionSeamValueBeforeBuilder: 187,
		.retentionSeamValueBeforeBuilderFillReadsValue: 33,
		.retentionSeamValueBeforeBuilderInnerSeam: 61,
		.retentionSeamValueBeforeBuilderLeafThroughInstantiator: 99,
		.retentionSeamValueBeforeBuilderSendable: 47,
		.holeErasureBeneathSeamInSendableFamily: 45,
		.holeErasureInsidePlainFill: 48,
		.holeErasureInsideSendableFill: 31,
		.holeForwardingPlace: 70,
		.holeForwardingPlaceLabeledPair: 59,
		.holeForwardingPlacePassedUp: 50,
		.holeForwardingPlaceSecondPlace: 63,
		.holeForwardingPlaceSecondPlaceSpelledOtherwise: 60,
		.holeInstantiatorPlace: 179,
		.holeInstantiatorPlaceBesideErased: 148,
		.holeInstantiatorPlaceBesidePlain: 154,
		.holeInstantiatorPlaceBesidePlainAcrossFamilies: 41,
		.holeLazyRoute: 97,
		.holeLazyRouteBeneathInstantiator: 33,
		.holeLazyRouteNestedSeamFillRequiresValue: 52,
		.holeLazyRouteReadOnlyIfAvailable: 51,
		.holeLazyRouteSecondFormPlace: 46,
		.holeLazyRouteSecondFormBeneathLevel: 27,
		.holeLazyRouteSendableWrapper: 20,
		.holeNothingForwardedPlace: 177,
		.holeNothingForwardedPlaceBesideInstantiator: 76,
		.holeNothingForwardedPlaceBesidePlain: 73,
		.holeNothingForwardedPlacePassedUp: 114,
		.retentionSeamValueBeforeBuilderForwardingPlace: 83,
		.carriedLevel: 125,
		.carriedLevelFillReadsForwarded: 41,
		.carriedLevelTwoRoutes: 84,
		.fillCallReadsOwnLevel: 166,
		.fillCallReadsOwnLevelInsideSendableFill: 44,
		.fillCallReadsOwnLevelSendableCall: 53,
		.fillCallReadsOwnLevelSendableRoute: 23,
		.fillCallReadsOwnLevelSharedLabel: 52,
		.holePassedUpPlaceReadsLazyValue: 38,
		.holePassedUpPlaceReadsOptionalField: 41,
		.holePassedUpPlaceReadsPassingSeamsValue: 39,
		.holePassedUpPlaceReadsValueTwoSeamsUp: 38,
		.passingUpCopies: 113,
		.passingUpCopiesFillReadsLabel: 50,
		.passingUpCopiesSeamsBindLabel: 27,
		.reenteredFill: 150,
		.reenteredFillCallBeneathFilledType: 42,
		.reenteredFillCallThroughSeamPassingPlaceUp: 63,
		.holeScreenPlace: 87,
		.holeScreenValueBuiltBySeam: 27,
		.holeScreenValueLostOnReentry: 1,
		.holeScreenValueReadWithoutReentry: 40,
		.holeScreenValueReceivedBySeam: 19,
		.holeScreenValueRequiredLostOnReentry: 0,
		.reenteredFillCallThroughSeamPassingPlaceUpByTypeOfAnotherModule: 13,
		.nestedCallChain: 40,
		.nestedCycleHole: 59,
		.nestedCycleHoleLabelDeclaredAfterCloser: 31,
		.nestedCycleHoleLabelReceivedBySeamPassingPlaceUp: 22,
		.nestedCycleHoleLabelReceivedByTypeBuiltAgain: 37,
		.nestedCycleHolePlaceOnScreen: 29,
		.nestedCycleHolePlacePassedUp: 22,
		.nestedCycleHoleThirdCycle: 19,
		.wrapperMix: 89,
		.wrapperMixValueAndSendableWrapper: 80,
		.wrapperMixWrapperReadInSendableFunction: 43,
		.placesOfOneCase: 136,
		.placesOfOneCaseHandFillsOtherValues: 114,
		.placesOfOneCaseFillReadsOnlyIfAvailable: 37,
		.reenteredFillCallThroughSeamPassingPlaceUpInSendableFill: 14,
		.reenteredFillReadsPlaceFieldDeclaredInFill: 40,
		.reenteredFillReadsPlaceFieldRemedied: 74,
		.reenteredFillEnclosingFillHoldsPlace: 58,
		.reenteredFillReadsValueAbove: 65,
		.reenteredFillReadsValueOfOneRouteRemedied: 69,
		.reenteredFillReentersEnclosingFill: 50,
		.carriedLevelFillReadsDeferredValue: 76,
		.carriedLevelFillReadsDeferredValueRootDeclares: 37,
		.carriedLevelFillReadsDeferredValueOnTopsRouteToo: 19,
		.carriedLevelFillReadsDeferredValueFromTwoSeams: 43,
		.carriedLevelFillReadsSendableWrapper: 14,
		.carriedLevelFillReadsSendableWrapperAlone: 14,
		.reenteredFillSendableCall: 13,
		.seamDependencyChainReadThroughView: 14,
		.seamDependencyReadThroughView: 80,
		.spelledAliasNamingProtocolWithoutAny: 23,
		.spelledAliasOnlyReceiveOfMockedChild: 13,
		.carrierDrawCoincidingLabel: 76,
		.carrierDrawCoincidingLabelOnSeamToo: 28,
		.carrierDrawKeySplitFamilies: 36,
		.carrierDrawLoopLevelReadByFill: 86,
		.carrierDrawLoopLevelReadByFillThreeMembers: 39,
		.optionalPlace: 150,
		.optionalPlaceFilled: 94,
		.optionalPlaceUnfilled: 56,
		.optionalPlaceOnSeam: 47,
		.optionalPlaceThroughInstantiator: 39,
		.optionalPlacePassedUp: 53,
		.optionalPlaceBesideRequiredPlace: 35,
		.optionalPlaceReceivedRequired: 60,
		.optionalPlaceSeamMocked: 14,
		.carrierDrawMixedInnerSeamFillAndPassUp: 60,
		.carrierDrawMixedInnerSeamFillAndPassUpThroughInstantiator: 29,
		.carrierDrawUnequalSiblings: 69,
		.carrierDrawUnequalSiblingsBeneathChild: 45,
		.carrierDrawWrappedBesidePlain: 84,
		.carrierDrawWrappedBesidePlainErased: 48,
		.carrierDrawWrappedBesidePlainLazy: 36,
		.nestedFillHole: 124,
		.nestedFillHoleBeneathInstantiator: 49,
		.nestedFillHoleInnerPlaceBeneathInstantiator: 45,
		.seamRing: 61,
		.seamRingOfSendableInstantiators: 16,
		.seamRingWithoutRootValues: 27,
		.seamRingRooted: 31,
		.twinsOverSharedScreen: 51,
		.twinsOverSharedScreenValueFirst: 27,
		.twinsOverSharedScreenWrapperFirst: 24,
		.twinsOverSharedScreenSendableWrapper: 12,
		.twinsOverSharedScreenScreenReceivesOnlyIfAvailable: 17,
		.twinsOverSharedScreenScreenBuildsPanel: 16,
		.twinsOverSharedScreenFirstThroughInstantiator: 28,
		.twinsOverSharedScreenTopOpensSecond: 21,
		.twinsOverSharedScreenInSeam: 51,
		.twinsOverSharedScreenThemeInSameForm: 16,
		.twinsOverSharedScreenThemeInMixedForms: 14,
		.twinsOverSharedScreenThemeInMixedFormsInsideSendableBuilder: 12,
		.holeSeamCallReachedOnTwoPaths: 70,
		.holeSendableFillKeptInItsCallCallsSeamItFills: 26,
		.holeRootDispatcherHandsCallersValue: 66,
		.holeFillBodySharedByCallsAtTwoDepths: 76,
		.holeFillBodySharedByPlacesAtTwoLevels: 40,
		.holeFillBodySharedReadsValueLevelBindsAgain: 16,
	]
	/// How many of the seam corpus's graphs name a type no declaration SafeDI reads declares, which the oracle compares
	/// with their read twin.
	static let seamCorpusReadTwinGraphCount = 288
	/// The seam corpus's seeds whose probes traverse more wrappers than a batch allows, compared on their own with
	/// `DifferentialValueLimits.isolatedFuzzerGraph`: seed 391, whose `S391_Root0()` traverses 130,726 through a chain of
	/// hole draws that re-enter one another (`HoleInner2`, `HoleDeep`, `HoleLoop`, `HoleSeam`), on its builds with the
	/// hole, visible and inline alike; and seed 883, whose `S883_Root0()` spends a batch's traversals through `HoleBoth`,
	/// `HolePing` and `HoleInner2` re-entering `HoleSeam`, with types shared under its hole, on both of its builds alike; and
	/// seed 945, whose `S945_HoleOtherRoot()` spends a batch's traversals through `HoleOuter`, `HoleRelay` and `HoleImpl`
	/// re-entering `HoleSeam`, whose place inside a plain fill `HoleNestScreen` holds, on both of its builds alike; and seed
	/// 1311, whose `S1311_Root0()` spends even a graph's own traversals through `HoleRelay`, `HoleLoop`, `HolePing` and
	/// `HoleDeep` re-entering `HoleSeam`, on both of its builds alike, as `seamKnownIssues` lists; the smoke batch's
	/// seeds 277 and 1890, below the corpus's size (`seamSmokeSeedsTraversingPastTheBatchBudget`); and seeds 4429 and
	/// 5059, past the corpus's size, which a run of the seam draw beyond the corpus spent a batch's traversals on through
	/// holes that re-enter `HoleSeam`, as seed 391 does, and which a graph's own traversals describe; and seeds 5043 and
	/// 5609, past the corpus's size too, which spend even a graph's own traversals through holes that re-enter `HoleSeam`,
	/// as seed 1311 does, in the comparator's probe alone: `generate` takes no longer on them than on another graph.
	static let seamCorpusSeedsTraversingPastTheBatchBudget: Set<UInt64> = [277, 391, 883, 945, 1_311, 1_890, 4_429, 5_043, 5_059, 5_609]

	/// The seam smoke batch's seeds whose probes traverse more wrappers than a batch allows, compared on their own as
	/// `seamCorpusSeedsTraversingPastTheBatchBudget`'s are: seed 1890, whose `S1890_HoleOtherRoot()` spends a batch's
	/// traversals through `HoleOuterS`, `HoleRelay` and `HoleDeep` re-entering `HoleSeam`; seed 3575, whose hole re-enters
	/// it through `HoleRelay` too; and seed 277, whose hole re-enters `HoleSeam` through a seam passing its place up, plain
	/// and `@Sendable`, beside the instantiator place.
	static let seamSmokeSeedsTraversingPastTheBatchBudget: Set<UInt64> = [277, 1_890, 3_575]

	/// The ordinary suite's batch of the seam corpus: graphs the tool accepts whose generated code, between them, shows
	/// every `GraphFuzzerSeamOutputFeature` – both kinds of pass-through, a call reading `.instance`, an `@escaping`
	/// closure parameter, an `@escaping @Sendable` one, an optional closure, the comment naming a type SafeDI reads no
	/// declaration of (seed 16), and a seam's own mock taking a builder that takes nothing (seed 934) – graphs split across
	/// modules, with a caller in another package, a caller in the seam's package without a package and a seam's module
	/// without one (seeds 31, 84, 180 and 215 between them), some
	/// also accepted inline, so the batch compiles every module, compares a split graph's values and compares one across the
	/// two integrations;
	/// graphs with a hole whose code, between them, shows every `GraphFuzzerHoleOutputFeature` – a passed-up builder whose
	/// fill re-enters the inner seam, a `@Sendable` builder whose fill re-enters its seam, a fill passed to a seam that passes
	/// its site up, also `@Sendable` (seeds 277 and 1890 between them) – and that draw, between them, every roll of
	/// `addingHoleShapes` with an accepted variant (with seeds 68, 227, 605 and 1890), the nested builders' draws among them
	/// – a second hole type (seed 215), a wrapper of the hole beside its by-value place (seeds 78 and 605), a cycle of two
	/// seams with a `@Sendable` edge (seed 93), and an inner seam reached by a plain and a `@Sendable` route, passed up with
	/// both enums, an inner `@Sendable` place on a `@Sendable` route and a place inside a `@Sendable` fill (seed 273), a place
	/// inside a plain fill on two routes of the inner seam's enum, two types deep, read through the inner seam's levels
	/// (seed 594, and seed 151 on two routes), on two calls (seed 1010) and read by its fulfiller (seed 1450), and a hole
	/// under a later member of a loop of received instantiators, declared by the seam (seed 347) or beneath it (seed 215),
	/// under every member through a shared leaf (seed 164), read from the member's level (seed 309), of three members (seed
	/// 1020) and with a member also built by value (seeds 309 and 347) – of which the name-stability oracle compares one
	/// without its second place; a split graph that
	/// declares a type in a flag's clause in the seam's module (`recordedInFlagClause`), which the two integrations agree
	/// on once the plugin flow's assertions about that module's block are excused (seed 84); and a graph it rejects, which
	/// `seamSmokeSeeds_exerciseSeamFeature_inGraphsTheToolAccepts` checks; and declarations moved beneath the seam's module
	/// (seed 153) and a chain of seams through the three modules beneath it (seed 347), which a caller computes from the
	/// seam's module's view (`GraphFuzzerSeamDependencyDraw`); and seams naming a type declared in a block that guards
	/// mock-only declarations, whose other clauses declare it at the same level (seed 277), wider (seed 151) or narrower
	/// (seed 1837), or which has none while another file declares it where `DEBUG` is inactive (seed 881), each compiled
	/// as a release build too; and `addingCycleParameterShapes`' cycle, its hole between the cycle's ends filled by a fill
	/// that reads the label the cycle declares again (seed 227), its hole on the seam (seed
	/// 705), the label aliased and both kinds of wrapper (seed 1010), instantiator declarations in a nested cycle (seed 24),
	/// and opened by value inside `Sendable` wrappers (seed 277). The union of the batches the hole rolls and the seam tests'
	/// draws were each pinned with, less the seeds whose renamed graph shows a known issue's shape: a tangle of cycles, which
	/// the tool now accepts, giving the seam a second hole type whose builders the move across wrapper names reorders
	/// (`seamBuilderOrderReason`), or a lazy cycle's configuration field (`lazyCycleConfigurationFieldReason`); seed 850 stands in for seed 93, whose forwarding place became a second
	/// hole type, for a hole read only if available. Seeds 227, 277, 309, 1020 and 1890, whose seams later draws gave a
	/// second hole type that the move reorders, stay for the shapes above: they are listed under `seamBuilderOrderReason`, a
	/// sanctioned order, which `seamSmokeSeeds_exerciseSeamFeature_inGraphsTheToolAccepts` counts as passing
	/// (`seamBuilderOrderShape(listedBy:)`). Seeds 0, 304 and 1010 are now rejected – both builds reject a
	/// re-entered fill's unremedied read of a value one route holds, and passing-up copies hide a label – so seeds 93, 273,
	/// 468, 743, 892 and 1986 show, accepted, the rolls they showed: a cycle of two seams with a `@Sendable` edge (seed 93),
	/// a diamond with a `@Sendable` seam, and seed 304's inner seam on a plain and a `@Sendable` route (seed 273),
	/// `HoleOwner` aliasing the field (seeds 468 and 1986), a fulfiller's
	/// `package` initializer in another package (seed 743), two calls of the plain fill (seed 892) and mixed wrapper kinds
	/// in the cycle (seed 1986); seeds 151, 309, 594 and 969 draw places inside a plain fill that spell their hole type
	/// with and without `any`, seed 969 with no known issue, and seeds 68 and 84 the remedied read of a value one route
	/// holds. Seed 2006 is a fill that builds its seam again and reads a value only the place it fills, inside an inner
	/// seam's screen, carries, which the tool rejects (`fieldOfReenteringPlace`), and seed 3575 one whose value the call that
	/// makes the fill hands on, a fill of a passed-up builder that calls the builder's seam again. Seeds 1815 and 4668
	/// fill a hole whose fill receives a parameter of the seam in a form the parameter does not provide, which the tool
	/// rejects as it rejects the seam whose own tree receives both forms. Pinned by `seamSmokeAndKnownIssueFixtureHash`.
	static let seamSmokeSeeds: [UInt64] = [0, 1, 16, 24, 31, 68, 78, 84, 92, 93, 151, 153, 164, 180, 215, 227, 273, 277, 304, 309, 347, 468, 594, 605, 705, 743, 850, 881, 892, 934, 969, 1_010, 1_020, 1_450, 1_815, 1_837, 1_890, 1_986, 2_006, 3_575, 4_668]

	static let seamSmokeAndKnownIssueFixtureHash: UInt64 = 0x435F7379543C0B50

	/// How many of the seam corpus's graphs each shape of `addingSeam` lands in, exactly, as the corpus run observed,
	/// so a draw that stops landing, or a change in a shape's share, fails
	/// `seamCorpus_drawsEachShapeInThePinnedNumberOfGraphs_whenFixturesAreGeneratedWithoutTheTool`.
	static let seamCorpusDrawFeatureCounts: [GraphFuzzerSeamDrawFeature: Int] = [
		.collidingFormsBeneathSeam: 136,
		.innerSeam: 1_263,
		.instanceHeldByCaller: 771,
		.instanceReceiveBeneathSeam: 1_146,
		.otherKindWrapperReceiveBeneathSeam: 63,
		.renameAboveSeam: 41,
		.renameOnSeamOrChild: 799,
		.requiredWrapperProvidingByValueForm: 361,
		.spelledAliasFulfillingProperty: 385,
		.spelledAliasNamingProtocolWithoutAny: 65,
		.spelledAliasOnlyReceiveOfMockedChild: 37,
		.spelledArray: 125,
		.spelledClosure: 131,
		.spelledClosureTakingExistential: 118,
		.spelledClosureWithParameterAndReturn: 133,
		.spelledExistential: 111,
		.spelledNestedType: 104,
		.spelledOnlyIfAvailablePassThrough: 205,
		.spelledOptionalClosure: 90,
		.spelledOptionalSendableClosure: 124,
		.spelledOwnForwarded: 476,
		.spelledOwnReceived: 377,
		.spelledRequiredPassThrough: 389,
		.spelledResult: 115,
		.spelledSendableClosure: 122,
		.spelledTupleWithClosure: 132,
		.spelledTypealias: 148,
		.synthesizedChild: 715,
		.synthesizedHeldProvider: 680,
		.synthesizedLazyProvider: 967,
		.synthesizedSharedProvider: 1_788,
		.uncreatedAliasDeclarationAbove: 170,
		.uncreatedAliasFulfillingPropertyPruned: 131,
		.uncreatedAliasLabelHeldByCaller: 241,
		.uncreatedAliasLabelParameter: 237,
		.uncreatedAliasOtherTypeBeside: 99,
		.uncreatedAliasReader: 95,
		.uncreatedAliasSamePropertyBeside: 89,
		.uncreatedAliasWrapperBeside: 164,
		.spelledOptionalFormOnSibling: 423,
		.spelledTreeMocked: 492,
		.uncreatedAliasFulfillingPropertyHeldByCaller: 351,
		.uncreatedAliasRequiredReader: 0,
		.uncreatedAliasLabelKeepingAliasReader: 76,
		.uncreatedAliasReaderInsideWrapper: 33,
		.uncreatedAliasReaderInsideNestedSeam: 35,
		.uncreatedAliasDeeperReader: 91,
		.uncreatedAliasOnSeamItself: 66,
		.uncreatedAliasFulfillingPropertyBeingBuilt: 92,
		.uncreatedAliasFulfillingPropertyGeneratedLater: 76,
		.uncreatedAliasRequiredOptionalParameter: 74,
		.uncreatedAliasExactFormAlias: 193,
		.uncreatedAliasAcceptedTwin: 325,
		.wrapperReceiveBeneathSeam: 1_158,
		.seamTypeNarrowerThanPublic: 457,
		.receiverNarrowerThanType: 590,
		.receiverTypeNarrowerThanItsInitializer: 151,
		.ownInitializerNarrowerWithNoPassThrough: 130,
		.ownInitializerNarrowerWithOnlyOptionalNarrowerPassThroughs: 163,
		.ownInitializerNarrowerThanTwoParameterLevels: 102,
		.requiredParameterNarrowerThanSeamType: 106,
		.ownOnlyIfAvailableParameter: 222,
		.ownOnlyIfAvailableParameterNarrowerThanSeam: 79,
		.providedValueHeldByCaller: 164,
		.providedValueHeldByNoCaller: 59,
		.unprovenAliasType: 50,
		.unprovenAliasTypeOnlyIfAvailable: 53,
		.aliasOfNarrowerInstantiableType: 49,
		.aliasFulfillingTypeAlsoReceived: 42,
		.namespaceExtensionUnspelled: 119,
		.namespaceExtensionSpelled: 75,
		.publicNamespace: 53,
		.namespaceInMarkerFreeFile: 100,
		.namespaceTypeOnlyThroughExistential: 103,
		.instantiableExtensionOfNarrowerType: 123,
		.qualifiedAllowlistMention: 40,
		.mockCappedByItsExtension: 111,
		.mockCapRaisedByUnreachedMention: 63,
		.mockInInstantiableExtension: 62,
		.typeInExtensionOfSeam: 81,
		.typeInExtensionOfNarrowerRecordedType: 71,
		.valueDeclaredAfterSeam: 138,
		.moduleSplit: 935,
		.otherPackageCaller: 430,
		.samePackageCallerRunWithoutPackageName: 116,
		.seamModuleRunWithoutPackageName: 124,
		.seamDependency: 749,
		.seamDependencyChain: 108,
		.seamDependencyReadThroughView: 400,
		.seamDependencyChainReadThroughView: 62,
		.hole: 647,
		.holeOwnedBySeam: 159,
		.holeProtocolInMarkerFreeFile: 314,
		.holeProtocolPackage: 121,
		.holeBeneathConstant: 118,
		.holeBeneathInstantiator: 177,
		.holeBeneathSendableInstantiator: 68,
		.holeBeneathLazilyInstantiated: 104,
		.holeBeneathSendableLazilyInstantiated: 21,
		.holeOwnerReachedAtTwoSites: 102,
		.holeReadsField: 328,
		.holeReadsCallerValue: 280,
		.holePassedUp: 425,
		.holeReentersSeam: 80,
		.holeReentersSeamBeneathRedeclaredLabel: 13,
		.holeReentersInnerSeamOfPassedUpBuilder: 31,
		.holeSeamReentersItself: 38,
		.holeSeamReentersItselfBeneathBoundLabel: 2,
		.holeCrossPackage: 180,
		.holeCrossPackageFulfillerInitializerPackage: 29,
		.holeCrossPackageFulfillerBuildsPackageInitializerOfSeamsPackage: 22,
		.holeNarrowerField: 37,
		.holeLevelOfSevenValues: 49,
		.holeLevelOfEightValues: 71,
		.holeLevelOfNineValues: 75,
		.holeLevelOfTwelveValues: 69,
		.holeLevelWithPackageValueOnPublicSeam: 52,
		.holeLevelOfPackageValuesOnPackageSeam: 43,
		.holeAliasOrOnlyIfAvailable: 118,
		.holeReadOnlyIfAvailable: 64,
		.holeOwnerAliasesField: 48,
		.holeOwnerLabeledAsKeyword: 205,
		.holeSendablePlaceLabeledAsKeyword: 42,
		.holeMocks: 99,
		.holeImplInNamespace: 95,
		.holeSeamModuleWithoutPackageName: 74,
		.holeReentryThroughPassingSeam: 36,
		.holeReentryThroughPassingSeamBeneathBoundLabel: 14,
		.holeReentryThroughSendablePassingSeam: 15,
		.holeSecondHole: 197,
		.holeSecondHoleBeneathRedeclaredLabel: 3,
		.holeSendableDiamond: 45,
		.holeNestedSameLabelFill: 42,
		.holeSecondHoleType: 68,
		.holeSecondHoleTypeCollidingStem: 98,
		.holeFillReadsForwardedValueOutsideSendableFunction: 10,
		.holeFillReadsDeclaredValueOutsideSendableFunction: 25,
		.holeForwardingPlace: 237,
		.holeInnerSeamPlainAndSendableRoutes: 60,
		.holeInnerSeamWithBothEnums: 31,
		.holeTwoSeamCycleWithSendableEdge: 49,
		.holeInnerSendablePlaceOnSendableRoute: 54,
		.holeLazyWrapperBesideByValuePlace: 117,
		.holeSendableLazyWrapperBesideByValuePlace: 48,
		.holePlaceInsideSendableFill: 178,
		.holeSharedTypes: 172,
		.holeSharedTypesThroughModel: 84,
		.holeTangleOfCycles: 154,
		.holeTangleReadsInstantiator: 75,
		.holeTangleTReadsMark: 136,
		.holeTangleTBuiltByValue: 82,
		.holeLazyRoute: 334,
		.holeLazyRouteSendableWrapper: 91,
		.holeLazyRouteReadOnlyIfAvailable: 152,
		.holeLazyRouteBeneathInstantiator: 137,
		.holeLazyRouteNestedSeamFillRequiresValue: 162,
		.holeLazyRouteSecondFormPlace: 167,
		.holeLazyRouteSecondFormBeneathLevel: 89,
		.holePlaceInsidePlainFill: 234,
		.holePlaceInsidePlainFillOnTwoInnerRoutes: 117,
		.holePlaceInsidePlainFillReadsInnerLevel: 120,
		.holePlaceInsidePlainFillTwoTypesDeep: 94,
		.holePlaceInsidePlainFillTwoCalls: 66,
		.holePlaceInsidePlainFillFulfillerReadsInnerLevel: 55,
		.holePlacesInsideFillSpellTypeWithAndWithoutAny: 136,
		.holeUnderLaterLoopMember: 84,
		.holeUnderEveryLoopMember: 60,
		.holeLoopOfThreeMembers: 26,
		.holeLoopPlaceThroughSharedLeaf: 28,
		.holeLoopBeneathSeam: 28,
		.holeLoopMemberLevelReadByFill: 29,
		.holeLoopMemberAlsoBuiltByValue: 27,
		.holeErasureInsidePlainFill: 180,
		.holeErasureInsideSendableFill: 163,
		.holeErasureBeneathSeamInSendableFamily: 216,
		.uncreatedAliasLabelLazilyInstantiatedBeside: 52,
		.uncreatedAliasLabelReceivedBeside: 33,
		.uncreatedAliasLabelOnMid: 7,
		.uncreatedAliasSeamRequiresLabel: 16,
		.uncreatedAliasSeamReceivesLabelAsAnotherType: 17,
		.uncreatedAliasLabelAliasesOtherParameter: 22,
		.uncreatedAliasLabelDeclaredAfterDetail: 66,
		.uncreatedAliasLabelDeclaredBesideAndAbove: 48,
		.uncreatedAliasClientReceivesWrapper: 34,
		.uncreatedAliasReaderOfAliasOfAlias: 25,
		.uncreatedAliasRequiredLabelKeepingAliasReader: 29,
		.uncreatedAliasReaderRedeclaresAlias: 23,
		.uncreatedAliasLabelGeneratedAfterDetail: 104,
		.uncreatedAliasSeamReceivesFulfillingPropertyOnlyIfAvailable: 89,
		.uncreatedAliasFulfillingPropertyRequiredBeside: 70,
		.uncreatedAliasAcrossModules: 223,
		.spelledAcrossModules: 357,
		.unreadParameterType: 288,
		.unreadParameterTypeThroughTypealias: 35,
		.recordedInsideConditionalBlock: 49,
		.recordedInFlagClause: 95,
		.unreadBoundaryInPackageExtension: 45,
		.unreadBoundaryInExtensionOfNestedType: 48,
		.unreadBoundaryInternalTypealias: 52,
		.unreadAcrossModules: 112,
		.mockOnlyBlockTypeElseSameLevel: 44,
		.mockOnlyBlockTypeElseWider: 61,
		.mockOnlyBlockTypeElseNarrower: 50,
		.mockOnlyBlockTypeRedeclaredWhereMockConditionIsInactive: 57,
		.mockOnlyBlockAcrossModules: 56,
		.formsAcrossModules: 282,
		.formsSeam: 986,
		.formsByValueReceive: 548,
		.formsWrapperReceive: 685,
		.formsOptionalWrapperReceive: 210,
		.formsSeamOwnReceive: 105,
		.formsDetailInSendableBuilder: 66,
		.formsCallerHoldsInstance: 115,
		.formsCallerHoldsWrapper: 478,
		.formsCallerForwardsOptionalForm: 133,
		.formsCallerHoldsNearerOptionalInstance: 42,
		.formsInstanceTreeBuildsSeam: 54,
		.formsInstanceTreeReceivesSeamOnlyIfAvailable: 91,
		.formsCallerHoldsNothing: 73,
		.formsUserDeclaredAfterSeam: 343,
		.foundationQualifiedAllowlistMention: 40,
		.mockOnlyFakeMentionsReceivedType: 118,
		.lazilyInstantiatedProvider: 47,
		.hostReceivesValuesOnlyIfAvailable: 114,
		.seamReachedThroughHolder: 201,
		.samePackageHostIsSeam: 327,
		.otherPackageHostIsSeam: 86,
		.cycleParameterSeam: 660,
		.cycleParameterOpenedByInstantiator: 291,
		.cycleParameterOpenedLazily: 273,
		.cycleParameterOpenedByValue: 96,
		.cycleParameterSendableWrappers: 180,
		.cycleParameterMixedWrapperKinds: 50,
		.cycleParameterTwoLevelsDeep: 264,
		.cycleParameterNestedCycle: 82,
		.cycleParameterDeclaredLazily: 208,
		.cycleParameterDeclaredAsInstantiators: 112,
		.cycleParameterDeclaredAsHidingInstantiator: 15,
		.cycleParameterDeclaredAsAlias: 81,
		.cycleParameterDeclaredAfterCloser: 130,
		.cycleParameterReaderRequiresValue: 203,
		.cycleParameterReaderReceivesOnlyIfAvailable: 169,
		.cycleParameterReaderRequiresWrapper: 29,
		.cycleParameterReaderReceivesWrapperOnlyIfAvailable: 28,
		.cycleParameterReaderReceivesInstantiator: 85,
		.cycleParameterWithoutReader: 84,
		.cycleParameterReaderBetween: 108,
		.cycleParameterSideReceivesValue: 164,
		.cycleParameterSideReceivesWrapper: 60,
		.cycleParameterSideReceivesInstantiator: 39,
		.cycleParameterDeclaredBySeam: 401,
		.cycleParameterDeferredFromCaller: 231,
		.cycleParameterUndeclaredAbove: 28,
		.cycleParameterHoleOnSeam: 104,
		.cycleParameterHoleOnClosedOnType: 244,
		.cycleParameterHoleBetween: 252,
		.cycleParameterHoleAtOrBeneathDeclaration: 218,
		.cycleParameterHoleOnReader: 60,
		.cycleParameterFillReadsLabel: 436,
		.cycleParameterFillReadsLabelNoParameterCarries: 5,
		.cycleParameterDeferredNote: 199,
		.cycleParameterNoteReceivedAfterLabel: 100,
		.cycleParameterNoteDeclaredAgain: 56,
		.cycleParameterFillReadsNote: 207,
		.cycleParameterMocked: 147,
		.forwardedLabelAcrossSeamCall: 797,
		.forwardedLabelAcrossSeamCallCallerInsideSeam: 260,
		.forwardedLabelAcrossSeamCallFillReadsLabel: 340,
		.forwardedLabelAcrossSeamCallInnerOptional: 111,
		.forwardedLabelAcrossSeamCallOtherTypes: 233,
		.forwardedLabelAcrossSeamCallOuterDefers: 120,
		.forwardedLabelAcrossSeamCallPlaceBeneath: 243,
		.forwardedLabelAcrossSeamCallSameClassType: 160,
		.forwardedLabelAcrossSeamCallSameValueType: 173,
		.forwardedLabelAcrossSeamCallSendable: 220,
		.retentionLoopOfBuilders: 539,
		.retentionLoopOfBuildersBeneathSeam: 227,
		.retentionLoopOfBuildersFourMembers: 202,
		.retentionLoopOfBuildersSendable: 142,
		.retentionSeamValueBeforeBuilder: 779,
		.retentionSeamValueBeforeBuilderFillReadsValue: 143,
		.retentionSeamValueBeforeBuilderInnerSeam: 270,
		.retentionSeamValueBeforeBuilderLeafThroughInstantiator: 395,
		.retentionSeamValueBeforeBuilderSendable: 208,
		.holeForwardingPlaceLabeledPair: 182,
		.holeForwardingPlaceSecondPlace: 210,
		.holeForwardingPlaceSecondPlaceSpelledOtherwise: 201,
		.holeForwardingPlacePassedUp: 176,
		.holeInstantiatorPlace: 615,
		.holeInstantiatorPlaceBesideErased: 514,
		.holeInstantiatorPlaceBesidePlain: 547,
		.holeInstantiatorPlaceBesidePlainAcrossFamilies: 207,
		.holeNothingForwardedPlace: 617,
		.holeNothingForwardedPlaceBesidePlain: 258,
		.holeNothingForwardedPlaceBesideInstantiator: 288,
		.holeNothingForwardedPlacePassedUp: 408,
		.retentionSeamValueBeforeBuilderForwardingPlace: 326,
		.fillCallReadsOwnLevel: 715,
		.fillCallReadsOwnLevelSharedLabel: 246,
		.fillCallReadsOwnLevelSendableRoute: 120,
		.fillCallReadsOwnLevelInsideSendableFill: 192,
		.fillCallReadsOwnLevelSendableCall: 199,
		.carriedLevel: 614,
		.carriedLevelTwoRoutes: 432,
		.carriedLevelFillReadsForwarded: 203,
		.carriedLevelFillReadsDeferredValue: 382,
		.carriedLevelFillReadsDeferredValueRootDeclares: 184,
		.carriedLevelFillReadsDeferredValueOnTopsRouteToo: 88,
		.carriedLevelFillReadsDeferredValueFromTwoSeams: 238,
		.carriedLevelFillReadsSendableWrapper: 78,
		.carriedLevelFillReadsSendableWrapperAlone: 75,
		.carriedLevelFillReadsOptionalSendableWrapper: 48,
		.carriedLevelFillReadsOptionalSendableWrapperOuterReceives: 16,
		.passingUpCopies: 507,
		.passingUpCopiesFillReadsLabel: 260,
		.passingUpCopiesSeamsBindLabel: 126,
		.passingUpCopiesHideLabel: 37,
		.reenteredFill: 705,
		.reenteredFillReadsValueAbove: 272,
		.reenteredFillReadsValueOfOneRoute: 37,
		.reenteredFillReadsValueOfOneRouteBoundAboveCall: 31,
		.reenteredFillReadsValueOfOneRouteRemedied: 246,
		.reenteredFillReadsPlaceField: 24,
		.reenteredFillReadsPlaceFieldBoundAboveCall: 20,
		.reenteredFillRequiresPlaceField: 22,
		.reenteredFillReadsPlaceFieldRemedied: 284,
		.reenteredFillReadsPlaceFieldDeclaredInFill: 162,
		.reenteredFillReadsLabelPassingUpSeamBinds: 11,
		.reenteredFillEnclosingFillHoldsPlace: 246,
		.reenteredFillReentersEnclosingFill: 224,
		.reenteredFillCallBeneathFilledType: 217,
		.reenteredFillSendableCall: 69,
		.reenteredFillCallThroughSeamPassingPlaceUp: 253,
		.holePassedUpPlaceReadsPassingSeamsValue: 143,
		.holePassedUpPlaceReadsValueTwoSeamsUp: 153,
		.holePassedUpPlaceReadsLazyValue: 153,
		.holePassedUpPlaceReadsOptionalField: 152,
		.holeScreenPlace: 300,
		.holeScreenValueLostOnReentry: 10,
		.holeScreenValueRequiredLostOnReentry: 2,
		.holeScreenValueReceivedBySeam: 68,
		.holeScreenValueBuiltBySeam: 104,
		.holeScreenValueReadWithoutReentry: 116,
		.reenteredFillCallThroughSeamPassingPlaceUpInSendableFill: 64,
		.reenteredFillCallThroughSeamPassingPlaceUpByTypeOfAnotherModule: 62,
		.nestedCallChain: 187,
		.nestedCycleHole: 263,
		.nestedCycleHoleLabelDeclaredAfterCloser: 132,
		.nestedCycleHoleLabelNoFunctionTakes: 16,
		.nestedCycleHoleLabelReceivedBySeamPassingPlaceUp: 94,
		.nestedCycleHoleLabelReceivedByTypeBuiltAgain: 153,
		.nestedCycleHolePlaceOnScreen: 126,
		.nestedCycleHolePlacePassedUp: 98,
		.nestedCycleHoleThirdCycle: 90,
		.wrapperMix: 378,
		.wrapperMixValueAndSendableWrapper: 372,
		.wrapperMixSendableWrapperBesidePlainMemo: 40,
		.wrapperMixWrapperDeclaredAboveCall: 13,
		.wrapperMixWrapperReadInSendableFunction: 249,
		.placesOfOneCase: 556,
		.placesOfOneCaseHandFillsOtherValues: 447,
		.placesOfOneCaseFillReadsOnlyIfAvailable: 165,
		.placesOfOneCaseFillClosesCycleAtTwoDepths: 21,
		.placesOfOneCaseFillCapturesWrapperOfEveryPlace: 43,
		.placesOfOneCaseValueBoundAfterOnePlace: 11,
		.nestedFillHole: 567,
		.nestedFillHoleBeneathInstantiator: 186,
		.nestedFillHoleInnerPlaceBeneathInstantiator: 207,
		.nestedFillHoleUnfilled: 19,
		.seamRing: 238,
		.seamRingOfSendableInstantiators: 71,
		.seamRingWithoutRootValues: 101,
		.seamRingRooted: 135,
		.holeSeamCallReachedOnTwoPaths: 251,
		.holeSendableFillKeptInItsCallCallsSeamItFills: 111,
		.holeRootDispatcherHandsCallersValue: 230,
		.holeFillBodySharedByCallsAtTwoDepths: 257,
		.holeFillBodySharedByPlacesAtTwoLevels: 116,
		.holeFillBodySharedReadsValueLevelBindsAgain: 47,
		.carrierDrawUnequalSiblings: 299,
		.carrierDrawUnequalSiblingsBeneathChild: 153,
		.carrierDrawCoincidingLabel: 332,
		.carrierDrawCoincidingLabelOnSeamToo: 115,
		.carrierDrawKeySplitFamilies: 256,
		.carrierDrawWrappedBesidePlain: 330,
		.carrierDrawWrappedBesidePlainLazy: 169,
		.carrierDrawWrappedBesidePlainErased: 161,
		.carrierDrawMixedInnerSeamFillAndPassUp: 284,
		.carrierDrawMixedInnerSeamFillAndPassUpThroughInstantiator: 124,
		.carrierDrawLoopLevelReadByFill: 340,
		.carrierDrawLoopLevelReadByFillThreeMembers: 144,
		.optionalPlace: 660,
		.optionalPlaceFilled: 404,
		.optionalPlaceUnfilled: 256,
		.optionalPlaceOnSeam: 175,
		.optionalPlaceThroughInstantiator: 179,
		.optionalPlacePassedUp: 247,
		.optionalPlaceBesideRequiredPlace: 154,
		.optionalPlaceReceivedRequired: 295,
		.optionalPlaceSeamMocked: 74,
		.twinsOverSharedScreen: 195,
		.twinsOverSharedScreenValueFirst: 98,
		.twinsOverSharedScreenWrapperFirst: 97,
		.twinsOverSharedScreenSendableWrapper: 57,
		.twinsOverSharedScreenScreenReceivesOnlyIfAvailable: 56,
		.twinsOverSharedScreenScreenBuildsPanel: 73,
		.twinsOverSharedScreenFirstThroughInstantiator: 101,
		.twinsOverSharedScreenTopOpensSecond: 71,
		.twinsOverSharedScreenInSeam: 195,
		.twinsOverSharedScreenThemeInSameForm: 67,
		.twinsOverSharedScreenThemeInMixedForms: 70,
		.twinsOverSharedScreenThemeInMixedFormsInsideSendableBuilder: 49,
	]

	/// Seeds in `0..<seamCorpusSeedCount` whose graphs fail today. The 1 000-seed run of this corpus found that each
	/// shape of `knownIssues` fails the same seeds here, below the corpus's size, but those the seam's own draw
	/// changes (`seamCorpusSeedsOfOtherShapes`), and fails some the base corpus does not list under it
	/// (`seamCorpusSeedsAddedToInheritedShapes`): the inherited shapes are listed from `knownIssues` with those
	/// adjustments, a shape left with no seed dropped, so that a fix there is a fix here, and the long run reports a
	/// seed that diverges as stale or new. The seam's own shape follows them. Each seed is listed once.
	static let seamKnownIssuesBesideBuilderSurface: [GraphFuzzerKnownIssue] = knownIssuesBesideReportedIssueShapes.compactMap { knownIssue in
		// The base corpus's value oracle runs in no other corpus.
		guard !knownIssue.isBaseCorpusValueOracleShape else { return nil }
		let seeds = (knownIssue.seeds.filter { $0 < UInt64(seamCorpusSeedCount) && !seamCorpusSeedsOfOtherShapes.contains($0) }
			+ (seamCorpusSeedsAddedToInheritedShapes[knownIssue.reason] ?? [])).sorted()
		return seeds.isEmpty ? nil : GraphFuzzerKnownIssue(reason: knownIssue.reason, signatures: knownIssue.signatures, seeds: seeds)
	} + [
		GraphFuzzerKnownIssue(
			reason: labelSortedPassThroughReason,
			signatures: [.renamedGraphDiffers(.dependencyTreeListOrder)],
			seeds: labelSortedPassThroughSeeds,
		),
		GraphFuzzerKnownIssue(
			reason: labelSortedPassThroughAndMockParametersReason,
			signatures: [.renamedGraphDiffers(.dependencyTreeListOrder), .renamedGraphDiffers(.mockParameterAndFieldOrder)],
			seeds: labelSortedPassThroughSeedsWhoseMockParametersAlsoChange,
		),
		// The nested builders' design orders a seam's builders by label, so by their hole types' names, which the move
		// across wrapper names reorders where two hole types take other letters, such as the two erasures of
		// `HoleGadgetImpl`, labeled by the types they return. 600 and 945 are the same: 2.4.6 rejected both for a fill that
		// calls its own seam again, and the seams' initializers list their builders in the order 2.4.6 gave them. Only
		// functions that wrap closures move, so no object is created at another time.
		GraphFuzzerKnownIssue(
			reason: seamBuilderOrderReason,
			signatures: [.renamedGraphDiffers(.dependencyTreeListOrder)],
			seeds: [
				15, 38, 69, 93, 94, 98, 121, 151, 164, 227, 273, 277, 283, 298, 309, 341, 347, 348, 407, 478, 481, 494,
				500, 527, 556, 562, 564, 594, 600, 605, 618, 663, 669, 670, 699, 701, 710, 752, 769, 787, 838, 850, 876, 883,
				892, 905, 930, 931, 945, 976, 1_020, 1_048, 1_050, 1_094, 1_096, 1_142, 1_156, 1_269, 1_317, 1_320, 1_336,
				1_340, 1_355, 1_393, 1_454, 1_463, 1_471, 1_475, 1_511, 1_528, 1_536, 1_541, 1_569, 1_581, 1_599, 1_605,
				1_610, 1_637, 1_657, 1_661, 1_668, 1_674, 1_678, 1_720, 1_763, 1_773, 1_788, 1_790, 1_794, 1_813, 1_849,
				1_850, 1_860, 1_890, 1_914, 1_954,
			],
		),
		// The chains of hole draws that re-enter one another of seeds 391 and 1311 hold more wrappers than a graph compared on
		// its own may traverse (`DifferentialValueLimits.isolatedFuzzerGraph`), so the comparator describes none of their
		// values beneath the point where their traversals run out; seed 967's hold more than a graph compared in the batch
		// may traverse, and run out at the batch's bound.
		GraphFuzzerKnownIssue(
			reason: "\(seamTraversalLimitReason); and \(seamBuilderOrderReason)",
			signatures: [
				.valueComparatorCouldNotDescribeGraph(containing: "spent its 200000 traversals"),
				.valueComparatorCouldNotDescribeGraph(containing: "spent its 10000 traversals"),
				.renamedGraphDiffers(.dependencyTreeListOrder),
			],
			seeds: [391, 967, 1_311],
		),
		// The forwarding place's hole type is a second hole type beside `HoleService`, so its builders reorder too; and the
		// erasures of `HoleGadgetImpl` in graphs whose mock shows the inherited shape of a mock's API, which the base corpus
		// lists 311, 338, 595, 836 and 948 under.
		GraphFuzzerKnownIssue(
			reason: "\(seamBuilderOrderReason); and \(lazyCycleConfigurationFieldReason)",
			signatures: [.renamedGraphDiffers(.dependencyTreeListOrder), .renamedGraphDiffers(.mockConfigurationFieldPresence)],
			seeds: [
				163, 383, 484, 567, 595, 742, 749, 751, 836, 886, 940, 948, 1_065, 1_145, 1_149, 1_232, 1_352, 1_464,
				1_524, 1_804, 1_888,
			],
		),
		GraphFuzzerKnownIssue(
			reason: "\(seamBuilderOrderReason); and \(mockParameterAndFieldOrderReason)",
			signatures: [.renamedGraphDiffers(.dependencyTreeListOrder), .renamedGraphDiffers(.mockParameterAndFieldOrder)],
			seeds: [146, 281, 300, 548, 1_163, 1_300, 1_301, 1_535, 1_561, 1_563],
		),
		// Seams with two or more pass-throughs whose builders the move across wrapper names reorders too.
		GraphFuzzerKnownIssue(
			reason: "\(labelSortedPassThroughReason); and \(seamBuilderOrderReason)",
			signatures: [.renamedGraphDiffers(.dependencyTreeListOrder)],
			seeds: [330, 809, 950, 1_055],
		),
		// The same, in a graph whose integrations also emit other compile-time assertions, as the base corpus's graph of the
		// seed did before `addingMockPassedLabelAboveAliasCycle` drew a cycle into it.
		GraphFuzzerKnownIssue(
			reason: "\(labelSortedPassThroughReason); and \(seamBuilderOrderReason); and \(compileTimeAssertionsDifferBetweenIntegrationsReason)",
			signatures: [.renamedGraphDiffers(.dependencyTreeListOrder), .integrationsDiffer(containing: "<compile-time assertions>")],
			seeds: [1_278],
		),
		GraphFuzzerKnownIssue(
			reason: "\(labelSortedPassThroughReason); and \(lazyCycleConfigurationFieldReason)",
			signatures: [.renamedGraphDiffers(.dependencyTreeListOrder), .renamedGraphDiffers(.mockConfigurationFieldPresence)],
			seeds: [1_154, 1_567],
		),
		// A seam's own internal mock takes a builder for each hole its tree cannot fill, sorted among its parameters by
		// label, so the move across wrapper names that reorders the seam's builders reorders the mock's too.
		GraphFuzzerKnownIssue(
			reason: "\(seamBuilderOrderReason); and \(seamMockBuilderOrderReason)",
			signatures: [.renamedGraphDiffers(.dependencyTreeListOrder), .renamedGraphDiffers(.mockCode)],
			seeds: [83, 108, 326, 362, 365, 797, 858, 929],
		),
		GraphFuzzerKnownIssue(
			reason: "\(seamBuilderOrderReason); and \(seamMockBuilderOrderReason); and \(lazyCycleConfigurationFieldReason)",
			signatures: [.renamedGraphDiffers(.dependencyTreeListOrder), .renamedGraphDiffers(.mockCode), .renamedGraphDiffers(.mockConfigurationFieldPresence)],
			seeds: [19, 1_139],
		),
		GraphFuzzerKnownIssue(
			reason: "\(seamBuilderOrderReason); and \(mockParameterAndFieldOrderAndLazyCycleConfigurationFieldReason)",
			signatures: [.renamedGraphDiffers(.dependencyTreeListOrder), .renamedGraphDiffers(.mockParameterAndFieldOrder), .renamedGraphDiffers(.mockConfigurationFieldPresence)],
			seeds: [21],
		),
		// Seed 848's seam's own mock and its configuration change with its builders' order, and its other mocks' parameters
		// with their labels, so it shows four shapes at once.
		GraphFuzzerKnownIssue(
			reason: "\(seamBuilderOrderReason); and \(seamMockBuilderOrderReason); and \(mockParameterAndFieldOrderAndLazyCycleConfigurationFieldReason)",
			signatures: [.renamedGraphDiffers(.dependencyTreeListOrder), .renamedGraphDiffers(.mockCode), .renamedGraphDiffers(.mockParameterAndFieldOrder), .renamedGraphDiffers(.mockConfigurationFieldPresence)],
			seeds: [848],
		),
		// The base corpus lists seed 1959 under the mock's parameter order alone; the seam's draw also gives its lazy cycle a
		// configuration field that a renaming drops.
		GraphFuzzerKnownIssue(
			reason: mockParameterAndFieldOrderAndLazyCycleConfigurationFieldReason,
			signatures: [.renamedGraphDiffers(.mockParameterAndFieldOrder), .renamedGraphDiffers(.mockConfigurationFieldPresence)],
			seeds: [1_959],
		),
		// The remedy oracle's shapes that only a seam's tree shows.
		GraphFuzzerKnownIssue(
			reason: remedySeamProvidingWrapperUndeclaredReason,
			signatures: [
				.remedyLeavesErrorAtSite(.declareProvidingFormOnSeam, containing: "` is not @Instantiated or @Forwarded in chain: "),
				.remedyLeavesErrorAtSite(.declareProvidingFormOnSeam, containing: "Dependency cycle: "),
			],
			seeds: [
				63, 107, 184, 260, 580, 685, 686, 715, 731, 871, 898, 911, 939, 957, 1_051, 1_123, 1_177, 1_200, 1_374,
				1_415, 1_504, 1_538, 1_752, 1_760, 1_955,
			],
		),
		// The remedy oracle's seam fill shapes whose advice names a wrapper that a `@Sendable` function cannot capture.
		GraphFuzzerKnownIssue(
			reason: remedySeamFillInstantiatedOutsideNotSendableReason,
			signatures: [.remedyLeavesErrorAtSite(.instantiateOutsideSeam, containing: "cannot be received inside a `@Sendable` function")],
			seeds: [1_401],
		),
		GraphFuzzerKnownIssue(
			reason: remedySeamFillBuilderPassedOnReason,
			signatures: [
				.remedyLeavesErrorAtSite(.instantiateOutsideSeam, containing: "would get another value"),
				.remedyLeavesErrorAtSite(.receiveOnSeam, containing: "on from its own caller, which cannot hand"),
			],
			seeds: [614],
		),
		GraphFuzzerKnownIssue(
			reason: remedyRelabelLeavesSeamLabelInTwoFormsReason,
			signatures: [.remedyLeavesErrorAtSite(.relabelHidingDeclaration, containing: "the same way in every type of the tree")],
			seeds: [1_935],
		),
		GraphFuzzerKnownIssue(
			reason: remedySeamFillCycleReceiveNotSendableReason,
			signatures: [.remedyLeavesErrorAtSite(.receiveOnTypeTheCycleBuilds, containing: "cannot be received inside a `@Sendable` function")],
			seeds: [1_916],
		),
		GraphFuzzerKnownIssue(
			reason: remedyWrapperHiddenOnSecondLapReason,
			signatures: [.remedyLeavesErrorAtSite(.declareAsSendableWrapper, containing: "is hidden in chain")],
			seeds: [1_509],
		),
		GraphFuzzerKnownIssue(
			reason: seamLoopLabelInTwoFormsReason,
			signatures: [.seamRejectsGraphInlineAccepts(containing: "which one value cannot carry together")],
			seeds: [451, 480, 505, 723, 1_964],
		),
	]

	/// `seamKnownIssuesBesideBuilderSurface` with each part of the builder surface added for its seeds.
	static let seamKnownIssues = addingSeamCreationOrderShapes(to: addingBuilderSurfaceShapes(seeds: seamBuilderSurfaceSeeds, to: seamKnownIssuesBesideBuilderSurface))

	/// `seamKnownIssues` and `seamSmokeKnownIssuesBeyondTheCorpus`, with the smoke seeds beyond the seam corpus that fail
	/// the builder surface, which the corpus's list, bounded by its size, cannot hold.
	static let seamSmokeKnownIssues = addingBuilderSurfaceShapes(
		seeds: BuilderSurfaceSeeds(
			base: [],
			labels: [],
			sameSupply: [],
			sameSupplyReason: seamMockTakesHoleValueReason,
			sameSupplyBuilderKindFlips: [],
			remedyBuilderKindFlips: [],
			addedSupply: [],
			forwardingOtherValues: [],
			callingMocks: [],
		),
		to: seamKnownIssues + seamSmokeKnownIssuesBeyondTheCorpus,
	)

	/// The fewest graphs of a corpus the builder surface must judge for each kind it floors (`Corpus.builderSurfaceFlooredKinds`):
	/// below ten, a draw no longer stands in for unit tests of its shape.
	static let builderSurfaceFloor = 10

	/// The seeds of a corpus that fail each part of the builder surface, each part's list apart: the base check, the label
	/// check, same supply (i), added supply (ii), places forwarding other values (iii) and calling mocks (iv).
	struct BuilderSurfaceSeeds {
		let base: [UInt64]
		let labels: [UInt64]
		let sameSupply: [UInt64]
		/// Why `sameSupply`'s graphs fail, which differs by corpus: the shape each corpus's same-supply edits show.
		let sameSupplyReason: String
		/// Seeds whose same-supply call stops compiling because the edit flips a builder's kind.
		let sameSupplyBuilderKindFlips: [UInt64]
		/// Why `sameSupplyBuilderKindFlips`' graphs fail, which differs by corpus: a seam's builder that flips between a struct
		/// and a closure over its enum (`sameSupplyBuilderKindFlipReason`), or a public mock's that flips between one that
		/// takes nothing and one handed the scope (`publicMockBuilderFormFlipReason`).
		var sameSupplyBuilderKindFlipsReason = sameSupplyBuilderKindFlipReason
		/// Seeds whose part (iii) remedy flips a builder's kind, so the remedy takes other builders, `remedyBuilderKindFlipReason`.
		let remedyBuilderKindFlips: [UInt64]
		let addedSupply: [UInt64]
		let forwardingOtherValues: [UInt64]
		let callingMocks: [UInt64]
	}

	/// `issues` with each part of the builder surface's shape added for its seeds (`GraphFuzzerKnownIssue.adding`).
	private static func addingBuilderSurfaceShapes(seeds: BuilderSurfaceSeeds, to issues: [GraphFuzzerKnownIssue]) -> [GraphFuzzerKnownIssue] {
		var issues = GraphFuzzerKnownIssue.adding(.builderSurface(.builderSurfaceNamesGeneratedType), reason: builderSurfaceReason, seeds: seeds.base, to: issues)
		issues = GraphFuzzerKnownIssue.adding(.builderSurface(.builderLabelBreaksContract), reason: labelReason, seeds: seeds.labels, to: issues)
		issues = GraphFuzzerKnownIssue.adding(.builderSurface(.sameSupplyCallStopsCompiling), reason: seeds.sameSupplyReason, seeds: seeds.sameSupply, to: issues)
		issues = GraphFuzzerKnownIssue.adding(.builderSurface(.sameSupplyCallStopsCompiling), reason: seeds.sameSupplyBuilderKindFlipsReason, seeds: seeds.sameSupplyBuilderKindFlips, to: issues)
		issues = GraphFuzzerKnownIssue.adding(.builderSurface(.remedyAddsBuilder), reason: remedyBuilderKindFlipReason, seeds: seeds.remedyBuilderKindFlips, to: issues)
		issues = GraphFuzzerKnownIssue.adding(.builderSurface(.addedBuilderChangesExistingBuilder), reason: addedSupplyReason, seeds: seeds.addedSupply, to: issues)
		issues = GraphFuzzerKnownIssue.adding(.builderSurface(.placesForwardingOtherValuesAccepted), reason: forwardingOtherValuesReason, seeds: seeds.forwardingOtherValues, to: issues)
		return GraphFuzzerKnownIssue.adding(.builderSurface(.callingMockChangesBuilder), reason: callingMocksReason, seeds: seeds.callingMocks, to: issues)
	}

	/// Why a graph with a hole fails the builder surface on main (`GraphFuzzerToolRuns.builderSurfaceFailure`).
	static let builderSurfaceReason = "A seam's readable initializer and a mock hand each hole's builder a generated scope enum, so a builder a person writes names generated code; the planned builder structs replace it with builders that take only what their place forwards"

	private static let labelReason = "A builder of a hole is labeled `<fillingType>Builder` until a second returned type of its filling type appears, and a calling mock names builders apart after each called type, where contract rule 8 labels each builder by its filling type, returned type and family alone"

	/// The seam corpus's same-supply shape, which stays for 2.x: an internal mock keeps 2.2.0's flat parameters, so
	/// `HoleOwner`'s internal `mock()` takes `holeService: any S98_HoleService` (seed 98) where the seam takes a builder,
	/// and a builder added later comes with a default beside the flat parameter ("A seam's own internal mock" in
	/// `public-mock-builders.md`).
	private static let seamMockTakesHoleValueReason = "An internal mock of a type that is not a seam, such as `HoleOwner`'s, takes the value of a place its module cannot build, or the wrapper the place spells, as a flat parameter where the seam takes one builder per filling type, returned type and family, so moving the place behind `LazilyInstantiated` or into an inner seam, or giving a second place the same label, changes the parameter's type, its label or its order (Intended: an internal mock keeps the flat parameters 2.2.0 gave it for 2.x, and a builder added later comes with a default beside the flat parameter)"

	/// The public mock corpus's same-supply shape, which stays for 2.x: an internal mock keeps 2.2.0's flat parameters, so
	/// an internal calling mock takes `hole: S128_Hole` (seed 128), and a builder added later comes with a default beside
	/// the flat parameter. Seeds 230 and 539 show its other form: a type a mock builds with its hand-written mock
	/// (`customMockName`) takes the hole's value as that mock's parameter, which stays a flat parameter, as a hand-written
	/// mock's parameters are its API. Seeds 79 and 658 show a third: the calling mock builds a promoted `HoleHost` from the
	/// hole's flat value and passes it to the called public mock (`S79_T6.__safeDI_mock(…, holeHostBuilder:)`).
	private static let callingMockTakesHoleValueReason = "An internal calling mock passes the called public mock's hole up as a flat parameter, the hole's value or the wrapper its place spells, where its twin takes one builder per filling type, returned type and family, or a type built with its hand-written mock takes that value or wrapper as the hand-written mock's parameter, so changing the place's wrapper changes the parameter's type or its label (Intended: an internal mock keeps the flat parameters 2.2.0 gave it for 2.x, and a builder added later comes with a default beside the flat parameter; a hand-written mock's parameters are its API)"

	/// Transitional: owned by the change that gives every public mock builder one form, which empties these seeds. The
	/// edit moves a place behind `LazilyInstantiated` or into an instantiator that forwards a value, which keeps the
	/// builder handed the scope, where the drawn graph's builder takes nothing, or the reverse, so the call written for one
	/// does not compile against the other: every problem these seeds add names such a builder parameter.
	private static let publicMockBuilderFormFlipReason = "A transitional builder-form flip: a public mock's builder takes nothing only while none of its places is lazily instantiated, built in a `@Sendable` function, forwards a value or reaches another scope, so an edit that moves a place behind `LazilyInstantiated` or into an instantiator that forwards a value flips the builder to one handed the scope, and a call written for the drawn graph stops compiling, until every public mock builder takes one form"

	/// Transitional: owned by the change that hands every seam builder structs, which empties these seeds.
	private static let sameSupplyBuilderKindFlipReason = "A transitional builder-kind flip: a seam takes builder structs only while its builders reach no place that forwards a value and hold no scope of another seam, so an edit that adds a place opening another seam's scope (an `.inner` case) flips a builder from a struct to a closure over a scope enum, and a call of the readable initializer stops compiling, until every seam takes builder structs"

	/// Transitional: owned by the change that hands every seam builder structs, which empties these seeds.
	private static let remedyBuilderKindFlipReason = "A transitional builder-kind flip: a seam takes builder structs only while its builders reach no place that forwards a value and hold no scope of another seam, so the remedy of places that forward other values, whose places forward the same values, flips a builder between a struct and a closure over a scope enum, keeping its label, until every seam takes builder structs"

	private static let addedSupplyReason = "A builder takes `<fillingType>_<ReturnedType>Builder` only once a second returned type of its filling type appears, so adding a place of a new builder of an existing filling type renames the existing builder"

	private static let forwardingOtherValuesReason = "Places of one builder that forward other values are merged into one builder rather than rejected, so the builder cannot take only what each place forwards"

	private static let callingMocksReason = "An internal mock that passes up the places of two calls of public mocks of one hole type names their builders apart after each called type, so adding the second call adds a builder and renames the first's, where the second call's places are places of the first's builder"

	/// The seam corpus's graphs that fail each part of the builder surface today, observed from a run of the tool over
	/// the corpus (`GraphFuzzerBuilderSurface`), each part's seeds apart: the base check (every graph with a hole the tool
	/// accepts), the label check, same supply (i), added supply (ii), places forwarding other values (iii) and calling
	/// mocks (iv). The planned builder structs empty them, each slice the seeds it fixes, but for same supply's, a shape
	/// that stays for 2.x (`seamMockTakesHoleValueReason`).
	static let seamBuilderSurfaceSeeds = BuilderSurfaceSeeds(
		base: [],
		labels: [],
		sameSupply: [98, 151, 273, 300, 990, 1_020, 1_050, 1_094, 1_159, 1_210, 1_331, 1_524],
		sameSupplyReason: seamMockTakesHoleValueReason,
		sameSupplyBuilderKindFlips: [],
		remedyBuilderKindFlips: [],
		addedSupply: [],
		forwardingOtherValues: [],
		callingMocks: [],
	)

	/// `seamSmokeKnownIssues` by seed, which the smoke batch consults.
	static let seamSmokeKnownIssuesBySeed = Dictionary(uniqueKeysWithValues: seamSmokeKnownIssues.flatMap { knownIssue in knownIssue.seeds.map { ($0, knownIssue) } })

	/// The known issues of the smoke batch's seeds beyond the seam corpus, which no corpus run reaches: the in-seam leak,
	/// until its fix, and the order of a seam's builders by label. In order of their seeds.
	static let seamSmokeKnownIssuesBeyondTheCorpus = [
		GraphFuzzerKnownIssue(
			reason: seamBuilderOrderReason,
			signatures: [.renamedGraphDiffers(.dependencyTreeListOrder)],
			seeds: [3_575],
		),
	]

	private static let inSeamLeakReason = "A seam's builder functions capture the values of each level on the way to a place, so holding a builder keeps them alive where the inline build frees them, until the in-seam leak fix"

	/// What the in-seam leak keeps alive in the seam corpus's graphs and the smoke batch's, each type after its graph's
	/// prefix with what is held and both counts, as the corpus runs observed: `addingRetentionShapes`' generated fill, and
	/// the hole draws' tangle, ring, nest and cycle.
	private static let inSeamLeakSignatures: [GraphFuzzerKnownIssue.Signature] = [
		"_ChainBase alive holding holeSeam.Protocol once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_ChainBase alive holding holeSeam.Self once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_ChainBase alive holding holeSeam.Type once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_ChainBase alive holding holeSeam.default once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_ChainBase alive holding holeSeam.holeNest.holeNestScreenBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_ChainBase alive holding holeSeam.holeNestBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_ChainBase alive holding holeSeam.holeOwnerBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_ChainBase alive holding holeSeam.holeTicketBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_ChainBase alive holding holeSeam.init once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_ChainBase alive holding holeTop.holeOuter.holeSeam.holeHandedHolder.holeHandedBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_ChainBase alive holding holeTop.holeOuter.holeSeam.holeNestBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_ChainLeaf alive holding holeSeam.Protocol once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_ChainLeaf alive holding holeSeam.Self once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_ChainLeaf alive holding holeSeam.Type once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_ChainLeaf alive holding holeSeam.default once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_ChainLeaf alive holding holeSeam.holeNest.holeNestScreenBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_ChainLeaf alive holding holeSeam.holeNestBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_ChainLeaf alive holding holeSeam.holeOwnerBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_ChainLeaf alive holding holeSeam.holeTicketBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_ChainLeaf alive holding holeSeam.init once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_ChainLeaf alive holding holeTop.holeOuter.holeSeam.holeHandedHolder.holeHandedBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_ChainLeaf alive holding holeTop.holeOuter.holeSeam.holeNestBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_ChainLink alive holding holeSeam.Protocol once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_ChainLink alive holding holeSeam.Self once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_ChainLink alive holding holeSeam.Type once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_ChainLink alive holding holeSeam.default once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_ChainLink alive holding holeSeam.holeNest.holeNestScreenBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_ChainLink alive holding holeSeam.holeNestBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_ChainLink alive holding holeSeam.holeOwnerBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_ChainLink alive holding holeSeam.holeTicketBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_ChainLink alive holding holeSeam.init once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_ChainLink alive holding holeTop.holeOuter.holeSeam.holeHandedHolder.holeHandedBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_ChainLink alive holding holeTop.holeOuter.holeSeam.holeNestBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_Cycle4Reader alive holding cycleSeam.cycle1A.cycle2BBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_CycleTag alive holding cycleSeam.cycle1A.cycle2BBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_CycleTag> alive holding cycleSeam.cycle1A once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_ForwardedUser alive holding forwardedHome.forwardedOuter.forwardedInnerBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleAnalytics alive holding holeBoth.holeSeamPlain.holeHandedErased once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleAnalytics alive holding holeBoth.holeSeamPlain.holeHandedHolder.holeHandedBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleAnalytics alive holding holeBothTop.holeBoth.holeSeamPlain.holeHandedHolder.holeHandedBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleAnalytics alive holding holeBothTop.holeBoth.holeSeamPlain.holeTicketBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleAnalytics alive holding holeBothTop.holeBoth.holeSeamPlain.holeTicketHolder.holeTicketOther once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleAnalytics alive holding holeOuter.holeSeam.holeHandedErased once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleAnalytics alive holding holeOuter.holeSeam.holeHandedHolder.holeHandedBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleAnalytics alive holding holeOuter.holeSeam.holeHandedLater once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleAnalytics alive holding holeOuter.holeSeam.holeLaterBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleAnalytics alive holding holeOuter.holeSeam.holeNestBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleAnalytics alive holding holeOuter.holeSeam.holeTangleC once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleAnalytics alive holding holeOuter.holeSeam.holeTangleT once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleAnalytics alive holding holeOuter.holeSeam.holeTangleTValue.holeTangleC once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleAnalytics alive holding holeOuter.holeSeam.holeTicketBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleAnalytics alive holding holeOuter.holeSeam.holeTicketHolder.holeTicketOther once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleAnalytics alive holding holeSeam.holeNest.holeNestScreenBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleAnalytics alive holding holeSeam.holeNestBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleAnalytics alive holding holeSeam.holeRingABuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleAnalytics alive holding holeSeam.holeRingAValue.holeRingBBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleAnalytics alive holding holeSeam.holeRingBBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleAnalytics alive holding holeSeam.holeTangleC once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleAnalytics alive holding holeSeam.holeTangleT once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleAnalytics alive holding holeSeam.holeTangleTValue.holeTangleC once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleAnalytics alive holding holeSeam.holeTangleTValue.holeTangleService.holeTangleC once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleAnalytics alive holding holeSeam.holeTicketBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleAnalytics alive holding holeTop.holeOuter.holeSeam.holeHandedErased once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleAnalytics alive holding holeTop.holeOuter.holeSeam.holeHandedHolder.holeHandedBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleAnalytics alive holding holeTop.holeOuter.holeSeam.holeLaterBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleAnalytics alive holding holeTop.holeOuter.holeSeam.holeNestBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleDeep> alive holding holeSeam.holeTangleC once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleDeep> alive holding holeSeam.holeTangleT once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleDeep> alive holding holeSeam.holeTangleTValue.holeTangleC once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleDeep> alive holding holeTop.holeOuter.holeSeam.holeNestBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleErasureImpl alive holding holeOuter.holeSeam.holeNest.holeNestScreenBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleErasureImpl alive holding holeSeam.holeNest.holeNestScreenBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleErasureImpl alive holding holeSeam.holeNestBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleGadgetImpl alive holding holeOuter.holeSeam.holeHandedErased once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleGadgetImpl alive holding holeOuter.holeSeam.holeHandedHolder.holeHandedBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleGadgetImpl alive holding holeOuter.holeSeam.holeHandedHolder.holeHandedBuilder once the probe's value is released: 2 on the feature path, 0 on the known-right path",
		"_HoleGadgetImpl alive holding holeOuter.holeSeam.holeHandedLater once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleGadgetImpl alive holding holeOuter.holeSeam.holeHandedLater once the probe's value is released: 2 on the feature path, 0 on the known-right path",
		"_HoleGadgetImpl alive holding holeOuter.holeSeam.holeLaterBuilder once the probe's value is released: 2 on the feature path, 0 on the known-right path",
		"_HoleGadgetImpl alive holding holeOuter.holeSeam.holeNest.holeNestScreenBuilder once the probe's value is released: 2 on the feature path, 0 on the known-right path",
		"_HoleGadgetImpl alive holding holeOuter.holeSeam.holeServiceLater once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleGadgetImpl alive holding holeOuter.holeSeam.holeServiceLater once the probe's value is released: 2 on the feature path, 0 on the known-right path",
		"_HoleGadgetImpl alive holding holeOuter.holeSeam.holeTicketBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleGadgetImpl alive holding holeOuter.holeSeam.holeTicketBuilder once the probe's value is released: 2 on the feature path, 0 on the known-right path",
		"_HoleGadgetImpl alive holding holeOuter.holeSeam.holeTicketHolder.holeTicketOther once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleGadgetImpl alive holding holeOuter.holeSeam.holeTicketHolder.holeTicketOther once the probe's value is released: 2 on the feature path, 0 on the known-right path",
		"_HoleGadgetImpl alive holding holeSeam.holeNestBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleGadgetImpl alive holding holeSeam.holeRingABuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleGadgetImpl alive holding holeSeam.holeRingAValue.holeRingBBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleGadgetImpl alive holding holeSeam.holeRingBBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleGadgetImpl alive holding holeSeam.holeTicketBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleGadgetImpl alive holding holeSeam.holeTicketBuilder once the probe's value is released: 2 on the feature path, 0 on the known-right path",
		"_HoleGadgetOwner alive holding holeOuter.holeSeam.holeHandedErased once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleGadgetOwner alive holding holeOuter.holeSeam.holeHandedHolder.holeHandedBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleGadgetOwner alive holding holeOuter.holeSeam.holeHandedLater once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleGadgetOwner alive holding holeOuter.holeSeam.holeLaterBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleGadgetOwner alive holding holeOuter.holeSeam.holeNest.holeNestScreenBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleGadgetOwner alive holding holeOuter.holeSeam.holeServiceLater once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleGadgetOwner alive holding holeOuter.holeSeam.holeTicketBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleGadgetOwner alive holding holeOuter.holeSeam.holeTicketHolder.holeTicketOther once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleGadgetOwner alive holding holeSeam.holeNestBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleGadgetOwner alive holding holeSeam.holeRingABuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleGadgetOwner alive holding holeSeam.holeRingAValue.holeRingBBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleGadgetOwner alive holding holeSeam.holeRingBBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleGadgetOwner alive holding holeSeam.holeTicketBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleHanded> alive holding holeBoth.holeSeamPlain.holeHandedErased once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleHanded> alive holding holeBoth.holeSeamPlain.holeServiceLater once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleHanded> alive holding holeOuter.holeSeam.holeHandedErased once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleHanded> alive holding holeOuter.holeSeam.holeHandedLater once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleHanded> alive holding holeOuter.holeSeam.holeLaterBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleHanded> alive holding holeOuter.holeSeam.holeNest.holeNestScreenBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleHanded> alive holding holeOuter.holeSeam.holeNest.holeNestScreenBuilder once the probe's value is released: 2 on the feature path, 0 on the known-right path",
		"_HoleHanded> alive holding holeOuter.holeSeam.holeNestBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleHanded> alive holding holeOuter.holeSeam.holeRingABuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleHanded> alive holding holeOuter.holeSeam.holeRingBBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleHanded> alive holding holeOuter.holeSeam.holeServiceLater once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleHanded> alive holding holeOuter.holeSeam.holeTangleC once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleHanded> alive holding holeOuter.holeSeam.holeTangleT once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleHanded> alive holding holeOuter.holeSeam.holeTangleTValue.holeTangleC once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleHanded> alive holding holeSeam.holeNest.holeNestScreenBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleHanded> alive holding holeSeam.holeNestBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleHanded> alive holding holeSeam.holeNestBuilder once the probe's value is released: 2 on the feature path, 0 on the known-right path",
		"_HoleHanded> alive holding holeSeam.holeRingABuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleHanded> alive holding holeSeam.holeRingABuilder once the probe's value is released: 2 on the feature path, 0 on the known-right path",
		"_HoleHanded> alive holding holeSeam.holeRingBBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleHanded> alive holding holeSeam.holeRingBBuilder once the probe's value is released: 2 on the feature path, 0 on the known-right path",
		"_HoleHanded> alive holding holeSeam.holeTangleC once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleHanded> alive holding holeSeam.holeTangleC once the probe's value is released: 2 on the feature path, 0 on the known-right path",
		"_HoleHanded> alive holding holeSeam.holeTangleT once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleHanded> alive holding holeSeam.holeTangleT once the probe's value is released: 2 on the feature path, 0 on the known-right path",
		"_HoleHanded> alive holding holeSeam.holeTangleTValue.holeTangleC once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleHanded> alive holding holeSeam.holeTangleTValue.holeTangleC once the probe's value is released: 2 on the feature path, 0 on the known-right path",
		"_HoleHanded> alive holding holeTop.holeOuter.holeSeam.holeHandedErased once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleHanded> alive holding holeTop.holeOuter.holeSeam.holeLaterBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleHanded> alive holding holeTop.holeOuter.holeSeam.holeNestBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleHandedHolder alive holding holeBoth.holeSeamPlain.holeHandedErased once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleHandedHolder alive holding holeBoth.holeSeamPlain.holeServiceLater once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleHandedHolder alive holding holeOuter.holeSeam.holeHandedErased once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleHandedHolder alive holding holeOuter.holeSeam.holeHandedLater once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleHandedHolder alive holding holeOuter.holeSeam.holeLaterBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleHandedHolder alive holding holeOuter.holeSeam.holeNest.holeNestScreenBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleHandedHolder alive holding holeOuter.holeSeam.holeNestBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleHandedHolder alive holding holeOuter.holeSeam.holeRingABuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleHandedHolder alive holding holeOuter.holeSeam.holeRingBBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleHandedHolder alive holding holeOuter.holeSeam.holeServiceLater once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleHandedHolder alive holding holeOuter.holeSeam.holeTangleC once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleHandedHolder alive holding holeOuter.holeSeam.holeTangleT once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleHandedHolder alive holding holeOuter.holeSeam.holeTangleTValue.holeTangleC once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleHandedHolder alive holding holeSeam.holeNest.holeNestScreenBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleHandedHolder alive holding holeSeam.holeNestBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleHandedHolder alive holding holeSeam.holeRingABuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleHandedHolder alive holding holeSeam.holeRingBBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleHandedHolder alive holding holeSeam.holeTangleC once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleHandedHolder alive holding holeSeam.holeTangleT once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleHandedHolder alive holding holeSeam.holeTangleTValue.holeTangleC once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleHandedHolder alive holding holeTop.holeOuter.holeSeam.holeHandedErased once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleHandedHolder alive holding holeTop.holeOuter.holeSeam.holeLaterBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleHandedHolder alive holding holeTop.holeOuter.holeSeam.holeNestBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleHandedHolder> alive holding holeBoth.holeSeamPlain.holeHandedErased once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleHandedHolder> alive holding holeBoth.holeSeamPlain.holeServiceLater once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleHandedHolder> alive holding holeOuter.holeSeam.holeHandedErased once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleHandedHolder> alive holding holeOuter.holeSeam.holeServiceLater once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleHandedHolder> alive holding holeSeam.holeTangleC once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleHandedHolder> alive holding holeSeam.holeTangleT once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleHandedHolder> alive holding holeSeam.holeTangleTValue.holeTangleC once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleHandedHolder> alive holding holeTop.holeOuter.holeSeam.holeHandedErased once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleHandedHolder> alive holding holeTop.holeOuter.holeSeam.holeLaterBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleHandedHolder> alive holding holeTop.holeOuter.holeSeam.holeNestBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleHandedImpl alive holding holeOuter.holeSeam.holeHandedLater once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleHandedImpl alive holding holeOuter.holeSeam.holeLaterBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleHandedImpl alive holding holeOuter.holeSeam.holeNest.holeNestScreenBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleHandedImpl alive holding holeOuter.holeSeam.holeNestBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleHandedImpl alive holding holeOuter.holeSeam.holeServiceLater once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleHandedImpl alive holding holeOuter.holeSeam.holeTangleC once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleHandedImpl alive holding holeOuter.holeSeam.holeTangleT once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleHandedImpl alive holding holeSeam.holeNest.holeNestScreenBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleHandedImpl alive holding holeSeam.holeNestBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleHandedImpl alive holding holeSeam.holeRingABuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleHandedImpl alive holding holeSeam.holeRingBBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleHandedImpl alive holding holeSeam.holeTangleC once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleHandedImpl alive holding holeSeam.holeTangleT once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleHandedImpl alive holding holeSeam.holeTangleTValue.holeTangleC once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleHandedImpl alive holding holeTop.holeOuter.holeSeam.holeLaterBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleImpl alive holding holeBoth.holeSeamPlain.holeHandedErased once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleImpl alive holding holeBoth.holeSeamPlain.holeHandedHolder.holeHandedBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleImpl alive holding holeBoth.holeSeamPlain.holeServiceLater once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleImpl alive holding holeOuter.holeSeam.holeHandedErased once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleImpl alive holding holeOuter.holeSeam.holeHandedHolder.holeHandedBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleImpl alive holding holeOuter.holeSeam.holeHandedHolder.holeHandedBuilder once the probe's value is released: 2 on the feature path, 0 on the known-right path",
		"_HoleImpl alive holding holeOuter.holeSeam.holeHandedLater once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleImpl alive holding holeOuter.holeSeam.holeHandedLater once the probe's value is released: 2 on the feature path, 0 on the known-right path",
		"_HoleImpl alive holding holeOuter.holeSeam.holeLaterBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleImpl alive holding holeOuter.holeSeam.holeLaterBuilder once the probe's value is released: 2 on the feature path, 0 on the known-right path",
		"_HoleImpl alive holding holeOuter.holeSeam.holeNest.holeNestScreenBuilder once the probe's value is released: 2 on the feature path, 0 on the known-right path",
		"_HoleImpl alive holding holeOuter.holeSeam.holeNestBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleImpl alive holding holeOuter.holeSeam.holeNestBuilder once the probe's value is released: 2 on the feature path, 0 on the known-right path",
		"_HoleImpl alive holding holeOuter.holeSeam.holeRingABuilder once the probe's value is released: 3 on the feature path, 0 on the known-right path",
		"_HoleImpl alive holding holeOuter.holeSeam.holeRingBBuilder once the probe's value is released: 3 on the feature path, 0 on the known-right path",
		"_HoleImpl alive holding holeOuter.holeSeam.holeSecondOwner.holeServiceLater once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleImpl alive holding holeOuter.holeSeam.holeServiceLater once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleImpl alive holding holeOuter.holeSeam.holeTicketBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleImpl alive holding holeOuter.holeSeam.holeTicketHolder.holeTicketOther once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleImpl alive holding holeSeam.holeNest.holeNestScreenBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleImpl alive holding holeSeam.holeNest.holeNestScreenBuilder once the probe's value is released: 2 on the feature path, 0 on the known-right path",
		"_HoleImpl alive holding holeSeam.holeNest.holeNestScreenBuilder once the probe's value is released: 4 on the feature path, 0 on the known-right path",
		"_HoleImpl alive holding holeSeam.holeNestBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleImpl alive holding holeSeam.holeNestBuilder once the probe's value is released: 2 on the feature path, 0 on the known-right path",
		"_HoleImpl alive holding holeSeam.holeNestBuilder once the probe's value is released: 3 on the feature path, 0 on the known-right path",
		"_HoleImpl alive holding holeSeam.holeRingABuilder once the probe's value is released: 2 on the feature path, 0 on the known-right path",
		"_HoleImpl alive holding holeSeam.holeRingABuilder once the probe's value is released: 3 on the feature path, 0 on the known-right path",
		"_HoleImpl alive holding holeSeam.holeRingAValue.holeRingBBuilder once the probe's value is released: 2 on the feature path, 0 on the known-right path",
		"_HoleImpl alive holding holeSeam.holeRingBBuilder once the probe's value is released: 2 on the feature path, 0 on the known-right path",
		"_HoleImpl alive holding holeSeam.holeRingBBuilder once the probe's value is released: 3 on the feature path, 0 on the known-right path",
		"_HoleImpl alive holding holeSeam.holeRingFlow.holeRingABuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleImpl alive holding holeSeam.holeRingFlow.holeRingBBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleImpl alive holding holeSeam.holeTangleC once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleImpl alive holding holeSeam.holeTangleC once the probe's value is released: 2 on the feature path, 0 on the known-right path",
		"_HoleImpl alive holding holeSeam.holeTangleT once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleImpl alive holding holeSeam.holeTangleT once the probe's value is released: 2 on the feature path, 0 on the known-right path",
		"_HoleImpl alive holding holeSeam.holeTangleTValue.holeTangleC once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleImpl alive holding holeSeam.holeTangleTValue.holeTangleC once the probe's value is released: 2 on the feature path, 0 on the known-right path",
		"_HoleImpl alive holding holeSeam.holeTangleTValue.holeTangleService.holeTangleC once the probe's value is released: 2 on the feature path, 0 on the known-right path",
		"_HoleImpl alive holding holeSeam.holeTicketBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleLaterService> alive holding holeOuter.holeSeam.holeNest.holeNestScreenBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleLaterService> alive holding holeOuter.holeSeam.holeNestBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleLaterService> alive holding holeOuter.holeSeam.holeTangleC once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleLaterService> alive holding holeOuter.holeSeam.holeTangleT once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleLaterService> alive holding holeSeam.holeNest.holeNestScreenBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleLaterService> alive holding holeSeam.holeNestBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleLogger alive holding holeBothTop.holeBoth.holeSeamPlain.holeHandedHolder.holeHandedBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleLogger alive holding holeBothTop.holeBoth.holeSeamPlain.holeTicketBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleLogger alive holding holeBothTop.holeBoth.holeSeamPlain.holeTicketHolder.holeTicketOther once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleLogger alive holding holeOuter.holeSeam.holeHandedErased once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleLogger alive holding holeOuter.holeSeam.holeHandedHolder.holeHandedBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleLogger alive holding holeOuter.holeSeam.holeHandedLater once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleLogger alive holding holeOuter.holeSeam.holeLaterBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleLogger alive holding holeOuter.holeSeam.holeNest.holeNestScreenBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleLogger alive holding holeOuter.holeSeam.holeNestBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleLogger alive holding holeOuter.holeSeam.holeTangleC once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleLogger alive holding holeOuter.holeSeam.holeTangleT once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleLogger alive holding holeOuter.holeSeam.holeTangleTValue.holeTangleC once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleLogger alive holding holeOuter.holeSeam.holeTicketBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleLogger alive holding holeOuter.holeSeam.holeTicketHolder.holeTicketOther once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleLogger alive holding holeSeam.holeNest.holeNestScreenBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleLogger alive holding holeSeam.holeNestBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleLogger alive holding holeSeam.holeRingFlow.holeRingABuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleLogger alive holding holeSeam.holeRingFlow.holeRingBBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleLogger alive holding holeSeam.holeTangleC once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleLogger alive holding holeSeam.holeTangleT once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleLogger alive holding holeSeam.holeTangleTValue.holeTangleC once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleLogger alive holding holeSeam.holeTangleTValue.holeTangleService.holeTangleC once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleLogger alive holding holeSeam.holeTicketBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleLogger alive holding holeTop.holeOuter.holeSeam.holeHandedHolder.holeHandedBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleModel alive holding holeOuter.holeSeam.holeRingABuilder once the probe's value is released: 2 on the feature path, 0 on the known-right path",
		"_HoleModel alive holding holeOuter.holeSeam.holeRingBBuilder once the probe's value is released: 2 on the feature path, 0 on the known-right path",
		"_HoleModel alive holding holeSeam.holeNestBuilder once the probe's value is released: 2 on the feature path, 0 on the known-right path",
		"_HoleModel alive holding holeSeam.holeRingABuilder once the probe's value is released: 2 on the feature path, 0 on the known-right path",
		"_HoleModel alive holding holeSeam.holeRingBBuilder once the probe's value is released: 2 on the feature path, 0 on the known-right path",
		"_HoleNamespace.S556_HoleImpl alive holding holeOuter.holeSeam.holeNest.holeNestScreenBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleNest alive holding holeSeam.holeNestBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleNest> alive holding holeSeam.holeNest.holeNestScreenBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleNest> alive holding holeSeam.holeRingABuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleNest> alive holding holeSeam.holeRingAValue.holeRingBBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleNest> alive holding holeSeam.holeRingBBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleNestImpl alive holding holeOuter.holeSeam.holeNest.holeNestScreenBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleNestImpl alive holding holeSeam.holeNest.holeNestScreenBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleNestImpl alive holding holeSeam.holeNestBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleNestScreen> alive holding holeSeam.holeNestBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleNestWidget alive holding holeSeam.holeNest.holeNestScreenBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleNestWidget alive holding holeSeam.holeNestBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleOwner alive holding holeOuter.holeSeam.holeHandedErased once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleOwner alive holding holeOuter.holeSeam.holeHandedHolder.holeHandedBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleOwner alive holding holeOuter.holeSeam.holeHandedHolder.holeHandedBuilder once the probe's value is released: 2 on the feature path, 0 on the known-right path",
		"_HoleOwner alive holding holeOuter.holeSeam.holeHandedLater once the probe's value is released: 2 on the feature path, 0 on the known-right path",
		"_HoleOwner alive holding holeOuter.holeSeam.holeLaterBuilder once the probe's value is released: 2 on the feature path, 0 on the known-right path",
		"_HoleOwner alive holding holeOuter.holeSeam.holeNestBuilder once the probe's value is released: 2 on the feature path, 0 on the known-right path",
		"_HoleOwner alive holding holeSeam.holeNest.holeNestScreenBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleOwner alive holding holeSeam.holeNestBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleOwner alive holding holeSeam.holeNestBuilder once the probe's value is released: 2 on the feature path, 0 on the known-right path",
		"_HoleOwner alive holding holeSeam.holeRingABuilder once the probe's value is released: 2 on the feature path, 0 on the known-right path",
		"_HoleOwner alive holding holeSeam.holeRingAValue.holeRingBBuilder once the probe's value is released: 2 on the feature path, 0 on the known-right path",
		"_HoleOwner alive holding holeSeam.holeRingBBuilder once the probe's value is released: 2 on the feature path, 0 on the known-right path",
		"_HoleOwner alive holding holeSeam.holeTangleC once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleOwner alive holding holeSeam.holeTangleC once the probe's value is released: 2 on the feature path, 0 on the known-right path",
		"_HoleOwner alive holding holeSeam.holeTangleT once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleOwner alive holding holeSeam.holeTangleT once the probe's value is released: 2 on the feature path, 0 on the known-right path",
		"_HoleOwner alive holding holeSeam.holeTangleTValue.holeTangleC once the probe's value is released: 2 on the feature path, 0 on the known-right path",
		"_HoleOwner alive holding holeSeam.holeTangleTValue.holeTangleService.holeTangleC once the probe's value is released: 2 on the feature path, 0 on the known-right path",
		"_HoleOwner alive holding holeSeam.holeTicketBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleOwner> alive holding holeBothTop.holeBoth.holeSeamPlain.holeHandedHolder.holeHandedBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleOwner> alive holding holeBothTop.holeBoth.holeSeamPlain.holeTicketBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleOwner> alive holding holeBothTop.holeBoth.holeSeamPlain.holeTicketHolder.holeTicketOther once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleOwner> alive holding holeOuter.holeSeam.holeHandedErased once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleOwner> alive holding holeOuter.holeSeam.holeHandedHolder.holeHandedBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleOwner> alive holding holeOuter.holeSeam.holeHandedLater once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleOwner> alive holding holeOuter.holeSeam.holeLaterBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleOwner> alive holding holeOuter.holeSeam.holeNest.holeNestScreenBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleOwner> alive holding holeOuter.holeSeam.holeRingABuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleOwner> alive holding holeOuter.holeSeam.holeRingBBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleOwner> alive holding holeOuter.holeSeam.holeSecondOwner.holeServiceLater once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleOwner> alive holding holeOuter.holeSeam.holeTangleC once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleOwner> alive holding holeOuter.holeSeam.holeTangleT once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleOwner> alive holding holeOuter.holeSeam.holeTangleTValue.holeTangleC once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleOwner> alive holding holeOuter.holeSeam.holeTicketBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleOwner> alive holding holeOuter.holeSeam.holeTicketHolder.holeTicketOther once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleOwner> alive holding holeSeam.holeNest.holeNestScreenBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleOwner> alive holding holeSeam.holeNestBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleOwner> alive holding holeSeam.holeRingABuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleOwner> alive holding holeSeam.holeRingBBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleOwner> alive holding holeSeam.holeRingFlow.holeRingABuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleOwner> alive holding holeSeam.holeRingFlow.holeRingBBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleOwner> alive holding holeSeam.holeTangleC once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleOwner> alive holding holeSeam.holeTangleT once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleOwner> alive holding holeSeam.holeTangleTValue.holeTangleC once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleOwner> alive holding holeSeam.holeTangleTValue.holeTangleService.holeTangleC once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleOwner> alive holding holeSeam.holeTicketBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleOwner> alive holding holeTop.holeOuter.holeSeam.holeHandedErased once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleOwner> alive holding holeTop.holeOuter.holeSeam.holeHandedHolder.holeHandedBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleOwner> alive holding holeTop.holeOuter.holeSeam.holeLaterBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleOwner> alive holding holeTop.holeOuter.holeSeam.holeNestBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HolePing> alive holding holeBothTop.holeBoth.holeSeamPlain.holeHandedHolder.holeHandedBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HolePing> alive holding holeBothTop.holeBoth.holeSeamPlain.holeTicketBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HolePing> alive holding holeBothTop.holeBoth.holeSeamPlain.holeTicketHolder.holeTicketOther once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HolePing> alive holding holeOuter.holeSeam.holeHandedHolder.holeHandedBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HolePing> alive holding holeOuter.holeSeam.holeTicketBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HolePing> alive holding holeOuter.holeSeam.holeTicketHolder.holeTicketOther once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HolePing> alive holding holeSeam.holeTangleC once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HolePing> alive holding holeSeam.holeTangleT once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HolePing> alive holding holeSeam.holeTangleTValue.holeTangleC once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HolePing> alive holding holeSeam.holeTicketBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleScreenA alive holding holeOuter.holeSeam.holeRingABuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleScreenA alive holding holeOuter.holeSeam.holeRingBBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleScreenA alive holding holeSeam.holeNest.holeNestScreenBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleScreenA alive holding holeSeam.holeNestBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleScreenA alive holding holeSeam.holeRingABuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleScreenA alive holding holeSeam.holeRingBBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleScreenB alive holding holeOuter.holeSeam.holeRingABuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleScreenB alive holding holeOuter.holeSeam.holeRingBBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleScreenB alive holding holeSeam.holeNest.holeNestScreenBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleScreenB alive holding holeSeam.holeNestBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleScreenB alive holding holeSeam.holeRingABuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleScreenB alive holding holeSeam.holeRingBBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleService> alive holding holeOuter.holeSeam.holeHandedErased once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleService> alive holding holeOuter.holeSeam.holeHandedHolder.holeHandedBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleService> alive holding holeOuter.holeSeam.holeNest.holeNestScreenBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleService> alive holding holeSeam.holeNest.holeNestScreenBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleService> alive holding holeSeam.holeNestBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleService> alive holding holeSeam.holeNestBuilder once the probe's value is released: 2 on the feature path, 0 on the known-right path",
		"_HoleService> alive holding holeSeam.holeRingABuilder once the probe's value is released: 2 on the feature path, 0 on the known-right path",
		"_HoleService> alive holding holeSeam.holeRingAValue.holeRingBBuilder once the probe's value is released: 2 on the feature path, 0 on the known-right path",
		"_HoleService> alive holding holeSeam.holeRingBBuilder once the probe's value is released: 2 on the feature path, 0 on the known-right path",
		"_HoleService> alive holding holeSeam.holeRingFlow.holeRingABuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleService> alive holding holeSeam.holeRingFlow.holeRingBBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleService> alive holding holeSeam.holeTangleC once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleService> alive holding holeSeam.holeTangleT once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleService> alive holding holeSeam.holeTicketBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleSettings alive holding holeOuter.holeSeam.holeHandedErased once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleSettings alive holding holeOuter.holeSeam.holeHandedHolder.holeHandedBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleSettings alive holding holeOuter.holeSeam.holeHandedLater once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleSettings alive holding holeOuter.holeSeam.holeLaterBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleSettings alive holding holeOuter.holeSeam.holeNest.holeNestScreenBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleSettings alive holding holeOuter.holeSeam.holeNestBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleSettings alive holding holeOuter.holeSeam.holeTicketBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleSettings alive holding holeOuter.holeSeam.holeTicketHolder.holeTicketOther once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleSettings alive holding holeSeam.holeNest.holeNestScreenBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleSettings alive holding holeSeam.holeNestBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleSettings alive holding holeSeam.holeRingFlow.holeRingABuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleSettings alive holding holeSeam.holeRingFlow.holeRingBBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleSettings alive holding holeSeam.holeTangleC once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleSettings alive holding holeSeam.holeTangleT once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleSettings alive holding holeSeam.holeTangleTValue.holeTangleC once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleSettings alive holding holeSeam.holeTangleTValue.holeTangleService.holeTangleC once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleSettings alive holding holeSeam.holeTicketBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleSettings alive holding holeTop.holeOuter.holeSeam.holeHandedHolder.holeHandedBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleSettings alive holding holeTop.holeOuter.holeSeam.holeNestBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleShared alive holding holeOuter.holeSeam.holeRingABuilder once the probe's value is released: 2 on the feature path, 0 on the known-right path",
		"_HoleShared alive holding holeOuter.holeSeam.holeRingBBuilder once the probe's value is released: 2 on the feature path, 0 on the known-right path",
		"_HoleShared alive holding holeSeam.holeNest.holeNestScreenBuilder once the probe's value is released: 2 on the feature path, 0 on the known-right path",
		"_HoleShared alive holding holeSeam.holeNestBuilder once the probe's value is released: 2 on the feature path, 0 on the known-right path",
		"_HoleShared alive holding holeSeam.holeRingABuilder once the probe's value is released: 2 on the feature path, 0 on the known-right path",
		"_HoleShared alive holding holeSeam.holeRingBBuilder once the probe's value is released: 2 on the feature path, 0 on the known-right path",
		"_HoleStager> alive holding holeSeam.holeTangleC once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleStager> alive holding holeSeam.holeTangleT once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleStager> alive holding holeSeam.holeTangleTValue.holeTangleC once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleTangleC> alive holding holeOuter.holeSeam.holeTangleTValue.holeTangleC once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleTangleC> alive holding holeSeam.holeNest.holeNestScreenBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleTangleC> alive holding holeSeam.holeNestBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleTangleC> alive holding holeSeam.holeTangleTValue.holeTangleC once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleTangleC> alive holding holeSeam.holeTangleTValue.holeTangleService.holeTangleC once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleTangleReader alive holding holeOuter.holeSeam.holeTangleTValue.holeTangleC once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleTangleReader alive holding holeSeam.holeTangleTValue.holeTangleC once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleTangleReader alive holding holeSeam.holeTangleTValue.holeTangleService.holeTangleC once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleTangleT> alive holding holeOuter.holeSeam.holeTangleC once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleTangleT> alive holding holeOuter.holeSeam.holeTangleTValue.holeTangleC once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleTangleT> alive holding holeSeam.holeNest.holeNestScreenBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleTangleT> alive holding holeSeam.holeNestBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleTangleT> alive holding holeSeam.holeTangleC once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleTangleT> alive holding holeSeam.holeTangleTValue.holeTangleC once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleTangleT> alive holding holeSeam.holeTangleTValue.holeTangleService.holeTangleC once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleTicketHolder alive holding holeBoth.holeSeamPlain.holeHandedErased once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleTicketHolder alive holding holeBoth.holeSeamPlain.holeHandedHolder.holeHandedBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleTicketHolder alive holding holeBoth.holeSeamPlain.holeServiceLater once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleTicketHolder alive holding holeBothTop.holeBoth.holeSeamPlain.holeHandedHolder.holeHandedBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleTicketHolder alive holding holeOuter.holeSeam.holeHandedErased once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleTicketHolder alive holding holeOuter.holeSeam.holeHandedHolder.holeHandedBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleTicketHolder alive holding holeOuter.holeSeam.holeHandedLater once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleTicketHolder alive holding holeOuter.holeSeam.holeLaterBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleTicketHolder alive holding holeOuter.holeSeam.holeServiceLater once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleTicketHolder alive holding holeOuter.holeSeam.holeTangleC once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleTicketHolder alive holding holeOuter.holeSeam.holeTangleT once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleTicketHolder alive holding holeOuter.holeSeam.holeTangleTValue.holeTangleC once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleTicketHolder alive holding holeSeam.holeNest.holeNestScreenBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleTicketHolder alive holding holeSeam.holeNestBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleTicketHolder alive holding holeTop.holeOuter.holeSeam.holeHandedErased once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleTicketHolder alive holding holeTop.holeOuter.holeSeam.holeLaterBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleTicketService> alive holding holeBoth.holeSeamPlain.holeHandedErased once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleTicketService> alive holding holeBoth.holeSeamPlain.holeHandedErased once the probe's value is released: 2 on the feature path, 0 on the known-right path",
		"_HoleTicketService> alive holding holeBoth.holeSeamPlain.holeHandedHolder.holeHandedBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleTicketService> alive holding holeBoth.holeSeamPlain.holeHandedHolder.holeHandedBuilder once the probe's value is released: 2 on the feature path, 0 on the known-right path",
		"_HoleTicketService> alive holding holeBoth.holeSeamPlain.holeServiceLater once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleTicketService> alive holding holeBoth.holeSeamPlain.holeServiceLater once the probe's value is released: 2 on the feature path, 0 on the known-right path",
		"_HoleTicketService> alive holding holeBothTop.holeBoth.holeSeamPlain.holeHandedHolder.holeHandedBuilder once the probe's value is released: 2 on the feature path, 0 on the known-right path",
		"_HoleTicketService> alive holding holeBothTop.holeBoth.holeSeamPlain.holeTicketHolder.holeTicketOther once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleTicketService> alive holding holeOuter.holeSeam.holeHandedErased once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleTicketService> alive holding holeOuter.holeSeam.holeHandedErased once the probe's value is released: 2 on the feature path, 0 on the known-right path",
		"_HoleTicketService> alive holding holeOuter.holeSeam.holeHandedHolder.holeHandedBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleTicketService> alive holding holeOuter.holeSeam.holeHandedHolder.holeHandedBuilder once the probe's value is released: 2 on the feature path, 0 on the known-right path",
		"_HoleTicketService> alive holding holeOuter.holeSeam.holeHandedLater once the probe's value is released: 2 on the feature path, 0 on the known-right path",
		"_HoleTicketService> alive holding holeOuter.holeSeam.holeLaterBuilder once the probe's value is released: 2 on the feature path, 0 on the known-right path",
		"_HoleTicketService> alive holding holeOuter.holeSeam.holeRingABuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleTicketService> alive holding holeOuter.holeSeam.holeRingBBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleTicketService> alive holding holeOuter.holeSeam.holeServiceLater once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleTicketService> alive holding holeOuter.holeSeam.holeServiceLater once the probe's value is released: 2 on the feature path, 0 on the known-right path",
		"_HoleTicketService> alive holding holeOuter.holeSeam.holeTangleC once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleTicketService> alive holding holeOuter.holeSeam.holeTangleC once the probe's value is released: 2 on the feature path, 0 on the known-right path",
		"_HoleTicketService> alive holding holeOuter.holeSeam.holeTangleT once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleTicketService> alive holding holeOuter.holeSeam.holeTangleT once the probe's value is released: 2 on the feature path, 0 on the known-right path",
		"_HoleTicketService> alive holding holeOuter.holeSeam.holeTangleTValue.holeTangleC once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleTicketService> alive holding holeOuter.holeSeam.holeTangleTValue.holeTangleC once the probe's value is released: 2 on the feature path, 0 on the known-right path",
		"_HoleTicketService> alive holding holeOuter.holeSeam.holeTicketHolder.holeTicketOther once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleTicketService> alive holding holeSeam.holeNest.holeNestScreenBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleTicketService> alive holding holeSeam.holeNest.holeNestScreenBuilder once the probe's value is released: 2 on the feature path, 0 on the known-right path",
		"_HoleTicketService> alive holding holeSeam.holeNestBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleTicketService> alive holding holeSeam.holeNestBuilder once the probe's value is released: 2 on the feature path, 0 on the known-right path",
		"_HoleTicketService> alive holding holeSeam.holeRingABuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleTicketService> alive holding holeSeam.holeRingBBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleTicketService> alive holding holeSeam.holeRingFlow.holeRingABuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleTicketService> alive holding holeSeam.holeRingFlow.holeRingBBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleTicketService> alive holding holeSeam.holeTangleC once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleTicketService> alive holding holeSeam.holeTangleT once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleTicketService> alive holding holeTop.holeOuter.holeSeam.holeHandedErased once the probe's value is released: 2 on the feature path, 0 on the known-right path",
		"_HoleTicketService> alive holding holeTop.holeOuter.holeSeam.holeLaterBuilder once the probe's value is released: 2 on the feature path, 0 on the known-right path",
		"_HoleTrackerImpl alive holding holeOuter.holeSeam.holeHandedErased once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleTrackerImpl alive holding holeOuter.holeSeam.holeHandedHolder.holeHandedBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleTrackerImpl alive holding holeOuter.holeSeam.holeHandedLater once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleTrackerImpl alive holding holeOuter.holeSeam.holeLaterBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleTrackerImpl alive holding holeOuter.holeSeam.holeNest.holeNestScreenBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleTrackerImpl alive holding holeOuter.holeSeam.holeNestBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleTrackerImpl alive holding holeOuter.holeSeam.holeTicketBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleTrackerImpl alive holding holeOuter.holeSeam.holeTicketHolder.holeTicketOther once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleTrackerImpl alive holding holeSeam.holeNest.holeNestScreenBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleTrackerImpl alive holding holeSeam.holeNestBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleTrackerImpl alive holding holeSeam.holeRingFlow.holeRingABuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleTrackerImpl alive holding holeSeam.holeRingFlow.holeRingBBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleTrackerImpl alive holding holeSeam.holeTangleC once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleTrackerImpl alive holding holeSeam.holeTangleT once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleTrackerImpl alive holding holeSeam.holeTangleTValue.holeTangleC once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleTrackerImpl alive holding holeSeam.holeTangleTValue.holeTangleService.holeTangleC once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleTrackerImpl alive holding holeSeam.holeTicketBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleTrackerImpl alive holding holeTop.holeOuter.holeSeam.holeHandedHolder.holeHandedBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_HoleTrackerImpl alive holding holeTop.holeOuter.holeSeam.holeNestBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		"_RetainNavigator alive holding retainHome.retainDetailBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
	].map { .seamRetainsWhatInlineFrees(containing: $0) }

	/// The shape of the builder label sort alone, `seamBuilderOrderReason` with the one signature its entries list, when
	/// `knownIssue` lists that reason among those it joins, or `nil`. The order is sanctioned (CLAUDE.md, "What may follow
	/// names"), so the seam smoke batch counts a graph whose renamed graph differs by it as exercising its shapes; no other
	/// reason a known issue lists is handed to `GraphFuzzerResult.passes(butForRetentionDocumentedBy:butForBuilderOrderDocumentedBy:)`.
	static func seamBuilderOrderShape(listedBy knownIssue: GraphFuzzerKnownIssue?) -> GraphFuzzerKnownIssue? {
		guard let knownIssue, knownIssue.reason.components(separatedBy: "; and ").contains(seamBuilderOrderReason) else { return nil }
		return GraphFuzzerKnownIssue(reason: seamBuilderOrderReason, signatures: [.renamedGraphDiffers(.dependencyTreeListOrder)], seeds: knownIssue.seeds)
	}

	private static let seamTraversalLimitReason = "A graph whose probes traverse more wrappers than a graph compared on its own may traverse, so the comparator describes none of its values beneath the point where its traversals run out (Intended: an oracle limit, not a SafeDI defect; raising the comparator's traversal bound for one graph would lengthen every graph's comparison)"

	/// The remedy oracle's finding in the label-forms and alias draws of seams split across modules: an error at a receive
	/// no declaration fulfills suggests every form of the label the chain declares, the first of which a closer declaration
	/// of the label with another type hides (seed 1034: `FormsHost` declares `formsUser: FormsUser?` above `FormsSummary`,
	/// whose `formsUser: LazilyInstantiated<FormsUser>` the error offers `formsUser: FormsUser` first).
	private static let seamMockBuilderOrderReason = "A seam's own mock takes a builder for each hole its tree cannot fill, labeled after the hole type's name and sorted among its parameters by label, so moving type names across wrapper names reorders the mock's parameters"

	private static let seamBuilderOrderReason = "A seam's builders are ordered by label, which its hole type's names spell, so moving type names across wrapper names reorders the builders of a seam with two hole types, its generated initializers and the calls of them (Intended: CLAUDE.md's \"What may follow names\" allows a label sort of equivalent parameters, so the rename oracle's reordering here is expected, not a defect)"

	private static let labelSortedPassThroughReason = "A seam's pass-through parameters are sorted by label, so reversing the labels reorders its generated initializer and the calls of it (Intended: CLAUDE.md's \"What may follow names\" allows a label sort of equivalent parameters, so the rename oracle's reordering here is expected, not a defect)"

	private static let labelSortedPassThroughAndMockParametersReason = "\(labelSortedPassThroughReason), and a mock's parameters and fields are sorted by label, so reversing the labels reorders them too"

	/// Seeds of `knownIssues` that the seam corpus's run observed failing with the seam's own shape, or not failing
	/// at all, since the seam's draw changed their graphs, or the base corpus's mock vocabulary draw, which the seam
	/// corpus does not draw, changed them there (154, 527, 657); the inherited lists leave them out. Observed, not
	/// derived: a seed here that a run finds failing its inherited shape again is a new failure, and goes back. Seeds
	/// 281, 300, 383, 548, 567, 595, 742, 749, 751, 836, 886, 940, 948, 1139, 1145, 1149, 1163, 1300, 1301, 1352, 1464,
	/// 1524, 1561, 1563 and 1804 fail it beside the builder order, 51, 772, 1567, 1742 and 1816 beside the label-sorted
	/// pass-throughs, 21 and 848 beside both a builder order and the lazy cycle's configuration field, and 1959 beside
	/// that field, and are listed with them; 107, 1051 and 1504 fail the remedy oracle's seam shape instead; 593, 617
	/// and the other seeds from 1000 no longer fail it. The remedy oracle's `@Sendable` builder shape fails 167 in the
	/// base corpus only. Seed 1329 failed the remedy oracle's seam fill shape that forwards a value into a lazy wrapper's type
	/// instead, which the fill error's advice to declare that wrapper as an instantiator fixed. The hole draw's value outside a `@Sendable` function lands
	/// in 338, 1042, 1072 and 1492, which the tool rejects, 338 and 1072 with that draw's error: 338 failed its inherited
	/// shape before the draw, and 1042, 1072 and 1492 failed theirs no longer. 1049 fails only the base corpus's split
	/// across modules (the compile-time assertions of a module that generates nothing else), which this corpus does not run.
	private static let seamCorpusSeedsOfOtherShapes: Set<UInt64> = [
		7, 14, 21, 27, 35, 45, 51, 107, 114, 116, 157, 167, 204, 264, 265, 272, 281, 300, 309, 323, 338, 342, 364, 371, 381,
		383, 431, 434, 455, 461, 476, 508, 525, 527, 545, 548, 567, 577, 593, 595, 617, 624, 628, 632, 634, 657, 695,
		714, 728, 735, 742, 749, 751, 768, 772, 774, 786, 801, 808, 836, 840, 847, 848, 886, 903, 912, 940, 948, 953,
		993, 1_024, 1_029, 1_035, 1_042, 1_044, 1_049, 1_051, 1_061, 1_072, 1_073, 1_081, 1_084, 1_092, 1_139, 1_145,
		1_147, 1_149, 1_163, 1_300, 1_301, 1_322, 1_329, 1_335, 1_352, 1_362, 1_366, 1_369, 1_372, 1_432, 1_433, 1_434,
		1_436, 1_447, 1_464, 1_483, 1_492, 1_504, 1_521, 1_524, 1_525, 1_531, 1_559, 1_561, 1_563, 1_567, 1_572, 1_580,
		1_602, 1_633, 1_646, 1_659, 1_664, 1_724, 1_742, 1_758, 1_784, 1_804, 1_805, 1_816, 1_832, 1_857, 1_864, 1_867,
		1_896, 1_898, 1_935, 1_959, 1_970,
	]

	/// Seeds that `knownIssues` does not list under an inherited shape, whose graphs the seam's draw changes so that
	/// they fail it, by the shape's reason. Observed, not derived, as `seamCorpusSeedsOfOtherShapes` is.
	private static let seamCorpusSeedsAddedToInheritedShapes: [String: [UInt64]] = [
		lazyCycleConfigurationFieldReason: [135, 1_049, 1_215, 1_289, 1_293],
	]

	/// Seeds whose seam has two or more pass-throughs. They are sorted by label – kept by ruling: a parameter order
	/// that follows label order is how mocks and initializers already work – so the oracle's label reversal
	/// reorders them, which is expected, not a defect, as the mock's label-sorted parameters are in `knownIssues`.
	private static let labelSortedPassThroughSeeds: [UInt64] = [604, 816, 928, 1_159]

	/// Seeds of the same shape whose generated mock also lists label-sorted parameters, so that it changes too.
	private static let labelSortedPassThroughSeedsWhoseMockParametersAlsoChange: [UInt64] = [51, 371, 381, 1_742, 1_816]

	/// The corpus drawn with `features`: the base corpus when there are none, and a feature's corpus for that
	/// feature. Every feature has a corpus, so the two are the only ones.
	static func corpus(for features: Set<GraphFuzzerGeneratorFeature>) -> Corpus {
		if features.contains(.generateMockPublic) {
			publicMockCorpus
		} else if features.contains(.generateDependencyTree) {
			seamCorpus
		} else {
			baseCorpus
		}
	}

	/// The corpus drawn with the `generateMockPublic` feature: seeds `0..<publicMockCorpusSeedCount`, each a graph of its
	/// own (`GraphFuzzerPublicMockDraw`) with types declared `generateMock: .public` and the consumers that reach them.
	static let publicMockCorpus = Corpus(
		name: GraphFuzzerGeneratorFeature.generateMockPublic.rawValue,
		features: [.generateMockPublic],
		seedCount: publicMockCorpusSeedCount,
		fixtureHash: publicMockCorpusFixtureHash,
		acceptedSeedCount: publicMockCorpusAcceptedSeedCount,
		acceptedSeedsSum: publicMockCorpusAcceptedSeedsSum,
		knownIssues: publicMockKnownIssues,
		knownIssuesName: "publicMockKnownIssues",
		staleSeedRemedy: { _, _ in "remove it from `publicMockKnownIssues`" },
		valueOracleInspectedGraphCount: publicMockCorpusValueOracleInspectedGraphCount,
		spellingDrawFeatures: [],
		omittedValueGraphCount: publicMockCorpusOmittedValueGraphCount,
		outputFeatureMinimumShares: publicMockCorpusOutputFeatureMinimumShares,
		errorMarkers: GraphFuzzerOracle.publicMockOnlyErrorMarkers + [GraphFuzzerOracle.publicMockStaleValueErrorMarker, GraphFuzzerOracle.publicMockSendableFunctionCarryErrorMarker],
		errorGraphCounts: publicMockCorpusErrorGraphCounts,
		publicMockDrawFeaturesCountedWhenAccepted: Set(GraphFuzzerPublicMockDrawFeature.allCases.filter(\.isCountedWhenAccepted)),
		acceptedPublicMockDrawFeatureCounts: publicMockCorpusAcceptedDrawFeatureCounts,
		readTwinGraphCount: publicMockCorpusReadTwinGraphCount,
		retentionCounts: publicMockCorpusRetentionCounts,
		levelFunctionCaptureCounts: publicMockCorpusLevelFunctionCaptureCounts,
		gatingPublicMockDrawFeatures: Set(GraphFuzzerPublicMockDrawFeature.allCases.filter(\.isCountedWhenAccepted)),
		builderSurfaceFlooredKinds: [
			"base-plain",
			"base-lazy",
			"base-forwarding",
			"base-sendable",
			"placeBehindLazilyInstantiated",
			"instantiatorPlaceMovedToPlainPlace",
			"plainPlaceMovedToInstantiator",
			"instantiatorChangedToErasedInstantiator",
			"erasedInstantiatorChangedToInstantiator",
			"sendableInstantiatorPlaceMovedToPlainPlace",
			"plainPlaceMovedToSendableInstantiator",
			"sendableInstantiatorChangedToSendableErasedInstantiator",
			"sendableErasedInstantiatorChangedToSendableInstantiator",
			"placeOfNewBuilderOfExistingFillingType",
			"placeForwardingOtherValues",
			"placeForwardingOtherValuesRemedied",
			"lazilyInstantiatedPlaceMovedBack",
			"secondCallOfPublicMock",
			"remedyKeepsDrawnBuilders",
		],
	)

	/// How many of the public mock corpus's accepted graphs show each gating draw (`isCountedWhenAccepted`), counted
	/// whether or not the graph fails: at least ten each (`acceptedDrawFeatureCounts_holdAtLeastTenGraphs_forEachGatingDraw`). Pins:
	/// derived on CI.
	static let publicMockCorpusAcceptedDrawFeatureCounts: [GraphFuzzerPublicMockDrawFeature: Int] = [
		.placeInsidePublicMockFill: 316,
		.placeInsidePublicMockFillFilledByConsumer: 228,
		.placeInsidePublicMockFillHoldsLoopOfBuilders: 109,
		.placeInsidePublicMockFillOnForwardingRoute: 128,
		.placeInsidePublicMockFillPassedUp: 88,
		.placeInsidePublicMockFillReadsForwardedValue: 63,
		.placeInsidePublicMockFillReadsOuterValue: 70,
		.retentionPublicMockValueBeforeBuilder: 131,
		.retentionPublicMockValueBeforeBuilderFillReadsValue: 39,
		.retentionPublicMockValueBeforeBuilderLeafThroughInstantiator: 65,
		.selfBuildingPublicMock: 344,
		.selfBuildingPublicMockFillReadsToken: 77,
		.selfBuildingPublicMockPassedUp: 78,
		.selfBuildingPublicMockPlaceBeneath: 115,
		.selfBuildingPublicMockReceivesBuilder: 177,
		.selfBuildingPublicMockThroughSendableInstantiator: 29,
		.selfBuildingPublicMockThroughStep: 91,
		.sharedConstructionPublicMock: 244,
		.sharedConstructionPublicMockBeneathCycleEdge: 56,
		.sharedConstructionPublicMockBesideDeclaringModulesOwn: 55,
		.sharedConstructionPublicMockErased: 104,
		.sharedConstructionPublicMockExtensionBased: 99,
		.sharedConstructionPublicMockInDeclaringModule: 68,
		.keywordLabeledPublicMock: 238,
		.keywordLabeledPublicMockBesideInternalConfiguration: 107,
		.sharedConstructionPublicMockOneHolder: 47,
		.sharedConstructionPublicMockWithoutMockFirst: 96,
		.holeHandWrittenMockBuiltInPublicMock: 87,
		.holeMockIsolatedToMainActor: 77,
		.overrideClosureCall: 311,
		.overrideClosureCallCanHand: 184,
		.overrideClosureCallFillReadsCalledMocksOtherPlace: 39,
		.overrideClosureCallFillReadsCalledMocksParameter: 39,
		.overrideClosureCallFillReadsConsumersValue: 28,
		.overrideClosureCallFillReadsValueCalledMockRenames: 38,
		.overrideClosureCallInternalCallerPassesPlaceUp: 72,
		.overrideClosureCallPlaceIsErasedInstantiator: 90,
		.overrideClosureCallPublicCallerPassesPlaceUp: 67,
		.carrierBeforeSibling: 127,
		.carrierBeforeSiblingBetweenSiblings: 52,
		.carrierBeforeSiblingThroughSameModuleSeam: 64,
		.carrierBeforeSiblingBeneathConfiguredChild: 59,
		.wrapperReadByValuePublicMock: 235,
		.wrapperReadByValuePublicMockMockedTypeReadsValue: 73,
		.wrapperReadByValuePublicMockMockedTypeReadsValueOnlyIfAvailable: 66,
		.wrapperReadByValuePublicMockReaderThroughInstantiator: 119,
		.wrapperReadByValuePublicMockSendably: 43,
		.wrapperReadByValuePublicMockTreeReadsValue: 96,
		.ownOptionalDefaultOnNonisolatedTypeThatBuilds: 503,
		.promotedHolePublicMock: 87,
		.promotedHolePublicMockLazily: 75,
		.promotedHolePublicMockPassedUp: 17,
		.promotedHolePublicMockPublicConsumer: 40,
		.promotedHolePublicMockSendableLazily: 12,
		.optionalPlacePublicMock: 165,
		.optionalPlacePublicMockOnLeaf: 73,
		.optionalPlacePublicMockSendably: 27,
		.optionalPlacePublicMockReceived: 84,
		.optionalPlacePublicMockPassedUp: 67,
		.optionalPlacePublicMockPublicConsumer: 45,
		.sendableHolderOfPublicMockCall: 54,
		.sendableHolderOfPublicMockCallThroughInstantiator: 32,
		.sharedTypeOfTwoSendableFunctions: 83,
		.sharedTypeOfTwoSendableFunctionsCalledByConsumer: 47,
		.sharedTypeOfTwoSendableFunctionsTakesTwoDefaults: 37,
		.sharedTypeOfTwoSendableFunctionsThroughLazyWrapper: 37,
		.sendableHolderOfPublicMockCallBesideByValueSibling: 40,
		.sendableHolderOfPublicMockCallFillReadsHoldersValue: 21,
		.outerFulfillerPublicMockCall: 112,
		.unbuildableValuePublicMockCall: 174,
		.unbuildableValuePublicMockCallPublicTier: 174,
		.carrierBeforeSiblingBeneathInternallyConfiguredChild: 26,
		.valueFormsBesidePublicMockCall: 257,
		.valueFormsBesidePublicMockCallBeneathCycleEdge: 49,
		.valueFormsBesidePublicMockCallCalledTakesOptional: 88,
		.valueFormsBesidePublicMockCallCalledTreeReceivesValue: 90,
		.valueFormsBesidePublicMockCallConsumerReceivesValue: 106,
		.valueFormsBesidePublicMockCallEmptyPublicMock: 108,
		.valueFormsBesidePublicMockCallLabelOfAnotherType: 98,
		.valueFormsBesidePublicMockCallPublicConsumer: 86,
		.valueFormsBesidePublicMockCallPublicOptionalWrapperBesideOtherType: 42,
		.valueFormsBesidePublicMockCallRenamed: 63,
		.valueFormsBesidePublicMockCallTwoWrapperForms: 19,
		.valueFormsBesidePublicMockCallUnbuildableValue: 119,
		.twinsPublicMock: 110,
		.twinsPublicMockValueFirst: 52,
		.twinsPublicMockWrapperFirst: 58,
		.twinsPublicMockSendableWrapper: 16,
		.twinsPublicMockScreenReceivesOnlyIfAvailable: 26,
		.twinsPublicMockScreenBuildsPanel: 38,
		.twinsPublicMockFirstThroughInstantiator: 47,
		.twinsPublicMockTopOpensSecond: 50,
		.passThroughRingPublicMock: 233,
		.passThroughRingPublicMockLinksArePublicMocks: 56,
		.passThroughRingPublicMockLongRing: 121,
		.passThroughRingPublicMockSelfLoop: 48,
		.passThroughRingPublicMockSeveralCallers: 132,
		.passThroughRingPublicMockValueUndeclared: 61,
	]

	/// The least share of the public mock corpus's accepted graphs, whether or not they fail, whose generated code shows
	/// each output feature, in percent: the floor of the share the corpus run observed, for each feature the generated code
	/// shows today. The commits that make another feature show pin it in turn.
	static let publicMockCorpusOutputFeatureMinimumShares: [GraphFuzzerPublicMockOutputFeature: Int] = [
		.allNonPublicConfiguration: 41,
		.configurationStruct: 34,
		.constructionFunction: 84,
		.consumerCall: 82,
		.consumerCallsTieredMockWithoutBuilderStruct: 43,
		.consumerErasedCall: 19,
		.consumerErasedInline: 3,
		.consumerFillReentersPublicMock: 2,
		.consumerFillsHole: 3,
		.consumerInline: 37,
		.consumerPassesHoleBuilderUp: 14,
		.consumerPassesLevelFunctionsStruct: 64,
		.consumerSendableFactory: 17,
		.defaultRewritten: 88,
		.forwardedProvider: 3,
		.generatedOnlyMockFunction: 88,
		.generatedOnlyMockFunctionBesideConstructionFunction: 7,
		.holeBuilder: 39,
		.holeLoopBuilder: 11,
		.holeLoopBuilderOfBuilderStruct: 9,
		.isolatedConstruction: 3,
		.isolatedGeneratedOnlyMockFunction: 9,
		.moduleConfiguration: 84,
		.publicMockTakesWrapper: 80,
		.publicTier: 100,
		.secondTier: 60,
		.sendableHoleBuilder: 2,
		.thirdTier: 0,
		.unreadTypeComment: 27,
	]

	static let publicMockCorpusSeedCount = 1_000
	static let publicMockCorpusFixtureHash: UInt64 = 0xD398191A41E4E877
	static let publicMockCorpusAcceptedSeedCount = 854
	static let publicMockCorpusAcceptedSeedsSum: UInt64 = 0x0A0030516C7DF62F
	/// How many of the public mock corpus's graphs the tool accepts as drawn and as their known-right path, which the
	/// value oracle compares.
	static let publicMockCorpusValueOracleInspectedGraphCount = 854
	/// How many of the public mock corpus's graphs the tool rejects because a caller provides a value the tier of the public
	/// mock it calls omits (`leafTierOmitsProvidedValue`), which the long run counts as it counts the seam's: the graphs of
	/// `GraphFuzzerPublicMockDrawFeature.unbuildableValuePublicMockCallTierOmits`, a value of a type whose spelling SafeDI
	/// cannot read that the consumer's `mock()` is passed because it cannot build it. No holder of `Dock` is one, since SafeDI
	/// reads `Dock`'s declaration inside a platform-conditioned block. Pins: derived on CI.
	static let publicMockCorpusOmittedValueGraphCount = 6
	/// How many of the public mock corpus's graphs name a type no declaration SafeDI reads declares, which the oracle
	/// compares with their read twin.
	static let publicMockCorpusReadTwinGraphCount = 260
	/// How many of the public mock corpus's graphs the tool rejects with each of a public mock's own errors, in the order
	/// of `GraphFuzzerOracle.publicMockOnlyErrorMarkers`: the public tier or a hole bound apart from its label (the graphs of
	/// `holeLabelReceivedByPromotedSibling`), a narrower enclosing type, a leaf tier (the graphs
	/// of `unbuildableValuePublicMockCallTierOmits`) and a nested leaf tier omitting a provided value, the mock condition, the
	/// by-name check, and the view that cannot call;
	/// then the fill that reads a value the loop around `T6`'s hole declares again
	/// (`GraphFuzzerOracle.publicMockStaleValueErrorMarker`), which rejects seeds 50, 85, 450, 555, 609, 688 and 967; and the
	/// fill, in a module that calls `T6`'s public mock, that reads the `holeContext` `T6` declares outside the `@Sendable`
	/// function above its hole (`GraphFuzzerOracle.publicMockSendableFunctionCarryErrorMarker`), which rejects seed 157.
	static let publicMockCorpusErrorGraphCounts = [
		49, 0, 6, 0, 37, 0, 0, 7, 1,
	]

	/// The ordinary suite's batch of the public mock corpus: graphs the tool accepts – a consumer in the same package
	/// calling a public mock with the `analytics` wrapper it holds, which the mock takes as that wrapper, of a `@MainActor`
	/// type whose public tier passes its own provider-defaulted parameter on (seed 0); a consumer in the same package only
	/// (seed 43); a `Sendable` wrapper above the leaf, a construction function isolated as the initializer
	/// it calls, and a leaf reached through an `ErasedInstantiator` (seed 46); both consumer modules, a differing mock
	/// condition and a configuration whose members are all narrower than `public` (seed 142); two leaves that each build
	/// the `session` their caller cannot name, M8.9b's, a leaf reached through an erased constant, and a hole's builder
	/// passed up (seed 151); a consumer in another package filling a hole whose fill builds the `.public` type again
	/// through an `Instantiator`, a fully lazy cycle (seed 197); a `@Sendable` builder for a hole beneath a `Sendable` wrapper
	/// (seed 59; seed 211, which showed it first, now draws `T6Twin` and is a known issue); a consumer in another package only and a differing mock condition (seed 253); a configuration's
	/// module-level forwarder of a default's provider, and a hole's builder passed up into a `@Sendable` builder function
	/// (seed 551); a third tier (seed 215); the comment naming a type SafeDI reads no declaration of (seed 10) – a graph the
	/// public tier rejects (seed 7), a graph whose configurations a renaming only reorders (seed 23), and a graph
	/// whose fill reads the `holeContext` the loop around `T6`'s hole declares again, which the mock rejects as a seam does
	/// and, without that check, fills with `T6`'s at every level (seed 555), and a graph whose fill reads `T6`'s
	/// `holeContext` under that loop, which the loop does not declare again (seed 836); declarations moved
	/// beneath the declaring module (seed 98) and a chain of public mocks through the three modules beneath it (seed 208),
	/// which a consumer computes from the declaring module's view (`GraphFuzzerSeamDependencyDraw`); and a type built with
	/// its hand-written mock inside another public mock of its module, whose extensions declare the function only generated
	/// code calls beside the construction function of that name (seed 37); and a graph that puts a place beneath a
	/// dependency the public mock promotes, which did not compile before a public mock kept such a place: `SelfPart`
	/// receiving `SelfNode`'s `SendableInstantiator` beside the place, whose construction function forwarded a flat
	/// `@autoclosure` parameter (seed 189, the adopter's own shape). Between them its passing graphs show every output feature `publicMockCorpusOutputFeatureMinimumShares` pins,
	/// which `publicMockSmokeSeeds_exercisePublicMockFeature_inGraphsTheToolAccepts` checks. Beyond the corpus, seeds
	/// 1339, 1649, 2687 and 2840 build a type whose public mock names `customMockName` erased to a concrete existential in
	/// another module's public mock, whose shared construction function returned the eraser and did not compile
	/// (`SafeDIToolPublicMockCustomMockConstructionTests`); no corpus graph showed it, and they pass with no known issue
	/// once every public mock builder takes a builder struct. Seeds 10, 551 and 836 also draw a type the public mocks of one module build two
	/// ways (`drawSharedConstructionPublicMock`), 836 with the hand-written mock only beneath a cycle edge, whose generated
	/// code did not compile before each construction had a function of its own
	/// (`SafeDIToolPublicMockSharedConstructionTests`); seed 555 draws it in the graph the tool rejects.
	/// Pinned by `publicMockSmokeAndKnownIssueFixtureHash`.
	static let publicMockSmokeSeeds: [UInt64] = [0, 7, 10, 23, 37, 43, 46, 59, 98, 142, 151, 189, 197, 208, 215, 253, 551, 555, 836, 1_339, 1_649, 2_687, 2_840]

	static let publicMockSmokeAndKnownIssueFixtureHash: UInt64 = 0x962DFB81F3E11B85

	/// Seeds in `0..<publicMockCorpusSeedCount` whose graphs fail today, by shape. Every seed is the feature's own: the
	/// draw shares no graph with the base corpus.
	static let publicMockKnownIssuesBesideBuilderSurface: [GraphFuzzerKnownIssue] = [
		GraphFuzzerKnownIssue(
			reason: publicMockParametersSortedByLabelReason,
			signatures: [.renamedGraphDiffers(.mockParameterAndFieldOrder)],
			seeds: [103, 106, 167, 251, 351, 514, 528, 771, 947],
		),
		// The base corpus's shape, in a consumer that builds a `.public` type's tree inline with a fill that closes a lazy
		// cycle through it, in the gating draw of the shape #702 fixed, a `.public` type that builds itself again through
		// `SelfStep`, whose two names the move across wrapper names now and then puts on either side of `Instantiator`, and in
		// the stale-value draw's loop around `T6`'s hole (`HoleHost` and `HoleLoop`), and in the shared-construction draw's
		// cycle through `ShareService` and `ShareTicker`, and in the twin draw's cycle through `TwinModel` and `TwinSecond`
		// (`drawTwinsPublicMock`; 474 and 836 are listed with their other reasons below), and in the pass-through ring's cycle
		// of two to four `RingLink<n>`s (`drawPassThroughRingPublicMock`). Release 2.4.1 generates the same
		// mocks for these graphs. ROADMAP section 0's row 5, which gives every back-edge a slot, removes every seed listed
		// under this reason.
		GraphFuzzerKnownIssue(
			reason: lazyCycleConfigurationFieldReason,
			signatures: [.renamedGraphDiffers(.mockConfigurationFieldPresence)],
			seeds: [
				3, 4, 6, 16, 48, 63, 93, 99, 104, 112, 116, 118, 143, 145, 170, 171, 190, 194, 206, 212, 213, 219, 241,
				265, 272, 289, 296, 301, 302, 309, 319, 331, 343, 362, 368, 371, 372, 402, 425, 432, 440, 466, 492, 498,
				509, 516, 542, 551, 561, 566, 571, 572, 574, 582, 583, 595, 598, 602, 603, 612, 616, 619, 620, 646, 649,
				653, 655, 674, 677, 681, 692, 697, 720, 726, 749, 757, 784, 786, 789, 808, 812, 814, 818, 820, 823, 825,
				832, 833, 875, 884, 887, 899, 906, 907, 909, 917, 934, 939, 940, 944, 946, 956, 974, 975, 995,
			],
		),
		// A shape the corpus first compiled once SafeDI proved a type's access from its plain declaration (2026-11-03):
		// before, a consumer held a holder the public tier omitted, which the tool rejected; now `Dock`'s own declaration
		// proves the holder `public`, or, `package`, leaves a consumer in another package holding none.
		GraphFuzzerKnownIssue(
			reason: "Two public mocks a consumer in another package calls each build their own instance of a dependency it cannot name (M8.9b), first built in a leaf's child, which the stated divergence's exemption does not derive (Intended: an oracle limit on a divergence the public mock contract states; one seed)",
			signatures: [.publicMockBuildsOtherValuesThanKnownRight(containing: "t1 > t4 > session")],
			seeds: [95],
		),
		// The nested builders' design, as a seam orders its builders: a mock's parameters are sorted by label, and a builder's
		// label begins with its hole type's name, which the move across wrapper names moves among the other labels.
		GraphFuzzerKnownIssue(
			reason: publicMockBuilderOrderReason,
			signatures: [.renamedGraphDiffers(.mockCode)],
			seeds: [176, 455],
		),
		// As above, with the optional builder of a hole type a calling mock's calls fill, which is listed among the flat
		// parameters by label as a required builder is; and a lazy cycle's configuration field.
		GraphFuzzerKnownIssue(
			reason: "\(publicMockBuilderOrderReason); and \(lazyCycleConfigurationFieldReason)",
			signatures: [.renamedGraphDiffers(.mockCode), .renamedGraphDiffers(.mockConfigurationFieldPresence)],
			seeds: [685, 897],
		),
		// The design's output stability: an internal consumer that passes up the places of two public mocks of one hole
		// type names the builders it takes for them apart, after each called type, so `T6Twin`'s call renames `T6`'s.
		GraphFuzzerKnownIssue(
			reason: "\(passedUpBuildersNamedApartReason); and \(publicMockBuilderOrderReason)",
			signatures: [.holeNamesChangeWithSecondPlace(containing: "`t6Twin`"), .renamedGraphDiffers(.mockCode)],
			seeds: [19, 299, 456, 510],
		),
		// The root-level stream's label in two forms (`holeRootReceivesLabelInTwoForms`), in `T6`'s mock and in a consumer's
		// call of it: a public mock's required parameters keep their places in the comparison, which sorts only the
		// optional ones (`GraphFuzzerMockDifference`).
		GraphFuzzerKnownIssue(
			reason: publicMockFormsNamedApartOrderReason,
			signatures: [.renamedGraphDiffers(.mockCode)],
			seeds: [18, 156, 242, 326, 327, 629, 731, 821, 881, 983],
		),
		// The root-level stream's label in two forms in a graph with a lazy cycle whose back-edge the move across wrapper
		// names moves: `SelfStep`'s, the stale-value draw's loop around `T6`'s hole (`HoleHost` and `HoleLoop`), or the
		// pass-through ring's (22).
		GraphFuzzerKnownIssue(
			reason: "\(lazyCycleConfigurationFieldReason); and \(publicMockFormsNamedApartOrderReason)",
			signatures: [.renamedGraphDiffers(.mockConfigurationFieldPresence), .renamedGraphDiffers(.mockCode)],
			seeds: [22, 47, 221, 381, 452, 474, 880, 886],
		),
		GraphFuzzerKnownIssue(
			reason: "\(publicMockParametersSortedByLabelReason); and \(lazyCycleConfigurationFieldReason)",
			signatures: [.renamedGraphDiffers(.mockParameterAndFieldOrder), .renamedGraphDiffers(.mockConfigurationFieldPresence)],
			seeds: [12, 65, 407, 562, 836],
		),
		GraphFuzzerKnownIssue(
			reason: "\(passedUpBuildersNamedApartReason); and \(lazyCycleConfigurationFieldReason)",
			signatures: [.holeNamesChangeWithSecondPlace(containing: "`t6Twin`"), .renamedGraphDiffers(.mockConfigurationFieldPresence)],
			seeds: [211, 307, 406],
		),
		GraphFuzzerKnownIssue(
			reason: "\(passedUpBuildersNamedApartReason); and \(publicMockBuilderOrderReason); and \(lazyCycleConfigurationFieldReason)",
			signatures: [.holeNamesChangeWithSecondPlace(containing: "`t6Twin`"), .renamedGraphDiffers(.mockCode), .renamedGraphDiffers(.mockConfigurationFieldPresence)],
			seeds: [597],
		),
		// Where `mockConditionalCompilation: nil` puts a mock in its type's dependency tree file, a change to it changes that file too.
		GraphFuzzerKnownIssue(
			reason: "\(publicMockFormsNamedApartOrderReason); and a public mock's parameters are sorted by label (`Property.precedesInMockOrder`), so reversing the labels reorders a `.public` consumer's `mock()`; and \(lazyCycleConfigurationFieldReason); and \(calledPublicMockArgumentOrderReason)",
			signatures: [.renamedGraphDiffers(.dependencyTreeCode), .renamedGraphDiffers(.mockConfigurationFieldPresence), .renamedGraphDiffers(.mockCode)],
			seeds: [708],
		),
		GraphFuzzerKnownIssue(
			reason: "\(publicMockParametersSortedByLabelReason); and \(calledPublicMockArgumentOrderReason)",
			signatures: [.renamedGraphDiffers(.mockCode)],
			seeds: [433],
		),
		// The lazy cycle around `T6`'s hole that the stale-value draw adds (`HoleHost` and `HoleLoop`), whose back-edge's override the move across wrapper names moves, in `T6`'s mock in its dependency tree file.
		GraphFuzzerKnownIssue(
			reason: "\(lazyCycleConfigurationFieldReason), in a mock that `mockConditionalCompilation: nil` puts in its type's dependency tree file",
			signatures: [.renamedGraphDiffers(.mockConfigurationFieldPresence), .renamedGraphDiffers(.dependencyTreeCode)],
			seeds: [137, 281, 863],
		),
		GraphFuzzerKnownIssue(
			reason: "\(passedUpBuildersNamedApartReason); and \(lazyCycleConfigurationFieldReason), in a mock that `mockConditionalCompilation: nil` puts in its type's dependency tree file",
			signatures: [.holeNamesChangeWithSecondPlace(containing: "`t6Twin`"), .renamedGraphDiffers(.mockConfigurationFieldPresence), .renamedGraphDiffers(.dependencyTreeCode)],
			seeds: [658],
		),
	]

	/// `publicMockKnownIssuesBesideBuilderSurface` with each part of the builder surface added for its seeds.
	static let publicMockKnownIssues = addingBuilderSurfaceShapes(seeds: publicMockBuilderSurfaceSeeds, to: publicMockKnownIssuesBesideBuilderSurface)

	/// The public mock corpus's graphs that fail each part of the builder surface today, observed from a run of the tool over
	/// the corpus (`GraphFuzzerBuilderSurface`), each part's seeds apart: the base check (every graph with a hole the tool
	/// accepts), the label check, same supply (i), added supply (ii), places forwarding other values (iii) and calling
	/// mocks (iv). The planned builder structs empty them, each slice the seeds it fixes, but for same supply's, a shape
	/// that stays for 2.x (`callingMockTakesHoleValueReason`).
	static let publicMockBuilderSurfaceSeeds = BuilderSurfaceSeeds(
		base: [],
		labels: [],
		sameSupply: [
			79, 122, 128, 136, 145, 230, 266, 332, 352, 411, 420, 427, 539, 580, 658, 681, 740, 786, 814, 823, 827, 853,
		],
		sameSupplyReason: callingMockTakesHoleValueReason,
		sameSupplyBuilderKindFlips: [406, 463],
		sameSupplyBuilderKindFlipsReason: publicMockBuilderFormFlipReason,
		remedyBuilderKindFlips: [],
		addedSupply: [],
		forwardingOtherValues: [],
		callingMocks: [230, 406],
	)

	/// `publicMockKnownIssues`, with the smoke seeds beyond the public mock corpus that fail the builder surface or show a
	/// public mock's leak, which the corpus's list, bounded by its size, cannot hold: none today.
	static let publicMockSmokeKnownIssues = addingBuilderSurfaceShapes(
		seeds: BuilderSurfaceSeeds(
			base: [],
			labels: [],
			sameSupply: [],
			sameSupplyReason: callingMockTakesHoleValueReason,
			sameSupplyBuilderKindFlips: [],
			remedyBuilderKindFlips: [],
			addedSupply: [],
			forwardingOtherValues: [],
			callingMocks: [],
		),
		to: publicMockKnownIssues,
	)

	private static let publicMockParametersSortedByLabelReason = "A public mock's parameters are sorted by label (decision 27), so reversing the labels reorders a `.public` consumer's `mock()` and the parameters it surfaces from its leaves (Intended: CLAUDE.md's \"What may follow names\" allows a label sort of equivalent parameters, so the rename oracle's reordering here is expected, not a defect)"

	private static let calledPublicMockArgumentOrderReason = "a `__safeDI_mock` call's arguments are a label-sorted list the comparator doesn't yet move, so where a consumer calls another module's public mock to honor its builders, the same reorderings read as a change of the mock's code, and the guard enum names that hash the called mock's signature change with it (Intended: an oracle limit; a later pull request teaches the comparator and deletes this)"

	private static let publicMockBuilderOrderReason = "A mock's parameters are sorted by label, and a builder's label begins with its hole type's name, so moving type names across wrapper names moves a consumer's builder among its other parameters (Intended: CLAUDE.md's \"What may follow names\" allows a label sort of equivalent parameters, so the rename oracle's reordering here is expected, not a defect)"

	private static let publicMockFormsNamedApartOrderReason = "A mock names the forms of a label its tree receives in two apart, after their types, and orders them by `Property.precedesInMockOrder` (label, kind, then type), so moving type names across wrapper names reorders a public mock's required parameters (Intended: CLAUDE.md's \"What may follow names\" allows a label sort of equivalent parameters, so the rename oracle's reordering here is expected, not a defect)"

	private static let passedUpBuildersNamedApartReason = "An internal consumer that passes up the places of two public mocks of one hole type names the builders it takes for them apart after each called type, so adding the second call renames the first's builder (Intended: CLAUDE.md's \"What may follow names\" allows a label sort of equivalent parameters, so the rename oracle's reordering here is expected, not a defect)"

	/// How many of the public mock corpus's graphs each shape of `GraphFuzzerPublicMockDraw` lands in, exactly, so a draw
	/// that stops landing, or a change in a shape's share, fails
	/// `publicMockCorpus_drawsEachShapeInThePinnedNumberOfGraphs_whenFixturesAreGeneratedWithoutTheTool`.
	static let publicMockCorpusDrawFeatureCounts: [GraphFuzzerPublicMockDrawFeature: Int] = [
		.allNonPublicConfiguration: 307,
		.allowlistedParameterType: 138,
		.bothConsumerModules: 393,
		.childDefaultNamingOwnStaticMember: 452,
		.closureDefault: 225,
		.consumerHoldsLazilyInstantiatedWrapper: 266,
		.consumerHoldsOmittedValue: 188,
		.consumerInstantiatesLeaf: 671,
		.consumerReachesHoleTypeThroughTwoPublicMocks: 57,
		.consumerReachesHoleTypeUnderTwoLabels: 87,
		.consumerReachesHoleTypeWithFill: 155,
		.consumerReachesHoleTypeWithoutFill: 166,
		.consumerReceivesLazilyInstantiatedWrapper: 133,
		.consumerReceivesLeaf: 537,
		.customMockName: 369,
		.declaringModuleConfigurationFile: 30,
		.erasedConstantLeaf: 119,
		.erasedInstantiatorLeaf: 116,
		.extensionBasedInstantiable: 212,
		.fakeExtensionPackage: 165,
		.fakeMockDefaultedParameter: 344,
		.fakeMockDependencyBoundParameter: 221,
		.fakeTypeInternal: 344,
		.holderlessOmittedValue: 57,
		.holeBeneathInstantiator: 35,
		.holeBeneathLazilyInstantiated: 47,
		.holeBeneathSendableWrapper: 12,
		.holeCallerInOtherPackage: 278,
		.holeCallerInSamePackage: 120,
		.holeDeclaredAsErasedConstant: 77,
		.holeDeclaredAsErasedInstantiator: 73,
		.holeDeclaredAsExistential: 86,
		.holeDeclaredAsInstantiator: 34,
		.holeFakeAlone: 7,
		.holeFakeBesideFill: 12,
		.holeHandWrittenMockBuiltInPublicMock: 113,
		.holeHandWrittenMockTakesNoOverrides: 29,
		.holeHostReceivedByValue: 17,
		.holeHostReceivedThroughInstantiator: 38,
		.holeHostReceivedThroughSendableInstantiator: 21,
		.holeFillClosesLazyCycle: 15,
		.holeFillReadsContextBoundOutsideSendableFunction: 1,
		.holeFillReceivesField: 56,
		.holeFillReceivesNonField: 40,
		.holeFillReceivesFormBoundAgain: 25,
		.holeFillReceivesRootLevelValue: 38,
		.holeFillReceivesRootLevelWrapper: 15,
		.holeForwardsValue: 43,
		.holeInsideLoop: 131,
		.holeLoopDeclaresContextAgain: 74,
		.holeMockIsolatedToMainActor: 93,
		.holeOnPublicMockType: 228,
		.holeRootLevelHoldsValues: 111,
		.holeRootLevelHoldsWrapper: 91,
		.holeRootReceivesLabelInTwoForms: 92,
		.holeScopeHoldsPackageValue: 103,
		.holeScopeHoldsPublicValue: 225,
		.passThroughRingPublicMock: 271,
		.passThroughRingPublicMockLinksArePublicMocks: 71,
		.passThroughRingPublicMockLongRing: 136,
		.passThroughRingPublicMockSelfLoop: 62,
		.passThroughRingPublicMockSeveralCallers: 149,
		.passThroughRingPublicMockValueUndeclared: 66,
		.placeInsidePublicMockFill: 355,
		.placeInsidePublicMockFillFilledByConsumer: 261,
		.placeInsidePublicMockFillHoldsLoopOfBuilders: 125,
		.placeInsidePublicMockFillOnForwardingRoute: 148,
		.placeInsidePublicMockFillPassedUp: 94,
		.placeInsidePublicMockFillReadsForwardedValue: 70,
		.placeInsidePublicMockFillReadsOuterValue: 76,
		.selfBuildingPublicMock: 383,
		.selfBuildingPublicMockFillReadsToken: 84,
		.selfBuildingPublicMockPassedUp: 82,
		.selfBuildingPublicMockPlaceBeneath: 127,
		.selfBuildingPublicMockReceivesBuilder: 200,
		.selfBuildingPublicMockThroughSendableInstantiator: 35,
		.selfBuildingPublicMockThroughStep: 103,
		.retentionPublicMockValueBeforeBuilder: 144,
		.retentionPublicMockValueBeforeBuilderFillReadsValue: 41,
		.retentionPublicMockValueBeforeBuilderLeafThroughInstantiator: 70,
		.sendableHolderOfPublicMockCall: 63,
		.sendableHolderOfPublicMockCallBesideByValueSibling: 49,
		.sendableHolderOfPublicMockCallFillReadsHoldersValue: 26,
		.sendableHolderOfPublicMockCallThroughInstantiator: 37,
		.sharedTypeOfTwoSendableFunctions: 95,
		.sharedTypeOfTwoSendableFunctionsCalledByConsumer: 53,
		.sharedTypeOfTwoSendableFunctionsTakesTwoDefaults: 43,
		.sharedTypeOfTwoSendableFunctionsThroughLazyWrapper: 44,
		.sharedConstructionPublicMock: 270,
		.sharedConstructionPublicMockBeneathCycleEdge: 60,
		.sharedConstructionPublicMockBesideDeclaringModulesOwn: 61,
		.sharedConstructionPublicMockErased: 113,
		.sharedConstructionPublicMockExtensionBased: 112,
		.sharedConstructionPublicMockInDeclaringModule: 73,
		.sharedConstructionPublicMockOneHolder: 49,
		.sharedConstructionPublicMockWithoutMockFirst: 108,
		.keywordLabeledPublicMock: 264,
		.keywordLabeledPublicMockBesideInternalConfiguration: 119,
		.overrideClosureCall: 358,
		.overrideClosureCallCanHand: 211,
		.overrideClosureCallFillReadsCalledMocksOtherPlace: 48,
		.overrideClosureCallFillReadsCalledMocksParameter: 45,
		.overrideClosureCallFillReadsConsumersValue: 34,
		.overrideClosureCallFillReadsValueCalledMockRenames: 41,
		.overrideClosureCallInternalCallerPassesPlaceUp: 82,
		.overrideClosureCallPublicCallerPassesPlaceUp: 81,
		.overrideClosureCallPlaceIsErasedInstantiator: 98,
		.promotedHolePublicMock: 96,
		.promotedHolePublicMockLazily: 83,
		.promotedHolePublicMockSendableLazily: 13,
		.promotedHolePublicMockPassedUp: 18,
		.promotedHolePublicMockPublicConsumer: 40,
		.optionalPlacePublicMock: 178,
		.optionalPlacePublicMockOnLeaf: 81,
		.optionalPlacePublicMockSendably: 30,
		.optionalPlacePublicMockReceived: 94,
		.optionalPlacePublicMockPassedUp: 70,
		.optionalPlacePublicMockPublicConsumer: 48,
		.unbuildableValuePublicMockCall: 198,
		.unbuildableValuePublicMockCallPublicTier: 191,
		.unbuildableValuePublicMockCallTierOmits: 7,
		.outerFulfillerPublicMockCall: 135,
		.holeLabelReceivedByPromotedSibling: 8,
		.holeLabelReceivedByPromotedSiblingHeldInInstantiator: 2,
		.holeLabelReceivedByPromotedSiblingHeldInLazilyInstantiated: 3,
		.holeLabelReceivedByPromotedSiblingEqualsGeneratedName: 2,
		.carrierBeforeSibling: 143,
		.carrierBeforeSiblingBetweenSiblings: 55,
		.carrierBeforeSiblingThroughSameModuleSeam: 76,
		.carrierBeforeSiblingBeneathConfiguredChild: 65,
		.carrierBeforeSiblingBeneathInternallyConfiguredChild: 29,
		.wrapperReadByValuePublicMock: 257,
		.wrapperReadByValuePublicMockMockedTypeReadsValue: 78,
		.wrapperReadByValuePublicMockMockedTypeReadsValueOnlyIfAvailable: 77,
		.wrapperReadByValuePublicMockReaderThroughInstantiator: 129,
		.wrapperReadByValuePublicMockSendably: 49,
		.wrapperReadByValuePublicMockTreeReadsValue: 102,
		.valueFormsBesidePublicMockCall: 324,
		.valueFormsBesidePublicMockCallUnbuildableValue: 158,
		.valueFormsBesidePublicMockCallPublicConsumer: 108,
		.valueFormsBesidePublicMockCallBeneathCycleEdge: 61,
		.valueFormsBesidePublicMockCallCalledTakesOptional: 103,
		.valueFormsBesidePublicMockCallTwoWrapperForms: 29,
		.valueFormsBesidePublicMockCallRenamed: 79,
		.valueFormsBesidePublicMockCallConsumerReceivesValue: 149,
		.valueFormsBesidePublicMockCallEmptyPublicMock: 136,
		.valueFormsBesidePublicMockCallLabelOfAnotherType: 150,
		.valueFormsBesidePublicMockCallCalledTreeReceivesValue: 135,
		.valueFormsBesidePublicMockCallPublicOptionalWrapperBesideOtherType: 53,
		.instantiableParameterType: 235,
		.internalInitializer: 520,
		.lazilyInstantiatedOmittedValueProvider: 58,
		.lazilyReceivedLabelWithOnlyIfAvailableByValueReceive: 227,
		.mainActorChildInitializerSpellsIsolation: 66,
		.mainActorChildIsolatedInitializer: 141,
		.mainActorChildNonisolatedInitializer: 40,
		.mockConditionDiffers: 103,
		.namespaceExtensionPackage: 93,
		.namespaceInMarkerFreeFile: 101,
		.dockPackage: 163,
		.dockInsidePlatformBlock: 172,
		.unreadParameterType: 260,
		.namespaceExtensionPublic: 44,
		.namespaceExtensionUnspelled: 78,
		.narrowerTreeType: 878,
		.nonOptionalDefault: 694,
		.omittedValueProviderAfterLeaf: 101,
		.omittedValueProviderAndLeafReceiveEachOther: 51,
		.omittedValueProviderBeforeLeaf: 100,
		.omittedValueProviderUnderSendableBuilder: 36,
		.onePublicMockType: 369,
		.optionalDefaultOfPackageType: 282,
		.optionalDefaultOfPublicType: 267,
		.optionalDefaultOfUnprovenType: 325,
		.otherPackageConsumerModuleOnly: 301,
		.ownOptionalDefaultOnNonisolatedTypeThatBuilds: 592,
		.seamDependency: 35,
		.seamDependencyChain: 32,
		.packageInitializer: 797,
		.plainTypeOnlyDefaultArgumentsName: 325,
		.plainTypeOnlyPackageInitializersTake: 214,
		.plainTypePublicInitializerTakes: 200,
		.protocolSlotFilledByFake: 686,
		.publicConsumer: 331,
		.publicConsumerLeavesLeafLabelUnprovided: 104,
		.qualifiedAllowlistedParameterType: 93,
		.requiredParameterNarrowerThanPublic: 43,
		.samePackageConsumerModuleOnly: 306,
		.sendableErasedInstantiatorLeaf: 15,
		.sendableWrapperAboveLeaf: 225,
		.spelledChildDefault: 147,
		.spelledClosure: 84,
		.spelledConsumerPasses: 109,
		.spelledExistential: 129,
		.spelledForwarded: 157,
		.spelledGeneric: 145,
		.spelledNested: 128,
		.spelledNonOptionalDefault: 150,
		.spelledOnlyIfAvailableReceive: 159,
		.spelledOptionalClosure: 136,
		.spelledOptionalDefault: 169,
		.spelledPlain: 118,
		.spelledRequiredReceive: 213,
		.spelledSendableClosure: 123,
		.spelledTuple: 120,
		.spelledTypealias: 127,
		.threePublicMockTypes: 332,
		.twoLeavesReceiveUnnameableDependency: 43,
		.twoPublicMockTypes: 299,
		.typeInExtensionOfInstantiable: 219,
		.twinsPublicMock: 130,
		.twinsPublicMockValueFirst: 61,
		.twinsPublicMockWrapperFirst: 69,
		.twinsPublicMockSendableWrapper: 22,
		.twinsPublicMockScreenReceivesOnlyIfAvailable: 33,
		.twinsPublicMockScreenBuildsPanel: 46,
		.twinsPublicMockFirstThroughInstantiator: 59,
		.twinsPublicMockTopOpensSecond: 57,
	]

	/// Seed 2760, whose mock of `S2760_T2` the tool rejected until a mock passed `nil` to a receive only if available that
	/// another receive's form pins (#718): `S2760_T2` instantiates `t3: LazilyInstantiated<S2760_Unbuildable1>`, which its
	/// mock takes as a parameter, and builds `S2760_T1` through a `SendableErasedInstantiator`, and `S2760_T1` receives `t3`
	/// by value, so the mock reads the lazy value inside the `@Sendable` function, which does not compile.
	private static let mockParameterAndFieldOrderReason = "A mock's parameters and fields are sorted by label, so a renaming that reorders labels reorders them (Intended: CLAUDE.md's \"What may follow names\" allows a label sort of equivalent parameters, so the rename oracle's reordering here is expected, not a defect)"

	private static let lazyCycleConfigurationFieldReason = "Which back-edge of a lazy cycle loses its override follows the order of type names, so one field of a configuration struct, with the reads of it, is present under one naming and absent under another"

	private static let mockParameterAndFieldOrderAndLazyCycleConfigurationFieldReason = "\(mockParameterAndFieldOrderReason), and which back-edge of a lazy cycle loses its override follows the order of type names, so one field of a configuration struct is present under one naming and absent under another"

	// The remedy oracle's shapes: advice an error states that does not fix it. Each names its minimal graph, a test in
	// `SafeDIToolGraphFuzzerRemedyTests` that expects the advice to work as a known issue.
	static let remedyCapturedInSendableBuilderReason = "An error at a receive inside a `@Sendable` builder advises receiving, or declaring, a property that is not `Sendable`, or relabeling the declaration that hides one, which then cannot be received there (remedyRuns_leaveNoErrorAtTheReceive_whenTheSuggestedOnlyIfAvailableReceiveIsInsideASendableBuilder: Root builds `t1Builder: SendableInstantiator<T1>` and `t2Builder: Instantiator<T2>`, and T1 requires `t2Builder: Instantiator<T2>?`, which the error says to receive only if available)"

	static let remedyHiddenByCloserDeclarationReason = "An error advises receiving a property only if available, or a suggested property, beneath a type whose mock is generated and that declares the label with another type, so the mock rejects the receive as hidden (remedyRuns_leaveNoErrorAtTheReceive_whenAMockedTypeBetweenDeclaresItsLabelWithAnotherType: T3, mocked, declares `t4: T1` and builds T5, which Root builds too and which requires `t4: T0?`, and the error says to declare `t4: T0` on Root and receive it only if available)"

	static let remedySuggestionClosesCycleReason = "An error suggests receiving a property whose receive closes a dependency cycle (remedyRuns_leaveNoErrorAtTheReceive_whenTheSuggestedPropertyIsOfTheMockedReceiversOwnType: T1, mocked, requires `t0: T1` beneath T2, which forwards `t0: T1?` and builds T1, and the error suggests `t0: T1?`, which the mock of T1 receives while building T1)"

	static let remedySuggestionsAlternateReason = "Each error reports one path to a receiver, so receiving the property one path suggests leaves an error on another path, which suggests the first label again (remedyRuns_leaveNoErrorAtTheReceive_whenTwoPathsToTheReceiverDeclareTheReceivedTypeUnderOtherLabels: T1 declares `t4: T4` and T2 declares `lazyT4: T4`, and each builds T3, which requires `t4: T4`)"

	static let remedyDeclarationClosesCycleThroughRootReason = "An error advises declaring a property on a root whose own properties the declared type's tree receives and that require the declaration, so the declaration closes a dependency cycle there (remedyRuns_leaveNoErrorAtTheReceive_whenTheDeclaredTypesTreeReceivesARootPropertyThatRequiresTheDeclaration: Root builds `t2: T2`, which requires `t0Builder: Instantiator<T0>`, and T0 receives `t2`)"
	static let compileTimeAssertionsDifferBetweenIntegrationsReason = "The two multi-module integrations emit other compile-time assertions for a module whose declarations sit inside `#if` blocks, in a build that reports its conditions (the graphs `addingGuardedMockParameterShapes` draws, the first the fuzzer runs with conditions): a module that generates nothing else gets its assertions from the module-info flow and no generate run from the SwiftPM plugin flow (seed 4880: Alpha holds `Guarded` alone, and only the module-info flow emits `#if !(!FUZZ_GUARD)` `#error`), and a condition two blocks of one declaration test is asserted twice by the plugin flow and once by the module-info flow (seed 2915: `FUZZ_OTHER`). Left as it is: the flows differ in assertions only, never in code that does not compile or in a value; the first loses a check only in a module that generates nothing depending on it, and the second states one check twice. Revisit if an adopter reports a condition SwiftPM missed"

	static let remedyHidingDeclarationMasksMockTreeReceiveReason = "In a mock whose tree a cycle builds again, the error for a receive that a declaration of its label hides names a declaration that a type above the receive also receives, so relabeling it leaves that type’s receive of the label, which the mock’s tree then reports as hiding the receive (\"Receive … under different labels\"), an error the first one masked (remedyRuns_relabelTheHidingDeclarationAndLeaveNoErrorAtTheReceive_whenAMockWhoseTreeACycleBuildsAgainReceivesTheLabelInTheHidingForm: S1_T1, which generates a mock, declares `t3: S1_T4` and builds S1_T2 through an instantiator, which generates a mock, receives `t3: S1_T4` and builds S1_T0, which receives `t3: S1_T3` and builds S1_T1 again; once S1_T1’s declaration is relabeled, both mocks report S1_T0’s receive hidden by S1_T2’s). The advice fixes the error it states; the error it uncovers is another one, which a root reports only once its first is gone"
	static let remedySeamFillInstantiatedOutsideNotSendableReason = "A fill's error for a value inside a `@Sendable` function advises instantiating it outside the seam as declared, a wrapper that is not `Sendable`, which the fill, inside that function, cannot capture from the builder's caller (a neighbour of adopter shape W8; seed 1401; remedyRuns_leaveNoErrorAtTheReceive_whenTheValueInstantiatedOutsideTheSeamIsALazyWrapperTheSendableFillCannotCapture: S1_Outer declares `logger: LazilyInstantiated<S1_Logger>` and calls S1_Inner, which builds the place in a `SendableInstantiator`, and the error says to instantiate `logger` outside S1_Outer). Its fix names the `Sendable` wrapper in the advice, `SendableLazilyInstantiated<S1_Logger>`"
	static let remedyWrapperHiddenOnSecondLapReason = "The error for a lazy wrapper read beneath a `SendableInstantiator` advises declaring it, on the seam and on the reader, as a `SendableLazilyInstantiated`; where the loop beneath the seam declares the label again as a plain wrapper, the reader’s second lap then finds that declaration in the other form (seed 1509: S1509_CycleSeam declares `cycle6Tag`, S1509_CycleB declares it again and builds S1509_CycleA again, whose S1509_Cycle5Side reads it). 2.4.6 rejects the graph too. The advice fixes the error it states, and the second error names the declaration that is left. Its fix names both declarations in the advice"
	static let seamLoopLabelInTwoFormsReason = "A seam whose tree holds a loop of builders that declares a label again, read in the loop both lazily and by value, is rejected (\"which one value cannot carry together\"), as 2.4.6 rejects it, where the same graph without a seam builds: a module without seams passes each reader the form it reads, and a seam’s own tree is still laid out from its root’s tree. Gone once a seam’s tree is laid out as a root’s is without one"
	static let remedySeamFillCycleReceiveNotSendableReason = "A fill's error for a value a cycle in the seam's tree declares again advises receiving it on the type the cycle builds again, which a `@Sendable` function builds, as the wrapper the cycle declares, which is not `Sendable`, so that type cannot receive it there (seed 1916; remedyRuns_leaveNoErrorAtTheReceive_whenTheTypeTheCycleBuildsAgainIsInsideASendableFunctionAndTheValueIsNotSendable: S1_Home declares `cache: Instantiator<S1_Cache>` and builds S1_Screen in a `SendableInstantiator`, S1_Screen builds S1_Step in another, and S1_Step declares `cache` again and builds S1_Screen again, and the error says to declare `@Received(onlyIfAvailable: true) let cache: Instantiator<S1_Cache>?` on S1_Screen). Its fix names the `Sendable` wrapper in the advice, `SendableInstantiator<S1_Cache>`"
	static let remedySeamFillBuilderPassedOnReason = "A fill's error for a value a type receives beneath a builder that a type in the seam's tree passes on from its own caller advises receiving the value on the seam, or instantiating it outside the seam, which leaves that builder passed on, so the error stays (\"passes the builder … on from its own caller\", or, where the builder is `@Sendable`, \"would get another value\"; seed 614: `S614_HoleRelay` passes the builder for `S614_HoleStageOwner`’s `holeService` on from its own caller, and the error at `S614_HoleImpl` says to declare `@Received let holeLogger: S614_HoleLogger` on `S614_HoleSeam`)"
	static let remedyRelabelLeavesSeamLabelInTwoFormsReason = "An error at a receive that a declaration of its label hides advises relabeling the hiding declaration, which leaves a seam's tree receiving the label in two forms, which a seam rejects (\"Receive `t0Builder` the same way in every type of the tree\"; seed 1935: relabeling `t0Builder: SendableInstantiator<S1935_T0>` on `S1935_T2` leaves `S1935_T1` receiving `t0Builder: Instantiator<S1935_T0>?` and `S1935_T4` receiving `t0Builder: Instantiator<S1935_T0>`)"
	static let remedySeamProvidingWrapperUndeclaredReason = "A seam's error for one label its tree receives in two forms advises declaring on the seam the wrapper that provides the others, which no type that builds the seam declares, so the seam's receive is then unfulfilled, or a dependency cycle through the wrapper's type (seed 871: `FormsUser` -> `FormsScreen` -> `FormsUser`; remedyRuns_leaveNoErrorAtTheSeam_whenTheProvidingFormIsAWrapperTheSeamsCallerDoesNotDeclare: Root declares `user: S1_User` and builds S1_Seam, which receives `user: LazilyInstantiated<S1_User>?` only if available and builds S1_Child, which requires `user: S1_User`, and the error says to declare `@Received let user: LazilyInstantiated<S1_User>` on S1_Seam). Plan row I8 owns the fix"
	static let valueOracleSendableTreeReceivingInstantiatorReason = "A value-oracle fixture limit: a root's mock accepts a `SendableInstantiator` tree that receives a non-`Sendable` `Instantiator` from outside, which production rejects under any host, so the fixture that calls the mock beside production is rejected (Intended: an oracle limit, not a SafeDI defect; seed 2764: `S2764_Root1` builds `t3Builder: SendableInstantiator<S2764_T1>`, and `S2764_T1` receives `t2Builder: Instantiator<S2764_T2>`, which cannot be received inside a `@Sendable` function)"
	static let loopLazyWrapperCapturedByASendableBuilderReason = "A `Sendable` builder in a loop captures a `LazilyInstantiated` declared above it (Intended: SafeDI leaves this to the compiler, which reports the capture; accepted only while the last stable release refuses the graph for the same value, 2.4.6 with an error of its own, which release acceptance checks: `GraphFuzzerRefusedLazyCapture`)"
	static let remedySendableWrapperNamesOneDeclarationReason = "An error at a receive inside a `@Sendable` function advises declaring the captured property as its `Sendable` wrapper on the one root its chain starts at, and at the receive, where another root declares the property, or another type receives it, as the wrapper that is not `Sendable`: the receive is then unfulfilled beneath the other root, or hidden beneath the other receiver (remedyRuns_leaveNoErrorAtTheReceive_whenAnotherRootDeclaresThePropertyTheSendableBuilderCannotCapture: Root0 builds T1 through `SendableInstantiator<T1>` and Root1 as a constant, each declares `t2Builder: Instantiator<T2>`, and T1 receives it). Naming every declaration whose `@Sendable` chain reaches the receive leaves out, in the base corpus's seeds 1436 and 4829, a root that reaches it on a chain that is not `@Sendable`, or the mock of a type that receives it"

	/// Seeds in `0..<corpusSeedCount` whose graphs fail today, grouped by shape. Every fix first adds a graph of
	/// its shape, reduced, as a hand-written regression test; removing the seeds is the last step of the fix.
	static let knownIssues = addingLaidOutMockShapes(to: addingReportedIssueShapes(to: knownIssuesBesideReportedIssueShapes))

	/// Why a laid-out mock's code changes under a renaming beyond its configuration's fields: which back-edge of a lazy
	/// cycle `computeCycleEdges` keeps follows the order of type names. Under one naming the mock leaves a place out that the
	/// other walks (2553, 2669, 3577), or a function is reached only through the nearest place of its type within a function
	/// entered only with new configurations, so it reads no override that the other naming reads (the others). The
	/// executed values of both namings are equal, as the value oracle shows when it runs each naming of these seeds'
	/// value-oracle fixtures with every mock root laid out.
	static let cycleEdgeChosenByNameReason = "With every mock root laid out from node records, the cycle edge chosen by name changes which places a laid-out mock leaves out, or which of its functions read an override, so its code differs beyond its configuration's fields, while the values both namings build are equal"

	/// The base corpus's seeds whose laid-out mocks show `cycleEdgeChosenByNameReason`, observed in the long run with every
	/// mock root laid out. Most are listed under another shape too, which the run without layout shows alone. 107 and 2974 follow the name in the last two releases too: the released 2.4.5 and 2.4.6 tools change these graphs' mocks under the same
	/// renamings, byte for byte alike, gaining and losing the same override fields (lead, 2026-12-04); 2.4.5 changes 35's and 265's mocks under the
	/// reversal of their type names too, and both namings build 2.4.5's values (lead, 2026-12-09). The change that stops
	/// choosing a cycle edge by name deletes this list.
	static let cycleEdgeChosenByNameSeeds: [UInt64] = [
		24, 35, 107, 168, 204, 265, 993, 1_677, 1_970, 2_553, 2_669, 2_974, 3_049, 3_577, 3_579, 3_805, 3_894, 4_206, 4_786,
	]

	/// Why a laid-out mock's configuration file changes under a renaming beyond its fields, in the seeds listed by seed
	/// alone (lead, 2026-12-01): the cycle edge chosen by name also moves what the module's configuration file declares.
	static let cycleEdgeChosenByNameConfigurationCodeReason = "With every mock root laid out from node records, the cycle edge chosen by name also changes the code of the mock configuration file, while the values both namings build are equal"

	/// The seeds listed one by one beside `cycleEdgeChosenByNameReason` (lead, 2026-12-01), each where the value oracle,
	/// run in every naming with every switch on, finds the values equal, and each kept under seed 114's debt for 2.4.7 or
	/// later; never a rule for any other seed. The base corpus's 204 is in `cycleEdgeChosenByNameSeeds`, and 2669 and 4206
	/// also change the configuration file's code (these two).
	static let cycleEdgeChosenByNameConfigurationCodeSeeds: [UInt64] = [2_669, 4_206]

	/// Why a seam corpus graph's hole build creates a hole's fill, or a value beside it, at another point than its visible
	/// build and its inline build: a seam's body builds a hole's fill once every value the hole's builder is handed exists, after its later
	/// siblings (gap A4), in shapes `DifferentialValueHoleFills` does not leave out of the comparison. 2.4.5 generates the
	/// same code for these graphs' hole builds.
	static let seamHoleFillCreationOrderReason = "A seam’s body builds a hole’s fill after its later siblings, once every value the hole’s builder is handed exists, as 2.4.5 does, so the hole build creates values in another order than its visible build and its inline build"

	/// The seam corpus's seeds that show `seamHoleFillCreationOrderReason`, from the corpus of the seam line's freeze head.
	static let seamHoleFillCreationOrderSeeds: [UInt64] = [627, 1_163, 1_320]

	/// Why a seam corpus graph's seam build creates a value at another point than its inline build: the seam's call reads
	/// the instance of a lazily built value the seam is handed, so the seam build creates it at the call, where the inline
	/// build creates it where it is first read (gap A5). 2.4.5 generates the same code for these graphs' seam builds.
	static let seamLazyInstanceAtCallCreationOrderReason = "A seam’s call reads the instance of a lazily built value it is handed, as 2.4.5 does, so the seam build creates that value at the call, where the inline build creates it where it is first read"

	/// The seam corpus's seeds that show `seamLazyInstanceAtCallCreationOrderReason`, from the corpus of the seam line's
	/// freeze head.
	static let seamLazyInstanceAtCallCreationOrderSeeds: [UInt64] = [958, 1_453]

	/// `issues` with the seam corpus's creation-order shapes added, each documenting only differences of creation order,
	/// combined with its seeds' other shapes.
	private static func addingSeamCreationOrderShapes(to issues: [GraphFuzzerKnownIssue]) -> [GraphFuzzerKnownIssue] {
		GraphFuzzerKnownIssue.adding(
			.seamBuildsOtherValuesThanInline(containing: "at creation order"),
			reason: seamLazyInstanceAtCallCreationOrderReason,
			seeds: seamLazyInstanceAtCallCreationOrderSeeds,
			to: GraphFuzzerKnownIssue.adding([.holeBuildsOtherValuesThanVisibleBuild(containing: "at creation order"), .seamBuildsOtherValuesThanInline(containing: "at creation order")], reason: seamHoleFillCreationOrderReason, seeds: seamHoleFillCreationOrderSeeds, to: issues),
		)
	}

	/// `issues` with `cycleEdgeChosenByNameReason`'s shape, combined with its seeds' other shapes, where the run lays out
	/// every mock root (`NodeRecordsChecks.laysOutMockRoots`: the tool edited to, as the mock on/off gate builds it, or
	/// `SAFEDI_NODE_RECORDS_LAY_OUT_MOCKS=1`; or `Old412GraphFuzzerLongRunConfiguration.laysOutMockRoots`); `issues` unchanged
	/// otherwise.
	private static func addingLaidOutMockShapes(to issues: [GraphFuzzerKnownIssue]) -> [GraphFuzzerKnownIssue] {
		let issues = addingLaidOutMockShapes(seeds: cycleEdgeChosenByNameSeeds, to: issues)
		guard NodeRecordsChecks.laysOutMockRoots || Old412GraphFuzzerLongRunConfiguration.laysOutMockRoots else { return issues }
		let withConfigurationCode = GraphFuzzerKnownIssue.adding(.renamedGraphDiffers(.mockConfigurationCode), reason: cycleEdgeChosenByNameConfigurationCodeReason, seeds: cycleEdgeChosenByNameConfigurationCodeSeeds, to: issues)
		return removingConfigurationFieldPresence(fromSeeds: cycleEdgeChosenByNameConfigurationCodeSeeds, of: withConfigurationCode)
	}

	/// `issues` with `.renamedGraphDiffers(.mockConfigurationFieldPresence)` taken from the entries of `seeds`, each such
	/// seed moved to an entry of its own without it: laid out, the seeds listed one by one beside the cycle edge chosen by
	/// name show the configuration file's code changing in its place, and no field present under one naming only.
	private static func removingConfigurationFieldPresence(fromSeeds seeds: [UInt64], of issues: [GraphFuzzerKnownIssue]) -> [GraphFuzzerKnownIssue] {
		let fieldPresence = GraphFuzzerKnownIssue.Signature.renamedGraphDiffers(.mockConfigurationFieldPresence)
		let movedSeeds = Set(seeds)
		var result = [GraphFuzzerKnownIssue]()
		for issue in issues {
			guard issue.signatures.contains(fieldPresence), issue.seeds.contains(where: movedSeeds.contains) else {
				result.append(issue)
				continue
			}
			let otherSeeds = issue.seeds.filter { !movedSeeds.contains($0) }
			if !otherSeeds.isEmpty {
				result.append(GraphFuzzerKnownIssue(reason: issue.reason, signatures: issue.signatures, seeds: otherSeeds))
			}
			result.append(GraphFuzzerKnownIssue(reason: issue.reason, signatures: issue.signatures.filter { $0 != fieldPresence }, seeds: issue.seeds.filter(movedSeeds.contains)))
		}
		return result
	}

	/// `issues` with `cycleEdgeChosenByNameReason`'s shape added for `seeds`, where the run lays out every mock root.
	private static func addingLaidOutMockShapes(seeds: [UInt64], to issues: [GraphFuzzerKnownIssue]) -> [GraphFuzzerKnownIssue] {
		// The lists are `static let`s, read once, maybe before the long run binds its switch, so the switch is read here too.
		guard NodeRecordsChecks.laysOutMockRoots || Old412GraphFuzzerLongRunConfiguration.laysOutMockRoots else { return issues }
		return GraphFuzzerKnownIssue.adding(.renamedGraphDiffers(.mockCode), reason: cycleEdgeChosenByNameReason, seeds: seeds, to: issues)
	}

	/// Why a graph that draws `GraphFuzzerGenerator.addingRepeatedAncestorShapes`'s roll changes under a renaming: the
	/// roll's `RepeatScreen` and `RepeatFlow` are a two-type lazy cycle, which shows `lazyCycleConfigurationFieldReason`.
	static let repeatedAncestorLazyCycleReason = "#720's roll closes a two-type lazy cycle, `RepeatScreen` building `RepeatFlow`, which builds `RepeatScreen` through an instantiator, and which back-edge of a lazy cycle loses its override follows the order of type names, so one field of a configuration struct, with the reads of it, is present under one naming and absent under another"

	/// The seeds of the base corpus whose graphs draw the roll of #720's shape and whose lazy cycle loses another field
	/// of its configuration under a renaming, but for those already listed under that shape, copied from a run of the
	/// rolls' seeds.
	static let repeatedAncestorLazyCycleSeeds: [UInt64] = [
		16, 24, 249, 279, 355, 579, 609, 850, 1_014, 1_093, 1_121, 1_175, 1_391, 1_513, 1_538, 1_572, 1_661, 1_677,
		1_759, 2_096, 2_147, 2_298, 2_330, 2_620, 2_634, 2_645, 2_665, 2_901, 3_049, 3_080, 3_393, 3_452, 3_909, 3_964,
		4_123,
	]

	/// Why a graph that draws `GraphFuzzerGenerator.addingReceiveThroughCycleWalkedEarlier`'s screens changes under a
	/// renaming: the screens open one another through instantiators, lazy cycles, which show `lazyCycleConfigurationFieldReason`.
	static let receiveThroughCycleWalkedEarlierLazyCycleReason = "The screens of the roll of a receive through a cycle walked earlier open one another through instantiators, and which back-edge of a lazy cycle loses its override follows the order of type names, so one field of a configuration struct, with the reads of it, is present under one naming and absent under another"

	/// The seeds of the base corpus whose graphs draw the screens of `addingReceiveThroughCycleWalkedEarlier` and whose lazy
	/// cycles lose another field of their configuration under a renaming, copied from a run of the roll's seeds.
	static let receiveThroughCycleWalkedEarlierLazyCycleSeeds: [UInt64] = [
		95, 121, 243, 259, 346, 413, 490, 497, 507, 512, 528, 653, 724, 744, 939, 966, 1_005, 1_043, 1_073, 1_293, 1_295,
		1_533, 1_547, 1_570, 1_585, 1_617, 1_627, 1_648, 1_827, 1_860, 2_034, 2_067, 2_093, 2_153, 2_176, 2_371, 2_394,
		2_452, 2_496, 2_564, 2_616, 2_679, 2_727, 2_729, 2_839, 2_860, 2_890, 2_931, 2_967, 2_985, 3_035, 3_040, 3_079,
		3_284, 3_484, 3_502, 3_524, 3_580, 3_714, 3_718, 3_815, 3_924, 3_956, 4_033, 4_051, 4_088, 4_219, 4_273, 4_277,
		4_297, 4_322, 4_439, 4_623, 4_695,
	]

	/// `issues` with the shapes of the reported issues the base corpus's rolls draw, each combined with a seed's other
	/// shapes in an entry of its own, since a seed is listed once. Only the base corpus draws these rolls, so the seam
	/// corpus inherits `knownIssuesBesideReportedIssueShapes`.
	private static func addingReportedIssueShapes(to issues: [GraphFuzzerKnownIssue]) -> [GraphFuzzerKnownIssue] {
		GraphFuzzerKnownIssue.adding(
			.renamedGraphDiffers(.mockConfigurationFieldPresence),
			reason: receiveThroughCycleWalkedEarlierLazyCycleReason,
			seeds: receiveThroughCycleWalkedEarlierLazyCycleSeeds,
			to: GraphFuzzerKnownIssue.adding(.renamedGraphDiffers(.mockConfigurationFieldPresence), reason: repeatedAncestorLazyCycleReason, seeds: repeatedAncestorLazyCycleSeeds, to: issues),
		)
	}

	/// `knownIssues` but for the shapes of the reported issues only the base corpus draws (`addingReportedIssueShapes`).
	static let knownIssuesBesideReportedIssueShapes: [GraphFuzzerKnownIssue] = [
		GraphFuzzerKnownIssue(
			reason: mockParameterAndFieldOrderReason,
			signatures: [.renamedGraphDiffers(.mockParameterAndFieldOrder)],
			seeds: [
				6, 7, 14, 27, 36, 45, 51, 55, 64, 157, 188, 209, 272, 281, 300, 342, 371, 380, 381, 434, 455, 476, 541,
				548, 577, 593, 624, 634, 657, 695, 774, 801, 808, 840, 848, 903, 1_024, 1_042, 1_073, 1_081, 1_140,
				1_163, 1_185, 1_216, 1_217, 1_300, 1_301, 1_335, 1_369, 1_432, 1_434, 1_442, 1_483, 1_521, 1_563, 1_572,
				1_646, 1_659, 1_664, 1_675, 1_742, 1_795, 1_805, 1_816, 1_817, 1_853, 1_867, 1_959, 2_051, 2_057, 2_083,
				2_149, 2_296, 2_337, 2_484, 2_532, 2_594, 2_626, 2_707, 2_790, 2_791, 2_836, 2_841, 2_863, 2_916, 2_935,
				2_949, 3_013, 3_040, 3_160, 3_352, 3_470, 3_491, 3_513, 3_527, 3_534, 3_537, 3_547, 3_589, 3_600, 3_613,
				3_623, 3_661, 3_674, 3_704, 3_822, 3_843, 3_908, 3_922, 3_940, 3_943, 3_987, 3_994, 4_015, 4_025, 4_090,
				4_103, 4_191, 4_192, 4_278, 4_430, 4_541, 4_607, 4_613, 4_634, 4_664, 4_712, 4_729, 4_834, 4_857, 4_865,
				4_891, 4_947, 4_955, 4_983,
			],
		),
		GraphFuzzerKnownIssue(
			reason: lazyCycleConfigurationFieldReason,
			signatures: [.renamedGraphDiffers(.mockConfigurationFieldPresence)],
			seeds: [
				3, 35, 107, 114, 116, 131, 168, 204, 223, 241, 264, 265, 311, 323, 338, 364, 383, 390, 431, 448, 450, 473,
				508, 515, 525, 527, 545, 567, 595, 617, 628, 630, 644, 680, 714, 728, 732, 735, 742, 749, 751, 768, 785,
				786, 836, 847, 886, 912, 940, 948, 953, 975, 987, 991, 993, 1_004, 1_029, 1_044, 1_051, 1_061, 1_064,
				1_072, 1_075, 1_084, 1_092, 1_139, 1_145, 1_147, 1_149, 1_172, 1_236, 1_244, 1_322, 1_329, 1_352, 1_362,
				1_372, 1_433, 1_441, 1_447, 1_453, 1_464, 1_492, 1_504, 1_524, 1_531, 1_559, 1_567, 1_580, 1_602, 1_633,
				1_708, 1_758, 1_781, 1_784, 1_804, 1_857, 1_896, 1_926, 1_938, 1_972, 2_009, 2_013, 2_017, 2_084, 2_123,
				2_152, 2_165, 2_234, 2_249, 2_270, 2_277, 2_282, 2_287, 2_316, 2_325, 2_335, 2_348, 2_389, 2_403, 2_430,
				2_432, 2_437, 2_444, 2_456, 2_529, 2_555, 2_577, 2_630, 2_633, 2_637, 2_669, 2_682, 2_732, 2_808, 2_835,
				2_845, 2_874, 2_914, 2_972, 3_004, 3_064, 3_074, 3_075, 3_091, 3_134, 3_180, 3_183, 3_196, 3_215, 3_221,
				3_232, 3_241, 3_250, 3_252, 3_298, 3_306, 3_329, 3_344, 3_345, 3_359, 3_361, 3_430, 3_504, 3_506, 3_522,
				3_526, 3_533, 3_541, 3_567, 3_577, 3_579, 3_582, 3_584, 3_588, 3_594, 3_596, 3_602, 3_648, 3_699, 3_707,
				3_715, 3_723, 3_741, 3_750, 3_775, 3_776, 3_805, 3_820, 3_823, 3_826, 3_832, 3_850, 3_858, 3_879, 3_885,
				3_894, 3_915, 4_044, 4_068, 4_102, 4_107, 4_110, 4_117, 4_122, 4_125, 4_156, 4_177, 4_206, 4_213, 4_215,
				4_217, 4_227, 4_254, 4_260, 4_266, 4_281, 4_304, 4_344, 4_358, 4_371, 4_396, 4_404, 4_420, 4_428, 4_515,
				4_534, 4_545, 4_549, 4_567, 4_603, 4_619, 4_637, 4_640, 4_642, 4_666, 4_684, 4_699, 4_707, 4_716, 4_717,
				4_775, 4_776, 4_781, 4_783, 4_786, 4_795, 4_859, 4_904, 4_918, 4_921, 4_922, 4_944, 4_963, 4_964, 4_996,
			],
		),
		// A graph that shows both reasons, under one renaming or across them, is documented only by the shape that names both.
		GraphFuzzerKnownIssue(
			reason: mockParameterAndFieldOrderAndLazyCycleConfigurationFieldReason,
			signatures: [.renamedGraphDiffers(.mockParameterAndFieldOrder), .renamedGraphDiffers(.mockConfigurationFieldPresence)],
			seeds: [
				21, 77, 461, 632, 772, 869, 1_035, 1_366, 1_496, 1_525, 1_970, 2_211, 2_518, 2_553, 2_667, 2_704, 2_741,
				2_902, 2_974, 3_023, 3_225, 3_439, 3_609, 4_496,
			],
		),
		GraphFuzzerKnownIssue(
			reason: "Intended: a root's mock rejects a tree that repeats a label along a branch, a receive, only if available, of a label a closer declaration holds with another type, which production accepts for the same tree",
			signatures: [.valueOracleFixtureRejected(containing: "is hidden in chain")],
			seeds: [
				47, 207, 451, 471, 598, 685, 939, 1_028, 1_116, 1_323, 1_374, 1_499, 1_614, 1_687, 1_793, 2_147, 2_775,
				3_089, 3_208, 3_698, 3_813, 4_079, 4_311, 4_388, 4_790,
			],
		),
		// A known rejection masks no later failure, so a graph that also changes under a renaming documents both.
		GraphFuzzerKnownIssue(
			reason: "Intended: a root's mock rejects a tree that repeats a label along a branch, a receive, only if available, of a label a closer declaration holds with another type, which production accepts for the same tree, in a graph whose mock's parameters and fields also reorder under a renaming",
			signatures: [.valueOracleFixtureRejected(containing: "is hidden in chain"), .renamedGraphDiffers(.mockParameterAndFieldOrder)],
			seeds: [309, 1_561, 1_864, 3_132, 3_141, 3_692],
		),
		GraphFuzzerKnownIssue(
			reason: "Intended: a root's mock rejects a tree that repeats a label along a branch, a receive, only if available, of a label a closer declaration holds with another type, which production accepts for the same tree, in a graph whose lazy cycle also drops another configuration field under a renaming",
			signatures: [.valueOracleFixtureRejected(containing: "is hidden in chain"), .renamedGraphDiffers(.mockConfigurationFieldPresence)],
			seeds: [2_201, 3_247],
		),
		GraphFuzzerKnownIssue(
			reason: remedyCapturedInSendableBuilderReason,
			signatures: [
				.remedyLeavesErrorAtSite(.instantiateOnRoot, containing: "cannot be received inside a `@Sendable` function"),
				.remedyLeavesErrorAtSite(.instantiateOnRootAndReceiveOnlyIfAvailable, containing: "cannot be received inside a `@Sendable` function"),
				.remedyLeavesErrorAtSite(.receiveOnlyIfAvailable, containing: "cannot be received inside a `@Sendable` function"),
				.remedyLeavesErrorAtSite(.receiveOptionallyIfAvailable, containing: "cannot be received inside a `@Sendable` function"),
				.remedyLeavesErrorAtSite(.receiveSuggestedProperty, containing: "cannot be received inside a `@Sendable` function"),
				.remedyLeavesErrorAtSite(.relabelHidingDeclaration, containing: "cannot be received inside a `@Sendable` function"),
			],
			seeds: [
				167, 456, 1_724, 1_935, 2_715, 3_145, 3_240, 4_345,
			],
		),
		GraphFuzzerKnownIssue(
			reason: remedyHiddenByCloserDeclarationReason,
			signatures: [
				.remedyLeavesErrorAtSite(.instantiateOnRootAndReceiveOnlyIfAvailable, containing: "is hidden in chain"),
				.remedyLeavesErrorAtSite(.receiveOnlyIfAvailable, containing: "is hidden in chain"),
				.remedyLeavesErrorAtSite(.receiveOptionallyIfAvailable, containing: "is hidden in chain"),
				.remedyLeavesErrorAtSite(.receiveSuggestedProperty, containing: "is hidden in chain"),
			],
			seeds: [
				492, 1_832, 2_322, 2_500, 2_663, 2_982, 3_529, 3_778, 3_799, 4_142, 4_441, 4_940,
			],
		),
		GraphFuzzerKnownIssue(
			reason: remedyHidingDeclarationMasksMockTreeReceiveReason,
			signatures: [.remedyLeavesErrorAtSite(.relabelHidingDeclaration, containing: "is hidden in chain")],
			seeds: [1_898],
		),
		GraphFuzzerKnownIssue(
			reason: remedySuggestionClosesCycleReason,
			signatures: [.remedyLeavesErrorAtSite(.receiveSuggestedProperty, containing: "Dependency cycle: ")],
			seeds: [1_132, 2_059, 2_560, 3_995, 4_333],
		),
		GraphFuzzerKnownIssue(
			reason: remedySuggestionsAlternateReason,
			signatures: [.remedyLeavesErrorAtSite(.receiveSuggestedProperty, containing: "Did you mean `")],
			seeds: [495, 2_272],
		),
		GraphFuzzerKnownIssue(
			reason: remedyDeclarationClosesCycleThroughRootReason,
			signatures: [.remedyLeavesErrorAtSite(.instantiateOnRoot, containing: "Dependency cycle: ")],
			seeds: [4_864],
		),
		GraphFuzzerKnownIssue(
			reason: remedySendableWrapperNamesOneDeclarationReason,
			signatures: [
				.remedyLeavesErrorAtSite(.declareAsSendableWrapper, containing: "` is not @Instantiated or @Forwarded in chain: "),
				.remedyLeavesErrorAtSite(.declareAsSendableWrapper, containing: "is hidden in chain"),
			],
			seeds: [1_436, 4_829],
		),
		GraphFuzzerKnownIssue(
			reason: valueOracleSendableTreeReceivingInstantiatorReason,
			signatures: [.valueOracleFixtureRejected(containing: "cannot be received inside a `@Sendable` function")],
			seeds: [2_764, 3_405],
		),
		GraphFuzzerKnownIssue(
			reason: loopLazyWrapperCapturedByASendableBuilderReason,
			signatures: GraphFuzzerRefusedLazyCapture.baseCorpusCaptures.map { .compilerError(containing: $0.compilerErrorText) },
			seeds: GraphFuzzerRefusedLazyCapture.baseCorpusCaptures.map(\.seed),
		),
		GraphFuzzerKnownIssue(
			reason: compileTimeAssertionsDifferBetweenIntegrationsReason,
			signatures: [.integrationsDiffer(containing: "<compile-time assertions>")],
			seeds: [1_049, 2_787, 3_019, 4_622, 4_839],
		),
	]

	/// Known issues for the tests of `GraphFuzzerFinding`, which must not depend on what `knownIssues` lists today.
	private static let valueOracleRejectionKnownIssue = GraphFuzzerKnownIssue(
		reason: "A root's mock rejects a receive of a hidden label",
		signatures: [.valueOracleFixtureRejected(containing: "is hidden in chain")],
		seeds: [47],
	)
	private static let hiddenInChainError = "/F/S47_T1.swift:7:2: error: @Received property `t1: S47_T3?` is hidden in chain: S47_Root0 -> S47_T0 -> S47_T1. `S47_T0` declares `t1: S47_T1` with the same label, so the types below `S47_T0` receive `t1: S47_T1` instead. Give `t1: S47_T1` on `S47_T0` a different label to fix."

	/// The failure of a value-oracle fixture the tool rejects with `errorLines`, each followed by a note, as the tool
	/// reports a hidden label.
	private static func valueOracleRejection(errorLines: [String]) -> GraphFuzzerFailure {
		let diagnostics = errorLines.map { "\($0)\n/F/S47_T0.swift:8:2: note: `t1: S47_T1` is declared here" }
		return GraphFuzzerFailure(
			seed: 47,
			kind: .valueOracleFixtureRejected,
			details: (diagnostics + ["The value-oracle fixture:", "…"]).joined(separator: "\n"),
			rejectionErrorLines: errorLines,
		)
	}

	/// A known issue that documents a difference of `comparison` whose description contains `documentedDifference`'s
	/// last line, and no other.
	private static func valueDivergenceKnownIssue(of comparison: Old412ValueComparisonUnderTest) -> GraphFuzzerKnownIssue {
		GraphFuzzerKnownIssue(
			reason: "A documented divergence",
			signatures: [comparison.signature(containing: "known right: aliasAuth: nil")],
			seeds: [430],
		)
	}

	private static let documentedDifference = "probe `Root()` at <1> Root > aliasSeam > aliasDetail > aliasAuth:\n  feature:     aliasAuth: <2> Value (seen, first at <1> Root > aliasSource)\n  known right: aliasAuth: nil"
	private static let undocumentedDifference = "probe `Root()` at <1> Root > aliasSeam > aliasRight > aliasToken:\n  feature:     aliasToken: nil\n  known right: aliasToken: <3> Value"

	/// The runs of the first seam smoke graph the tool accepts with its seam and without it whose root passes a value
	/// for a tier parameter received only if available, with its seam build's files and warnings.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static func valueProbeRuns() async throws -> (runs: GraphFuzzerToolRuns, seamFiles: [String: String], warnings: [String]) {
		for seed in seamSmokeSeeds {
			let runs = try await GraphFuzzerOracle.toolRuns(of: GraphFuzzerGenerator.fixture(forSeed: seed, features: [.generateDependencyTree]), renamings: [])
			guard case let .accepted(seamFiles, warnings) = runs.firstOutcome, case .accepted = runs.inlineOutcome, passingNil(forAnOnlyIfAvailableParameterIn: seamFiles, of: runs.fixture) != nil else { continue }
			return (runs, seamFiles, warnings)
		}
		throw Old412GraphFuzzerTestError.noSmokeGraphPassesValueForOnlyIfAvailableParameter
	}

	/// Seed 1637's runs, with the files of its seam build perturbed so that the one site of `CycleB`'s hole hands the fill
	/// the `cycle6Tag` the function's reader holds – the level above's – instead of its own `CycleB`'s, and that build's
	/// warnings. The perturbed build constructs other values than both the visible build and the inline build.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static func cycleFillReadingLevelAboveRuns() async throws -> (runs: GraphFuzzerToolRuns, perturbedFiles: [String: String], warnings: [String]) {
		let seed: UInt64 = 1_637
		let runs = try await GraphFuzzerOracle.toolRuns(of: GraphFuzzerGenerator.fixture(forSeed: seed, features: [.generateDependencyTree]), renamings: [])
		guard case let .accepted(files, warnings) = runs.firstOutcome, case .accepted = runs.visibleOutcome, case .accepted = runs.inlineOutcome else {
			throw Old412GraphFuzzerTestError.cycleSeedIsNoLongerAcceptedEveryWay
		}
		let seamFileName = try #require(files.keys.first { $0.hasSuffix("/S\(seed)_CycleSeam+SafeDI.swift") })
		let seamFile = try #require(files[seamFileName])
		// The type key declares `CycleB`'s function once at the seam's root, so the level above's `cycle6Tag`, which
		// `CycleA`'s function binds and its reader holds, is not in scope at the site. The edit hands it in: the function
		// takes it as one more parameter, `CycleA`'s function passes its own `cycle6Tag`, and the site, which calls its
		// carrier's member with the level's values positionally, `cycle6Tag` first, reads it in place of `CycleB`'s.
		let edits = [
			(
				"func __safeDI_cycle2BBuilder(__safeDI_s\(seed)_CycleServiceBuilder_cycle2BBuilder: __safeDI_S\(seed)_CycleServiceCarrier_S\(seed)_CycleB<any S\(seed)_CycleService>)",
				"func __safeDI_cycle2BBuilder(__safeDI_s\(seed)_CycleServiceBuilder_cycle2BBuilder: __safeDI_S\(seed)_CycleServiceCarrier_S\(seed)_CycleB<any S\(seed)_CycleService>, levelAboveCycle6Tag: S\(seed)_CycleTag)",
			),
			(
				"__safeDI_cycle2BBuilder(__safeDI_s\(seed)_CycleServiceBuilder_cycle2BBuilder: __safeDI_s\(seed)_CycleServiceBuilder_cycle2BBuilder)",
				"__safeDI_cycle2BBuilder(__safeDI_s\(seed)_CycleServiceBuilder_cycle2BBuilder: __safeDI_s\(seed)_CycleServiceBuilder_cycle2BBuilder, levelAboveCycle6Tag: cycle6Tag)",
			),
			(".cycle0Service(cycle6Tag, ", ".cycle0Service(levelAboveCycle6Tag, "),
		]
		var perturbedFile = seamFile
		for (text, replacement) in edits {
			try #require(perturbedFile.components(separatedBy: text).count == 2, "Seed \(seed)’s seam no longer holds `\(text)` once")
			perturbedFile = perturbedFile.replacingOccurrences(of: text, with: replacement)
		}
		var perturbedFiles = files
		perturbedFiles[seamFileName] = perturbedFile
		return (runs, perturbedFiles, warnings)
	}

	/// `seamFiles` with the first call, in a root's file, of a seam tier's parameter received only if available
	/// (`GraphFuzzerSeamParameterKinds`) passing `nil` instead of the value it passed, with the parameter's label; or
	/// `nil` when no root's call passes a value for such a parameter.
	private static func passingNil(forAnOnlyIfAvailableParameterIn seamFiles: [String: String], of fixture: GraphFuzzerFixture) -> (files: [String: String], label: String)? {
		let parameterKinds = GraphFuzzerSeamParameterKinds(fixture: fixture)
		for (_, contents) in seamFiles.sorted(by: { $0.key < $1.key }) where contents.contains("public enum __safeDI_") {
			for initializer in GraphFuzzerOracle.seamInitializerParameters(inGeneratedFile: contents) {
				for parameter in initializer.parameters {
					let label = parameter.prefix { $0 != ":" }.trimmingCharacters(in: .whitespaces)
					guard parameterKinds.isOnlyIfAvailable(label: label, ofSeam: initializer.seamTypeName) else { continue }
					for (rootFileName, rootContents) in seamFiles.sorted(by: { $0.key < $1.key }) where rootFileName.hasPrefix("\(fixture.typeNamePrefix)Root") {
						// The arguments of the first call of the seam: up to the parenthesis that closes it.
						guard let callRange = rootContents.range(of: "\(initializer.seamTypeName)(") else { continue }
						var depth = 1
						var callEnd = callRange.upperBound
						while depth > 0, callEnd < rootContents.endIndex {
							switch rootContents[callEnd] {
							case "(": depth += 1
							case ")": depth -= 1
							default: break
							}
							callEnd = rootContents.index(after: callEnd)
						}
						guard let argument = rootContents[callRange.upperBound..<callEnd].range(of: "\(label): \(label)") else { continue }
						var files = seamFiles
						files[rootFileName] = rootContents.replacingCharacters(in: argument, with: "\(label): nil")
						return (files, label)
					}
				}
			}
		}
		return nil
	}

	private static let compilerErrorKnownIssue = GraphFuzzerKnownIssue(
		reason: "A shape whose generated code redeclares a label",
		signatures: [.compilerError(containing: "invalid redeclaration")],
		seeds: [84],
	)
	private static let compilerWarningKnownIssue = GraphFuzzerKnownIssue(
		reason: "A shape whose generated code binds a value it never reads",
		signatures: [.compilerWarning(containing: "was never used")],
		seeds: [84],
	)
	private static let compilerCrashKnownIssue = GraphFuzzerKnownIssue(
		reason: "A shape whose generated mock crashes the compiler, or captures a closure before declaring it",
		signatures: [.compilerError(containing: "before it is declared"), .compilerCrashInGeneratedMock],
		seeds: [705],
	)

	private static let longRunBatchSize = 20

	/// Text of the error the tool reports for a graph whose code it cannot yet generate.
	private static let cannotYetGenerateMarker = "SafeDI cannot yet generate code"

	/// Every this many seeds, the long run also runs the `SafeDITool` executable in two processes and compares them.
	private static let crossProcessSampleInterval: UInt64 = 50

	/// What is wrong with `knownIssues`: a seed listed twice, a shape's seeds out of order, or a seed the long
	/// run's corpus does not cover.
	static func knownIssueListProblems(_ knownIssues: [GraphFuzzerKnownIssue] = knownIssues, corpusSeedCount: Int = corpusSeedCount) -> [String] {
		var problems = [String]()
		var seenSeeds = Set<UInt64>()
		for knownIssue in knownIssues {
			if knownIssue.seeds.isEmpty || knownIssue.signatures.isEmpty {
				problems.append("The known issue \"\(knownIssue.reason)\" lists no seeds or no signatures.")
			}
			if knownIssue.seeds != knownIssue.seeds.sorted() {
				problems.append("The seeds of \"\(knownIssue.reason)\" are not in increasing order.")
			}
			for seed in knownIssue.seeds {
				if !seenSeeds.insert(seed).inserted {
					problems.append("Seed \(seed) is listed as a known issue more than once.")
				}
				if seed >= UInt64(corpusSeedCount) {
					problems.append("Seed \(seed) is a known issue outside the corpus, seeds 0..<\(corpusSeedCount).")
				}
			}
		}
		return problems
	}

	static func fixtureHash(forSeeds seeds: [UInt64], features: Set<GraphFuzzerGeneratorFeature> = []) -> UInt64 {
		var hash = GraphFuzzerHash()
		for seed in seeds {
			hash.combine(GraphFuzzerGenerator.fixture(forSeed: seed, features: features).description)
		}
		return hash.value
	}

	static func partitionHash(forSeeds seeds: [UInt64]) -> UInt64 {
		var hash = GraphFuzzerHash()
		for seed in seeds {
			hash.combine(GraphFuzzerPartition.partition(of: GraphFuzzerGenerator.fixture(forSeed: seed)).description)
		}
		return hash.value
	}

	private static func hexadecimal(_ value: UInt64) -> String {
		"0x" + String(value, radix: 16, uppercase: true)
	}

	/// Records `finding` as an issue: as a known issue when it is one, and as a known issue that was not recorded,
	/// which fails the test, when the seed no longer fails.
	private static func record(_ finding: GraphFuzzerFinding, fixture: GraphFuzzerFixture) {
		switch finding {
		case .passed:
			break
		case let .knownIssue(knownIssue, failure):
			withKnownIssue("Seed \(fixture.seed): \(knownIssue.reason)") {
				Issue.record(failure.issueComment(fixture: fixture))
			}
		case let .staleKnownIssue(knownIssue):
			withKnownIssue("Seed \(fixture.seed) no longer fails, so \(Self.corpus(for: GraphFuzzerGeneratorFeature.features(drawnIn: fixture)).staleSeedRemedy(knownIssue, fixture.seed)): \(knownIssue.reason)") {}
		case let .staleRenamedGraphDifference(knownIssue, aspect):
			Issue.record("Seed \(fixture.seed) sits on \"\(knownIssue.reason)\", which lists \(aspect.rawValue), but its renamed graphs do not show it: list the seed under the entry that names exactly what it shows.")
		case let .staleBuilderSurfaceSignature(knownIssue, kind):
			Issue.record("Seed \(fixture.seed) sits on \"\(knownIssue.reason)\", which lists \(kind.rawValue), but the graph does not show it: list the seed under the entry that names exactly what it shows.")
		case let .staleLeakEntry(knownIssue):
			Issue.record("Seed \(fixture.seed) sits on \"\(knownIssue.reason)\", which lists a leak the graph no longer shows: remove the seed from the leak's entry.")
		case let .failure(failure):
			Issue.record(failure.issueComment(fixture: fixture))
		}
	}
}

/// The smoke batch's results, computed once per process and shared by the tests that check them.
@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *) private let old412_smokeResults = SharedTestWork {
	try await GraphFuzzerOracle.results(forSeeds: Old412SafeDIToolGraphFuzzerTests.smokeSeeds, isolatingValueGraphsOf: Old412SafeDIToolGraphFuzzerTests.baseCorpus.isolatedValueGraphSeeds)
}

/// The seam smoke batch's results, drawn with the `generateDependencyTree` feature, computed once per process.
@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *) private let old412_seamSmokeResults = SharedTestWork {
	try await GraphFuzzerOracle.results(forSeeds: Old412SafeDIToolGraphFuzzerTests.seamSmokeSeeds, features: [.generateDependencyTree], isolatingValueGraphsOf: Dictionary(uniqueKeysWithValues: Old412SafeDIToolGraphFuzzerTests.seamSmokeSeedsTraversingPastTheBatchBudget.map { ($0, DifferentialValueLimits.isolatedFuzzerGraph) }))
}

extension GraphFuzzerToolRuns {
	/// These runs, with one more generated file in both outcomes when the tool accepted the graph.
	func addingGeneratedFile(named fileName: String, contents: String) -> GraphFuzzerToolRuns {
		func adding(to outcome: GraphFuzzerToolOutcome) -> GraphFuzzerToolOutcome {
			switch outcome {
			case let .accepted(generatedFiles, warnings):
				.accepted(generatedFiles: generatedFiles.merging([fileName: contents]) { $1 }, warnings: warnings)
			case .rejected:
				outcome
			}
		}
		return GraphFuzzerToolRuns(fixture: fixture, firstOutcome: adding(to: firstOutcome), secondOutcome: adding(to: secondOutcome))
	}
}

/// The long run's settings, read from the environment.
struct Old412GraphFuzzerLongRunConfiguration {
	let iterations: Int
	let startingSeed: UInt64
	/// The seeds `SAFEDI_GRAPH_FUZZER_SEEDS` lists, in the order it lists them, which the run then covers in place of
	/// the `iterations` consecutive seeds from `startingSeed`; `iterations` is their count and `startingSeed` the first.
	let listedSeeds: [UInt64]?
	/// Whether `SAFEDI_GRAPH_FUZZER_SEEDS` is set, whatever it holds.
	let namesSeedList: Bool
	/// Whether `SAFEDI_GRAPH_FUZZER_SHARD` is set, whatever it holds: the run is one of the jobs a corpus is split across.
	let isShard: Bool
	/// The generator features the run's graphs are drawn with, which select the corpus and its pins, or `nil` when
	/// `SAFEDI_GRAPH_FUZZER_FEATURES` names a feature that does not exist, which the run reports.
	let features: Set<GraphFuzzerGeneratorFeature>?
	/// A file the run appends its progress to, which `graph-fuzzer.yml` reads: `seed <n>` before the tool first
	/// runs each graph; `failure <seed> <kind>`, with a renamed graph's difference after the kind, `known <seed> <reason>`,
	/// `stale <seed> <reason>`, or `misfiled <seed> <reason>` for each finding; `renamed <seed> <summary>` and `multimodule <seed> <summary>` for each renamed or partitioned run
	/// that gives other results, whether or not the graph fails another way; `problem <text>` for anything wrong
	/// with the run itself; `partitions …` with how many base corpus graphs are split into each number of modules and
	/// how many have a `Delta` depending on `Gamma`, whose two integrations combine declarations in different orders;
	/// `cpu …` with what each `GraphFuzzerPhase` cost (`GraphFuzzerPhaseAccount`); and `completed …` at the end.
	let reportPath: String?

	/// Whether the long run lays out every mock root from node records (`NodeRecordsObservation.laysOutMockRoots` bound to
	/// `true` around the whole run): `SAFEDI_GRAPH_FUZZER_LAYS_OUT_MOCK_ROOTS` is set to anything but the empty string.
	/// The mock gate's slice sets it on a commit whose tests name it, in place of editing the switch's default in the
	/// sources, so that it can run the tests Verify built.
	static var laysOutMockRoots: Bool {
		!(ProcessInfo.processInfo.environment["SAFEDI_GRAPH_FUZZER_LAYS_OUT_MOCK_ROOTS"] ?? "").isEmpty
	}

	/// Whether the long run shares a module's mock worlds (`NodeRecordsObservation.sharesMockWorlds` bound to `true` around
	/// the whole run): `SAFEDI_GRAPH_FUZZER_SHARES_MOCK_WORLDS` is set to anything but the empty string. Set beside
	/// `SAFEDI_GRAPH_FUZZER_LAYS_OUT_MOCK_ROOTS`, so that the value oracle compiles and compares the mocks the worlds'
	/// pre-pass lays out, until production's sharing switch flips.
	static var sharesMockWorlds: Bool {
		!(ProcessInfo.processInfo.environment["SAFEDI_GRAPH_FUZZER_SHARES_MOCK_WORLDS"] ?? "").isEmpty
	}

	/// Whether the long run's mocks call their types' homes (`MockBuilderHomesObservation.writesHomes` bound to `true` around
	/// the whole run): `SAFEDI_GRAPH_FUZZER_WRITES_HOMES` is set to anything but the empty string. Homes are written only by
	/// the worlds' pre-pass, so it is set beside `SAFEDI_GRAPH_FUZZER_SHARES_MOCK_WORLDS`; the mock corpora run once with
	/// it and once without, so that the value oracle judges both forms.
	static var writesHomes: Bool {
		!(ProcessInfo.processInfo.environment["SAFEDI_GRAPH_FUZZER_WRITES_HOMES"] ?? "").isEmpty
	}

	/// The process's settings: `configuration(inEnvironment:)` of its environment.
	static var current: Old412GraphFuzzerLongRunConfiguration? {
		configuration(inEnvironment: ProcessInfo.processInfo.environment)
	}

	/// `nil` unless `SAFEDI_GRAPH_FUZZER_ITERATIONS` or `SAFEDI_GRAPH_FUZZER_SEEDS` is set. `SAFEDI_GRAPH_FUZZER_ITERATIONS`
	/// is a count of seeds, or `corpus` for the seed count
	/// of the corpus `SAFEDI_GRAPH_FUZZER_FEATURES` selects – a comma-separated list of `GraphFuzzerGeneratorFeature`
	/// names, or unset for the corpus drawn without features. Anything else becomes zero, which the run reports.
	/// `SAFEDI_GRAPH_FUZZER_SHARD`, when set to `<index>/<count>`, runs only that shard of those seeds
	/// (`shard(_:of:startingSeed:iterations:)`), as `graph-fuzzer.yml`'s jobs do; any other value also becomes zero.
	/// `SAFEDI_GRAPH_FUZZER_SEEDS` is a comma-separated list of distinct seeds, such as `98,311,383`, which one process
	/// then runs in place of a process per seed. It replaces the count, the starting seed and the shard, so a list
	/// set beside any of them, an empty list, and a list that repeats a seed or holds anything but seeds also become
	/// zero. A listed run checks no corpus pin and no corpus hash, whatever it lists (`coversCorpus(ofSeedCount:)`,
	/// `drawsWholeCorpus`), and writes a `seeds`
	/// line where a range writes its `shard` line.
	static func configuration(inEnvironment environment: [String: String]) -> Old412GraphFuzzerLongRunConfiguration? {
		let seedList = environment["SAFEDI_GRAPH_FUZZER_SEEDS"]
		guard environment["SAFEDI_GRAPH_FUZZER_ITERATIONS"] != nil || seedList != nil else { return nil }
		let iterations = environment["SAFEDI_GRAPH_FUZZER_ITERATIONS"] ?? ""
		let featureNames = (environment["SAFEDI_GRAPH_FUZZER_FEATURES"] ?? "").split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
		let features = featureNames.compactMap(GraphFuzzerGeneratorFeature.init(rawValue:))
		let validFeatures: Set<GraphFuzzerGeneratorFeature>? = features.count == featureNames.count ? Set(features) : nil
		let requestedIterations = iterations == "corpus" ? validFeatures.map { Old412SafeDIToolGraphFuzzerTests.corpus(for: $0).seedCount } ?? 0 : Int(iterations) ?? 0
		let requestedStartingSeed = environment["SAFEDI_GRAPH_FUZZER_STARTING_SEED"].flatMap { UInt64($0) } ?? 0
		let seeds: (startingSeed: UInt64, iterations: Int)
		var listedSeeds: [UInt64]?
		if let seedList {
			let listed = seedList.split(separator: ",", omittingEmptySubsequences: false).map { UInt64($0.trimmingCharacters(in: .whitespacesAndNewlines)) }
			let namesNoOtherSeeds = ["SAFEDI_GRAPH_FUZZER_ITERATIONS", "SAFEDI_GRAPH_FUZZER_STARTING_SEED", "SAFEDI_GRAPH_FUZZER_SHARD"].allSatisfy { environment[$0] == nil }
			let valid = listed.compactMap(\.self)
			if namesNoOtherSeeds, valid.count == listed.count, Set(valid).count == valid.count, let first = valid.first {
				seeds = (first, valid.count)
				listedSeeds = valid
			} else {
				seeds = (requestedStartingSeed, 0)
			}
		} else if let shardDescription = environment["SAFEDI_GRAPH_FUZZER_SHARD"] {
			let parts = shardDescription.split(separator: "/", omittingEmptySubsequences: false).map { Int($0) }
			if parts.count == 2, let index = parts[0], let count = parts[1], let shard = shard(index, of: count, startingSeed: requestedStartingSeed, iterations: requestedIterations) {
				seeds = shard
			} else {
				seeds = (requestedStartingSeed, 0)
			}
		} else {
			seeds = (requestedStartingSeed, requestedIterations)
		}
		return Old412GraphFuzzerLongRunConfiguration(
			iterations: seeds.iterations,
			startingSeed: seeds.startingSeed,
			listedSeeds: listedSeeds,
			namesSeedList: seedList != nil,
			isShard: environment["SAFEDI_GRAPH_FUZZER_SHARD"] != nil,
			features: validFeatures,
			reportPath: environment["SAFEDI_GRAPH_FUZZER_REPORT"],
		)
	}

	/// The run's seed at `offset`, which is in `0..<iterations`.
	func seed(at offset: Int) -> UInt64 {
		if let listedSeeds {
			listedSeeds[offset]
		} else {
			startingSeed &+ UInt64(offset)
		}
	}

	/// Whether the run first draws every graph of its corpus and checks the corpus's fixture and partition hashes, as a
	/// run of a range of seeds does. A run of listed seeds does not: it runs its seeds whatever the hash pins say, so a
	/// seed can be run while a change has moved them.
	var drawsWholeCorpus: Bool {
		listedSeeds == nil
	}

	/// Whether the run is of the whole corpus of `seedCount` seeds, whose pins it then checks: consecutive seeds from
	/// zero. Listed seeds never are, in whatever order and number, so that a list's order does not decide it.
	func coversCorpus(ofSeedCount seedCount: Int) -> Bool {
		listedSeeds == nil && startingSeed == 0 && iterations == seedCount
	}

	/// What the run reports when its settings name no seed.
	var noSeedsProblem: String {
		if namesSeedList {
			"SAFEDI_GRAPH_FUZZER_SEEDS must be a comma-separated list of distinct seeds, set without SAFEDI_GRAPH_FUZZER_ITERATIONS, SAFEDI_GRAPH_FUZZER_STARTING_SEED or SAFEDI_GRAPH_FUZZER_SHARD."
		} else {
			"SAFEDI_GRAPH_FUZZER_ITERATIONS must be a positive integer or `corpus`, and SAFEDI_GRAPH_FUZZER_SHARD, when set, `<index>/<count>` naming a shard with at least one seed."
		}
	}

	/// What the report's line of accepted graphs begins with: `shard <starting seed> <count>` for consecutive seeds,
	/// which `ci.yml`'s combine job adds up, or `seeds <seed>,<seed>…` for listed ones, which belong to no shard.
	var seedsReportFields: String {
		if let listedSeeds {
			"seeds \(listedSeeds.map(String.init).joined(separator: ","))"
		} else {
			"shard \(startingSeed) \(iterations)"
		}
	}

	/// The seeds of shard `index` of `count` consecutive shards of the `iterations` seeds from `startingSeed`, the earlier
	/// shards one seed longer when `count` does not divide `iterations`; `nil` unless `index` is in `0..<count`.
	static func shard(_ index: Int, of count: Int, startingSeed: UInt64, iterations: Int) -> (startingSeed: UInt64, iterations: Int)? {
		guard count > 0, (0..<count).contains(index) else { return nil }
		let shortShardLength = iterations / count
		let longShardCount = iterations % count
		let offset = index * shortShardLength + min(index, longShardCount)
		return (startingSeed &+ UInt64(offset), shortShardLength + (index < longShardCount ? 1 : 0))
	}
}

/// An append-only progress log. Each line is written as it happens, so the log survives a crash of the process.
/// Batches run concurrently, so appends are serialized.
final class Old412GraphFuzzerReport: Sendable {
	init(path: String?) {
		self.path = path
	}

	let path: String?

	func append(_ line: String) {
		guard let path else { return }
		lock.withLock {
			if !FileManager.default.fileExists(atPath: path) {
				FileManager.default.createFile(atPath: path, contents: nil)
			}
			guard let fileHandle = FileHandle(forWritingAtPath: path) else { return }
			defer { try? fileHandle.close() }
			_ = try? fileHandle.seekToEnd()
			try? fileHandle.write(contentsOf: Data((line + "\n").utf8))
		}
	}

	private let lock = NSLock()
}

/// A comparison of a seam graph's values whose known issues are documented difference by difference
/// (`GraphFuzzerKnownIssue.matches(_:)`), for the tests that hold for each.
enum Old412ValueComparisonUnderTest: CaseIterable {
	/// The seam build against the inline build (`seamBuildsOtherValuesThanInline`).
	case seamAgainstInline
	/// The build that fills a hole against its visible build (`holeBuildsOtherValuesThanVisibleBuild`).
	case holeAgainstVisibleBuild

	/// The kind of the failure the comparison reports.
	var failureKind: GraphFuzzerFailure.Kind {
		switch self {
		case .seamAgainstInline: .seamBuildsOtherValuesThanInline
		case .holeAgainstVisibleBuild: .holeBuildsOtherValuesThanVisibleBuild
		}
	}

	/// The other comparison, which a graph with a hole runs beside this one.
	var other: Old412ValueComparisonUnderTest {
		switch self {
		case .seamAgainstInline: .holeAgainstVisibleBuild
		case .holeAgainstVisibleBuild: .seamAgainstInline
		}
	}

	/// The signature that documents a difference of this comparison whose description contains `text`.
	func signature(containing text: String) -> GraphFuzzerKnownIssue.Signature {
		switch self {
		case .seamAgainstInline: .seamBuildsOtherValuesThanInline(containing: text)
		case .holeAgainstVisibleBuild: .holeBuildsOtherValuesThanVisibleBuild(containing: text)
		}
	}
}

private enum Old412GraphFuzzerTestError: Error {
	case noSmokeGraphPassesValueForOnlyIfAvailableParameter
	/// Seed 1637 is no longer accepted with its hole, as its visible build and inline.
	case cycleSeedIsNoLongerAcceptedEveryWay
}

/// Extensions a generated configuration file might hold, for the tests of how a renamed graph's files are compared.
private enum Old412PublicConfiguration {
	static let firstStruct = "/// Configuration for how `S12_T0` is constructed within the public mock trees of this module.\npublic struct S12_T0Configuration {\n}"
	static let firstExtension = "extension S12_T0 {\n    static func make() {}\n}"
	static let first = "\(firstStruct)\n\n\(firstExtension)"
	static let secondStruct = "/// Configuration for how `S12_T1` is constructed within the public mock trees of this module.\npublic struct S12_T1Configuration {\n}"
	static let secondExtension = "extension S12_T1 {\n    static func make() {}\n}"
}

private enum Old412GeneratedExtension {
	static let first = "extension S12_T0 {\n    static let a = 1\n}\n"
	static let changedFirst = "extension S12_T0 {\n    static let a = 2\n}\n"
	static let second = "extension S12_T1 {\n    static let b = 1\n}\n"
	static let third = "extension S12_T2 {\n    static let c = 1\n}\n"
	static let fourth = "extension S12_T3 {\n    static let d = 1\n}\n"
}

/// What a `valuesInOrder` test's element throws.
private struct Old412ElementFailure: Error, CustomStringConvertible {
	let description: String
}

/// The elements a `valuesInOrder` test's closure was called with, in the order of the calls.
private actor Old412StartedElements {
	private(set) var elements = [Int]()

	func append(_ element: Int) {
		elements.append(element)
	}
}
