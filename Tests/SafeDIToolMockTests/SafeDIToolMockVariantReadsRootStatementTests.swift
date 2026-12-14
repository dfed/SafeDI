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

/// A variant of a cycle's per-type plan has no place of its own: a label it takes no parameter of is read from a
/// statement of the mock's own body, which every call of the variant sees, even where a body above one of its calls takes
/// that label as a parameter (`TypeKeyLayout.lookUp(_:inBody:before:)`).
struct SafeDIToolMockVariantReadsRootStatementTests: ~Copyable {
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

	/// `Card` is built beneath `Home`'s `panel` and again beneath `detail`'s own tree, through `detailBuilder` and
	/// `panelBuilder`. The `Badge` beneath each receives `detail` only if available: `nil` inside `detail`'s tree, and
	/// `Home`'s `detail` beneath `panel`, which the `Card` built there reads from the mock's body.
	@Test
	mutating func mock_readsMocksOwnDeclaration_whenVariantBuiltBeneathRootChildTakesNoParameterOfLabel() async throws {
		let (stream, continuation) = AsyncStream.makeStream(of: NodeRecordsReport.self)
		let output = try await NodeRecordsObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true, generateMock: true)
					public final class Home: Instantiable, @unchecked Sendable {
					    public init(detail: SendableLazilyInstantiated<Detail>, panel: Panel) {
					        self.detail = detail
					        self.panel = panel
					    }
					    @Instantiated public let detail: SendableLazilyInstantiated<Detail>
					    @Instantiated public let panel: Panel
					}
					""",
					"""
					@Instantiable
					public final class Badge: Instantiable, @unchecked Sendable {
					    public init(detailIfBuilt: Detail?) {
					        self.detailIfBuilt = detailIfBuilt
					    }
					    @Received(fulfilledByDependencyNamed: "detail", ofType: Detail.self, onlyIfAvailable: true) public let detailIfBuilt: Detail?
					}
					""",
					"""
					@Instantiable
					public final class Panel: Instantiable, @unchecked Sendable {
					    public init(card: Card) {
					        self.card = card
					    }
					    @Instantiated public let card: Card
					}
					""",
					"""
					@Instantiable
					public final class Card: Instantiable, @unchecked Sendable {
					    public init(badge: Badge, detailBuilder: SendableInstantiator<Detail>) {
					        self.badge = badge
					        self.detailBuilder = detailBuilder
					    }
					    @Instantiated public let badge: Badge
					    @Instantiated public let detailBuilder: SendableInstantiator<Detail>
					}
					""",
					"""
					@Instantiable
					public final class Detail: Instantiable, @unchecked Sendable {
					    public init(panelBuilder: Instantiator<Panel>) {
					        self.panelBuilder = panelBuilder
					    }
					    @Instantiated public let panelBuilder: Instantiator<Panel>
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		continuation.finish()
		var mockRootsLaidOutFromRecords = [String: Bool]()
		for await report in stream where report.isMockRoot {
			mockRootsLaidOutFromRecords[report.root] = report.isLaidOutFromNodeRecords
		}

