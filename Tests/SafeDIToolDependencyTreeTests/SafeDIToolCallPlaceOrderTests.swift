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

/// The order a scope builds its children in where each child on a cycle is a call place, beside today's order
/// (`CallPlaceOrderObservation`).
struct SafeDIToolCallPlaceOrderTests: ~Copyable {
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
	mutating func generate_buildsLoggerAfterBuilderItReceivesOnlyIfAvailable_whenScreenAndDetailOpenEachOther() async throws {
		// `Logger` receives `screenBuilder` only if available, so `Root` builds `logger`, declared first, after
		// `screenBuilder`, and `Screen`'s function, declared before `logger`, passes `Screen` `nil` for it. `Root` is
		// laid out from node records, so the root's whole text is what this pins.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(isRoot: true) public final class Root: Instantiable {
				    @Instantiated let logger: Logger
				    @Instantiated let screenBuilder: Instantiator<Screen>
				    public init(logger: Logger, screenBuilder: Instantiator<Screen>) { self.logger = logger; self.screenBuilder = screenBuilder }
				}

				@Instantiable public final class Logger: Instantiable {
				    @Received(onlyIfAvailable: true) let screenBuilder: Instantiator<Screen>?
				    public init(screenBuilder: Instantiator<Screen>?) { self.screenBuilder = screenBuilder }
				}

				@Instantiable public final class Screen: Instantiable {
				    @Received(onlyIfAvailable: true) let logger: Logger?
				    @Instantiated let detailBuilder: Instantiator<Detail>
				    public init(logger: Logger?, detailBuilder: Instantiator<Detail>) { self.logger = logger; self.detailBuilder = detailBuilder }
				}

