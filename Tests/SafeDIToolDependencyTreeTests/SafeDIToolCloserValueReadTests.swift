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

/// A closer of a loop passes the function it calls only the labels that function reads a value of
/// (`TypeKeyLayout.valueReads`): a label the function reads only as `nil`, as a receive only if available of another type
/// than the declaration above reads it, is passed nothing.
struct SafeDIToolCloserValueReadTests: ~Copyable {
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
	mutating func generate_closerPassesNothing_whenTargetReadsLabelOnlyAsNil() async throws {
		// `Router` forwards `panel: Panel` and builds `Screen` again, which reads `panel` only as `nil`: its receive only if
		// available is of another type, `Screen?`. The closer that builds `Screen` from `Router` passes it nothing, so the
		// variant of `Screen` takes no `panel` it cannot read; before, it was handed `Router`'s `panel` and the root was
		// refused. Every `Screen` gets `nil`, as in 2.4.5.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(isRoot: true) public final class Root: Instantiable {
				    public init(panel: LazilyInstantiated<Panel>) { self.panel = panel }
				    @Instantiated let panel: LazilyInstantiated<Panel>
				}
				@Instantiable public final class Panel: Instantiable {
				    public init(screenBuilder: ErasedInstantiator<(), AnyScreen>, sidebarBuilder: ErasedInstantiator<(), AnySidebar>) { self.screenBuilder = screenBuilder; self.sidebarBuilder = sidebarBuilder }
				    @Instantiated(fulfilledByType: "Screen", erasedToConcreteExistential: true) let screenBuilder: ErasedInstantiator<(), AnyScreen>
				    @Instantiated(fulfilledByType: "Sidebar", erasedToConcreteExistential: true) let sidebarBuilder: ErasedInstantiator<(), AnySidebar>
				}
				@Instantiable public final class Sidebar: Instantiable {
				    public init(panelBuilder: Instantiator<Panel>) { self.panelBuilder = panelBuilder }
				    @Instantiated let panelBuilder: Instantiator<Panel>
				}
				@Instantiable public final class Screen: Instantiable {
				    public init(routerBuilder: Instantiator<Router>, panelBuilder: Instantiator<Panel>, panel: Screen?) { self.routerBuilder = routerBuilder; self.panelBuilder = panelBuilder; self.panel = panel }
				    @Instantiated let routerBuilder: Instantiator<Router>
				    @Instantiated let panelBuilder: Instantiator<Panel>
				    @Received(onlyIfAvailable: true) let panel: Screen?
				}
				@Instantiable public final class Router: Instantiable {
				    public init(panel: Panel, screenBuilder: Instantiator<Screen>) { self.panel = panel; self.screenBuilder = screenBuilder }
				    @Forwarded let panel: Panel
				    @Instantiated let screenBuilder: Instantiator<Screen>
				}
				public final class AnyScreen { public init(_ value: Screen) { self.value = value }; public let value: Screen }
				public final class AnySidebar { public init(_ value: Sidebar) { self.value = value }; public let value: Sidebar }
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)
		#expect(output.dependencyTreeFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_panel() -> Panel {
			            let screenBuilder = ErasedInstantiator<(), AnyScreen> {
			                AnyScreen(__safeDI_screenBuilder())
			            }
			            let sidebarBuilder = ErasedInstantiator<(), AnySidebar> {
			                AnySidebar(__safeDI_sidebarBuilder())
			            }
			            return Panel(screenBuilder: screenBuilder, sidebarBuilder: sidebarBuilder)
			        }
			        func __safeDI_screenBuilder() -> Screen {
			            let routerBuilder = Instantiator<Router> {
			                __safeDI_routerBuilder(panel: $0)
			            }
			            let panelBuilder = Instantiator<Panel>(__safeDI_panel)
			            return Screen(routerBuilder: routerBuilder, panelBuilder: panelBuilder, panel: nil)
			        }
			        func __safeDI_routerBuilder(panel: Panel) -> Router {
			            let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder)
			            return Router(panel: panel, screenBuilder: screenBuilder)
			        }
			        func __safeDI_sidebarBuilder() -> Sidebar {
			            let panelBuilder = Instantiator<Panel>(__safeDI_panel)
			            return Sidebar(panelBuilder: panelBuilder)
			        }
			        let panel = LazilyInstantiated<Panel>(__safeDI_panel)
			        self.init(panel: panel)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_closerPassesNothing_whenTargetReadsLabelOnlyAsNilInSendableLoop() async throws {
		// The same loop built through `@Sendable` builders: the `Sendable…` wrappers lay out `@Sendable` functions, and the
		// closer passes `Screen`'s function nothing for `panel` there too.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(isRoot: true) public final class Root: Instantiable {
				    public init(panel: LazilyInstantiated<Panel>) { self.panel = panel }
				    @Instantiated let panel: LazilyInstantiated<Panel>
				}
				@Instantiable public final class Panel: Instantiable, Sendable {
				    public init(screenBuilder: SendableErasedInstantiator<(), AnyScreen>, sidebarBuilder: SendableErasedInstantiator<(), AnySidebar>) { self.screenBuilder = screenBuilder; self.sidebarBuilder = sidebarBuilder }
				    @Instantiated(fulfilledByType: "Screen", erasedToConcreteExistential: true) let screenBuilder: SendableErasedInstantiator<(), AnyScreen>
				    @Instantiated(fulfilledByType: "Sidebar", erasedToConcreteExistential: true) let sidebarBuilder: SendableErasedInstantiator<(), AnySidebar>
				}
				@Instantiable public final class Sidebar: Instantiable, Sendable {
				    public init(panelBuilder: SendableInstantiator<Panel>) { self.panelBuilder = panelBuilder }
				    @Instantiated let panelBuilder: SendableInstantiator<Panel>
				}
				@Instantiable public final class Screen: Instantiable, Sendable {
				    public init(routerBuilder: SendableInstantiator<Router>, panelBuilder: SendableInstantiator<Panel>, panel: Screen?) { self.routerBuilder = routerBuilder; self.panelBuilder = panelBuilder; self.panel = panel }
				    @Instantiated let routerBuilder: SendableInstantiator<Router>
				    @Instantiated let panelBuilder: SendableInstantiator<Panel>
				    @Received(onlyIfAvailable: true) let panel: Screen?
				}
				@Instantiable public final class Router: Instantiable, Sendable {
				    public init(panel: Panel, screenBuilder: SendableInstantiator<Screen>) { self.panel = panel; self.screenBuilder = screenBuilder }
				    @Forwarded let panel: Panel
				    @Instantiated let screenBuilder: SendableInstantiator<Screen>
				}
				public final class AnyScreen: Sendable { public init(_ value: Screen) { self.value = value }; public let value: Screen }
				public final class AnySidebar: Sendable { public init(_ value: Sidebar) { self.value = value }; public let value: Sidebar }
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)
		#expect(output.dependencyTreeFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        @Sendable nonisolated func __safeDI_screenBuilder() -> Screen {
			            let routerBuilder = SendableInstantiator<Router> {
			                __safeDI_routerBuilder(panel: $0)
			            }
			            let panelBuilder = SendableInstantiator<Panel>(__safeDI_panelBuilder)
			            return Screen(routerBuilder: routerBuilder, panelBuilder: panelBuilder, panel: nil)
			        }
			        @Sendable nonisolated func __safeDI_routerBuilder(panel: Panel) -> Router {
			            let screenBuilder = SendableInstantiator<Screen>(__safeDI_screenBuilder)
			            return Router(panel: panel, screenBuilder: screenBuilder)
			        }
			        @Sendable nonisolated func __safeDI_panelBuilder() -> Panel {
			            let screenBuilder = SendableErasedInstantiator<(), AnyScreen> {
			                AnyScreen(__safeDI_screenBuilder())
			            }
			            let sidebarBuilder = SendableErasedInstantiator<(), AnySidebar> {
			                AnySidebar(__safeDI_sidebarBuilder())
			            }
			            return Panel(screenBuilder: screenBuilder, sidebarBuilder: sidebarBuilder)
			        }
			        @Sendable nonisolated func __safeDI_sidebarBuilder() -> Sidebar {
			            let panelBuilder = SendableInstantiator<Panel>(__safeDI_panelBuilder)
			            return Sidebar(panelBuilder: panelBuilder)
			        }
			        func __safeDI_panel() -> Panel {
			            let screenBuilder = SendableErasedInstantiator<(), AnyScreen> {
			                AnyScreen(__safeDI_screenBuilder())
			            }
			            let sidebarBuilder = SendableErasedInstantiator<(), AnySidebar> {
			                AnySidebar(__safeDI_sidebarBuilder())
			            }
			            return Panel(screenBuilder: screenBuilder, sidebarBuilder: sidebarBuilder)
			        }
			        let panel = LazilyInstantiated<Panel>(__safeDI_panel)
			        self.init(panel: panel)
			    }
			}
			""",
		])
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