		// The records lay out `Home`'s mock: with the look-up of a variant that takes no parameter of the label reverted, they
		// refuse it, and the mock's tree, which writes the same text, builds it instead.
		#expect(mockRootsLaidOutFromRecords["Home"] == true)
		#expect(output.mockFiles["Home+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Home {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            detail: Detail.SafeDIMockConfiguration = .init(),
		            panel: Panel.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                detail: detail,
		                panel: panel
		            )
		        }

		        var detail: Detail.SafeDIMockConfiguration { __safeDI_storage.detail }
		        var panel: Panel.SafeDIMockConfiguration { __safeDI_storage.panel }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                detail: Detail.SafeDIMockConfiguration,
		                panel: Panel.SafeDIMockConfiguration
		            ) {
		                self.detail = detail
		                self.panel = panel
		            }

		            let detail: Detail.SafeDIMockConfiguration
		            let panel: Panel.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Home {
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
		            let entered0: UInt64
		            init(slot: Int?, isNearestOfType: Bool, configured: any Sendable, above: __safeDI_Place?) {
		                self.slot = slot
		                self.isNearestOfType = isNearestOfType
		                self.configured = configured
		                self.above = above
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
		            func nearest<Handed: Sendable>(_: Handed.Type) -> Handed? {
		                let type = ObjectIdentifier(__safeDI_Configured<Handed>.self)
		                var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		                if let candidate = place, candidate.configuredType != type {
		                    place = candidate.nearestOfEachTypeAbove[type]
		                }
		                guard let place, let found = place.configured as? __safeDI_Configured<Handed> else { return nil }
		                return found.configuration
		            }
		            func entering<Handed: Sendable>(_ slot: Int, _ handed: @autoclosure () -> Handed, nearestOfType: Bool = false) -> __safeDI_Entered<Handed> {
		                if var place = top, place.has(slot) {
		                    while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {
		                        place = next
		                    }
		                    if let found = place.configured as? __safeDI_Configured<Handed> {
		                        return .init(configuration: found.configuration, top: place)
		                    }
		                }
		                if nearestOfType, let nearest = nearest(Handed.self) {
		                    return .init(configuration: nearest, top: __safeDI_Place(slot: slot, isNearestOfType: true, configured: __safeDI_Configured(configuration: nearest), above: top))
		                }
		                let configuration = handed()
		                return .init(configuration: configuration, top: __safeDI_Place(slot: slot, isNearestOfType: nearestOfType, configured: __safeDI_Configured(configuration: configuration), above: top))
		            }
		            func enteringNearest<Handed: Sendable>(_ handed: Handed) -> __safeDI_Entered<Handed> {
		                .init(configuration: handed, top: __safeDI_Place(slot: nil, isNearestOfType: true, configured: __safeDI_Configured(configuration: handed), above: top))
		            }
		        }
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        let __safeDI_detail__overrides = safeDIOverrides.detail
		        @Sendable nonisolated func __safeDI_detail(detail: SendableLazilyInstantiated<Detail>?, __safeDI_entered: __safeDI_Entered<Detail.SafeDIMockConfiguration>) -> Detail {
		            let panelBuilder = Instantiator<Panel> { __safeDI_panelBuilder(detail: detail, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.panelBuilder, nearestOfType: true)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(panelBuilder) } else { Detail(panelBuilder: panelBuilder) }
		        }
		        @Sendable nonisolated func __safeDI_panelBuilder(detail: SendableLazilyInstantiated<Detail>?, __safeDI_entered: __safeDI_Entered<Panel.SafeDIMockConfiguration>) -> Panel {
		            let card: Card = __safeDI_card(detail: detail, __safeDI_entered: __safeDI_entered.entering(1, Card.SafeDIMockConfiguration()))
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(card) } else { Panel(card: card) }
		        }
		        @Sendable nonisolated func __safeDI_card(detail: SendableLazilyInstantiated<Detail>?, __safeDI_entered: __safeDI_Entered<Card.SafeDIMockConfiguration>) -> Card {
		            let badge: Badge = __safeDI_badge(detail: detail)
		            let detailBuilder = SendableInstantiator<Detail> {
		                __safeDI_detail(detail: detail, __safeDI_entered: __safeDI_entered.entering(2, __safeDI_entered.configuration.detailBuilder, nearestOfType: true))
		            }
		            return Card(badge: badge, detailBuilder: detailBuilder)
		        }
		        @Sendable nonisolated func __safeDI_badge(detail: SendableLazilyInstantiated<Detail>?) -> Badge {
		            let detailIfBuilt: Detail? = detail?.instance // Declared as Badge.detailIfBuilt
		            return Badge(detailIfBuilt: detailIfBuilt)
		        }
		        let detail = SendableLazilyInstantiated<Detail> {
		            __safeDI_detail(detail: nil, __safeDI_entered: __safeDI_entered.enteringNearest(__safeDI_detail__overrides))
		        }
		        func __safeDI_card_(__safeDI_entered: __safeDI_Entered<Card.SafeDIMockConfiguration>) -> Card {
		            let badge: Badge = __safeDI_badge_()
		            let detailBuilder = SendableInstantiator<Detail> {
		                __safeDI_detail(detail: detail, __safeDI_entered: __safeDI_entered.entering(2, __safeDI_entered.configuration.detailBuilder, nearestOfType: true))
		            }
		            return Card(badge: badge, detailBuilder: detailBuilder)
		        }
		        func __safeDI_badge_() -> Badge {
		            let detailIfBuilt: Detail? = detail.instance // Declared as Badge.detailIfBuilt
		            return Badge(detailIfBuilt: detailIfBuilt)
		        }
		        func __safeDI_panel(__safeDI_entered: __safeDI_Entered<Panel.SafeDIMockConfiguration>) -> Panel {
		            let card: Card = __safeDI_card_(__safeDI_entered: __safeDI_entered.entering(1, Card.SafeDIMockConfiguration()))
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(card) } else { Panel(card: card) }
		        }
		        let panel: Panel = __safeDI_panel(__safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.panel))
		        return Home(detail: detail, panel: panel)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Home+SafeDIMock.swift"] ?? "")")
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
