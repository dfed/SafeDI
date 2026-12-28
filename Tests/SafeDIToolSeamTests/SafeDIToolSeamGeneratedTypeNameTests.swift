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

/// A person's type named like a type a seam's generated code declares: each test generates `Home`, a seam in `Feature`
/// that builds `Detail` through `detailBuilder`, whose `Leaf` holds the place `api: any Api` that `App` fills with
/// `LiveApi`, beside such a type, and shows that the generated code names the person's type where the person wrote it
/// and compiles, or that SafeDI reports the name.
struct SafeDIToolSeamGeneratedTypeNameTests: ~Copyable {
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

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_namesValuesStructApart_whenSeamBindsUserTypeNamedLikeIt() async throws {
		// `Home` binds `detailValues` of `Feature`'s own type `detailBuilder_Values` before `detailBuilder`, and `LiveApi` reads
		// it: inside `SafeDIScope_Api`, the payload struct of that name would hide the type its field spells, so the struct
		// takes `_`, and `App`'s level functions spell the person's type.
		let output = try await executeSafeDIToolMultiModuleTest(modules: Self.modules(homeDeclarations: ["@Instantiated public let detailValues: detailBuilder_Values", Self.detailBuilder], featureTypes: [seamFixtureType(named: "detailBuilder_Values", isFinalClass: true, declarations: [])], liveApiDeclarations: ["@Received public let detailValues: detailBuilder_Values"]), integration: .moduleInfo, compileVerification: .returningOutcomeOnly, filesToDelete: &filesToDelete)

		#expect(output.modules["Feature"]?.generatedFiles["Feature.swift"] == generatedFileHeader + """
		extension Home {
		    public typealias __safeDI_ApiBuilt = any Api

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_ApiCarrier<__safeDI_Built> {
		        public let detailBuilder: (detailBuilder_Values) -> __safeDI_ApiCarrier_Detail<__safeDI_Built>

		        public init(detailBuilder: @escaping (detailBuilder_Values) -> __safeDI_ApiCarrier_Detail<__safeDI_Built>) {
		            self.detailBuilder = detailBuilder
		        }
		    }

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_ApiCarrier_Detail<__safeDI_Built> {
		        public let leafBuilder: __safeDI_ApiCarrier_Leaf<__safeDI_Built>

		        public init(leafBuilder: __safeDI_ApiCarrier_Leaf<__safeDI_Built>) {
		            self.leafBuilder = leafBuilder
		        }
		    }

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_ApiCarrier_Leaf<__safeDI_Built> {
		        public let api: () -> __safeDI_Built

		        public init(api: @escaping () -> __safeDI_Built) {
		            self.api = api
		        }
		    }

		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
		    public convenience init(__safeDI_apiBuilder: __safeDI_ApiCarrier<__safeDI_ApiBuilt>) {
		        let detailValues = detailBuilder_Values()
		        @inline(never) func __safeDI_leafBuilder(up: __safeDI_ApiCarrier_Leaf<any Api>) -> Leaf {
		            let api: any Api = up.api()
		            return Leaf(api: api)
		        }
		        @inline(never) func __safeDI_detailBuilder(up: __safeDI_ApiCarrier_Detail<any Api>) -> Detail {
		            let leafBuilder = Instantiator<Leaf> {
		                __safeDI_leafBuilder(up: up.leafBuilder)
		            }
		            return Detail(leafBuilder: leafBuilder)
		        }
		        let __safeDI_apiBuilder_detailBuilder = __safeDI_apiBuilder.detailBuilder(detailValues)
		        let detailBuilder = Instantiator<Detail> {
		            __safeDI_detailBuilder(up: __safeDI_apiBuilder_detailBuilder)
		        }
		        self.init(detailValues: detailValues, detailBuilder: detailBuilder)
		    }
		}

		public typealias __safeDI_Feature_Home = Home

		extension Home {
		    public enum __safeDI_Home_CF7F566E9AD09F37 {}
		}
		""")
		#expect(output.modules["App"]?.generatedFiles["App.swift"] == generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		import class Feature.detailBuilder_Values
		#endif

		extension Root {
		    public convenience init() {
		        func __safeDI_apiBuilder() -> __safeDI_Feature_Home.__safeDI_ApiCarrier<__safeDI_Feature_Home.__safeDI_ApiBuilt> {
		            .init(detailBuilder: { values_detailValues in __safeDI_detailBuilder(detailValues: values_detailValues) })
		        }
		        func __safeDI_detailBuilder(detailValues: detailBuilder_Values) -> __safeDI_Feature_Home.__safeDI_ApiCarrier_Detail<__safeDI_Feature_Home.__safeDI_ApiBuilt> {
		            .init(leafBuilder: __safeDI_leafBuilder(detailValues: detailValues))
		        }
		        func __safeDI_leafBuilder(detailValues: detailBuilder_Values) -> __safeDI_Feature_Home.__safeDI_ApiCarrier_Leaf<__safeDI_Feature_Home.__safeDI_ApiBuilt> {
		            .init(api: { LiveApi(detailValues: detailValues) })
		        }
		        func __safeDI_home() -> Home {
		            _ = Home.__safeDI_Home_CF7F566E9AD09F37.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Home(__safeDI_apiBuilder: __safeDI_apiBuilder())
		        }
		        let home: Home = __safeDI_home()
		        self.init(home: home)
		    }
		}
		""")
		try Self.expectCompiles(output)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_namesTypesEnumApart_whenTreeTypeIsNamedLikeAnotherTypesEnum() async throws {
		// `Detail` builds `Detail_Scope`, a type of the tree whose name is `Detail`'s enum's: `Detail_Scope`'s enum is
		// `Detail_Scope_Scope`, and the initializer spells the person's type outside the root enum.
		let output = try await executeSafeDIToolMultiModuleTest(modules: Self.modules(featureTypes: [seamFixtureType(named: "Detail_Scope", isFinalClass: true, declarations: ["@Instantiated public let leafBuilder: Instantiator<Leaf>"])], detailDeclarations: ["@Instantiated public let scopeBuilder: Instantiator<Detail_Scope>"]), integration: .moduleInfo, compileVerification: .returningOutcomeOnly, filesToDelete: &filesToDelete)

		#expect(output.modules["Feature"]?.generatedFiles["Feature.swift"] == generatedFileHeader + """
		extension Home {
		    public typealias __safeDI_ApiBuilt = any Api

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_ApiCarrier<__safeDI_Built> {
		        public let detailBuilder: __safeDI_ApiCarrier_Detail<__safeDI_Built>

		        public init(detailBuilder: __safeDI_ApiCarrier_Detail<__safeDI_Built>) {
		            self.detailBuilder = detailBuilder
		        }
		    }

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_ApiCarrier_Detail<__safeDI_Built> {
		        public let scopeBuilder: __safeDI_ApiCarrier_Detail_Scope<__safeDI_Built>

		        public init(scopeBuilder: __safeDI_ApiCarrier_Detail_Scope<__safeDI_Built>) {
		            self.scopeBuilder = scopeBuilder
		        }
		    }

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_ApiCarrier_Detail_Scope<__safeDI_Built> {
		        public let leafBuilder: __safeDI_ApiCarrier_Leaf<__safeDI_Built>

		        public init(leafBuilder: __safeDI_ApiCarrier_Leaf<__safeDI_Built>) {
		            self.leafBuilder = leafBuilder
		        }
		    }

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_ApiCarrier_Leaf<__safeDI_Built> {
		        public let api: () -> __safeDI_Built

		        public init(api: @escaping () -> __safeDI_Built) {
		            self.api = api
		        }
		    }

		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
		    public convenience init(__safeDI_apiBuilder: __safeDI_ApiCarrier<__safeDI_ApiBuilt>) {
		        @inline(never) func __safeDI_scopeBuilder(up: __safeDI_ApiCarrier_Detail_Scope<any Api>) -> Detail_Scope {
		            let leafBuilder = Instantiator<Leaf> {
		                __safeDI_leafBuilder(up: up.leafBuilder)
		            }
		            return Detail_Scope(leafBuilder: leafBuilder)
		        }
		        @inline(never) func __safeDI_leafBuilder(up: __safeDI_ApiCarrier_Leaf<any Api>) -> Leaf {
		            let api: any Api = up.api()
		            return Leaf(api: api)
		        }
		        @inline(never) func __safeDI_detailBuilder(up: __safeDI_ApiCarrier_Detail<any Api>) -> Detail {
		            let scopeBuilder = Instantiator<Detail_Scope> {
		                __safeDI_scopeBuilder(up: up.scopeBuilder)
		            }
		            return Detail(scopeBuilder: scopeBuilder)
		        }
		        let detailBuilder = Instantiator<Detail> {
		            __safeDI_detailBuilder(up: __safeDI_apiBuilder.detailBuilder)
		        }
		        self.init(detailBuilder: detailBuilder)
		    }
		}

		public typealias __safeDI_Feature_Home = Home

		extension Home {
		    public enum __safeDI_Home_5E00940DB1757F7F {}
		}
		""")
		#expect(output.modules["App"]?.generatedFiles["App.swift"] == generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public convenience init() {
		        func __safeDI_apiBuilder() -> __safeDI_Feature_Home.__safeDI_ApiCarrier<__safeDI_Feature_Home.__safeDI_ApiBuilt> {
		            .init(detailBuilder: __safeDI_detailBuilder())
		        }
		        func __safeDI_detailBuilder() -> __safeDI_Feature_Home.__safeDI_ApiCarrier_Detail<__safeDI_Feature_Home.__safeDI_ApiBuilt> {
		            .init(scopeBuilder: __safeDI_scopeBuilder())
		        }
		        func __safeDI_scopeBuilder() -> __safeDI_Feature_Home.__safeDI_ApiCarrier_Detail_Scope<__safeDI_Feature_Home.__safeDI_ApiBuilt> {
		            .init(leafBuilder: __safeDI_leafBuilder())
		        }
		        func __safeDI_leafBuilder() -> __safeDI_Feature_Home.__safeDI_ApiCarrier_Leaf<__safeDI_Feature_Home.__safeDI_ApiBuilt> {
		            .init(api: { LiveApi() })
		        }
		        func __safeDI_home() -> Home {
		            _ = Home.__safeDI_Home_5E00940DB1757F7F.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Home(__safeDI_apiBuilder: __safeDI_apiBuilder())
		        }
		        let home: Home = __safeDI_home()
		        self.init(home: home)
		    }
		}
		""")
		try Self.expectCompiles(output)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_callsSeam_whenCallingModuleRenamesItsTypeNamedLikeSeam() async throws {
		// The remedy of `generate_reportsDuplicateName_whenCallingModuleDeclaresInstantiableNamedLikeSeam`: `App`'s type,
		// renamed `AppHome`, no longer shares the seam's name, and `App` calls `Home`.
		let output = try await executeSafeDIToolMultiModuleTest(modules: Self.modules(appTypes: [seamFixtureType(named: "AppHome", isFinalClass: true, declarations: [])]), integration: .moduleInfo, compileVerification: .returningOutcomeOnly, filesToDelete: &filesToDelete)

		#expect(output.modules["Feature"]?.generatedFiles["Feature.swift"] == generatedFileHeader + """
		extension Home {
		    public typealias __safeDI_ApiBuilt = any Api

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_ApiCarrier<__safeDI_Built> {
		        public let detailBuilder: __safeDI_ApiCarrier_Detail<__safeDI_Built>

		        public init(detailBuilder: __safeDI_ApiCarrier_Detail<__safeDI_Built>) {
		            self.detailBuilder = detailBuilder
		        }
		    }

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_ApiCarrier_Detail<__safeDI_Built> {
		        public let leafBuilder: __safeDI_ApiCarrier_Leaf<__safeDI_Built>

		        public init(leafBuilder: __safeDI_ApiCarrier_Leaf<__safeDI_Built>) {
		            self.leafBuilder = leafBuilder
		        }
		    }

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_ApiCarrier_Leaf<__safeDI_Built> {
		        public let api: () -> __safeDI_Built

		        public init(api: @escaping () -> __safeDI_Built) {
		            self.api = api
		        }
		    }

		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
		    public convenience init(__safeDI_apiBuilder: __safeDI_ApiCarrier<__safeDI_ApiBuilt>) {
		        @inline(never) func __safeDI_leafBuilder(up: __safeDI_ApiCarrier_Leaf<any Api>) -> Leaf {
		            let api: any Api = up.api()
		            return Leaf(api: api)
		        }
		        @inline(never) func __safeDI_detailBuilder(up: __safeDI_ApiCarrier_Detail<any Api>) -> Detail {
		            let leafBuilder = Instantiator<Leaf> {
		                __safeDI_leafBuilder(up: up.leafBuilder)
		            }
		            return Detail(leafBuilder: leafBuilder)
		        }
		        let detailBuilder = Instantiator<Detail> {
		            __safeDI_detailBuilder(up: __safeDI_apiBuilder.detailBuilder)
		        }
		        self.init(detailBuilder: detailBuilder)
		    }
		}

		public typealias __safeDI_Feature_Home = Home

		extension Home {
		    public enum __safeDI_Home_3768984570F7981B {}
		}
		""")
		#expect(output.modules["App"]?.generatedFiles["App.swift"] == generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public convenience init() {
		        func __safeDI_apiBuilder() -> __safeDI_Feature_Home.__safeDI_ApiCarrier<__safeDI_Feature_Home.__safeDI_ApiBuilt> {
		            .init(detailBuilder: __safeDI_detailBuilder())
		        }
		        func __safeDI_detailBuilder() -> __safeDI_Feature_Home.__safeDI_ApiCarrier_Detail<__safeDI_Feature_Home.__safeDI_ApiBuilt> {
		            .init(leafBuilder: __safeDI_leafBuilder())
		        }
		        func __safeDI_leafBuilder() -> __safeDI_Feature_Home.__safeDI_ApiCarrier_Leaf<__safeDI_Feature_Home.__safeDI_ApiBuilt> {
		            .init(api: { LiveApi() })
		        }
		        func __safeDI_home() -> Home {
		            _ = Home.__safeDI_Home_3768984570F7981B.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Home(__safeDI_apiBuilder: __safeDI_apiBuilder())
		        }
		        let home: Home = __safeDI_home()
		        self.init(home: home)
		    }
		}
		""")
		try Self.expectCompiles(output)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_spellsUsersTypeNamedBuilt_whenPlaceForwardsIt() async throws {
		// `Leaf`'s place `apiBuilder` forwards `Feature`'s own type `Built`, which each builder struct's member and no-scope
		// initializer spell beside the struct's generic parameter, named `__safeDI_Built` so that `Built` names the person's
		// type inside the struct.
		let output = try await executeSafeDIToolMultiModuleTest(modules: Self.modules(featureTypes: [Self.built], leafDeclarations: [#"@Instantiated(fulfilledByType: "LiveApi") public let apiBuilder: ErasedInstantiator<Built, any Api>"#], liveApiDeclarations: ["@Forwarded public let built: Built"]), integration: .moduleInfo, compileVerification: .returningOutcomeOnly, filesToDelete: &filesToDelete)

		#expect(output.modules["Feature"]?.generatedFiles["Feature.swift"] == generatedFileHeader + """
		extension Home {
		    public typealias __safeDI_LiveApi_ApiBuilt = any Api

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_LiveApi_ApiCarrier<__safeDI_Built> {
		        public let detailBuilder: __safeDI_LiveApi_ApiCarrier_Detail<__safeDI_Built>

		        public init(detailBuilder: __safeDI_LiveApi_ApiCarrier_Detail<__safeDI_Built>) {
		            self.detailBuilder = detailBuilder
		        }
		    }

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_LiveApi_ApiCarrier_Detail<__safeDI_Built> {
		        public let leafBuilder: __safeDI_LiveApi_ApiCarrier_Leaf<__safeDI_Built>

		        public init(leafBuilder: __safeDI_LiveApi_ApiCarrier_Leaf<__safeDI_Built>) {
		            self.leafBuilder = leafBuilder
		        }
		    }

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_LiveApi_ApiCarrier_Leaf<__safeDI_Built> {
		        public let apiBuilder: () -> ErasedInstantiator<Built, __safeDI_Built>.Builder

		        public init(apiBuilder: @escaping () -> ErasedInstantiator<Built, __safeDI_Built>.Builder) {
		            self.apiBuilder = apiBuilder
		        }
		    }

		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
		    public convenience init(__safeDI_liveApi_ApiBuilder: __safeDI_LiveApi_ApiCarrier<__safeDI_LiveApi_ApiBuilt>) {
		        @inline(never) func __safeDI_leafBuilder(up: __safeDI_LiveApi_ApiCarrier_Leaf<any Api>) -> Leaf {
		            let apiBuilder = ErasedInstantiator<Built, any Api>(up.apiBuilder())
		            return Leaf(apiBuilder: apiBuilder)
		        }
		        @inline(never) func __safeDI_detailBuilder(up: __safeDI_LiveApi_ApiCarrier_Detail<any Api>) -> Detail {
		            let leafBuilder = Instantiator<Leaf> {
		                __safeDI_leafBuilder(up: up.leafBuilder)
		            }
		            return Detail(leafBuilder: leafBuilder)
		        }
		        let detailBuilder = Instantiator<Detail> {
		            __safeDI_detailBuilder(up: __safeDI_liveApi_ApiBuilder.detailBuilder)
		        }
		        self.init(detailBuilder: detailBuilder)
		    }
		}

		public typealias __safeDI_Feature_Home = Home

		extension Home {
		    public enum __safeDI_Home_9134C880C0249592 {}
		}
		""")
		#expect(output.modules["App"]?.generatedFiles["App.swift"] == generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public convenience init() {
		        func __safeDI_liveApi_ApiBuilder() -> __safeDI_Feature_Home.__safeDI_LiveApi_ApiCarrier<any Api> {
		            .init(detailBuilder: __safeDI_detailBuilder())
		        }
		        func __safeDI_detailBuilder() -> __safeDI_Feature_Home.__safeDI_LiveApi_ApiCarrier_Detail<any Api> {
		            .init(leafBuilder: __safeDI_leafBuilder())
		        }
		        func __safeDI_leafBuilder() -> __safeDI_Feature_Home.__safeDI_LiveApi_ApiCarrier_Leaf<any Api> {
		            .init(apiBuilder: { { __safeDI_apiBuilder(built: $0) } })
		        }
		        func __safeDI_apiBuilder(built: Built) -> LiveApi {
		            LiveApi(built: built)
		        }
		        func __safeDI_home() -> Home {
		            _ = Home.__safeDI_Home_9134C880C0249592.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Home(__safeDI_liveApi_ApiBuilder: __safeDI_liveApi_ApiBuilder())
		        }
		        let home: Home = __safeDI_home()
		        self.init(home: home)
		    }
		}
		""")
		try Self.expectCompiles(output)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_spellsUsersTypeNamedBuilt_whenPlaceForwardsItInTuple() async throws {
		// As `generate_spellsUsersTypeNamedBuilt_whenPlaceForwardsIt`, with `Built` an element of the tuple `apiBuilder`
		// forwards.
		let output = try await executeSafeDIToolMultiModuleTest(modules: Self.modules(featureTypes: [Self.built], leafDeclarations: [#"@Instantiated(fulfilledByType: "LiveApi") public let apiBuilder: ErasedInstantiator<(built: Built, id: Int), any Api>"#], liveApiDeclarations: ["@Forwarded public let built: Built", "@Forwarded public let id: Int"]), integration: .moduleInfo, compileVerification: .returningOutcomeOnly, filesToDelete: &filesToDelete)

		#expect(output.modules["Feature"]?.generatedFiles["Feature.swift"] == generatedFileHeader + """
		extension Home {
		    public typealias __safeDI_LiveApi_ApiBuilt = any Api

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_LiveApi_ApiCarrier<__safeDI_Built> {
		        public let detailBuilder: __safeDI_LiveApi_ApiCarrier_Detail<__safeDI_Built>

		        public init(detailBuilder: __safeDI_LiveApi_ApiCarrier_Detail<__safeDI_Built>) {
		            self.detailBuilder = detailBuilder
		        }
		    }

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_LiveApi_ApiCarrier_Detail<__safeDI_Built> {
		        public let leafBuilder: __safeDI_LiveApi_ApiCarrier_Leaf<__safeDI_Built>

		        public init(leafBuilder: __safeDI_LiveApi_ApiCarrier_Leaf<__safeDI_Built>) {
		            self.leafBuilder = leafBuilder
		        }
		    }

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_LiveApi_ApiCarrier_Leaf<__safeDI_Built> {
		        public let apiBuilder: () -> ErasedInstantiator<(built: Built, id: Int), __safeDI_Built>.Builder

		        public init(apiBuilder: @escaping () -> ErasedInstantiator<(built: Built, id: Int), __safeDI_Built>.Builder) {
		            self.apiBuilder = apiBuilder
		        }
		    }

		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
		    public convenience init(__safeDI_liveApi_ApiBuilder: __safeDI_LiveApi_ApiCarrier<__safeDI_LiveApi_ApiBuilt>) {
		        @inline(never) func __safeDI_leafBuilder(up: __safeDI_LiveApi_ApiCarrier_Leaf<any Api>) -> Leaf {
		            let apiBuilder = ErasedInstantiator<(built: Built, id: Int), any Api>(up.apiBuilder())
		            return Leaf(apiBuilder: apiBuilder)
		        }
		        @inline(never) func __safeDI_detailBuilder(up: __safeDI_LiveApi_ApiCarrier_Detail<any Api>) -> Detail {
		            let leafBuilder = Instantiator<Leaf> {
		                __safeDI_leafBuilder(up: up.leafBuilder)
		            }
		            return Detail(leafBuilder: leafBuilder)
		        }
		        let detailBuilder = Instantiator<Detail> {
		            __safeDI_detailBuilder(up: __safeDI_liveApi_ApiBuilder.detailBuilder)
		        }
		        self.init(detailBuilder: detailBuilder)
		    }
		}

		public typealias __safeDI_Feature_Home = Home

		extension Home {
		    public enum __safeDI_Home_98BA726F198227ED {}
		}
		""")
		#expect(output.modules["App"]?.generatedFiles["App.swift"] == generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public convenience init() {
		        func __safeDI_liveApi_ApiBuilder() -> __safeDI_Feature_Home.__safeDI_LiveApi_ApiCarrier<any Api> {
		            .init(detailBuilder: __safeDI_detailBuilder())
		        }
		        func __safeDI_detailBuilder() -> __safeDI_Feature_Home.__safeDI_LiveApi_ApiCarrier_Detail<any Api> {
		            .init(leafBuilder: __safeDI_leafBuilder())
		        }
		        func __safeDI_leafBuilder() -> __safeDI_Feature_Home.__safeDI_LiveApi_ApiCarrier_Leaf<any Api> {
		            .init(apiBuilder: { { __safeDI_apiBuilder(built: $0.built, id: $0.id) } })
		        }
		        func __safeDI_apiBuilder(built: Built, id: Int) -> LiveApi {
		            LiveApi(built: built, id: id)
		        }
		        func __safeDI_home() -> Home {
		            _ = Home.__safeDI_Home_98BA726F198227ED.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Home(__safeDI_liveApi_ApiBuilder: __safeDI_liveApi_ApiBuilder())
		        }
		        let home: Home = __safeDI_home()
		        self.init(home: home)
		    }
		}
		""")
		try Self.expectCompiles(output)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_reportsDuplicateName_whenCallingModuleDeclaresInstantiableNamedLikeSeam() async {
		// `App` declares an @Instantiable `Home` beside `Feature`'s seam `Home`, which it can name too: the duplicate-name
		// error, whose remedy is to rename one.
		let message = "error: `Home` is declared in modules `App` and `Feature`. SafeDI tells apart by name the @Instantiable types a module can name, and every type declared with `generateDependencyTree: true` or `generateMock: .public` that a run reads. Rename one."
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]?["Home.swift"] ?? ""):3:1: \(message)
			\(fixtures["Feature"]?["Home.swift"] ?? ""):1:1: \(message)
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(
				modules: Self.modules(liveApiDeclarations: [], appTypes: [seamFixtureType(named: "Home", isFinalClass: true, declarations: [])]),
				integration: .moduleInfo,
				compileVerification: .skipped,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_namesDispatcherLikeBuilderFunction_whenSeamHoldsPropertyNamedLikeDispatcher() async throws {
		// `Home`, a seam with a place, holds `Detail` in `serviceBuilder_Other`, whose builder function is
		// `__safeDI_serviceBuilder_Other`, and calls `Other`, a seam of `Lib` whose place `Home` fills with `LiveService`. The
		// call's dispatcher of `Other`'s `serviceBuilder` takes that name first, so the builder function of
		// `serviceBuilder_Other`, which the scope declares after the call, takes the name of the type it builds after it,
		// `__safeDI_serviceBuilder_Other_Detail`.
		let lib = [
			"public protocol Service: AnyObject {}",
			seamFixtureType(named: "Gadget", isFinalClass: true, declarations: ["@Instantiated public let service: any Service"]),
			seamFixtureType(named: "Other", isSeam: true, isFinalClass: true, declarations: ["@Instantiated public let gadgetBuilder: Instantiator<Gadget>"]),
		]
		let feature = [
			"public protocol Api: AnyObject {}",
			seamFixtureType(named: "LiveService", isFinalClass: true, declarations: [], conformances: ", Service")
				.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [Service.self])\n"),
			seamFixtureType(named: "Detail", isFinalClass: true, declarations: ["@Instantiated public let api: any Api"]),
			seamFixtureType(named: "Home", isSeam: true, isFinalClass: true, declarations: ["@Instantiated public let serviceBuilder_Other: Instantiator<Detail>", "@Instantiated public let other: Other"]),
		]
		let app = [
			seamFixtureType(named: "LiveApi", isFinalClass: true, declarations: [], conformances: ", Api")
				.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [Api.self])\n"),
			seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated public let home: Home"]),
		]
		let output = try await executeSafeDIToolMultiModuleTest(modules: [
			ModuleFixture(name: "Lib", packageName: "Shop", swiftFileContent: lib),
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: feature.map { "import Lib\n\n" + $0 }, dependencies: ["Lib"]),
			ModuleFixture(name: "App", packageName: "Other", swiftFileContent: app.map { "import Feature\nimport Lib\n\n" + $0 }, dependencies: ["Feature", "Lib"]),
		], integration: .moduleInfo, compileVerification: .returningOutcomeOnly, filesToDelete: &filesToDelete)

		#expect(output.modules["Feature"]?.generatedFiles["Feature.swift"] == generatedFileHeader + """
		#if canImport(Lib)
		import Lib
		#endif

		extension Home {
		    public typealias __safeDI_ApiBuilt = any Api

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_ApiCarrier<__safeDI_Built> {
		        public let serviceBuilder_Other: (Other) -> __safeDI_ApiCarrier_Detail<__safeDI_Built>

		        public init(serviceBuilder_Other: @escaping (Other) -> __safeDI_ApiCarrier_Detail<__safeDI_Built>) {
		            self.serviceBuilder_Other = serviceBuilder_Other
		        }
		    }

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_ApiCarrier_Detail<__safeDI_Built> {
		        public let api: () -> __safeDI_Built

		        public init(api: @escaping () -> __safeDI_Built) {
		            self.api = api
		        }
		    }

		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
		    public convenience init(__safeDI_apiBuilder: __safeDI_ApiCarrier<__safeDI_ApiBuilt>) {
		        @inline(never) func __safeDI_serviceBuilder() -> __safeDI_Lib_Other.__safeDI_ServiceCarrier<__safeDI_Lib_Other.__safeDI_ServiceBuilt> {
		            .init(gadgetBuilder: __safeDI_gadgetBuilder())
		        }
		        @inline(never) func __safeDI_gadgetBuilder() -> __safeDI_Lib_Other.__safeDI_ServiceCarrier_Gadget<__safeDI_Lib_Other.__safeDI_ServiceBuilt> {
		            .init(service: { LiveService() })
		        }
		        @inline(never) func __safeDI_other() -> Other {
		            _ = Other.__safeDI_Other_A0298DBB0B47435B.self // If this line does not compile, compile the code SafeDI generates for module Lib into Lib: under Bazel, add Lib’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Other(__safeDI_serviceBuilder: __safeDI_serviceBuilder())
		        }
		        let other: Other = __safeDI_other()
		        @inline(never) func __safeDI_serviceBuilder_Other(up: __safeDI_ApiCarrier_Detail<any Api>) -> Detail {
		            let api: any Api = up.api()
		            return Detail(api: api)
		        }
		        let __safeDI_apiBuilder_serviceBuilder_Other = __safeDI_apiBuilder.serviceBuilder_Other(other)
		        let serviceBuilder_Other = Instantiator<Detail> {
		            __safeDI_serviceBuilder_Other(up: __safeDI_apiBuilder_serviceBuilder_Other)
		        }
		        self.init(serviceBuilder_Other: serviceBuilder_Other, other: other)
		    }
		}

		public typealias __safeDI_Feature_Home = Home

		extension Home {
		    public enum __safeDI_Home_6BD423EEED951EF8 {}
		}
		""")
		try Self.expectCompiles(output)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_namesDispatcherApart_whenSeamBindsValuesNamedLikeIt() async throws {
		// `Home`, a seam whose place is of `service`, holds `Detail` in `Other_Gadget_Scope`, so it binds the values its
		// builder hands that level as `__safeDI_serviceBuilder_Other_Gadget_Scope`, and calls `Other`, a seam of `Lib` whose
		// place of `Service` `Home` fills with `LiveService`. The call's dispatcher of `Other`'s `Gadget` level would take
		// that name in the same scope, which declares the binding, so it takes `_`: a call's names are claimed apart from
		// the names the seam whose tree holds it binds for its builders.
		let lib = [
			"public protocol Service: AnyObject {}",
			seamFixtureType(named: "Gadget", isFinalClass: true, declarations: ["@Instantiated public let service: any Service"]),
			seamFixtureType(named: "Other", isSeam: true, isFinalClass: true, declarations: ["@Instantiated public let gadgetBuilder: Instantiator<Gadget>"]),
		]
		let feature = [
			"public protocol service: AnyObject {}",
			seamFixtureType(named: "LiveService", isFinalClass: true, declarations: [], conformances: ", Service")
				.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [Service.self])\n"),
			seamFixtureType(named: "Detail", isFinalClass: true, declarations: ["@Instantiated public let api: any service"]),
			seamFixtureType(named: "Home", isSeam: true, isFinalClass: true, declarations: ["@Instantiated public let Other_Gadget_Scope: Instantiator<Detail>", "@Instantiated public let other: Other"]),
		]
		let app = [
			seamFixtureType(named: "LiveApi", isFinalClass: true, declarations: [], conformances: ", service")
				.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [service.self])\n"),
			seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated public let home: Home"]),
		]
		let output = try await executeSafeDIToolMultiModuleTest(modules: [
			ModuleFixture(name: "Lib", packageName: "Shop", swiftFileContent: lib),
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: feature.map { "import Lib\n\n" + $0 }, dependencies: ["Lib"]),
			ModuleFixture(name: "App", packageName: "Other", swiftFileContent: app.map { "import Feature\nimport Lib\n\n" + $0 }, dependencies: ["Feature", "Lib"]),
		], integration: .moduleInfo, compileVerification: .returningOutcomeOnly, filesToDelete: &filesToDelete)

		#expect(output.modules["Feature"]?.generatedFiles["Feature.swift"] == generatedFileHeader + """
		#if canImport(Lib)
		import Lib
		#endif

		extension Home {
		    public typealias __safeDI_serviceBuilt = any service

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_serviceCarrier<__safeDI_Built> {
		        public let Other_Gadget_Scope: (Other) -> __safeDI_serviceCarrier_Detail<__safeDI_Built>

		        public init(Other_Gadget_Scope: @escaping (Other) -> __safeDI_serviceCarrier_Detail<__safeDI_Built>) {
		            self.Other_Gadget_Scope = Other_Gadget_Scope
		        }
		    }

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_serviceCarrier_Detail<__safeDI_Built> {
		        public let api: () -> __safeDI_Built

		        public init(api: @escaping () -> __safeDI_Built) {
		            self.api = api
		        }
		    }

		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
		    public convenience init(__safeDI_serviceBuilder: __safeDI_serviceCarrier<__safeDI_serviceBuilt>) {
		        @inline(never) func __safeDI_serviceBuilder_() -> __safeDI_Lib_Other.__safeDI_ServiceCarrier<__safeDI_Lib_Other.__safeDI_ServiceBuilt> {
		            .init(gadgetBuilder: __safeDI_gadgetBuilder())
		        }
		        @inline(never) func __safeDI_gadgetBuilder() -> __safeDI_Lib_Other.__safeDI_ServiceCarrier_Gadget<__safeDI_Lib_Other.__safeDI_ServiceBuilt> {
		            .init(service: { LiveService() })
		        }
		        @inline(never) func __safeDI_other() -> Other {
		            _ = Other.__safeDI_Other_A0298DBB0B47435B.self // If this line does not compile, compile the code SafeDI generates for module Lib into Lib: under Bazel, add Lib’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Other(__safeDI_serviceBuilder: __safeDI_serviceBuilder_())
		        }
		        let other: Other = __safeDI_other()
		        @inline(never) func __safeDI_Other_Gadget_Scope(up: __safeDI_serviceCarrier_Detail<any service>) -> Detail {
		            let api: any service = up.api()
		            return Detail(api: api)
		        }
		        let __safeDI_serviceBuilder_Other_Gadget_Scope = __safeDI_serviceBuilder.Other_Gadget_Scope(other)
		        let Other_Gadget_Scope = Instantiator<Detail> {
		            __safeDI_Other_Gadget_Scope(up: __safeDI_serviceBuilder_Other_Gadget_Scope)
		        }
		        self.init(Other_Gadget_Scope: Other_Gadget_Scope, other: other)
		    }
		}

		public typealias __safeDI_Feature_Home = Home

		extension Home {
		    public enum __safeDI_Home_A4844F28C2D59E46 {}
		}
		""")
		try Self.expectCompiles(output)
	}

	// MARK: Private

	private var filesToDelete: [URL]

	private static let detailBuilder = "@Instantiated public let detailBuilder: Instantiator<Detail>"

	/// `Built`, a type of `Feature`'s named like the builder struct's generic parameter without its prefix.
	private static let built = "public final class Built {\n    public init() {}\n}"

	/// `Feature`, declaring `Home` with `homeDeclarations`, `Detail` with `detailDeclarations`, `Leaf` with
	/// `leafDeclarations`, `Api` and `featureTypes`, and `App`, declaring `LiveApi` with `liveApiDeclarations`, `Root` and
	/// `appTypes`.
	private static func modules(
		homeDeclarations: [String] = [detailBuilder],
		featureTypes: [String] = [],
		detailDeclarations: [String] = ["@Instantiated public let leafBuilder: Instantiator<Leaf>"],
		leafDeclarations: [String] = ["@Instantiated public let api: any Api"],
		liveApiDeclarations: [String] = [],
		appTypes: [String] = [],
	) -> [ModuleFixture] {
		let feature = [
			"public protocol Api: AnyObject {}",
			seamFixtureType(named: "Leaf", isFinalClass: true, declarations: leafDeclarations),
			seamFixtureType(named: "Detail", isFinalClass: true, declarations: detailDeclarations),
			seamFixtureType(named: "Home", isSeam: true, isFinalClass: true, declarations: homeDeclarations),
		] + featureTypes
		let app = [
			seamFixtureType(named: "LiveApi", isFinalClass: true, declarations: liveApiDeclarations, conformances: ", Api")
				.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [Api.self])\n"),
			seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated public let home: Home"]),
		] + appTypes
		return [
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: feature),
			ModuleFixture(name: "App", packageName: "Other", swiftFileContent: app.map { "import Feature\n\n" + $0 }, dependencies: ["Feature"]),
		]
	}

	/// Expects every module of `output` to have compiled, where compile verification is enabled.
	private static func expectCompiles(_ output: MultiModuleTestOutput, sourceLocation: SourceLocation = #_sourceLocation) throws {
		guard compileVerificationIsEnabled else { return }
		let compilation = try #require(output.compilation, sourceLocation: sourceLocation)
		for module in compilation.modules {
			#expect(module.result.exitCode == 0, "\(module.moduleName): \(module.result.stderr)", sourceLocation: sourceLocation)
		}
	}
}
