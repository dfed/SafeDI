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

/// A call of another module's public mock, laid out from node records (`NodeRecords+PublicMockCall.swift`): each cell is an
/// internal mock in `App` that calls `Feed`'s public mock, whose bytes equal the walk's, and whose mock root node records lay
/// out. Each refusal cell names the refusal the root's world holds.
struct Old412SafeDIToolNodeRecordsPublicMockCallTests: ~Copyable {
	// MARK: Initialization

	init() {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try! FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: Laid out

	// MARK: Refused

	// MARK: Values

	// MARK: Fixtures

	/// `Feed` of the tests of a call reached on a route to a root that takes the label of another type: `Screen`’s public
	/// mock receives `holder` only if available.
	private static let callReachingRootOfAnotherTypeFeed = """
	import SafeDI

	public protocol Holder {}

	@Instantiable(generateMock: .public)
	public final class Screen: Instantiable {
	    init(holder: (any Holder)?) {
	        self.holder = holder
	    }

	    @Received(onlyIfAvailable: true) let holder: (any Holder)?
	}
	"""

	/// `App` of the tests of a call reached on a route to a root that takes the label of another type: `Middle`, which calls
	/// `Screen`’s mock, is built by `First`, which builds a `holder`, and by `Second`, which does not, beneath a `Root` that
	/// receives `holder` as a `Token`.
	private static let callReachingRootOfAnotherTypeApp = """
	public final class Token {
	    public init() {}
	}

	@Instantiable
	public final class Middle: Instantiable {
	    public init(screen: Screen) {
	        self.screen = screen
	    }

	    @Instantiated let screen: Screen
	}

	@Instantiable
	public final class PlainHolder: Holder, Instantiable {
	    public init() {}
	}

	@Instantiable
	public final class First: Instantiable {
	    public init(holder: any Holder, middle: Middle) {
	        self.holder = holder
	        self.middle = middle
	    }

	    @Instantiated(fulfilledByType: "PlainHolder") let holder: any Holder
	    @Instantiated let middle: Middle
	}

	@Instantiable
	public final class Second: Instantiable {
	    public init(middle: Middle) {
	        self.middle = middle
	    }

	    @Instantiated let middle: Middle
	}

	@Instantiable(generateMock: true)
	public final class Root: Instantiable {
	    public init(holder: Token, first: First, second: Second) {
	        self.holder = holder
	        self.first = first
	        self.second = second
	    }

	    @Received let holder: Token
	    @Instantiated let first: First
	    @Instantiated let second: Second
	}
	"""

	/// `Feed`’s `Host`, whose hole `Root`’s mock fills, on a cycle with `Loop` that `Mid` and `MidTwin` each enter.
	private static let holeBeneathTwoEntriesFeed = """
	import SafeDI

	public protocol HoleProtocol: Sendable {}

	public struct AnyHole: HoleProtocol {
	    public init(_ value: any HoleProtocol) {
	        self.value = value
	    }

	    public let value: any HoleProtocol
	}

	public struct HoleMarker: HoleProtocol {
	    public init(_ name: String) {
	        self.name = name
	    }

	    public let name: String
	}

	@Instantiable
	public final class Host: Instantiable, Sendable {
	    public init(hole: AnyHole, loopBuilder: SendableInstantiator<Loop>) {
	        self.hole = hole
	        self.loopBuilder = loopBuilder
	    }

	    @Instantiated(fulfilledByType: "HoleFill", erasedToConcreteExistential: true) public let hole: AnyHole
	    @Instantiated public let loopBuilder: SendableInstantiator<Loop>
	}

	@Instantiable
	public final class Loop: Instantiable, Sendable {
	    public init(hostBuilder: SendableInstantiator<Host>) {
	        self.hostBuilder = hostBuilder
	    }

	    @Instantiated public let hostBuilder: SendableInstantiator<Host>
	}

	@Instantiable(generateMock: .public)
	public final class Mid: Instantiable, Sendable {
	    public init(hostBuilder: SendableInstantiator<Host>) {
	        self.hostBuilder = hostBuilder
	    }

	    @Instantiated public let hostBuilder: SendableInstantiator<Host>
	}

	@Instantiable(generateMock: .public)
	public final class MidTwin: Instantiable, Sendable {
	    public init(hostBuilder: SendableInstantiator<Host>) {
	        self.hostBuilder = hostBuilder
	    }

	    @Instantiated public let hostBuilder: SendableInstantiator<Host>
	}
	"""

	/// `Feed`’s types for a hole beneath a `@Sendable` cycle, `Host` and `Loop`, whose functions two parents enter: `Mid`
	/// enters `Host`’s and `MidTwin` enters `Loop`’s, which hands the places on to `Host`’s.
	private static let holeBeneathTwoFunctionsOfCycleFeed = """
	import SafeDI

	public protocol HoleProtocol: Sendable {}

	public struct AnyHole: HoleProtocol {
	    public init(_ value: any HoleProtocol) {
	        self.value = value
	    }

	    public let value: any HoleProtocol
	}

	public struct HoleMarker: HoleProtocol {
	    public init(_ name: String) {
	        self.name = name
	    }

	    public let name: String
	}

	@Instantiable
	public final class Host: Instantiable, Sendable {
	    public init(hole: AnyHole, loopBuilder: SendableInstantiator<Loop>) {
	        self.hole = hole
	        self.loopBuilder = loopBuilder
	    }

	    @Instantiated(fulfilledByType: "HoleFill", erasedToConcreteExistential: true) public let hole: AnyHole
	    @Instantiated public let loopBuilder: SendableInstantiator<Loop>
	}

	@Instantiable
	public final class Loop: Instantiable, Sendable {
	    public init(hostBuilder: SendableInstantiator<Host>) {
	        self.hostBuilder = hostBuilder
	    }

	    @Instantiated public let hostBuilder: SendableInstantiator<Host>
	}

	@Instantiable(generateMock: .public)
	public final class Mid: Instantiable, Sendable {
	    public init(hostBuilder: SendableInstantiator<Host>) {
	        self.hostBuilder = hostBuilder
	    }

	    @Instantiated public let hostBuilder: SendableInstantiator<Host>
	}

	@Instantiable(generateMock: .public)
	public final class MidTwin: Instantiable, Sendable {
	    public init(loopBuilder: SendableInstantiator<Loop>) {
	        self.loopBuilder = loopBuilder
	    }

	    @Instantiated public let loopBuilder: SendableInstantiator<Loop>
	}
	"""

	/// `Feed`’s `Screen`, whose public mock `App` calls, holding lazily a `Host` whose hole `App` fills, on a cycle with
	/// `Loop` of `Instantiator` and `LazilyInstantiated`, whose functions are not `@Sendable`.
	private static let holeBeneathLazyCycleFeed = """
	import SafeDI

	public protocol HoleProtocol: Sendable {}

	public struct AnyHole: HoleProtocol {
	    public init(_ value: any HoleProtocol) {
	        self.value = value
	    }

	    public let value: any HoleProtocol
	}

	public struct HoleMarker: HoleProtocol {
	    public init(_ name: String) {
	        self.name = name
	    }

	    public let name: String
	}

	@Instantiable
	public final class Host: Instantiable, @unchecked Sendable {
	    public init(hole: AnyHole, loopBuilder: Instantiator<Loop>) {
	        self.hole = hole
	        self.loopBuilder = loopBuilder
	    }

	    @Instantiated(fulfilledByType: "HoleFill", erasedToConcreteExistential: true) public let hole: AnyHole
	    @Instantiated public let loopBuilder: Instantiator<Loop>
	}

	@Instantiable
	public final class Loop: Instantiable, @unchecked Sendable {
	    public init(host: LazilyInstantiated<Host>) {
	        self.host = host
	    }

	    @Instantiated public let host: LazilyInstantiated<Host>
	}

	@Instantiable(generateMock: .public)
	public final class Screen: Instantiable, @unchecked Sendable {
	    public init(host: LazilyInstantiated<Host>) {
	        self.host = host
	    }

	    @Instantiated public let host: LazilyInstantiated<Host>
	}
	"""

	/// `App`’s `Root`, whose `@Sendable` function builds `Detail`, which builds `Feed`’s `Screen` twice.
	private static let sendableFunctionBuildingScreenTwiceApp = """
	@Instantiable(generateMock: .public)
	public final class Root: Instantiable {
	    public init(detailBuilder: SendableInstantiator<Detail>) {
	        self.detailBuilder = detailBuilder
	    }

	    @Instantiated public let detailBuilder: SendableInstantiator<Detail>
	}

	@Instantiable
	public final class Detail: Instantiable, Sendable {
	    public init(screen: Screen, screenTwin: Screen) {
	        self.screen = screen
	        self.screenTwin = screenTwin
	    }

	    @Instantiated public let screen: Screen
	    @Instantiated public let screenTwin: Screen
	}
	"""

	/// `App`’s `Root`, whose `@Sendable` function builds `Detail`, which builds `Mid` and `MidTwin`.
	private static let sendableFunctionBuildingTwoEntriesApp = """
	@Instantiable(generateMock: .public)
	public final class Root: Instantiable {
	    public init(detailBuilder: SendableInstantiator<Detail>) {
	        self.detailBuilder = detailBuilder
	    }

	    @Instantiated public let detailBuilder: SendableInstantiator<Detail>
	}

	@Instantiable
	public final class Detail: Instantiable, Sendable {
	    public init(mid: Mid, midTwin: MidTwin) {
	        self.mid = mid
	        self.midTwin = midTwin
	    }

	    @Instantiated public let mid: Mid
	    @Instantiated public let midTwin: MidTwin
	}
	"""

	/// `Feed`’s `Host`, whose hole `Root`’s mock leaves to the builders it takes, and `Entry` and `Loop`, a cycle that a
	/// `SendableInstantiator` closes and whose `Loop` builds `Host` inside its `@Sendable` function.
	private static let holeBuiltByRootAndInSendableCycleFeed = """
	import SafeDI

	public protocol HoleProtocol: Sendable {}

	public struct HoleMarker: HoleProtocol {
	    public init(_ name: String) {
	        self.name = name
	    }

	    public let name: String
	}

	@Instantiable
	public final class Host: Instantiable {
	    public init(hole: any HoleProtocol) {
	        self.hole = hole
	    }

	    @Instantiated public let hole: any HoleProtocol
	}

	@Instantiable
	public final class Entry: Instantiable {
	    public init(loopBuilder: Instantiator<Loop>) {
	        self.loopBuilder = loopBuilder
	    }

	    @Instantiated public let loopBuilder: Instantiator<Loop>
	}

	@Instantiable
	public final class Loop: Instantiable {
	    public init(entryBuilder: SendableInstantiator<Entry>, host: Host) {
	        self.entryBuilder = entryBuilder
	        self.host = host
	    }

	    @Instantiated public let entryBuilder: SendableInstantiator<Entry>
	    @Instantiated public let host: Host
	}
	"""

	/// `App`’s `Root`, which builds `Host` and `Entry`.
	private static let holeBuiltByRootAndInSendableCycleApp = """
	@Instantiable(generateMock: .public)
	public final class Root: Instantiable {
	    public init(host: Host, entry: Entry) {
	        self.host = host
	        self.entry = entry
	    }

	    @Instantiated public let host: Host
	    @Instantiated public let entry: Entry
	}
	"""

	/// `Feed`’s `Host`, whose hole `Root`’s mock leaves to the builder it takes, `Entry` and `Loop`, a cycle that a
	/// `SendableInstantiator` closes, and `Holder`, which `Entry` builds and which builds `Host` and `Entry` again.
	private static let holeBuiltOnTwoCyclesThroughOneTypeFeed = """
	import SafeDI

	public protocol HoleProtocol: Sendable {}

	public struct HoleMarker: HoleProtocol {
	    public init(_ name: String) {
	        self.name = name
	    }

	    public let name: String
	}

	@Instantiable
	public final class Host: Instantiable {
	    public init(hole: any HoleProtocol) {
	        self.hole = hole
	    }

	    @Instantiated public let hole: any HoleProtocol
	}

	@Instantiable
	public final class Entry: Instantiable {
	    public init(loopBuilder: Instantiator<Loop>, holderBuilder: Instantiator<Holder>) {
	        self.loopBuilder = loopBuilder
	        self.holderBuilder = holderBuilder
	    }

	    @Instantiated public let loopBuilder: Instantiator<Loop>
	    @Instantiated public let holderBuilder: Instantiator<Holder>
	}

	@Instantiable
	public final class Loop: Instantiable {
	    public init(entryBuilder: SendableInstantiator<Entry>) {
	        self.entryBuilder = entryBuilder
	    }

	    @Instantiated public let entryBuilder: SendableInstantiator<Entry>
	}

	@Instantiable
	public final class Holder: Instantiable {
	    public init(entryBuilder: Instantiator<Entry>, host: Host) {
	        self.entryBuilder = entryBuilder
	        self.host = host
	    }

	    @Instantiated public let entryBuilder: Instantiator<Entry>
	    @Instantiated public let host: Host
	}
	"""

	/// `App`’s `Root`, which builds `Entry`.
	private static let holeBuiltOnTwoCyclesThroughOneTypeApp = """
	@Instantiable(generateMock: .public)
	public final class Root: Instantiable {
	    public init(entry: Entry) {
	        self.entry = entry
	    }

	    @Instantiated public let entry: Entry
	}
	"""

	/// `App`’s `Root`, which builds `Mid` and `MidTwin`.
	private static let holeBeneathTwoEntriesApp = """
	@Instantiable(generateMock: .public)
	public final class Root: Instantiable {
	    public init(mid: Mid, midTwin: MidTwin) {
	        self.mid = mid
	        self.midTwin = midTwin
	    }

	    @Instantiated public let mid: Mid
	    @Instantiated public let midTwin: MidTwin
	}
	"""

	/// `Feed`'s `Screen`, whose public mock `App` calls since its initializer is `internal`: it receives `session`, and
	/// instantiates `analytics`, so its mock takes `SafeDIOverrides`; with neither, its mock takes none.
	private static func screen(forwardsID: Bool = false, holdsService: Bool = false, receivesSessionOnlyIfAvailable: Bool = false, holdsAnalytics: Bool = true, receivesSession: Bool = true) -> String {
		var parameters = [String]()
		var assignments = [String]()
		var properties = [String]()
		if forwardsID {
			parameters.append("id: Int")
			assignments.append("self.id = id")
			properties.append("@Forwarded let id: Int")
		}
		if receivesSession {
			parameters.append(receivesSessionOnlyIfAvailable ? "session: Session?" : "session: Session")
			assignments.append("self.session = session")
			properties.append(receivesSessionOnlyIfAvailable ? "@Received(onlyIfAvailable: true) let session: Session?" : "@Received let session: Session")
		}
		if holdsAnalytics {
			parameters.append("analytics: Analytics")
			assignments.append("self.analytics = analytics")
			properties.append("@Instantiated let analytics: Analytics")
		}
		if holdsService {
			parameters.append("service: Service")
			assignments.append("self.service = service")
			properties.append("@Instantiated let service: Service")
		}
		return """
		import SafeDI

		@Instantiable
		public final class Session: Instantiable {
		    public init() {}
		}

		@Instantiable
		public final class Analytics: Instantiable {
		    public init() {}
		}
		\(holdsService ? "\npublic protocol Service {}\n" : "")
		@Instantiable(generateMock: .public)
		public final class Screen: Instantiable {
		    init(\(parameters.joined(separator: ", "))) {
		        \(assignments.joined(separator: "\n        "))
		    }

		    \(properties.joined(separator: "\n    "))
		}
		"""
	}

	/// `Feed`'s `Screen`, which receives `session` of a type nothing builds and takes a default-valued parameter, and holds
	/// `analytics` where `holdsAnalytics` is set.
	private static func stampedScreen(holdsAnalytics: Bool) -> String {
		"""
		import SafeDI

		public final class Session: Sendable {
		    public init() {}
		}

		public final class Stamp: Sendable {
		    public init() {}
		}

		@Instantiable
		public final class Analytics: Instantiable {
		    public init() {}
		}

		@Instantiable(generateMock: .public)
		public final class Screen: Instantiable {
		    init(session: Session\(holdsAnalytics ? ", analytics: Analytics" : ""), stamp: Stamp = Stamp()) {
		        self.session = session\(holdsAnalytics ? "\n        self.analytics = analytics" : "")
		    }

		    @Received let session: Session\(holdsAnalytics ? "\n    @Instantiated let analytics: Analytics" : "")
		}
		"""
	}

	/// `App`'s `Root`, which builds `Holder`, which calls `Screen`'s public mock and builds itself through `holderBuilder`, and
	/// `Feed2`, which receives a `session` of another type than `Screen`'s.
	private static let holderBuildingItselfBesideFeedReceivingSessionOfAnotherType = """
	@Instantiable(generateMock: true)
	public final class Root: Instantiable {
	    public init(holder: Holder, feed2: Feed2) {
	        self.holder = holder
	        self.feed2 = feed2
	    }

	    @Instantiated let holder: Holder
	    @Instantiated let feed2: Feed2
	}

	@Instantiable
	public final class Holder: Instantiable {
	    public init(screen: Screen, holderBuilder: Instantiator<Holder>) {
	        self.screen = screen
	        self.holderBuilder = holderBuilder
	    }

	    @Instantiated let screen: Screen
	    @Instantiated let holderBuilder: Instantiator<Holder>
	}

	@Instantiable
	public final class Marker: Instantiable {
	    public init() {}
	}

	@Instantiable
	public final class Feed2: Instantiable {
	    public init(session: Marker) {
	        self.session = session
	    }

	    @Received let session: Marker
	}
	"""

	/// `Feed`'s `Screen`, which receives `session` and holds an erased instantiator of `AnyService` that forwards nothing,
	/// built by `DefaultService`, which nothing in `Feed` declares.
	private static let instantiatorScreen = """
	import SafeDI

	@Instantiable
	public final class Session: Instantiable {
	    public init() {}
	}

	public protocol Service {}

	public struct AnyService: Service {
	    public init(_ service: any Service) {}
	}

	@Instantiable(generateMock: .public)
	public final class Screen: Instantiable {
	    init(session: Session, serviceBuilder: ErasedInstantiator<(), AnyService>) {
	        self.session = session
	        self.serviceBuilder = serviceBuilder
	    }

	    @Received let session: Session
	    @Instantiated(fulfilledByType: "DefaultService", erasedToConcreteExistential: true) let serviceBuilder: ErasedInstantiator<(), AnyService>
	}
	"""

	/// `Feed`'s `Screen`, which receives `session` and holds `serviceBuilder`, an erased instantiator of `any Service` built
	/// by `DefaultService`, which nothing in `Feed` declares, forwarding `id` or nothing. `Session` is `@Instantiable` only
	/// in `App`, so `Screen`'s mock takes it and a builder for the place, and no overrides.
	private static func erasedPlaceScreen(forwardsID: Bool) -> String {
		let forwarded = forwardsID ? "Int" : "()"
		return """
		import SafeDI

		public final class Session: Instantiable {
		    public init() {}
		}

		public protocol Service {}

		@Instantiable(generateMock: .public)
		public final class Screen: Instantiable {
		    init(session: Session, serviceBuilder: ErasedInstantiator<\(forwarded), any Service>) {
		        self.session = session
		        self.serviceBuilder = serviceBuilder
		    }

		    @Received let session: Session
		    @Instantiated(fulfilledByType: "DefaultService") let serviceBuilder: ErasedInstantiator<\(forwarded), any Service>
		}
		"""
	}

	/// `Feed`'s `Screen`, whose public mock builds it with its hand-written mock `preview(service:)`, `internal` so that
	/// `App` calls the public mock, and takes a builder for `service`, which nothing in `Feed` fulfills.
	private static let screenWithHandWrittenMock = """
	import SafeDI

	@Instantiable
	public final class Session: Instantiable {
	    public init() {}
	}

	public protocol Service {}

	@Instantiable(generateMock: .public, customMockName: "preview")
	public final class Screen: Instantiable {
	    init(service: Service) {
	        self.service = service
	    }

	    static func preview(service: Service) -> Screen {
	        Screen(service: service)
	    }

	    @Instantiated let service: Service
	}
	"""

	/// `Feed`'s `Screen` with every type `Sendable`, so that `App` builds a call of its public mock inside a `@Sendable`
	/// function.
	private static let sendableScreen = """
	import SafeDI

	@Instantiable
	public final class Session: Instantiable, Sendable {
	    public init() {}
	}

	@Instantiable
	public final class Analytics: Instantiable, Sendable {
	    public init() {}
	}

	@Instantiable(generateMock: .public)
	public final class Screen: Instantiable, @unchecked Sendable {
	    init(session: Session, analytics: Analytics) {
	        self.session = session
	        self.analytics = analytics
	    }

	    @Received let session: Session
	    @Instantiated let analytics: Analytics
	}
	"""

	/// `Feed`'s `Screen`, whose public mock takes a builder of the places of `Service`, which `App` fills.
	private static let screenFillingService = """
	import SafeDI

	public protocol Service {}

	@Instantiable(generateMock: .public)
	public final class Screen: Instantiable {
	    init(service: Service) {
	        self.service = service
	    }

	    @Instantiated let service: Service
	}
	"""

	/// `App`'s `Root`, whose public mock calls `Screen`'s and fills its place of `Service` with `DefaultService`.
	private static let rootCallingScreenFillingService = """
	@Instantiable(generateMock: .public)
	public final class Root: Instantiable {
	    public init(screen: Screen) {
	        self.screen = screen
	    }

	    @Instantiated let screen: Screen
	}

	@Instantiable(fulfillingAdditionalTypes: [Service.self])
	public final class DefaultService: Service, Instantiable {
	    public init() {}
	}
	"""

	/// `App`'s `Root`, whose public mock calls `Screen`'s and fills its place of `Service` with `DefaultService`, which
	/// builds a place of `Gadget` and takes a default-valued parameter, so that its configuration has a field.
	private static let rootCallingScreenFillingServiceThatBuildsPlace = """
	public protocol Gadget {}

	@Instantiable(generateMock: .public)
	public final class Root: Instantiable {
	    public init(screen: Screen) {
	        self.screen = screen
	    }

	    @Instantiated let screen: Screen
	}

	@Instantiable(fulfillingAdditionalTypes: [Service.self])
	public final class DefaultService: Service, Instantiable {
	    public init(gadget: Gadget, count: Int = 0) {
	        self.gadget = gadget
	    }

	    @Instantiated let gadget: Gadget
	}
	"""

	/// `Root`'s public mock of `rootCallingScreenFillingServiceThatBuildsPlace`.
	private static let rootCallingScreenFillingServiceThatBuildsPlaceMock = generatedFileHeader + """
	#if canImport(Feed)
	import Feed
	#endif
	#if canImport(SafeDI)
	import SafeDI
	#endif

	#if DEBUG
	extension Root {
	    nonisolated public enum SafeDIMockScope_Gadget {
	        nonisolated public struct screen_serviceBuilder_Values {}

	        nonisolated public enum DefaultService_Scope {
	            nonisolated public struct gadget_Values {}

	            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
	            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
	                public let gadget: (gadget_Values) -> __safeDI_Built

	                public init(gadget: @escaping (gadget_Values) -> __safeDI_Built) {
	                    self.gadget = gadget
	                }

	                public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
	                    self.init(gadget: { _ in __safeDI_builder() })
	                }
	            }
	        }

	        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
	        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
	            public let screen_serviceBuilder: (screen_serviceBuilder_Values) -> Screen.SafeDIMockScope_Service.__safeDI_Builder<SafeDIMockScope_Gadget.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>

	            public init(screen_serviceBuilder: @escaping (screen_serviceBuilder_Values) -> Screen.SafeDIMockScope_Service.__safeDI_Builder<SafeDIMockScope_Gadget.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>) {
	                self.screen_serviceBuilder = screen_serviceBuilder
	            }

	            public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
	                self.init(screen_serviceBuilder: { _ in .init(__safeDI_noScope: { .init(__safeDI_noScope: __safeDI_builder) }) })
	            }
	        }
	    }

	    /// Overrides for the mock dependency tree.
	    nonisolated public struct SafeDIOverrides {
	        public init() {}
	    }

	    public static func mock(
	        gadgetBuilder: @escaping () -> Gadget,
	        serviceBuilder: (() -> Service)? = nil,
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> Root {
	        Root.__safeDI_mock(gadgetBuilder: .init(__safeDI_noScope: gadgetBuilder), serviceBuilder: serviceBuilder, safeDIOverrides: safeDIOverrides)
	    }

	    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
	    public static func __safeDI_mock(
	        gadgetBuilder __safeDI_gadgetBuilder: Root.SafeDIMockScope_Gadget.__safeDI_Builder<Gadget>,
	        serviceBuilder __safeDI_serviceBuilder: (() -> Service)? = nil,
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> Root {
	        let __safeDI_gadgetBuilder_screen_serviceBuilder = __safeDI_gadgetBuilder.screen_serviceBuilder(SafeDIMockScope_Gadget.screen_serviceBuilder_Values())
	        func __safeDI_screen() -> Screen {
	            func __safeDI_serviceBuilder_Screen_service(_ scope: Screen.SafeDIMockScope_Service.service_Values, __safeDI_screen_serviceBuilder: SafeDIMockScope_Gadget.DefaultService_Scope.__safeDI_Builder<Gadget>) -> Service {
	                func __safeDI_service() -> DefaultService {
	                    let gadget: Gadget = __safeDI_screen_serviceBuilder.gadget(SafeDIMockScope_Gadget.DefaultService_Scope.gadget_Values())
	                    return DefaultService(gadget: gadget)
	                }
	                let service: Service = __safeDI_service()
	                return service
	            }
	            func __safeDI_serviceBuilder_Screen(up: Screen.SafeDIMockScope_Service.__safeDI_Builder<SafeDIMockScope_Gadget.DefaultService_Scope.__safeDI_Builder<Gadget>>) -> Screen.SafeDIMockScope_Service.__safeDI_Builder<Service> {
	                .init(service: { scope in __safeDI_serviceBuilder_Screen_service(scope, __safeDI_screen_serviceBuilder: up.service(scope)) })
	            }
	            _ = Screen.__safeDI_Screen_mock_46B0A8678544AF32.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
	            return Screen.__safeDI_mock(serviceBuilder: __safeDI_serviceBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_serviceBuilder_Screen(up: __safeDI_gadgetBuilder_screen_serviceBuilder))
	        }
	        let screen: Screen = __safeDI_screen()
	        return Root(screen: screen)
	    }
	}

	extension Root {
	    public enum __safeDI_Root_mock_62B1647049691391 {}
	}
	#endif
	"""

	/// `Feed`'s `Screen`, whose public mock takes a builder of the places of `Service`, and `Badge`, which declares a public
	/// mock and has no place.
	private static let screenFillingServiceAndBadge = """
	import SafeDI

	public protocol Service {}

	@Instantiable(generateMock: .public)
	public final class Screen: Instantiable {
	    init(service: Service) {
	        self.service = service
	    }

	    @Instantiated let service: Service
	}

	@Instantiable(generateMock: .public)
	public final class Badge: Instantiable {
	    public init() {}
	}
	"""

	/// `screenFillingServiceAndBadge` with a place of `Gadget` in `Badge`.
	private static let screenFillingServiceAndBadgeWithPlace = """
	import SafeDI

	public protocol Service {}
	public protocol Gadget {}

	@Instantiable(generateMock: .public)
	public final class Screen: Instantiable {
	    init(service: Service) {
	        self.service = service
	    }

	    @Instantiated let service: Service
	}

	@Instantiable(generateMock: .public)
	public final class Badge: Instantiable {
	    public init(gadget: Gadget) {
	        self.gadget = gadget
	    }

	    @Instantiated let gadget: Gadget
	}
	"""

	/// `App`'s `Root`, whose mock calls `Screen`'s and fills its place of `Service` with `DefaultService`, which builds `Badge`.
	private static let rootFillingServiceWithBadge = """
	@Instantiable(generateMock: true)
	public final class Root: Instantiable {
	    public init(screen: Screen) {
	        self.screen = screen
	    }

	    @Instantiated let screen: Screen
	}

	@Instantiable(fulfillingAdditionalTypes: [Service.self])
	public final class DefaultService: Service, Instantiable {
	    public init(badge: Badge) {
	        self.badge = badge
	    }

	    @Instantiated let badge: Badge
	}
	"""

	/// `rootFillingServiceWithBadge` with `Root`'s mock public.
	private static let publicRootFillingServiceWithBadge = """
	@Instantiable(generateMock: .public)
	public final class Root: Instantiable {
	    public init(screen: Screen) {
	        self.screen = screen
	    }

	    @Instantiated let screen: Screen
	}

	@Instantiable(fulfillingAdditionalTypes: [Service.self])
	public final class DefaultService: Service, Instantiable {
	    public init(badge: Badge) {
	        self.badge = badge
	    }

	    @Instantiated let badge: Badge
	}
	"""

	/// `App`'s generated mock of `Root` (`publicRootFillingServiceWithBadge`).
	private static let publicRootFillingServiceWithBadgeMock = generatedFileHeader + """
	#if canImport(Feed)
	import Feed
	#endif
	#if canImport(SafeDI)
	import SafeDI
	#endif

	#if DEBUG
	extension Root {
	    /// Overrides for the mock dependency tree.
	    nonisolated public struct SafeDIOverrides {
	        public init(
	            screen: ((@escaping () -> Service) -> Screen)? = nil
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                screen: screen
	            )
	        }

	        public var screen: ((@escaping () -> Service) -> Screen)? { __safeDI_storage.screen }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage {
	            init(
	                screen: ((@escaping () -> Service) -> Screen)?
	            ) {
	                self.screen = screen
	            }

	            let screen: ((@escaping () -> Service) -> Screen)?
	        }
	    }

	    public static func mock(
	        serviceBuilder: (() -> Service)? = nil,
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> Root {
	        Root.__safeDI_mock(serviceBuilder: serviceBuilder, safeDIOverrides: safeDIOverrides)
	    }

	    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
	    public static func __safeDI_mock(
	        serviceBuilder __safeDI_serviceBuilder: (() -> Service)? = nil,
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> Root {
	        func __safeDI_screen() -> Screen {
	            func __safeDI_serviceBuilder_Screen_service() -> Service {
	                func __safeDI_service() -> DefaultService {
	                    let badge = Badge()
	                    return DefaultService(badge: badge)
	                }
	                let service: Service = __safeDI_service()
	                return service
	            }
	            func __safeDI_serviceBuilder_Screen() -> Screen.SafeDIMockScope_Service.__safeDI_Builder<Service> {
	                .init(service: { _ in __safeDI_serviceBuilder_Screen_service() })
	            }
	            _ = Screen.__safeDI_Screen_mock_46B0A8678544AF32.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
	            return if let safeDIBuilder = safeDIOverrides.screen { safeDIBuilder({ if let __safeDI_serviceBuilder { __safeDI_serviceBuilder() } else { __safeDI_serviceBuilder_Screen_service() } }) } else { Screen.__safeDI_mock(serviceBuilder: __safeDI_serviceBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_serviceBuilder_Screen()) }
	        }
	        let screen: Screen = __safeDI_screen()
	        return Root(screen: screen)
	    }
	}

	extension Root {
	    public enum __safeDI_Root_mock_E1553F902C7FFA09 {}
	}
	#endif
	"""

	/// `App`'s generated mock of `Root` (`rootFillingServiceWithBadge`).
	private static let rootFillingServiceWithBadgeMock = generatedFileHeader + """
	#if canImport(Feed)
	import Feed
	#endif
	#if canImport(SafeDI)
	import SafeDI
	#endif

	#if DEBUG
	extension Root {
	    /// Overrides for the mock dependency tree.
	    struct SafeDIOverrides {
	        init(
	            screen: ((@escaping () -> Service) -> Screen)? = nil
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                screen: screen
	            )
	        }

	        var screen: ((@escaping () -> Service) -> Screen)? { __safeDI_storage.screen }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage {
	            init(
	                screen: ((@escaping () -> Service) -> Screen)?
	            ) {
	                self.screen = screen
	            }

	            let screen: ((@escaping () -> Service) -> Screen)?
	        }
	    }

	    static func mock(
	        serviceBuilder: (() -> Service)? = nil,
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> Root {
	        func __safeDI_screen() -> Screen {
	            func __safeDI_serviceBuilder_Screen_service() -> Service {
	                func __safeDI_service() -> DefaultService {
	                    let badge = Badge()
	                    return DefaultService(badge: badge)
	                }
	                let service: Service = __safeDI_service()
	                return service
	            }
	            func __safeDI_serviceBuilder_Screen() -> Screen.SafeDIMockScope_Service.__safeDI_Builder<Service> {
	                .init(service: { _ in __safeDI_serviceBuilder_Screen_service() })
	            }
	            _ = Screen.__safeDI_Screen_mock_46B0A8678544AF32.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
	            return if let safeDIBuilder = safeDIOverrides.screen { safeDIBuilder({ if let serviceBuilder { serviceBuilder() } else { __safeDI_serviceBuilder_Screen_service() } }) } else { Screen.__safeDI_mock(serviceBuilder: serviceBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_serviceBuilder_Screen()) }
	        }
	        let screen: Screen = __safeDI_screen()
	        return Root(screen: screen)
	    }
	}
	#endif
	"""

	/// `App`'s `Root`, whose public mock builds `Holder`, which calls `Screen`'s public mock and fills its place of `Service`
	/// with `DefaultService`.
	private static let rootBuildingHolderCallingScreenFillingService = """
	@Instantiable(generateMock: .public)
	public final class Root: Instantiable {
	    public init(holder: Holder) {
	        self.holder = holder
	    }

	    @Instantiated let holder: Holder
	}

	@Instantiable
	public final class Holder: Instantiable {
	    public init(screen: Screen) {
	        self.screen = screen
	    }

	    @Instantiated let screen: Screen
	}

	@Instantiable(fulfillingAdditionalTypes: [Service.self])
	public final class DefaultService: Service, Instantiable {
	    public init() {}
	}
	"""

	/// `Feed`'s `Screen`, whose public mock takes builders of the places of `Service` and `Gadget` and which receives `Mark`
	/// again in `MarkReader`.
	private static let screenFillingServicePassingUpServiceSendableReceivingMark = """
	import SafeDI

	public protocol Service {}

	public protocol ServiceSendable {}

	@Instantiable(generateMock: .public)
	public struct Screen: Instantiable {
	    init(markReader: MarkReader, mark: Mark, service: any Service, serviceSendable: any ServiceSendable) {
	        self.markReader = markReader
	        self.mark = mark
	        self.service = service
	        self.serviceSendable = serviceSendable
	    }

	    @Instantiated let markReader: MarkReader
	    @Instantiated let mark: Mark
	    @Instantiated public let service: any Service
	    @Instantiated public let serviceSendable: any ServiceSendable
	}

	@Instantiable
	public final class Mark: Instantiable {
	    public init() {}
	}

	@Instantiable
	public final class MarkReader: Instantiable {
	    public init(mark: Mark) {
	        self.mark = mark
	    }

	    @Received let mark: Mark
	}
	"""

	/// `App`'s `Root`, whose mock calls `Screen`'s and fills its place of `Service` with `LiveService`.
	private static let rootCallingScreenFillingServiceWithLive = """
	@Instantiable(fulfillingAdditionalTypes: [Service.self])
	public struct LiveService: Service, Instantiable {
	    public init() {}
	}

	@Instantiable(generateMock: true)
	public struct Root: Instantiable {
	    public init(screen: Screen) {
	        self.screen = screen
	    }

	    @Instantiated public let screen: Screen
	}
	"""

	/// `App`'s generated mock of `Root` (`rootCallingScreenFillingService`).
	private static let rootCallingScreenFillingServiceMock = generatedFileHeader + """
	#if canImport(Feed)
	import Feed
	#endif
	#if canImport(SafeDI)
	import SafeDI
	#endif

	#if DEBUG
	extension Root {
	    /// Overrides for the mock dependency tree.
	    nonisolated public struct SafeDIOverrides {
	        public init(
	            screen: ((@escaping () -> Service) -> Screen)? = nil
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                screen: screen
	            )
	        }

	        public var screen: ((@escaping () -> Service) -> Screen)? { __safeDI_storage.screen }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage {
	            init(
	                screen: ((@escaping () -> Service) -> Screen)?
	            ) {
	                self.screen = screen
	            }

	            let screen: ((@escaping () -> Service) -> Screen)?
	        }
	    }

	    public static func mock(
	        serviceBuilder: (() -> Service)? = nil,
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> Root {
	        Root.__safeDI_mock(serviceBuilder: serviceBuilder, safeDIOverrides: safeDIOverrides)
	    }

	    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
	    public static func __safeDI_mock(
	        serviceBuilder __safeDI_serviceBuilder: (() -> Service)? = nil,
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> Root {
	        func __safeDI_screen() -> Screen {
	            func __safeDI_serviceBuilder_Screen_service() -> Service {
	                let service: Service = DefaultService()
	                return service
	            }
	            func __safeDI_serviceBuilder_Screen() -> Screen.SafeDIMockScope_Service.__safeDI_Builder<Service> {
	                .init(service: { _ in __safeDI_serviceBuilder_Screen_service() })
	            }
	            _ = Screen.__safeDI_Screen_mock_46B0A8678544AF32.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
	            return if let safeDIBuilder = safeDIOverrides.screen { safeDIBuilder({ if let __safeDI_serviceBuilder { __safeDI_serviceBuilder() } else { __safeDI_serviceBuilder_Screen_service() } }) } else { Screen.__safeDI_mock(serviceBuilder: __safeDI_serviceBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_serviceBuilder_Screen()) }
	        }
	        let screen: Screen = __safeDI_screen()
	        return Root(screen: screen)
	    }
	}

	extension Root {
	    public enum __safeDI_Root_mock_E1553F902C7FFA09 {}
	}
	#endif
	"""

	/// `Feed`'s `Service`, whose public mock `App` calls since `Session`, which it instantiates, is `package`, and which
	/// `App` reaches erased to `AnyServicing`.
	private static let erasedService = """
	import SafeDI

	@Instantiable
	public final class Analytics: Instantiable {
	    public init() {}
	}

	@Instantiable
	package final class Session: Instantiable {
	    package init() {}
	}

	@Instantiable(generateMock: .public)
	public final class Service: Instantiable {
	    package init(analytics: Analytics, session: Session) {
	        self.analytics = analytics
	        self.session = session
	    }

	    @Received let analytics: Analytics
	    @Instantiated let session: Session
	}

	public protocol Servicing {}

	extension Service: Servicing {}

	public struct AnyServicing: Servicing {
	    public init(_ servicing: any Servicing) {}
	}
	"""

	/// `Feed`'s `Node`, a public mock whose `Step` receives a builder of `Node` that nothing in `Node`'s tree builds.
	private static let loopingNode = """
	import SafeDI

	public protocol Api {}

	@Instantiable(generateMock: .public)
	public final class Node: Instantiable {
	    init(api: any Api, step: Step) {
	        self.api = api
	        self.step = step
	    }

	    @Instantiated let api: any Api
	    @Instantiated let step: Step
	}

	@Instantiable
	public final class Step: Instantiable {
	    public init(nodeBuilder: Instantiator<Node>) {
	        self.nodeBuilder = nodeBuilder
	    }

	    @Received let nodeBuilder: Instantiator<Node>
	}
	"""

	/// `App`'s generated mock file as the walk writes it, from the modules `mockOfRoot(feed:app:)` generates.
	private mutating func walkMockOfRoot(feed: String, app: String) async throws -> String? {
		let modules = [
			ModuleFixture(name: "Feed", packageName: "feedpkg", swiftFileContentByFilePath: ["Screen.swift": feed]),
			ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: ["Root.swift": "import Feed\nimport SafeDI\n\n" + app], dependencies: ["Feed"]),
		]
		var filesMade = [URL]()
		defer { filesToDelete += filesMade }
		let output = try await generatingMocksByTheWalk {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesMade)
		}
		return output.modules["App"]?.generatedFiles.values.first
	}

	/// `mockOfRoot(feed:app:)` under the four switches the mock gate runs with (mock layout, filled calls, shared mock worlds
	/// and homes).
	private mutating func mockOfRootUnderMockGateSwitches(feed: String, app: String, integration: MultiModuleIntegration = .moduleInfo) async throws -> (output: String?, reports: [NodeRecordsReport]) {
		try await NodeRecordsObservation.$recordsFilledCalls.withValue(true) {
			try await NodeRecordsObservation.$sharesMockWorlds.withValue(true) {
				try await MockBuilderHomesObservation.$writesHomes.withValue(true) {
					try await mockOfRoot(feed: feed, app: app, integration: integration)
				}
			}
		}
	}

	/// `mockOfRoot(feed:app:)`, with what became of `Root` where the mock worlds’ pre-pass left its tree unbuilt
	/// (`MockRootTreeSkipReport`): laid out from its own lowering’s records, or built after they refused.
	private mutating func mockOfRootReportingTreeSkips(feed: String, app: String) async throws -> (output: String?, reports: [NodeRecordsReport], treeSkips: [MockRootTreeSkipReport]) {
		let (stream, continuation) = AsyncStream.makeStream(of: MockRootTreeSkipReport.self)
		let (output, reports) = try await MockRootTreeSkipObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
			try await mockOfRoot(feed: feed, app: app)
		}
		continuation.finish()
		var treeSkips = [MockRootTreeSkipReport]()
		for await report in stream where report.root == "Root" {
			treeSkips.append(report)
		}
		return (output, reports, treeSkips)
	}

	/// The comment on a generated line that names the guard enum of `typeName`, declared in module `moduleName`, under
	/// `integration`.
	private static func guardComment(under integration: MultiModuleIntegration, moduleName: String, typeName: String) -> String {
		switch integration {
		case .moduleInfo:
			"If this line does not compile, compile the code SafeDI generates for module \(moduleName) into \(moduleName): under Bazel, add \(moduleName)’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes."
		case .swiftPackagePlugin:
			"If this line does not compile, add the SafeDI plugin to the target that declares \(typeName)."
		}
	}

	/// What `probes` of the mock of `Root` of `feed` and `app` build, laid out from node records, or `nil` where compile
	/// verification is off, and whether each mock of `Root` is laid out from node records.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func descriptionOfMockOfRoot(feed: String, app: String, probes: [DifferentialValueProbe]) async throws -> (String?, [Bool]) {
		let modules = [
			ModuleFixture(name: "Feed", packageName: "feedpkg", swiftFileContentByFilePath: ["Screen.swift": feed]),
			ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: ["Root.swift": "import Feed\nimport SafeDI\n\n" + app], dependencies: ["Feed"]),
		]
		let (stream, continuation) = AsyncStream.makeStream(of: NodeRecordsReport.self)
		var filesMade = [URL]()
		let output = try await NodeRecordsObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesMade)
		}
		filesToDelete += filesMade
		continuation.finish()
		var isLaidOutFromNodeRecords = [Bool]()
		for await report in stream where report.isMockRoot && report.root == "Root" {
			isLaidOutFromNodeRecords.append(report.isLaidOutFromNodeRecords)
		}
		let description = try await DifferentialValueOracle.describe(
			DifferentialValuePath(output: output, modules: modules),
			probes: probes,
			filesToDelete: &filesToDelete,
		)
		return (description, isLaidOutFromNodeRecords)
	}

	/// `App`'s generated mock file under `integration`, and the report of each mock root of `App`.
	/// The message of each error generating `Root`’s modules reports, after its location, where `generate` refuses them.
	private mutating func errorMessagesOfMockOfRoot(feed: String, app: String) async -> [String] {
		let modules = [
			ModuleFixture(name: "Feed", packageName: "feedpkg", swiftFileContentByFilePath: ["Screen.swift": feed]),
			ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: ["Root.swift": "import Feed\nimport SafeDI\n\n" + app], dependencies: ["Feed"]),
		]
		var filesMade = [URL]()
		defer { filesToDelete += filesMade }
		do {
			_ = try await NodeRecordsObservation.$laysOutRoots.withValue(true) {
				try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesMade)
			}
			return []
		} catch {
			return "\(error)".split(separator: "\n").map { line in
				line.components(separatedBy: ": error: ").last ?? String(line)
			}
		}
	}

	private mutating func mockOfRoot(feed: String, app: String, integration: MultiModuleIntegration = .moduleInfo) async throws -> (String?, [NodeRecordsReport]) {
		let modules = [
			ModuleFixture(name: "Feed", packageName: "feedpkg", swiftFileContentByFilePath: ["Screen.swift": feed]),
			ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: ["Root.swift": "import Feed\nimport SafeDI\n\n" + app], dependencies: ["Feed"]),
		]
		let (stream, continuation) = AsyncStream.makeStream(of: NodeRecordsReport.self)
		var filesMade = [URL]()
		defer { filesToDelete += filesMade }
		let output = try await NodeRecordsObservation.$laysOutRoots.withValue(true) {
			try await NodeRecordsObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
				try await executeSafeDIToolMultiModuleTest(modules: modules, integration: integration, filesToDelete: &filesMade)
			}
		}
		continuation.finish()
		var reports = [NodeRecordsReport]()
		for await report in stream where report.isMockRoot && report.root == "Root" {
			reports.append(report)
		}
		// The SwiftPM plugin writes a file per mocked type, where every other integration writes one file per module.
		let generatedFiles = output.modules["App"]?.generatedFiles
		switch integration {
		case .moduleInfo:
			return (generatedFiles?.values.first, reports)
		case .swiftPackagePlugin:
			return (generatedFiles?["Root+SafeDIMock.swift"], reports)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_refusesMockActor_whenLeafBothCyclesBuildIsOnSendableCycleOfItsOwn() async {
		// `Leaf`, which `A`’s `@Sendable` cycle beneath the actor `Store` and the plain `C` and `D` cycle both build, is on a
		// `@Sendable` cycle of its own, so it takes the places: its one function joins the `Sendable` group to the plain
		// one, whose configurations the `Sendable` places cannot hold, so the world stays refused.
		let messages = await errorMessagesOfMockOfRoot(
			feed: Self.screen(receivesSession: false),
			app: """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(store: Store, cBuilder: Instantiator<C>) {
			        self.store = store
			        self.cBuilder = cBuilder
			    }

			    @Instantiated let store: Store
			    @Instantiated let cBuilder: Instantiator<C>
			}

			@Instantiable
			public actor Store: Instantiable {
			    public init(aBuilder: SendableInstantiator<A>) {
			        self.aBuilder = aBuilder
			    }

			    @Instantiated let aBuilder: SendableInstantiator<A>
			}

			@Instantiable
			public final class A: Instantiable, Sendable {
			    public init(again: SendableInstantiator<A>, leaf: Leaf) {
			        self.again = again
			        self.leaf = leaf
			    }

			    @Instantiated let again: SendableInstantiator<A>
			    @Instantiated let leaf: Leaf
			}

			@Instantiable
			public final class C: Instantiable {
			    public init(dBuilder: Instantiator<D>, leaf: Leaf) {
			        self.dBuilder = dBuilder
			        self.leaf = leaf
			    }

			    @Instantiated let dBuilder: Instantiator<D>
			    @Instantiated let leaf: Leaf
			}

			@Instantiable
			public final class D: Instantiable {
			    public init(cBuilder: Instantiator<C>) {
			        self.cBuilder = cBuilder
			    }

			    @Instantiated let cBuilder: Instantiator<C>
			}

			@Instantiable
			public final class Leaf: Instantiable, Sendable {
			    public init(inner: Inner, againBuilder: SendableInstantiator<Leaf>) {
			        self.inner = inner
			        self.againBuilder = againBuilder
			    }

			    @Instantiated let inner: Inner
			    @Instantiated let againBuilder: SendableInstantiator<Leaf>
			}

			@Instantiable
			public final class Inner: Instantiable, Sendable {
			    public init(value: Int = 3) {
			        self.value = value
			    }

			    let value: Int
			}
			""",
		)
		#expect(messages == ["SafeDI cannot yet generate code for `Root`: mock built after records refused (mockActor). Please file an issue with this graph."])
	}

	/// A `Feed` whose `@Sendable` cycle of `Host` and `Loop` holds a hole: `Host`’s function holds the hole and builds
	/// `Loop`, whose lazily held `Host` closes the cycle, and `MidTwin`, a public mock, enters it at `Loop`.
	private static let holeBeneathSendableCycleEnteredAtLoopFeed = """
	import SafeDI

	public protocol HoleProtocol: Sendable {}

	public struct AnyHole: HoleProtocol {
	    public init(_ value: any HoleProtocol) {
	        self.value = value
	    }

	    public let value: any HoleProtocol
	}

	public struct HoleMarker: HoleProtocol {
	    public init(_ name: String) {
	        self.name = name
	    }

	    public let name: String
	}

	@Instantiable
	public final class Host: Instantiable, @unchecked Sendable {
	    public init(hole: AnyHole, loopBuilder: SendableInstantiator<Loop>) {
	        self.hole = hole
	        self.loopBuilder = loopBuilder
	    }

	    @Instantiated(fulfilledByType: "HoleFill", erasedToConcreteExistential: true) public let hole: AnyHole
	    @Instantiated public let loopBuilder: SendableInstantiator<Loop>
	}

	@Instantiable
	public final class Loop: Instantiable, @unchecked Sendable {
	    public init(host: LazilyInstantiated<Host>) {
	        self.host = host
	    }

	    @Instantiated public let host: LazilyInstantiated<Host>
	}

	@Instantiable(generateMock: .public)
	public final class MidTwin: Instantiable, @unchecked Sendable {
	    public init(loopBuilder: SendableInstantiator<Loop>) {
	        self.loopBuilder = loopBuilder
	    }

	    @Instantiated public let loopBuilder: SendableInstantiator<Loop>
	}
	"""

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_refusesSendable_whenOneParentEntersSendableCycleAboveHoleAtHostAndAnotherAtLoop() async {
		// `Detail` enters the cycle at `Host`, whose function holds the hole, and `MidTwin` at `Loop`, which only hands the
		// places on: `Loop`’s function would make the member call on `MidTwin`’s route that no body hands it, and `Host`’s
		// would read `Detail`’s route for the host `MidTwin`’s loop builds, so the world stays refused.
		let messages = await errorMessagesOfMockOfRoot(
			feed: Self.holeBeneathSendableCycleEnteredAtLoopFeed,
			app: """
			@Instantiable(generateMock: .public)
			public final class Root: Instantiable, @unchecked Sendable {
			    public init(detailBuilder: Instantiator<Detail>) {
			        self.detailBuilder = detailBuilder
			    }

			    @Instantiated let detailBuilder: Instantiator<Detail>
			}

			@Instantiable
			public final class Detail: Instantiable, @unchecked Sendable {
			    public init(host: LazilyInstantiated<Host>, midTwin: MidTwin) {
			        self.host = host
			        self.midTwin = midTwin
			    }

			    @Instantiated let host: LazilyInstantiated<Host>
			    @Instantiated let midTwin: MidTwin
			}
			""",
		)
		#expect(messages == ["SafeDI cannot yet generate code for `Root`: mock built after records refused (sendable). Please file an issue with this graph."])
	}

	/// A public mock whose place `hole` the caller’s module fills with `HoleFill`.
	private static let panelWithFilledPlace = """
	import SafeDI

	public protocol HoleProtocol: Sendable {}

	public struct AnyHole: HoleProtocol {
	    public init(_ value: any HoleProtocol) {
	        self.value = value
	    }

	    public let value: any HoleProtocol
	}

	@Instantiable
	public final class HoleContext: Instantiable, Sendable {
	    public init() {}
	}

	@Instantiable(generateMock: .public)
	public final class Panel: Instantiable, Sendable {
	    init(hole: AnyHole) {
	        self.hole = hole
	    }

	    @Instantiated(fulfilledByType: "HoleFill", erasedToConcreteExistential: true) let hole: AnyHole
	}
	"""

	/// `Root`, whose `@Sendable` builder builds a `Page` that builds a `Panel` under each of `labels`, and the `HoleFill`
	/// that fills each `Panel`’s place.
	private static func pageBuildingPanels(_ labels: [String]) -> String {
		"""
		@Instantiable
		public final class HoleFill: Instantiable, HoleProtocol, Sendable {
		    public init(holeContext: HoleContext) {
		        self.holeContext = holeContext
		    }

		    @Received let holeContext: HoleContext
		}

		@Instantiable(generateMock: .public)
		public final class Root: Instantiable, Sendable {
		    public init(pageBuilder: SendableInstantiator<Page>) {
		        self.pageBuilder = pageBuilder
		    }

		    @Instantiated let pageBuilder: SendableInstantiator<Page>
		}

		@Instantiable
		public final class Page: Instantiable, Sendable {
		    public init(\(labels.map { "\($0): Panel" }.joined(separator: ", "))) {
		\(labels.map { "        self.\($0) = \($0)" }.joined(separator: "\n"))
		    }

		\(labels.map { "    @Instantiated let \($0): Panel" }.joined(separator: "\n"))
		}
		"""
	}

	/// The values of `probes` of the mocks of the roots of `sendableCallFeed` and `app` laid out from node records,
	/// compared with the walk’s, and whether each of `roots` is laid out from node records.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func sendableCallComparison(roots: Set<String>, app: [String: String] = Self.sendableCallApp, probes: [DifferentialValueProbe]) async throws -> (DifferentialValueComparison?, [String: [Bool]]) {
		let modules = [
			ModuleFixture(name: "Feed", packageName: "feedpkg", swiftFileContentByFilePath: Self.sendableCallFeed),
			ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: app, dependencies: ["Feed"]),
		]
		let walkOutput = try await generatingMocksByTheWalk { try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete) }
		let (stream, continuation) = AsyncStream.makeStream(of: NodeRecordsReport.self)
		var filesMade = [URL]()
		let output = try await NodeRecordsObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesMade)
		}
		filesToDelete += filesMade
		continuation.finish()
		var reports = [String: [Bool]]()
		for await report in stream where report.isMockRoot && roots.contains(report.root) {
			reports[report.root, default: []].append(report.isLaidOutFromNodeRecords)
		}
		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(output: output, modules: modules),
			knownRight: DifferentialValuePath(output: walkOutput, modules: modules),
			probes: probes,
			filesToDelete: &filesToDelete,
		)
		return (comparison, reports)
	}

	/// `Feed` of the `@Sendable` call tests: `F`’s public mock, which `App` calls, instantiates `api`.
	private static let sendableCallFeed: [String: String] = [
		"F.swift": """
		import SafeDI

		public protocol Marked: AnyObject {
		    var marker: String { get set }
		}

		public func marked<Value: Marked>(_ value: Value, _ marker: String) -> Value {
		    value.marker = marker
		    return value
		}

		public protocol Api: Marked, Sendable {}

		public final class Made: Api, @unchecked Sendable {
		    public init() {}

		    public var marker = "made"
		}

		@Instantiable(generateMock: .public)
		public final class F: Instantiable, Marked, @unchecked Sendable {
		    init(api: any Api) {
		        self.api = api
		    }

		    @Instantiated public let api: any Api
		    public var marker = "built"
		}
		""",
	]

	/// `App` of the `@Sendable` call tests: `First` builds `Hub`, which calls `F`’s public mock, outside any `@Sendable`
	/// function, `Second` inside one, and `Third` both.
	private static let sendableCallApp: [String: String] = [
		"Roots.swift": """
		import Feed
		import SafeDI

		@Instantiable(fulfillingAdditionalTypes: [Api.self])
		public final class Live: Api, Instantiable, @unchecked Sendable {
		    public init() {}

		    public var marker = "built"
		}

		@Instantiable
		public final class Hub: Instantiable, @unchecked Sendable {
		    public init(f: F) {
		        self.f = f
		    }

		    @Instantiated public let f: F
		}

		@Instantiable(generateMock: true)
		public final class First: Instantiable {
		    public init(hub: Hub) {
		        self.hub = hub
		    }

		    @Instantiated public let hub: Hub
		}

		@Instantiable(generateMock: true)
		public final class Second: Instantiable {
		    public init(hubBuilder: SendableInstantiator<Hub>) {
		        self.hubBuilder = hubBuilder
		    }

		    @Instantiated public let hubBuilder: SendableInstantiator<Hub>
		}

		@Instantiable(generateMock: true)
		public final class Third: Instantiable {
		    public init(hub: Hub, hubBuilder: SendableInstantiator<Hub>) {
		        self.hub = hub
		        self.hubBuilder = hubBuilder
		    }

		    @Instantiated public let hub: Hub
		    @Instantiated public let hubBuilder: SendableInstantiator<Hub>
		}
		""",
	]

	/// `App` of the `@Sendable` cycle test: `Screen` builds itself again through a `SendableInstantiator`, and `Middle`, an
	/// unmocked type, between it and `Hub`, which calls `F`’s public mock.
	private static let sendableCycleApp: [String: String] = [
		"Roots.swift": """
		import Feed
		import SafeDI

		@Instantiable(fulfillingAdditionalTypes: [Api.self])
		public final class Live: Api, Instantiable, @unchecked Sendable {
		    public init() {}

		    public var marker = "built"
		}

		@Instantiable
		public final class Hub: Instantiable, @unchecked Sendable {
		    public init(f: F) {
		        self.f = f
		    }

		    @Instantiated public let f: F
		}

		@Instantiable
		public final class Middle: Instantiable, @unchecked Sendable {
		    public init(hub: Hub) {
		        self.hub = hub
		    }

		    @Instantiated public let hub: Hub
		}

		@Instantiable
		public final class Screen: Instantiable, @unchecked Sendable {
		    public init(middle: Middle, screenBuilder: SendableInstantiator<Screen>) {
		        self.middle = middle
		        self.screenBuilder = screenBuilder
		    }

		    @Instantiated public let middle: Middle
		    @Instantiated public let screenBuilder: SendableInstantiator<Screen>
		}

		@Instantiable(generateMock: true)
		public final class Root: Instantiable {
		    public init(screen: Screen) {
		        self.screen = screen
		    }

		    @Instantiated public let screen: Screen
		}

		@Instantiable(generateMock: true)
		public final class SendableRoot: Instantiable {
		    public init(screenBuilder: SendableInstantiator<Screen>) {
		        self.screenBuilder = screenBuilder
		    }

		    @Instantiated public let screenBuilder: SendableInstantiator<Screen>
		}
		""",
	]

	/// `Feed` of the value test: `Panel` and `Screen`, whose public mocks `App` calls, each receive `session` and instantiate
	/// `analytics`, and `Screen` forwards `id`. Each type carries a marker an override's closure sets.
	private static let valueFeed: [String: String] = [
		"Marked.swift": """
		public protocol Marked: AnyObject {
		    var marker: String { get set }
		}

		public func marked<Value: Marked>(_ value: Value, _ marker: String) -> Value {
		    value.marker = marker
		    return value
		}
		""",
		"Screen.swift": """
		import SafeDI

		@Instantiable
		public final class Session: Instantiable, Marked {
		    public init() {}

		    public var marker = "built"
		}

		@Instantiable
		public final class Analytics: Instantiable, Marked {
		    public init() {}

		    public var marker = "built"
		}

		@Instantiable(generateMock: .public)
		public final class Panel: Instantiable, Marked {
		    init(session: Session, analytics: Analytics) {
		        self.session = session
		        self.analytics = analytics
		    }

		    @Received let session: Session
		    @Instantiated let analytics: Analytics
		    public var marker = "built"
		}

		@Instantiable(generateMock: .public)
		public final class Screen: Instantiable, Marked {
		    init(id: Int, session: Session, analytics: Analytics) {
		        self.id = id
		        self.session = session
		        self.analytics = analytics
		    }

		    @Forwarded let id: Int
		    @Received let session: Session
		    @Instantiated let analytics: Analytics
		    public var marker = "built"
		}
		""",
	]

	/// `App` of the value test: `Root` calls `Panel`'s public mock as a constant, and `Screen`'s from an `Instantiator` and
	/// from an `Instantiator` inside `Middle`'s.
	private static let valueApp: [String: String] = [
		"Root.swift": """
		import Feed
		import SafeDI

		@Instantiable(generateMock: true)
		public final class Root: Instantiable {
		    public init(session: Session, panel: Panel, screenBuilder: Instantiator<Screen>, middleBuilder: Instantiator<Middle>) {
		        self.session = session
		        self.panel = panel
		        self.screenBuilder = screenBuilder
		        self.middleBuilder = middleBuilder
		    }

		    @Instantiated let session: Session
		    @Instantiated let panel: Panel
		    @Instantiated let screenBuilder: Instantiator<Screen>
		    @Instantiated let middleBuilder: Instantiator<Middle>
		}

		@Instantiable
		public final class Middle: Instantiable, Marked {
		    public init(session: Session, screenBuilder: Instantiator<Screen>) {
		        self.session = session
		        self.screenBuilder = screenBuilder
		    }

		    @Received let session: Session
		    @Instantiated let screenBuilder: Instantiator<Screen>
		    public var marker = "built"
		}
		""",
	]

	/// `Feed` of the value test of a `Sendable` configuration: `Screen`, whose public mock `App` calls, receives `session`
	/// and instantiates `analytics`. Each type carries a marker an override's closure sets.
	private static let sendableValueFeed: [String: String] = [
		"Marked.swift": """
		public protocol Marked: AnyObject {
		    var marker: String { get set }
		}

		public func marked<Value: Marked>(_ value: Value, _ marker: String) -> Value {
		    value.marker = marker
		    return value
		}
		""",
		"Screen.swift": """
		import SafeDI

		@Instantiable
		public final class Session: Instantiable, Marked, @unchecked Sendable {
		    public init() {}

		    public var marker = "built"
		}

		@Instantiable
		public final class Analytics: Instantiable, Marked, @unchecked Sendable {
		    public init() {}

		    public var marker = "built"
		}

		@Instantiable(generateMock: .public)
		public final class Screen: Instantiable, Marked, @unchecked Sendable {
		    init(session: Session, analytics: Analytics) {
		        self.session = session
		        self.analytics = analytics
		    }

		    @Received let session: Session
		    @Instantiated let analytics: Analytics
		    public var marker = "built"
		}
		""",
	]

	/// `App` of that test: `Root` builds `Middle` as a constant, whose configuration is `@Sendable`-typed since `Holder`
	/// builds it in a `SendableInstantiator`, and `Middle` calls `Screen`'s public mock from an `Instantiator`.
	private static let sendableValueApp: [String: String] = [
		"Root.swift": """
		import Feed
		import SafeDI

		@Instantiable(generateMock: true)
		public final class Root: Instantiable {
		    public init(middle: Middle) {
		        self.middle = middle
		    }

		    @Instantiated let middle: Middle
		}

		@Instantiable(generateMock: true)
		public final class Holder: Instantiable, Sendable {
		    public init(middleBuilder: SendableInstantiator<Middle>) {
		        self.middleBuilder = middleBuilder
		    }

		    @Instantiated let middleBuilder: SendableInstantiator<Middle>
		}

		@Instantiable
		public final class Middle: Instantiable, Marked, @unchecked Sendable {
		    public init(session: Session, screenBuilder: Instantiator<Screen>) {
		        self.session = session
		        self.screenBuilder = screenBuilder
		    }

		    @Instantiated let session: Session
		    @Instantiated let screenBuilder: Instantiator<Screen>
		    public var marker = "built"
		}
		""",
	]

	private var filesToDelete: [URL]
}
