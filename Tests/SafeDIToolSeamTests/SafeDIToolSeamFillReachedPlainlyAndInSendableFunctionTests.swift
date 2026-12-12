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

/// A seam a root builds both plainly and inside a `Sendable` wrapper's function, whose fill builds the seam again: the fill
/// is one node of the root's world with both calls as parents, so the call inside it is reached on two routes, and on each
/// it names the functions of the call whose fill holds it there, spelled in that call's own function.
struct SafeDIToolSeamFillReachedPlainlyAndInSendableFunctionTests: ~Copyable {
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
	mutating func generate_namesEachRoutesEnclosingFunctions_whenFillBuildingSeamAgainIsReachedPlainlyAndInSendableFunction() async throws {
		let output = try await executeSafeDIToolMultiModuleTest(modules: [
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
				"public protocol Service: Sendable {}",
				seamFixtureType(named: "Screen", declarations: ["@Instantiated let service: any Service"], conformances: ", @unchecked Sendable"),
				seamFixtureType(named: "Panel", isSeam: true, declarations: ["@Instantiated let screen: Screen"], conformances: ", @unchecked Sendable"),
			]),
			ModuleFixture(name: "App", packageName: "Other", swiftFileContent: [
				seamFixtureType(named: "DefaultService", declarations: ["@Instantiated let panelBuilder: Instantiator<Panel>"], conformances: ", @unchecked Sendable, Service")
					.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [Service.self])\n"),
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let panel: Panel", "@Instantiated let panelSendableBuilder: SendableInstantiator<Panel>"]),
			].map { "import Feature\n\n" + $0 }, dependencies: ["Feature"]),
		], integration: .moduleInfo, filesToDelete: &filesToDelete)
		expectGeneratedFiles(output.modules["App"]?.generatedFiles, ["App.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public init() {
		        func __safeDI_panel() -> Panel {
		            _ = Panel.__safeDI_Panel_0B55343D1B24A58D.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            func __safeDI_serviceBuilder_Panel_Screen_Scope_service() -> any Service {
		                func __safeDI_service() -> DefaultService {
		                    func __safeDI_panelBuilder() -> Panel {
		                        _ = Panel.__safeDI_Panel_0B55343D1B24A58D.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                        return Panel(__safeDI_serviceBuilder: __safeDI_serviceBuilder_Panel())
		                    }
		                    let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
		                    return DefaultService(panelBuilder: panelBuilder)
		                }
		                let service: any Service = __safeDI_service()
		                return service
		            }
		            func __safeDI_serviceBuilder_Panel() -> Panel.__safeDI_ServiceCarrier<any Service> {
		                .init(screen: __safeDI_serviceBuilder_Panel_Screen_Scope())
		            }
		            func __safeDI_serviceBuilder_Panel_Screen_Scope() -> Panel.__safeDI_ServiceCarrier_Screen<any Service> {
		                .init(service: { __safeDI_serviceBuilder_Panel_Screen_Scope_service() })
		            }
		            return Panel(__safeDI_serviceBuilder: __safeDI_serviceBuilder_Panel())
		        }
		        let panel: Panel = __safeDI_panel()
		        @Sendable nonisolated func __safeDI_panelSendableBuilder() -> Panel {
		            _ = Panel.__safeDI_Panel_0B55343D1B24A58D.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            func __safeDI_serviceBuilder_Panel_Screen_Scope_service() -> any Service {
		                func __safeDI_service() -> DefaultService {
		                    func __safeDI_panelBuilder() -> Panel {
		                        _ = Panel.__safeDI_Panel_0B55343D1B24A58D.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                        return Panel(__safeDI_serviceBuilder: __safeDI_serviceBuilder_Panel())
		                    }
		                    let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
		                    return DefaultService(panelBuilder: panelBuilder)
		                }
		                let service: any Service = __safeDI_service()
		                return service
		            }
		            func __safeDI_serviceBuilder_Panel() -> Panel.__safeDI_ServiceCarrier<any Service> {
		                .init(screen: __safeDI_serviceBuilder_Panel_Screen_Scope())
		            }
		            func __safeDI_serviceBuilder_Panel_Screen_Scope() -> Panel.__safeDI_ServiceCarrier_Screen<any Service> {
		                .init(service: { __safeDI_serviceBuilder_Panel_Screen_Scope_service() })
		            }
		            return Panel(__safeDI_serviceBuilder: __safeDI_serviceBuilder_Panel())
		        }
		        let panelSendableBuilder = SendableInstantiator<Panel>(__safeDI_panelSendableBuilder)
		        self.init(panel: panel, panelSendableBuilder: panelSendableBuilder)
		    }
		}
		"""])
	}

	// MARK: Private

	private var filesToDelete: [URL]

	private func expectGeneratedFiles(_ generatedFiles: [String: String]?, _ expected: [String: String], sourceLocation: SourceLocation = #_sourceLocation) {
		#expect(generatedFiles == expected, sourceLocation: sourceLocation)
		if let generatedFiles, generatedFiles != expected {
			Issue.record(Comment(rawValue: generatedFiles.sorted { $0.key < $1.key }.map { "=== \($0.key)\n\($0.value)" }.joined(separator: "\n")), sourceLocation: sourceLocation)
		}
	}
}
