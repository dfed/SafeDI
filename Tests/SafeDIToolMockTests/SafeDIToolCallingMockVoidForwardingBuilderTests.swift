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

/// A calling mock takes a builder for the places of a hole type its tree builds inline, which a place of another module's
/// public mock reads where its own override is unset (`NodeRecords.readingInlinePlaceBuilder(_:of:variant:in:)`). Where the
/// places are instantiators of a type that conforms to `Instantiable` by hand, the builder is the instantiator's `Builder`,
/// which takes the type's `ForwardedProperties`, `Void` where it forwards nothing.
///
/// `Feature` declares `Hole`, which `App` makes `Instantiable` in an extension, and `Panel`, a public mock with a custom mock
/// that instantiates `holeBuilder: Instantiator<Hole>`, which `App`'s `Screen` builds inline, and `PanelTwin`, a public mock
/// of the same hole without one, whose call passes the hole's builder up to `Screen`'s `mock()`.
struct SafeDIToolCallingMockVoidForwardingBuilderTests: ~Copyable {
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

	/// The place calls the builder `mock()` takes with `()`, the `Void` it takes, where the layout before called it with no
	/// argument, which does not compile.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_callsInlinePlaceBuilderWithVoid_whenBuilderIsInstantiatorBuilderOfTypeForwardingNothing() async throws {
		let output = try await executeSafeDIToolMultiModuleTest(modules: Self.modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		expectGeneratedFiles(output.modules["App"]?.generatedFiles, ["App.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif

		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            session: (() -> Session)? = nil,
		            panel: Panel.SafeDIMockConfiguration = .init(),
		            panelTwin: PanelTwin.SafeDIOverrides = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                session: session,
		                panel: panel,
		                panelTwin: panelTwin
		            )
		        }

		        var session: (() -> Session)? { __safeDI_storage.session }
		        var panel: Panel.SafeDIMockConfiguration { __safeDI_storage.panel }
		        var panelTwin: PanelTwin.SafeDIOverrides { __safeDI_storage.panelTwin }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                session: (() -> Session)?,
		                panel: Panel.SafeDIMockConfiguration,
		                panelTwin: PanelTwin.SafeDIOverrides
		            ) {
		                self.session = session
		                self.panel = panel
		                self.panelTwin = panelTwin
		            }

