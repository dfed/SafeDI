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

/// A production lazy cycle whose function two calls reach with one label in two forms: one call inside a function that
/// took the label by value, the other beneath a type that forwards the label's `LazilyInstantiated`. Each function the
/// cycle closes on takes the wrapper, every call hands it on, and the type that receives the value reads its instance,
/// as 2.4.5 and 2.4.6 write the tree.
struct SafeDIToolLazyCycleWrapperParameterTests: ~Copyable {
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
	mutating func generate_handsEveryCallTheWrapper_whenCallsOfCycleFunctionSeeLabelAsValueAndAsWrappersInstance() async throws {
		// `Screen` receives `session` by value. `Panel` builds it beneath `Menu`, whose function took `session`, and `Flow` builds
		// it beneath its own forwarded `LazilyInstantiated<Session>`.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				public final class Session {}

				@Instantiable(isRoot: true)
				public final class App: Instantiable {
				    public init(flowBuilder: Instantiator<Flow>) {
				        self.flowBuilder = flowBuilder
				    }

				    @Instantiated let flowBuilder: Instantiator<Flow>
				}

				@Instantiable
				public final class Flow: Instantiable {
				    public init(session: LazilyInstantiated<Session>, menuBuilder: ErasedInstantiator<(), AnyMenu>, screenBuilder: Instantiator<Screen>) {
				        self.session = session
				        self.menuBuilder = menuBuilder
				        self.screenBuilder = screenBuilder
				    }

				    @Forwarded let session: LazilyInstantiated<Session>
				    @Instantiated(fulfilledByType: "Menu", erasedToConcreteExistential: true) let menuBuilder: ErasedInstantiator<(), AnyMenu>
				    @Instantiated let screenBuilder: Instantiator<Screen>
				}

				public final class AnyFlow {
				    public init(_ value: Flow) {
				        self.value = value
				    }

				    public let value: Flow
				}

				@Instantiable
				public final class Menu: Instantiable {
				    public init(panel: AnyPanel, flowBuilder: ErasedInstantiator<LazilyInstantiated<Session>, AnyFlow>) {
				        self.panel = panel
				        self.flowBuilder = flowBuilder
				    }

				    @Instantiated(fulfilledByType: "Panel", erasedToConcreteExistential: true) let panel: AnyPanel
				    @Instantiated(fulfilledByType: "Flow", erasedToConcreteExistential: true) let flowBuilder: ErasedInstantiator<LazilyInstantiated<Session>, AnyFlow>
				}

				public final class AnyMenu {
				    public init(_ value: Menu) {
				        self.value = value
				    }

				    public let value: Menu
				}

				@Instantiable
				public final class Panel: Instantiable {
				    public init(screenBuilder: Instantiator<Screen>) {
				        self.screenBuilder = screenBuilder
				    }

				    @Instantiated let screenBuilder: Instantiator<Screen>
				}

				public final class AnyPanel {
				    public init(_ value: Panel) {
				        self.value = value
				    }

				    public let value: Panel
				}

				@Instantiable
				public final class Screen: Instantiable {
				    public init(stepBuilder: Instantiator<Step>, session: Session) {
				        self.stepBuilder = stepBuilder
				        self.session = session
				    }

				    @Instantiated let stepBuilder: Instantiator<Step>
				    @Received let session: Session
				}

				@Instantiable
				public final class Step: Instantiable {
				    public init(session: LazilyInstantiated<Session>, panelBuilder: ErasedInstantiator<(), AnyPanel>) {
				        self.session = session
				        self.panelBuilder = panelBuilder
				    }

				    @Forwarded let session: LazilyInstantiated<Session>
				    @Instantiated(fulfilledByType: "Panel", erasedToConcreteExistential: true) let panelBuilder: ErasedInstantiator<(), AnyPanel>
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.generatedFiles?["App+SafeDI.swift"] == generatedFileHeader + """
		extension App {
		    public convenience init() {
		        func __safeDI_flowBuilder(session: LazilyInstantiated<Session>) -> Flow {
		            let menuBuilder = ErasedInstantiator<(), AnyMenu> {
		                AnyMenu(__safeDI_menuBuilder(session: session))
		            }
		            let screenBuilder = Instantiator<Screen> {
		                __safeDI_screenBuilder(session: session)
		            }
		            return Flow(session: session, menuBuilder: menuBuilder, screenBuilder: screenBuilder)
		        }
		        func __safeDI_menuBuilder(session: LazilyInstantiated<Session>) -> Menu {
		            let panel = AnyPanel(__safeDI_panel(session: session))
		            let flowBuilder = ErasedInstantiator<LazilyInstantiated<Session>, AnyFlow> {
		                AnyFlow(__safeDI_flowBuilder(session: $0))
		            }
		            return Menu(panel: panel, flowBuilder: flowBuilder)
		        }
		        func __safeDI_panel(session: LazilyInstantiated<Session>) -> Panel {
		            let screenBuilder = Instantiator<Screen> {
		                __safeDI_screenBuilder(session: session)
		            }
		            return Panel(screenBuilder: screenBuilder)
		        }
		        func __safeDI_screenBuilder(session: LazilyInstantiated<Session>) -> Screen {
		            let stepBuilder = Instantiator<Step> {
		                __safeDI_stepBuilder(session: $0)
		            }
		            return Screen(stepBuilder: stepBuilder, session: session.instance)
		        }
		        func __safeDI_stepBuilder(session: LazilyInstantiated<Session>) -> Step {
		            let panelBuilder = ErasedInstantiator<(), AnyPanel> {
		                AnyPanel(__safeDI_panel(session: session))
		            }
		            return Step(session: session, panelBuilder: panelBuilder)
		        }
		        let flowBuilder = Instantiator<Flow> {
		            __safeDI_flowBuilder(session: $0)
		        }
		        self.init(flowBuilder: flowBuilder)
		    }
		}
		""")
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
