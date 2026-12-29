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

/// The internal mock of a type that generates its dependency tree, laid out from node records where it takes a builder for
/// the places it builds: the type that instantiates a place binds it from the builder at the top of its function, and the
/// mocked type's own place is bound before the nodes, as the mock's walk writes them.
struct SafeDIToolNodeRecordsSeamPlaceBuilderTests: ~Copyable {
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

	@Test(arguments: SeamPlaceBuilderCell.laidOut)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsReleasedValues_whenSeamsOwnMockBindsPlacesFromBuilder(cell: SeamPlaceBuilderCell) async throws {
		let modules = cell.modules
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		if let expectedMock = cell.mock {
			let mock = try Self.mock(of: #require(output.modules["Feature"]?.generatedFiles["Feature.swift"]))
			#expect(mock == expectedMock, "Unexpected mock \(mock)")
		}
		try await RecordedMockValues.expect(
			// The values of the code SafeDI 2.4.6 generates.
			.text(cell.values),
			of: DifferentialValuePath(output: output, modules: modules),
			probes: [
				DifferentialValueProbe("plainProbe()"),
				DifferentialValueProbe(name: "overridden root", expression: "overriddenProbe()"),
			],
			filesToDelete: &filesToDelete,
		)
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// The text of `Service.mock()` in `generatedFile`, from its declaration to its closing brace.
	private static func mock(of generatedFile: String) throws -> String {
		let start = try #require(generatedFile.range(of: "    static func mock("))
		let end = try #require(generatedFile.range(of: "\n    }\n", range: start.upperBound..<generatedFile.endIndex))
		return String(generatedFile[start.lowerBound..<end.upperBound])
	}
}

/// A seam `Service` that generates its own mock and holds places of `UserService`, with the values its mock builds.
struct SeamPlaceBuilderCell: CustomTestStringConvertible, Sendable {
	/// What the cell tests.
	let testDescription: String
	/// The properties `Service` declares.
	let serviceDeclarations: [String]
	/// The call of `Service.mock` that sets every builder and override, each marking the value it returns; empty for a cell
	/// that runs no probe.
	let overriddenCall: String
	/// The call of `Service.mock` the plain probe makes, where it is not the one every other cell's makes.
	var plainCall: String?
	/// What each probe returns beside the `Service` it builds, named `service`.
	var reads = [String]()
	/// What both probes read, in which each builder and override marks the value it set.
	let values: String
	/// The text of `mock()`, where the cell names it.
	var mock: String?

	/// Module `Feature`, which declares the cell's `Service` and the types it builds.
	var modules: [ModuleFixture] {
		let parameters = serviceDeclarations.map { declaration in
			declaration.split(separator: " ").drop { !$0.hasSuffix(":") || $0.hasPrefix("@") }.joined(separator: " ")
		}
		let labels = parameters.map { $0.prefix { $0 != ":" } }
		let returned = (["service"] + reads).joined(separator: ", ")
		return [
			ModuleFixture(name: "Feature", packageName: "Feature", swiftFileContent: [
				Self.types,
				"""
				import SafeDI

				@Instantiable(generateDependencyTree: true, generateMock: true)
				public final class Service: Instantiable {
				    public init(\(parameters.joined(separator: ", "))) {
				\(labels.map { "        self.\($0) = \($0)" }.joined(separator: "\n"))
				    }

				\(serviceDeclarations.map { "    \($0)" }.joined(separator: "\n"))
				}
				""",
			] + (overriddenCall.isEmpty ? [] : [
				"""
				func plainProbe() -> [Any] {
				    let service = \(plainCall ?? "Service.mock(otherServiceBuilder: { LiveOtherService() }, userServiceBuilder: { LiveUserService() })")
				    return [\(returned)]
				}

				func overriddenProbe() -> [Any] {
				    let service = \(overriddenCall)
				    return [\(returned)]
				}
				""".replacingOccurrences(of: "otherServiceBuilder: { LiveOtherService() }, ", with: overriddenCall.contains("otherServiceBuilder") ? "otherServiceBuilder: { LiveOtherService() }, " : ""),
			])),
		]
	}

	/// The cells whose mock is laid out from node records.
	static let laidOut: [SeamPlaceBuilderCell] = [
		SeamPlaceBuilderCell(
			testDescription: "two siblings instantiate the place under one label beside the mocked type's own place",
			serviceDeclarations: ["@Instantiated public let userService: any UserService", "@Instantiated public let settings: Settings", "@Instantiated public let account: Account"],
			overriddenCall: "Service.mock(userServiceBuilder: { marked(LiveUserService(), \"place\") }, safeDIOverrides: .init(settings: { marked(Settings(service: $0), \"settings\") }, account: { marked(Account(service: $0), \"account\") }))",
			values: """
			probe plainProbe()
			Array<Any>
			  0: <1> Service
			    userService: <2> LiveUserService
			      marker: String "built"
			    settings: <3> Settings
			      service: <4> LiveUserService
			        marker: String "built"
			      marker: String "built"
			    account: <5> Account
			      service: <6> LiveUserService
			        marker: String "built"
			      marker: String "built"
			probe overridden root
			Array<Any>
			  0: <1> Service
			    userService: <2> LiveUserService
			      marker: String "place"
			    settings: <3> Settings
			      service: <4> LiveUserService
			        marker: String "place"
			      marker: String "settings"
			    account: <5> Account
			      service: <6> LiveUserService
			        marker: String "place"
			      marker: String "account"

			""",
		),
		SeamPlaceBuilderCell(
			testDescription: "a node receives the mocked type's own place",
			serviceDeclarations: ["@Instantiated public let userService: any UserService", "@Instantiated public let reader: Reader"],
			overriddenCall: "Service.mock(userServiceBuilder: { marked(LiveUserService(), \"place\") }, safeDIOverrides: .init(reader: { marked(Reader(userService: $0), \"reader\") }))",
			values: """
			probe plainProbe()
			Array<Any>
			  0: <1> Service
			    userService: <2> LiveUserService
			      marker: String "built"
			    reader: <3> Reader
			      userService: <2> LiveUserService (seen)
			      marker: String "built"
			probe overridden root
			Array<Any>
			  0: <1> Service
			    userService: <2> LiveUserService
			      marker: String "place"
			    reader: <3> Reader
			      userService: <2> LiveUserService (seen)
			      marker: String "reader"

			""",
		),
		SeamPlaceBuilderCell(
			testDescription: "the mocked type holds its only place lazily",
			serviceDeclarations: ["@Instantiated public let userService: LazilyInstantiated<any UserService>"],
			overriddenCall: "Service.mock(userServiceBuilder: { marked(LiveUserService(), \"place\") })",
			reads: ["service.userService.instance"],
			values: """
			probe plainProbe()
			Array<Any>
			  0: <1> Service
			    userService: <2> LazilyInstantiated<UserService> (already instantiated, instance read last)
			  1: <3> LiveUserService
			    marker: String "built"
			<2>.instance: <3> LiveUserService (seen)
			probe overridden root
			Array<Any>
			  0: <1> Service
			    userService: <2> LazilyInstantiated<UserService> (already instantiated, instance read last)
			  1: <3> LiveUserService
			    marker: String "place"
			<2>.instance: <3> LiveUserService (seen)

			""",
		),
		SeamPlaceBuilderCell(
			testDescription: "the mocked type holds a place in an instantiator beside a node",
			serviceDeclarations: ["@Instantiated public let gadgetBuilder: Instantiator<Gadget>", "@Instantiated public let settings: Settings"],
			overriddenCall: "Service.mock(gadgetBuilder: { _ in marked(Gadget(), \"gadget\") }, userServiceBuilder: { marked(LiveUserService(), \"place\") }, safeDIOverrides: .init(settings: { marked(Settings(service: $0), \"settings\") }))",
			plainCall: "Service.mock(gadgetBuilder: { _ in Gadget() }, userServiceBuilder: { LiveUserService() })",
			reads: ["service.gadgetBuilder.instantiate()"],
			values: """
			probe plainProbe()
			Array<Any>
			  0: <1> Service
			    gadgetBuilder: Instantiator<Gadget>
			      instantiate(): <2> Gadget
			        marker: String "built"
			      instantiate() again: <3> Gadget
			        marker: String "built"
			    settings: <4> Settings
			      service: <5> LiveUserService
			        marker: String "built"
			      marker: String "built"
			  1: <6> Gadget
			    marker: String "built"
			probe overridden root
			Array<Any>
			  0: <1> Service
			    gadgetBuilder: Instantiator<Gadget>
			      instantiate(): <2> Gadget
			        marker: String "gadget"
			      instantiate() again: <3> Gadget
			        marker: String "gadget"
			    settings: <4> Settings
			      service: <5> LiveUserService
			        marker: String "place"
			      marker: String "settings"
			  1: <6> Gadget
			    marker: String "gadget"

			""",
		),
		SeamPlaceBuilderCell(
			testDescription: "the mocked type holds a place lazily beside a node",
			serviceDeclarations: ["@Instantiated public let userService: LazilyInstantiated<any UserService>", "@Instantiated public let settings: Settings"],
			overriddenCall: "Service.mock(userServiceBuilder: { marked(LiveUserService(), \"place\") }, safeDIOverrides: .init(settings: { marked(Settings(service: $0), \"settings\") }))",
			reads: ["service.userService.instance"],
			values: """
			probe plainProbe()
			Array<Any>
			  0: <1> Service
			    userService: <2> LazilyInstantiated<UserService> (already instantiated, instance read last)
			    settings: <3> Settings
			      service: <4> LiveUserService
			        marker: String "built"
			      marker: String "built"
			  1: <5> LiveUserService
			    marker: String "built"
			<2>.instance: <5> LiveUserService (seen)
			probe overridden root
			Array<Any>
			  0: <1> Service
			    userService: <2> LazilyInstantiated<UserService> (already instantiated, instance read last)
			    settings: <3> Settings
			      service: <4> LiveUserService
			        marker: String "place"
			      marker: String "settings"
			  1: <5> LiveUserService
			    marker: String "place"
			<2>.instance: <5> LiveUserService (seen)

			""",
		),
		SeamPlaceBuilderCell(
			testDescription: "a node receives by value the place the mocked type holds lazily",
			serviceDeclarations: ["@Instantiated public let userService: LazilyInstantiated<any UserService>", "@Instantiated public let reader: Reader"],
			overriddenCall: "Service.mock(userServiceBuilder: { marked(LiveUserService(), \"place\") }, safeDIOverrides: .init(reader: { marked(Reader(userService: $0), \"reader\") }))",
			reads: ["service.userService.instance"],
			values: """
			probe plainProbe()
			Array<Any>
			  0: <1> Service
			    userService: <2> LazilyInstantiated<UserService> (already instantiated, instance read last)
			    reader: <3> Reader
			      userService: <4> LiveUserService
			        marker: String "built"
			      marker: String "built"
			  1: <4> LiveUserService (seen)
			<2>.instance: <4> LiveUserService (seen)
			probe overridden root
			Array<Any>
			  0: <1> Service
			    userService: <2> LazilyInstantiated<UserService> (already instantiated, instance read last)
			    reader: <3> Reader
			      userService: <4> LiveUserService
			        marker: String "place"
			      marker: String "reader"
			  1: <4> LiveUserService (seen)
			<2>.instance: <4> LiveUserService (seen)

			""",
		),
		SeamPlaceBuilderCell(
			testDescription: "the place is beneath an instantiator",
			serviceDeclarations: ["@Instantiated public let profileBuilder: Instantiator<Profile>"],
			overriddenCall: "Service.mock(userServiceBuilder: { marked(LiveUserService(), \"place\") }, safeDIOverrides: .init(profileBuilder: { marked(Profile(userService: $0), \"profile\") }))",
			reads: ["service.profileBuilder.instantiate()", "service.profileBuilder.instantiate()"],
			values: """
			probe plainProbe()
			Array<Any>
			  0: <1> Service
			    profileBuilder: Instantiator<Profile>
			      instantiate(): <2> Profile
			        userService: <3> LiveUserService
			          marker: String "built"
			        marker: String "built"
			      instantiate() again: <4> Profile
			        userService: <5> LiveUserService
			          marker: String "built"
			        marker: String "built"
			  1: <6> Profile
			    userService: <7> LiveUserService
			      marker: String "built"
			    marker: String "built"
			  2: <8> Profile
			    userService: <9> LiveUserService
			      marker: String "built"
			    marker: String "built"
			probe overridden root
			Array<Any>
			  0: <1> Service
			    profileBuilder: Instantiator<Profile>
			      instantiate(): <2> Profile
			        userService: <3> LiveUserService
			          marker: String "place"
			        marker: String "profile"
			      instantiate() again: <4> Profile
			        userService: <5> LiveUserService
			          marker: String "place"
			        marker: String "profile"
			  1: <6> Profile
			    userService: <7> LiveUserService
			      marker: String "place"
			    marker: String "profile"
			  2: <8> Profile
			    userService: <9> LiveUserService
			      marker: String "place"
			    marker: String "profile"

			""",
		),
		SeamPlaceBuilderCell(
			testDescription: "the place is beneath a `@Sendable` instantiator",
			serviceDeclarations: ["@Instantiated public let profileBuilder: SendableInstantiator<SendableProfile>"],
			overriddenCall: "Service.mock(userServiceSendableBuilder: { marked(LiveUserService(), \"place\") })",
			plainCall: "Service.mock(userServiceSendableBuilder: { LiveUserService() })",
			reads: ["service.profileBuilder.instantiate().userService"],
			values: """
			probe plainProbe()
			Array<Any>
			  0: <1> Service
			    profileBuilder: SendableInstantiator<SendableProfile>
			      instantiate(): <2> SendableProfile
			        userService: <3> LiveUserService
			          marker: String "built"
			      instantiate() again: <4> SendableProfile
			        userService: <5> LiveUserService
			          marker: String "built"
			  1: <6> LiveUserService
			    marker: String "built"
			probe overridden root
			Array<Any>
			  0: <1> Service
			    profileBuilder: SendableInstantiator<SendableProfile>
			      instantiate(): <2> SendableProfile
			        userService: <3> LiveUserService
			          marker: String "place"
			      instantiate() again: <4> SendableProfile
			        userService: <5> LiveUserService
			          marker: String "place"
			  1: <6> LiveUserService
			    marker: String "place"

			""",
		),
		SeamPlaceBuilderCell(
			testDescription: "the place is beside a `@Sendable` instantiator",
			serviceDeclarations: ["@Instantiated public let profile: Profile", "@Instantiated public let workerBuilder: SendableInstantiator<SendableWorker>"],
			overriddenCall: "Service.mock(userServiceBuilder: { marked(LiveUserService(), \"place\") }, safeDIOverrides: .init(profile: { marked(Profile(userService: $0), \"profile\") }))",
			reads: ["service.workerBuilder.instantiate()"],
			values: """
			probe plainProbe()
			Array<Any>
			  0: <1> Service
			    profile: <2> Profile
			      userService: <3> LiveUserService
			        marker: String "built"
			      marker: String "built"
			    workerBuilder: SendableInstantiator<SendableWorker>
			      instantiate(): <4> SendableWorker
			      instantiate() again: <5> SendableWorker
			  1: <6> SendableWorker
			probe overridden root
			Array<Any>
			  0: <1> Service
			    profile: <2> Profile
			      userService: <3> LiveUserService
			        marker: String "place"
			      marker: String "profile"
			    workerBuilder: SendableInstantiator<SendableWorker>
			      instantiate(): <4> SendableWorker
			      instantiate() again: <5> SendableWorker
			  1: <6> SendableWorker

			""",
		),
		SeamPlaceBuilderCell(
			testDescription: "two types instantiate places of two hole types under one label",
			serviceDeclarations: ["@Instantiated public let settings: Settings", "@Instantiated public let ledger: Ledger"],
			overriddenCall: "Service.mock(otherServiceBuilder: { marked(LiveOtherService(), \"other\") }, userServiceBuilder: { marked(LiveUserService(), \"place\") }, safeDIOverrides: .init(settings: { marked(Settings(service: $0), \"settings\") }, ledger: { marked(Ledger(service: $0), \"ledger\") }))",
			values: """
			probe plainProbe()
			Array<Any>
			  0: <1> Service
			    settings: <2> Settings
			      service: <3> LiveUserService
			        marker: String "built"
			      marker: String "built"
			    ledger: <4> Ledger
			      service: <5> LiveOtherService
			        marker: String "built"
			      marker: String "built"
			probe overridden root
			Array<Any>
			  0: <1> Service
			    settings: <2> Settings
			      service: <3> LiveUserService
			        marker: String "place"
			      marker: String "settings"
			    ledger: <4> Ledger
			      service: <5> LiveOtherService
			        marker: String "other"
			      marker: String "ledger"

			""",
		),
		SeamPlaceBuilderCell(
			testDescription: "the type that instantiates the place declares a property labeled like the builder",
			serviceDeclarations: ["@Instantiated public let badge: Badge"],
			overriddenCall: "Service.mock(userServiceBuilder: { marked(LiveUserService(), \"place\") }, safeDIOverrides: .init(badge: .init(userServiceBuilder: { marked(Analytics(), \"analytics\") }, { marked(Badge(userService: $0, userServiceBuilder: $1), \"badge\") })))",
			reads: ["service.badge.userServiceBuilder.instantiate()"],
			values: """
			probe plainProbe()
			Array<Any>
			  0: <1> Service
			    badge: <2> Badge
			      userService: <3> LiveUserService
			        marker: String "built"
			      userServiceBuilder: Instantiator<Analytics>
			        instantiate(): <4> Analytics
			          marker: String "built"
			        instantiate() again: <5> Analytics
			          marker: String "built"
			      marker: String "built"
			  1: <6> Analytics
			    marker: String "built"
			probe overridden root
			Array<Any>
			  0: <1> Service
			    badge: <2> Badge
			      userService: <3> LiveUserService
			        marker: String "place"
			      userServiceBuilder: Instantiator<Analytics>
			        instantiate(): <4> Analytics
			          marker: String "analytics"
			        instantiate() again: <5> Analytics
			          marker: String "analytics"
			      marker: String "badge"
			  1: <6> Analytics
			    marker: String "analytics"

			""",
			mock: """
			    static func mock(
			        userServiceBuilder: @escaping () -> any UserService,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Service {
			        let __safeDI_userServiceBuilder_ = userServiceBuilder
			        let __safeDI_userService: () -> any UserService = { __safeDI_userServiceBuilder_() }
			        func __safeDI_userServiceBuilder(safeDIBuilder: (() -> Analytics)?) -> Analytics {
			            if let safeDIBuilder { safeDIBuilder() } else { Analytics() }
			        }
			        func __safeDI_badge(safeDIOverrides: Badge.SafeDIMockConfiguration) -> Badge {
			            let userService = __safeDI_userService()
			            let userServiceBuilder = Instantiator<Analytics> {
			                __safeDI_userServiceBuilder(safeDIBuilder: safeDIOverrides.userServiceBuilder)
			            }
			            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(userService, userServiceBuilder) } else { Badge(userService: userService, userServiceBuilder: userServiceBuilder) }
			        }
			        let badge: Badge = __safeDI_badge(safeDIOverrides: safeDIOverrides.badge)
			        return Service(badge: badge)
			    }

			""",
		),
	]

	/// The types every cell's module declares.
	private static let types = """
	import SafeDI

	public protocol Marked: AnyObject {
	    var marker: String { get set }
	}

	func marked<Value: Marked>(_ value: Value, _ marker: String) -> Value {
	    value.marker = marker
	    return value
	}

	public protocol UserService: AnyObject {}

	public protocol OtherService: AnyObject {}

	public final class LiveUserService: UserService, Marked, @unchecked Sendable {
	    public init() {}

	    public var marker = "built"
	}

	public final class LiveOtherService: OtherService, Marked {
	    public init() {}

	    public var marker = "built"
	}

	@Instantiable
	public final class Analytics: Instantiable, Marked {
	    public init() {}

	    public var marker = "built"
	}

	@Instantiable
	public final class Profile: Instantiable, Marked {
	    public init(userService: any UserService) {
	        self.userService = userService
	    }

	    @Instantiated public let userService: any UserService
	    public var marker = "built"
	}

	@Instantiable
	public final class SendableProfile: Instantiable, @unchecked Sendable {
	    public init(userService: any UserService) {
	        self.userService = userService
	    }

	    @Instantiated public let userService: any UserService
	}

	@Instantiable
	public final class SendableWorker: Instantiable, @unchecked Sendable {
	    public init() {}
	}

	/// An instantiable type no declaration SafeDI reads fulfills, which a seam therefore holds as a place.
	public final class Gadget: Instantiable, Marked {
	    public init() {}

	    public var marker = "built"
	}

	@Instantiable
	public final class Settings: Instantiable, Marked {
	    public init(service: any UserService) {
	        self.service = service
	    }

	    @Instantiated public let service: any UserService
	    public var marker = "built"
	}

	@Instantiable
	public final class Account: Instantiable, Marked {
	    public init(service: any UserService) {
	        self.service = service
	    }

	    @Instantiated public let service: any UserService
	    public var marker = "built"
	}

	@Instantiable
	public final class Ledger: Instantiable, Marked {
	    public init(service: any OtherService) {
	        self.service = service
	    }

	    @Instantiated public let service: any OtherService
	    public var marker = "built"
	}

	@Instantiable
	public final class Reader: Instantiable, Marked {
	    public init(userService: any UserService) {
	        self.userService = userService
	    }

	    @Received public let userService: any UserService
	    public var marker = "built"
	}

	@Instantiable
	public final class Badge: Instantiable, Marked {
	    public init(userService: any UserService, userServiceBuilder: Instantiator<Analytics>) {
	        self.userService = userService
	        self.userServiceBuilder = userServiceBuilder
	    }

	    @Instantiated public let userService: any UserService
	    @Instantiated public let userServiceBuilder: Instantiator<Analytics>
	    public var marker = "built"
	}
	"""
}
