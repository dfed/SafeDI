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

/// A root that holds one seam in an `Instantiator` and in a `SendableInstantiator`, whose fill builds a type that holds the
/// seam again in an `Instantiator` of the root’s label, so the call inside the fill closes a cycle on the root’s plain
/// call. Each call fills the seam’s place with a function of its own family: the `@Sendable` call’s fill declares its own
/// builder of the seam, since no `@Sendable` function can capture the root’s plain one, and the plain call’s fill calls the
/// root’s plain builder by name.
struct SafeDIToolSeamFillBuildingSeamHeldPlainlyAndSendablyTests: ~Copyable {
	// MARK: Initialization

	init() {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try? FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: Tests

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsEachCallInItsOwnFamily_whenRootHoldsSeamPlainlyAndSendablyAndFillBuildsItAgain(sendableBuilderFirst: Bool) async throws {
		let rootDeclarations = ["@Instantiated let panelBuilder: Instantiator<Panel>", "@Instantiated let panelSendableBuilder: SendableInstantiator<Panel>"]
		let output = try await executeSafeDIToolMultiModuleTest(modules: [
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
				"public protocol Service: Sendable {}",
				seamFixtureType(named: "Panel", isSeam: true, declarations: ["@Instantiated let service: any Service"], conformances: ", @unchecked Sendable"),
			]),
			ModuleFixture(name: "App", packageName: "Other", swiftFileContent: [
				seamFixtureType(named: "DefaultService", declarations: ["@Instantiated let panelBuilder: Instantiator<Panel>"], conformances: ", @unchecked Sendable, Service")
					.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [Service.self])\n"),
				seamFixtureType(named: "Root", isRoot: true, declarations: sendableBuilderFirst ? rootDeclarations.reversed() : rootDeclarations),
			].map { "import Feature\n\n" + $0 }, dependencies: ["Feature"]),
		], integration: .moduleInfo, filesToDelete: &filesToDelete)
		expectGeneratedFiles(output.modules["App"]?.generatedFiles, ["App.swift": generatedFileHeader + (sendableBuilderFirst ? Self.expectedAppWhenSendableBuilderIsFirst : Self.expectedApp)])
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// The plain call’s fill holds the call that builds `Panel` again, which closes on the root’s plain builder function by
	/// name; the `@Sendable` call’s fill declares a builder function of its own, which closes on itself.
	private static let expectedApp =
		"""
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public init() {
		        func __safeDI_panelBuilder() -> Panel {
		            _ = Panel.__safeDI_Panel_0C95A208935C529F.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            func __safeDI_serviceBuilder_Panel_service() -> any Service {
		                func __safeDI_service() -> DefaultService {
		                    let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
		                    return DefaultService(panelBuilder: panelBuilder)
		                }
		                let service: any Service = __safeDI_service()
		                return service
		            }
		            func __safeDI_serviceBuilder_Panel() -> Panel.__safeDI_ServiceCarrier<any Service> {
		                .init(service: { __safeDI_serviceBuilder_Panel_service() })
		            }
		            return Panel(__safeDI_serviceBuilder: __safeDI_serviceBuilder_Panel())
		        }
		        let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
		        @Sendable nonisolated func __safeDI_panelSendableBuilder() -> Panel {
		            _ = Panel.__safeDI_Panel_0C95A208935C529F.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            func __safeDI_serviceBuilder_Panel_service() -> any Service {
		                func __safeDI_service() -> DefaultService {
		                    func __safeDI_panelBuilder() -> Panel {
		                        _ = Panel.__safeDI_Panel_0C95A208935C529F.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                        return Panel(__safeDI_serviceBuilder: __safeDI_serviceBuilder_Panel())
		                    }
		                    let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
		                    return DefaultService(panelBuilder: panelBuilder)
		                }
		                let service: any Service = __safeDI_service()
		                return service
		            }
		            func __safeDI_serviceBuilder_Panel() -> Panel.__safeDI_ServiceCarrier<any Service> {
		                .init(service: { __safeDI_serviceBuilder_Panel_service() })
		            }
		            return Panel(__safeDI_serviceBuilder: __safeDI_serviceBuilder_Panel())
		        }
		        let panelSendableBuilder = SendableInstantiator<Panel>(__safeDI_panelSendableBuilder)
		        self.init(panelBuilder: panelBuilder, panelSendableBuilder: panelSendableBuilder)
		    }
		}
		"""

	/// The `@Sendable` call is built first, so each call’s fill declares its own builder function of `Panel`.
	private static let expectedAppWhenSendableBuilderIsFirst =
		"""
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public init() {
		        @Sendable nonisolated func __safeDI_panelSendableBuilder() -> Panel {
		            _ = Panel.__safeDI_Panel_0C95A208935C529F.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            func __safeDI_serviceBuilder_Panel_service() -> any Service {
		                func __safeDI_service() -> DefaultService {
		                    func __safeDI_panelBuilder() -> Panel {
		                        _ = Panel.__safeDI_Panel_0C95A208935C529F.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                        return Panel(__safeDI_serviceBuilder: __safeDI_serviceBuilder_Panel())
		                    }
		                    let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
		                    return DefaultService(panelBuilder: panelBuilder)
		                }
		                let service: any Service = __safeDI_service()
		                return service
		            }
		            func __safeDI_serviceBuilder_Panel() -> Panel.__safeDI_ServiceCarrier<any Service> {
		                .init(service: { __safeDI_serviceBuilder_Panel_service() })
		            }
		            return Panel(__safeDI_serviceBuilder: __safeDI_serviceBuilder_Panel())
		        }
		        let panelSendableBuilder = SendableInstantiator<Panel>(__safeDI_panelSendableBuilder)
		        func __safeDI_panelBuilder() -> Panel {
		            _ = Panel.__safeDI_Panel_0C95A208935C529F.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            func __safeDI_serviceBuilder_Panel_service() -> any Service {
		                func __safeDI_service() -> DefaultService {
		                    func __safeDI_panelBuilder() -> Panel {
		                        _ = Panel.__safeDI_Panel_0C95A208935C529F.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                        return Panel(__safeDI_serviceBuilder: __safeDI_serviceBuilder_Panel())
		                    }
		                    let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
		                    return DefaultService(panelBuilder: panelBuilder)
		                }
		                let service: any Service = __safeDI_service()
		                return service
		            }
		            func __safeDI_serviceBuilder_Panel() -> Panel.__safeDI_ServiceCarrier<any Service> {
		                .init(service: { __safeDI_serviceBuilder_Panel_service() })
		            }
		            return Panel(__safeDI_serviceBuilder: __safeDI_serviceBuilder_Panel())
		        }
		        let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
		        self.init(panelSendableBuilder: panelSendableBuilder, panelBuilder: panelBuilder)
		    }
		}
		"""

	private func expectGeneratedFiles(_ generatedFiles: [String: String]?, _ expected: [String: String], sourceLocation: SourceLocation = #_sourceLocation) {
		#expect(generatedFiles == expected, sourceLocation: sourceLocation)
		if let generatedFiles, generatedFiles != expected {
			Issue.record(Comment(rawValue: generatedFiles.sorted { $0.key < $1.key }.map { "=== \($0.key)\n\($0.value)" }.joined(separator: "\n")), sourceLocation: sourceLocation)
		}
	}
}
