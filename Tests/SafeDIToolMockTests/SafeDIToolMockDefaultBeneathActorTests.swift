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

/// Mocks whose nodes take a default-valued parameter beneath an actor that a mock builds with its initializer.
struct SafeDIToolMockDefaultBeneathActorTests: ~Copyable {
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
	mutating func mock_handsRootChildTheEnteredPlaces_whenPublicMockIsEnteredAgainBeneathActorAndChildHasDefault() async throws {
		// `Loader`, an actor, builds `Screen` again, so `Part`'s function takes the places entered, and the public mock's
		// root body hands it its own configuration through them, as the function's other call does, rather than the
		// builder and fields an extraction would bind.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [],
			swiftFileContentByFilePath: ["Screen.swift": """
			@Instantiable(generateMock: .public)
			public final class Screen: Instantiable, @unchecked Sendable {
			    public init(part: Part, loaderBuilder: Instantiator<Loader>) {
			        self.part = part
			        self.loaderBuilder = loaderBuilder
			    }

			    @Instantiated let part: Part
			    @Instantiated let loaderBuilder: Instantiator<Loader>
			}

			@Instantiable
			public final class Part: Instantiable, @unchecked Sendable {
			    public init(tag: String = "part") {
			        self.tag = tag
			    }

			    let tag: String
			}

			@Instantiable
			public actor Loader: Instantiable {
			    public init(screen: Screen) {
			        self.screen = screen
			    }

			    @Instantiated let screen: Screen
			}
			"""],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)
		#expect(output.mockFiles["Screen+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    nonisolated public struct SafeDIOverrides {
		        public init(
		            part: __safeDI_Part_MockConfiguration = .init(),
		            loaderBuilder: __safeDI_Loader_MockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                part: part,
		                loaderBuilder: loaderBuilder
		            )
		        }

		        public var part: __safeDI_Part_MockConfiguration { __safeDI_storage.part }
		        public var loaderBuilder: __safeDI_Loader_MockConfiguration { __safeDI_storage.loaderBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                part: __safeDI_Part_MockConfiguration,
		                loaderBuilder: __safeDI_Loader_MockConfiguration
		            ) {
		                self.part = part
		                self.loaderBuilder = loaderBuilder
		            }

		            let part: __safeDI_Part_MockConfiguration
		            let loaderBuilder: __safeDI_Loader_MockConfiguration
		        }
		    }

		    public static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        Screen.__safeDI_mock(safeDIOverrides: safeDIOverrides)
		    }

		    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
		    public static func __safeDI_mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        nonisolated struct __safeDI_Configured<Configuration: Sendable>: Sendable {
		            let configuration: Configuration
		        }
		        nonisolated final class __safeDI_Place: Sendable {
		            let slot: Int?
		            let isNearestOfType: Bool
		            let configured: any Sendable
		            let above: __safeDI_Place?
		            let jump: __safeDI_Place?
		            let nearestOfTypeAbove: __safeDI_Place?
		            let configuredType: ObjectIdentifier
		            let nearestOfEachTypeAbove: [ObjectIdentifier: __safeDI_Place]
		            let depth: Int
		            let isLeftOut: Bool
		            let entered0: UInt64
		            init(slot: Int?, isNearestOfType: Bool, configured: any Sendable, isLeftOut: Bool, above: __safeDI_Place?) {
		                self.slot = slot
		                self.isNearestOfType = isNearestOfType
		                self.configured = configured
		                self.above = above
		                self.isLeftOut = isLeftOut
		                let depthAbove = above?.depth ?? 0
		                let near = above?.jump
		                let nearDepth = near?.depth ?? 0
		                depth = depthAbove + 1
		                jump = depthAbove - nearDepth == nearDepth - (near?.jump?.depth ?? 0) ? near?.jump : above
		                let nearestAbove = above.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		                nearestOfTypeAbove = nearestAbove
		                configuredType = ObjectIdentifier(type(of: configured))
		                if isNearestOfType, let nearestAbove {
		                    var nearestOfEachType = nearestAbove.nearestOfEachTypeAbove
		                    nearestOfEachType[nearestAbove.configuredType] = nearestAbove
		                    nearestOfEachTypeAbove = nearestOfEachType
		                } else {
		                    nearestOfEachTypeAbove = [:]
		                }
		                let word = slot.map { $0 >> 6 } ?? -1
		                let bit: UInt64 = slot.map { 1 << UInt64($0 & 63) } ?? 0
		                entered0 = (above?.entered0 ?? 0) | (word == 0 ? bit : 0)
		            }
		            func has(_ slot: Int) -> Bool {
		                let bit: UInt64 = 1 << UInt64(slot & 63)
		                switch slot >> 6 {
		                case 0: return entered0 & bit != 0
		                default: return false
		                }
		            }
		        }
		        nonisolated struct __safeDI_Entered<Configuration: Sendable>: Sendable {
		            let configuration: Configuration
		            var top: __safeDI_Place?
		            var isLeftOut = false
		            var leavingOut: __safeDI_Entered<Configuration> { .init(configuration: configuration, top: top, isLeftOut: true) }
		            func nearest<Handed: Sendable>(_: Handed.Type) -> Handed? {
		                let type = ObjectIdentifier(__safeDI_Configured<Handed>.self)
		                var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		                if let candidate = place, candidate.configuredType != type {
		                    place = candidate.nearestOfEachTypeAbove[type]
		                }
		                guard let place, let found = place.configured as? __safeDI_Configured<Handed>, !place.isLeftOut else { return nil }
		                return found.configuration
		            }
		            func entering<Handed: Sendable>(_ slot: Int, _ handed: @autoclosure () -> Handed, nearestOfType: Bool = false) -> __safeDI_Entered<Handed> {
		                if var place = top, place.has(slot) {
		                    while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {
		                        place = next
		                    }
		                    if let found = place.configured as? __safeDI_Configured<Handed> {
		                        return .init(configuration: place.isLeftOut ? handed() : found.configuration, top: place, isLeftOut: place.isLeftOut)
		                    }
		                }
		                if nearestOfType, let nearest = nearest(Handed.self) {
		                    return .init(configuration: nearest, top: __safeDI_Place(slot: slot, isNearestOfType: true, configured: __safeDI_Configured(configuration: nearest), isLeftOut: false, above: top))
		                }
		                let configuration = handed()
		                return .init(configuration: configuration, top: __safeDI_Place(slot: slot, isNearestOfType: nearestOfType, configured: __safeDI_Configured(configuration: configuration), isLeftOut: isLeftOut, above: top), isLeftOut: isLeftOut)
		            }
		            func passing<Handed: Sendable>(_ handed: Handed) -> __safeDI_Entered<Handed> {
		                .init(configuration: handed, top: top, isLeftOut: isLeftOut)
		            }
		        }
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_part(__safeDI_entered: __safeDI_Entered<__safeDI_Part_MockConfiguration>) -> Part {
		            return Part.__safeDI_init(tag: __safeDI_entered.configuration.tag(), safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		        }
		        let part: Part = __safeDI_part(__safeDI_entered: __safeDI_entered.passing(safeDIOverrides.part))
		        func __safeDI_loaderBuilder(__safeDI_entered: __safeDI_Entered<__safeDI_Loader_MockConfiguration>) -> Loader {
		            let screen: Screen = __safeDI_screen(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.isLeftOut ? __safeDI_Screen_MockConfiguration() : __safeDI_entered.configuration.screen))
		            return Loader.__safeDI_init(screen: screen, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		        }
		        func __safeDI_screen(__safeDI_entered: __safeDI_Entered<__safeDI_Screen_MockConfiguration>) -> Screen {
		            let part: Part = __safeDI_part(__safeDI_entered: __safeDI_entered.passing(__safeDI_entered.isLeftOut ? __safeDI_Part_MockConfiguration() : __safeDI_entered.configuration.part))
		            let loaderBuilder = Instantiator<Loader> { __safeDI_loaderBuilder(__safeDI_entered: __safeDI_entered.leavingOut.entering(0, __safeDI_Loader_MockConfiguration())) }
		            return Screen.__safeDI_init(part: part, loaderBuilder: loaderBuilder, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		        }
		        let loaderBuilder = Instantiator<Loader> { __safeDI_loaderBuilder(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.loaderBuilder)) }
		        return Screen(part: part, loaderBuilder: loaderBuilder)
		    }
		}

		extension Screen {
		    public enum __safeDI_Screen_mock_51799E6AA5E7B634 {}
		}
		#endif
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_readsSendableConfigurationsDefault_whenNodeWithSendableAutoclosureDefaultIsBuiltLazilyBeneathActorsArgument() async throws {
		// `Child` is built beneath `Worker`, the argument `Store`, an actor, is sent, so its configuration is of the
		// `Sendable` form and the `@Sendable` `@autoclosure` its default is passed in may capture it, two levels down.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [],
			swiftFileContentByFilePath: ["Store.swift": """
			@Instantiable(generateMock: true)
			public actor Store: Instantiable {
			    public init(worker: Worker) {
			        self.worker = worker
			    }

			    @Instantiated let worker: Worker
			}

			@Instantiable
			public final class Worker: Instantiable {
			    public init(helper: Helper) {
			        self.helper = helper
			    }

			    @Instantiated let helper: Helper
			}

			@Instantiable
			public final class Helper: Instantiable {
			    public init(child: LazilyInstantiated<Child>) {
			        self.child = child
			    }

			    @Instantiated let child: LazilyInstantiated<Child>
			}

			@Instantiable
			public final class Child: Instantiable {
			    public init(count: @autoclosure @escaping @Sendable () -> Int = 3) {
			        self.count = count()
			    }

			    let count: Int
			}
			"""],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)
		#expect(output.mockFiles["Store+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Store {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            worker: Worker.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                worker: worker
		            )
		        }

		        var worker: Worker.SafeDIMockConfiguration { __safeDI_storage.worker }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                worker: Worker.SafeDIMockConfiguration
		            ) {
		                self.worker = worker
		            }

		            let worker: Worker.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Store {
		        func __safeDI_helper(safeDIOverrides: Helper.SafeDIMockConfiguration) -> Helper {
		            let child = LazilyInstantiated<Child> {
		                __safeDI_child(safeDIOverrides: safeDIOverrides.child)
		            }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(child) } else { Helper(child: child) }
		        }
		        func __safeDI_child(safeDIOverrides: Child.SafeDIMockConfiguration) -> Child {
		            if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(safeDIOverrides.count()) } else { Child(count: safeDIOverrides.count()) }
		        }
		        func __safeDI_worker(safeDIOverrides: Worker.SafeDIMockConfiguration) -> Worker {
		            let helper: Helper = __safeDI_helper(safeDIOverrides: safeDIOverrides.helper)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(helper) } else { Worker(helper: helper) }
		        }
		        let worker: Worker = __safeDI_worker(safeDIOverrides: safeDIOverrides.worker)
		        return Store(worker: worker)
		    }
		}
		#endif
		""")
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