				@Instantiable public final class Detail: Instantiable {
				    @Instantiated let screenBuilder: Instantiator<Screen>
				    public init(screenBuilder: Instantiator<Screen>) { self.screenBuilder = screenBuilder }
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)
		#expect(output.generatedFiles?["Root+SafeDI.swift"] == generatedFileHeader + """
		extension Root {
		    public convenience init() {
		        func __safeDI_screenBuilder() -> Screen {
		            let detailBuilder = Instantiator<Detail>(__safeDI_detailBuilder)
		            return Screen(logger: nil, detailBuilder: detailBuilder)
		        }
		        func __safeDI_detailBuilder() -> Detail {
		            let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder)
		            return Detail(screenBuilder: screenBuilder)
		        }
		        let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder)
		        let logger = Logger(screenBuilder: screenBuilder)
		        self.init(logger: logger, screenBuilder: screenBuilder)
		    }
		}
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_ordersChildrenOfTypeInsideCycleAsToday_whenItsChildrenOnCycleAreCallPlaces() async throws {
		// `T0`, built inside `T3`'s cycle, builds its own `logger` after its `t3Builder`, as `Root` does: every place of
		// each scope is compared with the scope's order where `t3Builder`, `t0Builder` and `t4Builder` are call places.
		let orders = try await orders(of: """
		@Instantiable(isRoot: true) public final class Root: Instantiable {
		    @Instantiated let session: Session
		    @Instantiated let logger: Logger
		    @Instantiated let t3Builder: Instantiator<T3>
		    public init(session: Session, logger: Logger, t3Builder: Instantiator<T3>) { self.session = session; self.logger = logger; self.t3Builder = t3Builder }
		}

		@Instantiable public final class T3: Instantiable {
		    @Received(onlyIfAvailable: true) let session: Session?
		    @Received(onlyIfAvailable: true) let logger: Logger?
		    @Instantiated let t0Builder: Instantiator<T0>
		    @Instantiated let t4Builder: Instantiator<T4>
		    public init(session: Session?, logger: Logger?, t0Builder: Instantiator<T0>, t4Builder: Instantiator<T4>) { self.session = session; self.logger = logger; self.t0Builder = t0Builder; self.t4Builder = t4Builder }
		}

		@Instantiable public final class T0: Instantiable {
		    @Instantiated let session: Session
		    @Instantiated let logger: Logger
		    @Instantiated let t3Builder: Instantiator<T3>
		    public init(session: Session, logger: Logger, t3Builder: Instantiator<T3>) { self.session = session; self.logger = logger; self.t3Builder = t3Builder }
		}

		@Instantiable public final class T4: Instantiable {
		    @Instantiated let t3Builder: Instantiator<T3>
		    public init(t3Builder: Instantiator<T3>) { self.t3Builder = t3Builder }
		}

		@Instantiable public final class Session: Instantiable { public init() {} }

		@Instantiable public final class Logger: Instantiable {
		    @Received(onlyIfAvailable: true) let t3Builder: Instantiator<T3>?
		    public init(t3Builder: Instantiator<T3>?) { self.t3Builder = t3Builder }
		}
		""")

		#expect(orders == [
			Orders(scope: "Root", todaysOrder: [0, 2, 1], callPlaceOrder: [0, 2, 1]),
			Orders(scope: "\"t3Builder: Instantiator<T3>\"", todaysOrder: [0, 1], callPlaceOrder: [0, 1]),
			Orders(scope: "\"t0Builder: Instantiator<T0>\"", todaysOrder: [0, 2, 1], callPlaceOrder: [0, 2, 1]),
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_ordersChildrenOfSeamCallAsToday_whenCallPassesFill() async throws {
		// `Core`'s seam `Feature` takes builders of `any Service` and `any Store`, which `App` fills, so `Root`'s call of
		// `Feature` holds the two fills. The copy of the call keeps its fills, so it orders them as today's call does;
		// without them the copy has no child (seam corpus seed 71).
		let (stream, continuation) = AsyncStream.makeStream(of: Orders.self)
		try await CallPlaceOrderObservation.$observer.withValue(TaskLocalFunction { scope, todaysOrder, callPlaceOrder in
			continuation.yield(Orders(scope: scope, todaysOrder: todaysOrder, callPlaceOrder: callPlaceOrder))
		}) {
			_ = try await executeSafeDIToolMultiModuleTest(
				modules: [
					ModuleFixture(
						name: "Core",
						packageName: "Shop",
						swiftFileContent: [
							"public protocol Service: AnyObject {}",
							"public protocol Store: AnyObject {}",
							seamFixtureType(named: "Feature", isSeam: true, isFinalClass: true, declarations: ["@Instantiated public let service: any Service", "@Instantiated public let store: any Store"]),
						],
					),
					ModuleFixture(
						name: "App",
						packageName: "Shop",
						swiftFileContent: [
							"""
							import Core

							@Instantiable(fulfillingAdditionalTypes: [Service.self])
							public final class DefaultService: Instantiable, Service {
							    public init() {}
							}

							@Instantiable(fulfillingAdditionalTypes: [Store.self])
							public final class DefaultStore: Instantiable, Store {
							    public init() {}
							}
							""",
							seamFixtureType(named: "Screen", isFinalClass: true, declarations: ["@Instantiated public let screenBuilder: Instantiator<Screen>"]),
							"import Core\n\n" + seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated public let feature: Feature", "@Instantiated public let screenBuilder: Instantiator<Screen>"]),
						],
						dependencies: ["Core"],
					),
				],
				integration: .moduleInfo,
				filesToDelete: &filesToDelete,
			)
		}
		continuation.finish()
		var orders = [Orders]()
		for await order in stream where !orders.contains(order) {
			orders.append(order)
		}

		#expect(orders == [
			Orders(scope: "Root", todaysOrder: [0, 1], callPlaceOrder: [0, 1]),
			Orders(scope: "\"feature: Feature\"", todaysOrder: [0, 1], callPlaceOrder: [0, 1]),
		])
	}

	// MARK: Private

	private struct Orders: Equatable {
		let scope: String
		let todaysOrder: [Int]
		let callPlaceOrder: [Int]
	}

	private var filesToDelete: [URL]

	/// Each distinct comparison the tool hands on while it generates from `swiftFileContent`, in the order first handed
	/// on: a run builds a root's tree more than once.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func orders(of swiftFileContent: String) async throws -> [Orders] {
		let (stream, continuation) = AsyncStream.makeStream(of: Orders.self)
		try await CallPlaceOrderObservation.$observer.withValue(TaskLocalFunction { scope, todaysOrder, callPlaceOrder in
			continuation.yield(Orders(scope: scope, todaysOrder: todaysOrder, callPlaceOrder: callPlaceOrder))
		}) {
			_ = try await executeSafeDIToolTest(
				swiftFileContent: [swiftFileContent],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		continuation.finish()
		var orders = [Orders]()
		for await order in stream where !orders.contains(order) {
			orders.append(order)
		}
		return orders
	}
}