		            let session: (() -> Session)?
		            let panel: Panel.SafeDIMockConfiguration
		            let panelTwin: PanelTwin.SafeDIOverrides
		        }
		    }

		    static func mock(
		        holeBuilder: Instantiator<Hole>.Builder? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        let __safeDI_holeBuilder_ = holeBuilder
		        let session = if let safeDIBuilder = safeDIOverrides.session { safeDIBuilder() } else { Session() }
		        func __safeDI_holeBuilder(safeDIOverrides: ((Session) -> Hole)?) -> Hole {
		            if let __safeDI_holeBuilder_, safeDIOverrides == nil { __safeDI_holeBuilder_(()) } else if let safeDIBuilder = safeDIOverrides { safeDIBuilder(session) } else { Hole.instantiate(session: session) }
		        }
		        func __safeDI_panel(safeDIOverrides: Panel.SafeDIMockConfiguration) -> Panel {
		            let holeBuilder: Instantiator<Hole> = Instantiator<Hole> {
		                __safeDI_holeBuilder(safeDIOverrides: safeDIOverrides.holeBuilder)
		            }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(session, holeBuilder) } else { Panel.customMock(session: session, holeBuilder: holeBuilder) }
		        }
		        let panel: Panel = __safeDI_panel(safeDIOverrides: safeDIOverrides.panel)
		        func __safeDI_panelTwin() -> PanelTwin {
		            func __safeDI_holeBuilder_PanelTwin_holeBuilder(session: Session) -> Instantiator<Hole>.Builder {
		                func __safeDI_holeBuilder() -> Hole {
		                    Hole.instantiate(session: session)
		                }
		                return { _ in __safeDI_holeBuilder() }
		            }
		            func __safeDI_holeBuilder_PanelTwin() -> PanelTwin.SafeDIMockScope_Hole.__safeDI_Builder<Hole> {
		                .init(holeBuilder: { values in __safeDI_holeBuilder_PanelTwin_holeBuilder(session: values.session) })
		            }
		            _ = PanelTwin.__safeDI_PanelTwin_mock_983FAC1E36046D44.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return PanelTwin.__safeDI_mock(holeBuilder: __safeDI_holeBuilder_.map { .init(__safeDI_noScope: $0) } ?? __safeDI_holeBuilder_PanelTwin(), session: session, safeDIOverrides: safeDIOverrides.panelTwin)
		        }
		        let panelTwin: PanelTwin = __safeDI_panelTwin()
		        return Screen(session: session, panel: panel, panelTwin: panelTwin)
		    }
		}
		#endif

		#if DEBUG
		extension Panel {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            holeBuilder: ((Session) -> Hole)? = nil,
		            _ safeDIBuilder: ((Session, Instantiator<Hole>) -> Panel)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                holeBuilder: holeBuilder,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var holeBuilder: ((Session) -> Hole)? { __safeDI_storage.holeBuilder }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Session, Instantiator<Hole>) -> Panel)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                holeBuilder: ((Session) -> Hole)?,
		                safeDIBuilder: ((Session, Instantiator<Hole>) -> Panel)?
		            ) {
		                self.holeBuilder = holeBuilder
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let holeBuilder: ((Session) -> Hole)?
		            let safeDIBuilder: ((Session, Instantiator<Hole>) -> Panel)?
		        }
		    }
		}
		#endif

		"""])
	}

	// MARK: Private

	private var filesToDelete: [URL]

	private static var modules: [ModuleFixture] {
		[
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
				"public final class Hole: Instantiable, Sendable {\n\tpublic init() {}\n}",
				"@Instantiable public final class Session: Instantiable { public init() {} }",
				"""
				@Instantiable(generateMock: .public, customMockName: "customMock") public final class Panel: Instantiable {
					init(session: Session, holeBuilder: Instantiator<Hole>) { self.session = session; self.holeBuilder = holeBuilder }
					@Received let session: Session
					@Instantiated let holeBuilder: Instantiator<Hole>

					public static func customMock(session: Session, holeBuilder: Instantiator<Hole>) -> Panel {
						Panel(session: session, holeBuilder: holeBuilder)
					}
				}
				""",
				"""
				@Instantiable(generateMock: .public) public final class PanelTwin: Instantiable {
					init(session: Session, holeBuilder: Instantiator<Hole>) { self.session = session; self.holeBuilder = holeBuilder }
					@Received let session: Session
					@Instantiated let holeBuilder: Instantiator<Hole>
				}
				""",
			]),
			ModuleFixture(name: "App", packageName: "Other", swiftFileContent: [
				"""
				@Instantiable(conformsElsewhere: true) extension Hole {
					public static func instantiate(session: Session) -> Hole { Hole() }
				}
				""",
				"""
				@Instantiable(generateMock: true) public final class Screen: Instantiable {
					public init(session: Session, panel: Panel, panelTwin: PanelTwin) { self.session = session; self.panel = panel; self.panelTwin = panelTwin }
					@Instantiated let session: Session
					@Instantiated let panel: Panel
					@Instantiated let panelTwin: PanelTwin
				}
				""",
			].map { "import Feature\n\n" + $0 }, dependencies: ["Feature"]),
		]
	}

	private func expectGeneratedFiles(_ generatedFiles: [String: String]?, _ expected: [String: String], sourceLocation: SourceLocation = #_sourceLocation) {
		#expect(generatedFiles == expected, sourceLocation: sourceLocation)
		if let generatedFiles, generatedFiles != expected {
			Issue.record(Comment(rawValue: generatedFiles.sorted { $0.key < $1.key }.map { "=== \($0.key)\n\($0.value)" }.joined(separator: "\n")), sourceLocation: sourceLocation)
		}
	}
}
