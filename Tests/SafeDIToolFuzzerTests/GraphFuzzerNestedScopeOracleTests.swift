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
@testable import SafeDIToolLibrary
@testable import SafeDIToolTestSupport

/// The graph fuzzer's oracle of a hole's scope nested by type: the scope enums the generator nests by type
/// (`GraphFuzzerScopeDeclarations`), which a second path to a type that holds a place must not change.
struct GraphFuzzerNestedScopeOracleTests: ~Copyable {
	// MARK: Initialization

	init() {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try! FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: Tests of the places' facts

	// MARK: Tests of the scope enums

	@Test
	func scopeDeclarations_readEveryNestedEnumCaseAndField_whenTheGeneratedFileNestsByType() {
		let declarations = GraphFuzzerScopeDeclarations(generatedFiles: ["Home+SafeDI.swift": Self.nestedHomeScope(screenBHoldsShared: true)])

		// Compared as sorted lists, so that a failure prints both in one order on every run.
		#expect(declarations.entries.sorted() == [
			"enum Home.SafeDIScope_Service",
			"case Home.SafeDIScope_Service.screenA(screenA_Values, SafeDIScope_Service.ScreenA_Scope)",
			"case Home.SafeDIScope_Service.screenB(screenB_Values, SafeDIScope_Service.ScreenB_Scope)",
			"case Home.SafeDIScope_Service.inner(Inner.SafeDIScope_Service)",
			"struct Home.SafeDIScope_Service.screenA_Values",
			"struct Home.SafeDIScope_Service.screenB_Values",
			"field Home.SafeDIScope_Service.screenB_Values: public screenA: ScreenA",
			"enum Home.SafeDIScope_Service.ScreenA_Scope",
			"case Home.SafeDIScope_Service.ScreenA_Scope.shared(shared_Values, SafeDIScope_Service.Shared_Scope)",
			"struct Home.SafeDIScope_Service.ScreenA_Scope.shared_Values",
			"enum Home.SafeDIScope_Service.ScreenB_Scope",
			"case Home.SafeDIScope_Service.ScreenB_Scope.service(service_Values)",
			"case Home.SafeDIScope_Service.ScreenB_Scope.shared(shared_Values, SafeDIScope_Service.Shared_Scope)",
			"struct Home.SafeDIScope_Service.ScreenB_Scope.service_Values",
			"struct Home.SafeDIScope_Service.ScreenB_Scope.shared_Values",
			"field Home.SafeDIScope_Service.ScreenB_Scope.shared_Values: internal service: any Service",
			"enum Home.SafeDIScope_Service.Shared_Scope",
			"case Home.SafeDIScope_Service.Shared_Scope.service(service_Values)",
			"struct Home.SafeDIScope_Service.Shared_Scope.service_Values",
		].sorted())
	}

	@Test
	func secondPathChanges_isEmpty_whenOnlyTheSecondPathsOwnCaseIsAdded() {
		let declarations = GraphFuzzerScopeDeclarations(generatedFiles: ["Home+SafeDI.swift": Self.nestedHomeScope(screenBHoldsShared: true)])
		let declarationsWithoutPath = GraphFuzzerScopeDeclarations(generatedFiles: ["Home+SafeDI.swift": Self.nestedHomeScope(screenBHoldsShared: false)])

		#expect(declarations.secondPathChanges(comparedWith: declarationsWithoutPath, typeName: "ScreenB", label: "shared") == [])
	}

	@Test
	func secondPathChanges_reportsEachCaseAndStruct_whenTheScopeHasOneCasePerPath() {
		// An enum with a case per path, as 2.2.0 generates, adds a case for each new path to the shared type's place.
		let declarations = GraphFuzzerScopeDeclarations(generatedFiles: ["Home+SafeDI.swift": Self.flatHomeScope(screenBHoldsShared: true)])
		let declarationsWithoutPath = GraphFuzzerScopeDeclarations(generatedFiles: ["Home+SafeDI.swift": Self.flatHomeScope(screenBHoldsShared: false)])

		#expect(declarations.secondPathChanges(comparedWith: declarationsWithoutPath, typeName: "ScreenB", label: "shared") == [
			"The second path adds `case Home.SafeDIScope_Service.screenB_shared_service(screenB_shared_service_Values)`.",
			"The second path adds `struct Home.SafeDIScope_Service.screenB_shared_service_Values`.",
		])
	}

	// MARK: Tests of the draws

	@Test
	func fixtureWithoutSecondPath_leavesOutScreenBsSharedProperty_whenSeamCorpusGraphDrawsSharedTypes() {
		// The second-path oracle runs every graph that draws types shared under a hole without `HoleScreenB`'s
		// `holeShared`, and no other graph with a hole. A graph without a hole records no second path: `addingHoleShapes`
		// records it, and draws nothing in such a graph.
		var mismatchedSeeds = [UInt64]()
		var drawingSeeds = [UInt64]()
		let fixtures = (0..<UInt64(SafeDIToolGraphFuzzerTests.seamCorpusSeedCount)).lazy.map { GraphFuzzerGenerator.fixture(forSeed: $0, features: [.generateDependencyTree]) }
		for fixture in fixtures where fixture.drawsHole {
			let seed = fixture.seed
			let drawsSharedTypes = GraphFuzzerFeature.seamDrawFeatures(of: fixture).contains(.holeSharedTypes)
			let withoutPath = GraphFuzzerGenerator.fixtureWithoutSecondPath(forSeed: seed, features: [.generateDependencyTree])
			let leavesOutTheProperty = withoutPath.map { withoutPath in
				withoutPath.typeName == fixture.typeNamePrefix + "HoleScreenB"
					&& withoutPath.label == "holeShared"
					&& !GraphFuzzerFeature.seamDrawFeatures(of: withoutPath.fixture).contains(.holeSharedTypes)
			}
			if drawsSharedTypes {
				drawingSeeds.append(seed)
			}
			if leavesOutTheProperty != (drawsSharedTypes ? true : nil) {
				mismatchedSeeds.append(seed)
			}
		}
		#expect(mismatchedSeeds == [])
		#expect(drawingSeeds.count >= 10)
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// A seam, `Home`, building `ScreenA` and `ScreenB`, which both instantiate `Shared`, which holds a place of `Service`:
	/// the design's shape E, `ScreenB` declaring `screenBDeclarations`.
	private static func sharedTypeFiles(screenBDeclarations: [String]) -> [String] {
		[
			"public protocol Service {}",
			seamFixtureType(named: "Shared", isFinalClass: true, declarations: ["@Instantiated let service: any Service"]),
			seamFixtureType(named: "ScreenA", isFinalClass: true, declarations: ["@Instantiated let shared: Shared"]),
			seamFixtureType(named: "ScreenB", isFinalClass: true, declarations: screenBDeclarations),
			seamFixtureType(named: "Home", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let screenA: ScreenA", "@Instantiated let screenB: ScreenB"]),
		]
	}

	/// `nestedHomeScope(screenBHoldsShared: true)` with the call `inner`'s case for `Inner`'s `gadgetBuilder`, which `Home`
	/// fills with `DefaultGadget`, which holds a place of `Service`.
	private static let nestedHomeScopeWithFillCase = nestedHomeScope(screenBHoldsShared: true)
		.replacingOccurrences(of: "        case inner(Inner.SafeDIScope_Service)\n", with: "        case inner(Inner.SafeDIScope_Service)\n        case inner_gadgetBuilder(inner_gadgetBuilder_Values, Inner.SafeDIScope_Gadget, SafeDIScope_Service.DefaultGadget_Scope)\n")
		.replacingOccurrences(of: "        @frozen public enum Shared_Scope {", with: "        @frozen public enum DefaultGadget_Scope {\n            case service(service_Values)\n\n            public struct service_Values {}\n        }\n\n        @frozen public enum Shared_Scope {")

	/// `nestedHomeScopeWithFillCase` as the tool declares a seam's enums that take builder structs: namespaces with no case,
	/// each declaring `__safeDI_Builder` with a member per case, beside a `@Sendable` root whose case holds `ScreenA`'s enum.
	/// Only what the readers read is spelled: the members, not the initializers.
	private static let nestedHomeScopeOfBuilderStructs = """
	extension Home {
	    nonisolated public enum SafeDIScope_Service {
	        nonisolated public struct screenA_Values {}

	        nonisolated public struct screenB_Values {
	            public let screenA: ScreenA
	        }

	        nonisolated public struct inner_Values {}

	        nonisolated public struct inner_gadgetBuilder_Values {}

	        nonisolated public enum ScreenA_Scope {
	            nonisolated public struct shared_Values {}

	            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
	            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
	                public let shared: (shared_Values) -> SafeDIScope_Service.Shared_Scope.__safeDI_Builder<__safeDI_Built>
	            }
	        }

	        nonisolated public enum ScreenB_Scope {
	            nonisolated public struct service_Values {}

	            nonisolated public struct shared_Values {
	                public let service: any Service
	            }

	            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
	            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
	                public let shared: (shared_Values) -> SafeDIScope_Service.Shared_Scope.__safeDI_Builder<__safeDI_Built>

	                public let service: (service_Values) -> __safeDI_Built
	            }
	        }

	        nonisolated public enum DefaultGadget_Scope {
	            nonisolated public struct service_Values {}

	            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
	            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
	                public let service: (service_Values) -> ErasedInstantiator<(), __safeDI_Built>.Builder
	            }
	        }

	        nonisolated public enum Shared_Scope {
	            nonisolated public struct service_Values {}

	            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
	            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
	                public let service: (service_Values) -> __safeDI_Built
	            }
	        }

	        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
	        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
	            public let screenA: (screenA_Values) -> SafeDIScope_Service.ScreenA_Scope.__safeDI_Builder<__safeDI_Built>
	            public let screenB: (screenB_Values) -> SafeDIScope_Service.ScreenB_Scope.__safeDI_Builder<__safeDI_Built>
	            public let inner: (inner_Values) -> Inner.SafeDIScope_Service.__safeDI_Builder<__safeDI_Built>
	            public let inner_gadgetBuilder: (inner_gadgetBuilder_Values) -> Inner.SafeDIScope_Gadget.__safeDI_Builder<SafeDIScope_Service.DefaultGadget_Scope.__safeDI_Builder<__safeDI_Built>>
	        }
	    }

	    nonisolated public enum SafeDISendableScope_Service {
	        nonisolated public struct screenA_Sendable_Values: Sendable {}

	        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
	        nonisolated public struct __safeDI_Builder<__safeDI_Built>: Sendable {
	            public let screenA_Sendable: @Sendable (screenA_Sendable_Values) -> SafeDIScope_Service.ScreenA_Scope.__safeDI_Builder<__safeDI_Built>
	        }
	    }
	}

	"""

	/// The members of `DefaultGadget_Scope` in `nestedHomeScopeOfBuilderStructs`: its `service` place's struct and member.
	private static let defaultGadgetMembers = """
	            nonisolated public struct service_Values {}

	            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
	            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
	                public let service: (service_Values) -> ErasedInstantiator<(), __safeDI_Built>.Builder
	            }
	"""

	/// `nestedHomeScopeOfBuilderStructs` with a member labeled `label` in the `@Sendable` root's builder struct, which carries
	/// no values and returns the struct of `DefaultGadget`, the type `Home`'s fill of `Inner`'s builder builds.
	private static func nestedHomeScopeOfBuilderStructs(addingSendableMemberLabeled label: String) -> String {
		let sendableMember = "            public let screenA_Sendable: @Sendable (screenA_Sendable_Values) -> SafeDIScope_Service.ScreenA_Scope.__safeDI_Builder<__safeDI_Built>\n"
		return nestedHomeScopeOfBuilderStructs.replacingOccurrences(
			of: sendableMember,
			with: sendableMember + "            public let \(label): @Sendable (\(label)_Values) -> SafeDIScope_Service.DefaultGadget_Scope.__safeDI_Builder<__safeDI_Built>\n",
		)
	}

	/// `name`, an `@Instantiable` type that fulfills `fulfilledType`, declaring `declarations`.
	private static func fulfillingType(named name: String, fulfilling fulfilledType: String, declarations: [String]) -> String {
		seamFixtureType(named: name, declarations: declarations, conformances: ", \(fulfilledType)")
			.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [\(fulfilledType).self])\n")
	}

	/// `Home`'s scope of `Service` nested by type, as the design's contract spells it, with `ScreenB`'s case for its second
	/// path to `Shared` when `screenBHoldsShared`, and an inner seam's wrapping case.
	private static func nestedHomeScope(screenBHoldsShared: Bool) -> String {
		"""
		extension Home {
		    @frozen public enum SafeDIScope_Service {
		        case screenA(screenA_Values, SafeDIScope_Service.ScreenA_Scope)
		        case screenB(screenB_Values, SafeDIScope_Service.ScreenB_Scope)
		        case inner(Inner.SafeDIScope_Service)

		        public struct screenA_Values {}

		        public struct screenB_Values {
		            public let screenA: ScreenA
		        }

		        @frozen public enum ScreenA_Scope {
		            case shared(shared_Values, SafeDIScope_Service.Shared_Scope)

		            public struct shared_Values {}
		        }

		        @frozen public enum ScreenB_Scope {
		            case service(service_Values)
		\(screenBHoldsShared ? "            case shared(shared_Values, SafeDIScope_Service.Shared_Scope)\n" : "")
		            public struct service_Values {}
		\(screenBHoldsShared ? "\n            public struct shared_Values {\n                let service: any Service\n            }\n" : "")
		        }

		        @frozen public enum Shared_Scope {
		            case service(service_Values)

		            public struct service_Values {}
		        }
		    }
		}

		"""
	}

	/// `Home`'s scope of `Service` with one case per path, as 2.2.0 generates it.
	private static func flatHomeScope(screenBHoldsShared: Bool) -> String {
		"""
		extension Home {
		    @frozen public enum SafeDIScope_Service {
		        case screenA_shared_service(screenA_shared_service_Values)
		        case screenB_service(screenB_service_Values)
		\(screenBHoldsShared ? "        case screenB_shared_service(screenB_shared_service_Values)\n" : "")
		        public struct screenA_shared_service_Values {}

		        public struct screenB_service_Values {}
		\(screenBHoldsShared ? "\n        public struct screenB_shared_service_Values {}\n" : "")
		    }
		}

		"""
	}
}
