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

/// A call in a seam's own tree, made in a `@Sendable` builder function, that fills a place of the called seam whose fill
/// builds a place of the calling seam: the calling seam's builder struct is read at the call's level at the top of the
/// function, before the call hands it up to the fill.
struct SafeDIToolSeamFilledCallMemberCallTests: ~Copyable {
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
	mutating func generate_bindsCallingSeamsLevelBeforeCall_whenSendableBuilderInSeamsOwnTreeCallsSeamWhoseFillBuildsCallingSeamsPlace() async throws {
		// The seam's own root is laid out from its node records, with its filled call's records made.
		let output = try await NodeRecordsObservation.$laysOutRoots.withValue(true) {
			try await NodeRecordsObservation.$recordsFilledCallsInSeamTrees.withValue(true) {
				try await executeSafeDIToolMultiModuleTest(modules: Self.modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
			}
		}
		#expect(output.modules["Feature"]?.generatedFiles == [
			"Feature.swift": generatedFileHeader + """
			#if canImport(Session)
			import Session
			#endif

			extension Host {
			    nonisolated public enum SafeDIScope_Service {
			        nonisolated public enum DeepImpl_Scope {
			            nonisolated public struct service_Values {}

			            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			                public let service: (service_Values) -> __safeDI_Built

			                public init(service: @escaping (service_Values) -> __safeDI_Built) {
			                    self.service = service
			                }
			            }
			        }
			    }

			    nonisolated public enum SafeDISendableScope_Service {
			        nonisolated public struct deepBuilder_deepServiceBuilder_Values: Sendable {}

			        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			        nonisolated public struct __safeDI_Builder<__safeDI_Built>: Sendable {
			            public let deepBuilder_deepServiceBuilder: @Sendable (deepBuilder_deepServiceBuilder_Values) -> Deep.__safeDI_DeepServiceCarrier<SafeDIScope_Service.DeepImpl_Scope.__safeDI_Builder<__safeDI_Built>>

			            public init(deepBuilder_deepServiceBuilder: @escaping @Sendable (deepBuilder_deepServiceBuilder_Values) -> Deep.__safeDI_DeepServiceCarrier<SafeDIScope_Service.DeepImpl_Scope.__safeDI_Builder<__safeDI_Built>>) {
			                self.deepBuilder_deepServiceBuilder = deepBuilder_deepServiceBuilder
			            }
			        }
			    }

			    // SafeDI counts `Service` as `public`: no module it reads declares it narrower. If `Service` is `package` in a first-party module, run SafeDI on that module and list it among this module’s SafeDI dependencies.
			    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
			    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
			    public convenience init(__safeDI_serviceSendableBuilder: SafeDISendableScope_Service.__safeDI_Builder<any Service>) {
			        @inline(never) @Sendable nonisolated func __safeDI_deepBuilder() -> Deep {
			            let __safeDI_serviceSendableBuilder_deepBuilder_deepServiceBuilder = __safeDI_serviceSendableBuilder.deepBuilder_deepServiceBuilder(SafeDISendableScope_Service.deepBuilder_deepServiceBuilder_Values())
			            _ = Deep.__safeDI_Deep_65E54ED846111223.self // If this line does not compile, compile the code SafeDI generates for module Session into Session: under Bazel, add Session’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            @inline(never) func __safeDI_deepServiceBuilder_Deep_deepService(__safeDI_deepBuilder_deepServiceBuilder: SafeDIScope_Service.DeepImpl_Scope.__safeDI_Builder<any Service>) -> any DeepService {
			                @inline(never) func __safeDI_deepService() -> DeepImpl {
			                    let service: any Service = __safeDI_deepBuilder_deepServiceBuilder.service(SafeDIScope_Service.DeepImpl_Scope.service_Values())
			                    return DeepImpl(service: service)
			                }
			                let deepService: any DeepService = __safeDI_deepService()
			                return deepService
			            }
			            @inline(never) func __safeDI_deepServiceBuilder_Deep(up: Deep.__safeDI_DeepServiceCarrier<SafeDIScope_Service.DeepImpl_Scope.__safeDI_Builder<any Service>>) -> Deep.__safeDI_DeepServiceCarrier<any DeepService> {
			                .init(deepService: { __safeDI_deepServiceBuilder_Deep_deepService(__safeDI_deepBuilder_deepServiceBuilder: up.deepService()) })
			            }
			            return Deep(__safeDI_deepServiceBuilder: __safeDI_deepServiceBuilder_Deep(up: __safeDI_serviceSendableBuilder_deepBuilder_deepServiceBuilder))
			        }
			        let deepBuilder = SendableInstantiator<Deep>(__safeDI_deepBuilder)
			        self.init(deepBuilder: deepBuilder)
			    }
			}

			extension Host {
			    public enum __safeDI_Host_8FC75F00916A4675 {}
			}
			""",
		])
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// `Session` declares `Deep`, a seam whose `deepService` is a hole. `Feature` declares `Host`, a seam that builds `Deep`
	/// from a `@Sendable` builder and whose `service` is a hole, and `DeepImpl`, which fills `Deep`'s hole and builds a
	/// `service` of its own. `App` fills `Host`'s hole.
	private static let modules = [
		ModuleFixture(name: "Session", packageName: "Shop", swiftFileContent: [
			"public protocol Service: Sendable {}",
			"public protocol DeepService: Sendable {}",
			seamFixtureType(named: "Deep", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let deepService: any DeepService"], conformances: ", Sendable"),
		]),
		ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
			seamFixtureType(named: "DeepImpl", isFinalClass: true, declarations: ["@Instantiated let service: any Service"], conformances: ", DeepService, Sendable")
				.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [DeepService.self])\n"),
			seamFixtureType(named: "Host", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let deepBuilder: SendableInstantiator<Deep>"], conformances: ", Sendable"),
		].map { "import Session\n\n" + $0 }, dependencies: ["Session"]),
		ModuleFixture(name: "App", packageName: "Other", swiftFileContent: [
			seamFixtureType(named: "ServiceImpl", isFinalClass: true, declarations: [], conformances: ", Service, Sendable")
				.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [Service.self])\n"),
		].map { "import Session\nimport Feature\n\n" + $0 }, dependencies: ["Session", "Feature"]),
	]
}
