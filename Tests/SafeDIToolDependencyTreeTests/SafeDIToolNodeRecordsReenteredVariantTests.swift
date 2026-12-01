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

/// Numbered difference 69: a variant built at the root and built again, with other values, beneath a builder its own
/// tree holds, in a module with no seams. The tree declares the root's place apart and a family of functions per path
/// (`__safeDI_…_`); node records declare one function a variant, which the root's place calls with the root's values and
/// each re-entry with its own. Each test compares the values, identities and creation order the records' code builds
/// with those 2.4.5's text builds.
struct SafeDIToolNodeRecordsReenteredVariantTests: ~Copyable {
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

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootFromRecordsBuildingTheTreesValues_whenVariantBuiltAtRootIsBuiltAgainBeneathItsOwnBuilder(reversingFileOrder: Bool) async throws {
		try await expectRecordsBuildTheTreesValues(reversingFileOrder: reversingFileOrder, probes: [DifferentialValueProbe("Root()")])
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootFromRecordsBuildingTheTreesValues_whenVariantIsBuiltAgainTwoLapsDeep(reversingFileOrder: Bool) async throws {
		// The second lap enters `Office` again through `Relay`, then through the screen's `Middle`, whose `tag` is the screen's.
		try await expectRecordsBuildTheTreesValues(reversingFileOrder: reversingFileOrder, probes: [
			DifferentialValueProbe(
				name: "two laps",
				expression: "Root().office.ownerBuilder.instantiate().service.middle.relayBuilder.instantiate().officeBuilder.instantiate().screenBuilder.instantiate(Tag()).service.middle.officeBuilder.instantiate()",
			),
		])
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootFromRecordsBuildingTheTreesValues_whenPathsHandOneVariantsFunctionOtherValuesOfOneLabel(reversingFileOrder: Bool) async throws {
		// The root's `Office` takes `tag` `nil` and the root's `logger`; the one built again beneath the screen takes the
		// screen's `tag` and `Middle`'s own `logger`, through the same function in the records' code.
		try await expectRecordsBuildTheTreesValues(reversingFileOrder: reversingFileOrder, probes: [
			DifferentialValueProbe(
				name: "values handed on each path",
				expression: "{ let root = Root(); let tag = Tag(); let screen = root.office.screenBuilder.instantiate(tag); let again = screen.service.middle.officeBuilder.instantiate(); return [root.office.tag == nil, again.tag === tag, root.office.logger === root.logger, again.logger === screen.service.middle.logger, again.logger !== root.logger] }()",
			),
		])
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// Generates `fixtureFiles` in the order given, or reversed, expects the records' text, and compares what `probes`
	/// build from it with what 2.4.5's text builds.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectRecordsBuildTheTreesValues(
		reversingFileOrder: Bool,
		probes: [DifferentialValueProbe],
		sourceLocation: SourceLocation = #_sourceLocation,
	) async throws {
		let ordered = reversingFileOrder ? Array(Self.fixtureFiles.reversed()) : Self.fixtureFiles
		var fixtureFiles = [String: String]()
		for (index, file) in ordered.enumerated() {
			fixtureFiles["F\(index)_\(file.name).swift"] = file.content
		}
		var output: TestOutput?
		// The observer compares the records with the tree, whose text is 2.4.5's, and reports each function the tree
		// declares that the records do not: the difference this test proves.
		try await withKnownIssue("Numbered difference 69: the tree declares a family of functions per path, node records one function a variant") {
			output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		} matching: { issue in
			issue.comments.contains { $0.rawValue.hasPrefix("Node records differ from the tree’s records of root Root: root: ") }
		}
		let generatedFiles = try #require(output?.generatedFiles, sourceLocation: sourceLocation)
		let rootFile = "F\(ordered.firstIndex { $0.name == "Root" }!)_Root+SafeDI.swift"
		#expect(generatedFiles[rootFile] == generatedFileHeader + Self.recordsText, sourceLocation: sourceLocation)
		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: generatedFiles),
			knownRight: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: generatedFiles.merging([rootFile: generatedFileHeader + Self.treeText]) { $1 }),
			probes: probes,
			samples: [DifferentialValueSample(type: "Tag", expression: "Tag()")],
			filesToDelete: &filesToDelete,
		)
		// Nothing is compared where compile verification is off.
		guard let comparison else { return }
		for difference in comparison.differences {
			Issue.record("The records' code builds other values than 2.4.5's for \(difference)\n\(comparison.report)", sourceLocation: sourceLocation)
		}
	}

	/// The fixture's files, each a type with a creation stamp: `Office` is built at the root and built again beneath
	/// `Middle`, which `Service` builds, on the path through `Owner` and on the path through `Screen`, which forwards `tag`.
	private static let fixtureFiles: [(name: String, content: String)] = [
		("Root", """
		@Instantiable(isRoot: true)
		public final class Root: Instantiable {
		    public init(logger: Logger, office: Office) {
		        self.logger = logger
		        self.office = office
		    }

		    @Instantiated let logger: Logger
		    @Instantiated let office: Office
		    let differentialValueCreationStamp = Stamps.next()
		}

		\(DifferentialValueCreationStamp.counterDeclaration(named: "Stamps"))
		"""),
		("Logger", """
		@Instantiable
		public final class Logger: Instantiable {
		    public init() {}

		    let differentialValueCreationStamp = Stamps.next()
		}
		"""),
		("Tag", """
		@Instantiable
		public final class Tag: Instantiable {
		    public init() {}

		    let differentialValueCreationStamp = Stamps.next()
		}
		"""),
		("Office", """
		@Instantiable
		public final class Office: Instantiable {
		    public init(ownerBuilder: Instantiator<Owner>, screenBuilder: Instantiator<Screen>, tag: Tag?, logger: Logger) {
		        self.ownerBuilder = ownerBuilder
		        self.screenBuilder = screenBuilder
		        self.tag = tag
		        self.logger = logger
		    }

		    @Instantiated let ownerBuilder: Instantiator<Owner>
		    @Instantiated let screenBuilder: Instantiator<Screen>
		    @Received(onlyIfAvailable: true) let tag: Tag?
		    @Received let logger: Logger
		    let differentialValueCreationStamp = Stamps.next()
		}
		"""),
		("Owner", """
		@Instantiable
		public final class Owner: Instantiable {
		    public init(service: Service) {
		        self.service = service
		    }

		    @Instantiated let service: Service
		    let differentialValueCreationStamp = Stamps.next()
		}
		"""),
		("Screen", """
		@Instantiable
		public final class Screen: Instantiable {
		    public init(tag: Tag, service: Service) {
		        self.tag = tag
		        self.service = service
		    }

		    @Forwarded let tag: Tag
		    @Instantiated let service: Service
		    let differentialValueCreationStamp = Stamps.next()
		}
		"""),
		("Service", """
		@Instantiable
		public final class Service: Instantiable {
		    public init(middle: Middle, tag: Tag?, logger: Logger) {
		        self.middle = middle
		        self.tag = tag
		        self.logger = logger
		    }

		    @Instantiated let middle: Middle
		    @Received(onlyIfAvailable: true) let tag: Tag?
		    @Received let logger: Logger
		    let differentialValueCreationStamp = Stamps.next()
		}
		"""),
		("Middle", """
		@Instantiable
		public final class Middle: Instantiable {
		    public init(logger: Logger, officeBuilder: Instantiator<Office>, relayBuilder: Instantiator<Relay>) {
		        self.logger = logger
		        self.officeBuilder = officeBuilder
		        self.relayBuilder = relayBuilder
		    }

		    @Instantiated let logger: Logger
		    @Instantiated let officeBuilder: Instantiator<Office>
		    @Instantiated let relayBuilder: Instantiator<Relay>
		    let differentialValueCreationStamp = Stamps.next()
		}
		"""),
		("Relay", """
		@Instantiable
		public final class Relay: Instantiable {
		    public init(logger: Logger, officeBuilder: Instantiator<Office>) {
		        self.logger = logger
		        self.officeBuilder = officeBuilder
		    }

		    @Instantiated let logger: Logger
		    @Instantiated let officeBuilder: Instantiator<Office>
		    let differentialValueCreationStamp = Stamps.next()
		}
		"""),
	]

	/// The records' text: one function a variant, `__safeDI_office(tag:logger:)`, which the root's place calls with `nil`.
	private static let recordsText = """
		extension Root {
		    public convenience init() {
		        let logger = Logger()
		        func __safeDI_office(tag: Tag?, logger: Logger) -> Office {
		            let ownerBuilder = Instantiator<Owner> {
		                __safeDI_ownerBuilder(tag: tag, logger: logger)
		            }
		            let screenBuilder = Instantiator<Screen> {
		                __safeDI_screenBuilder(tag: $0, logger: logger)
		            }
		            return Office(ownerBuilder: ownerBuilder, screenBuilder: screenBuilder, tag: tag, logger: logger)
		        }
		        func __safeDI_ownerBuilder(tag: Tag?, logger: Logger) -> Owner {
		            let service: Service = __safeDI_service(tag: tag, logger: logger)
		            return Owner(service: service)
		        }
		        func __safeDI_service(tag: Tag?, logger: Logger) -> Service {
		            let middle: Middle = __safeDI_middle(tag: tag)
		            return Service(middle: middle, tag: tag, logger: logger)
		        }
		        func __safeDI_middle(tag: Tag?) -> Middle {
		            let logger = Logger()
		            let officeBuilder = Instantiator<Office> {
		                __safeDI_office(tag: tag, logger: logger)
		            }
		            let relayBuilder = Instantiator<Relay> {
		                __safeDI_relayBuilder(tag: tag)
		            }
		            return Middle(logger: logger, officeBuilder: officeBuilder, relayBuilder: relayBuilder)
		        }
		        func __safeDI_screenBuilder(tag: Tag, logger: Logger) -> Screen {
		            let service: Service = __safeDI_service(tag: tag, logger: logger)
		            return Screen(tag: tag, service: service)
		        }
		        func __safeDI_relayBuilder(tag: Tag?) -> Relay {
		            let logger = Logger()
		            let officeBuilder = Instantiator<Office> {
		                __safeDI_office(tag: tag, logger: logger)
		            }
		            return Relay(logger: logger, officeBuilder: officeBuilder)
		        }
		        let office: Office = __safeDI_office(tag: nil, logger: logger)
		        self.init(logger: logger, office: office)
		    }
		}
		"""

	/// 2.4.5's text, the tree's: the root's `__safeDI_office()` apart, and the builders' functions once per path.
	private static let treeText = """
		extension Root {
		    public convenience init() {
		        let logger = Logger()
		        func __safeDI_ownerBuilder(tag: Tag?, logger: Logger) -> Owner {
		            let service: Service = __safeDI_service(tag: tag, logger: logger)
		            return Owner(service: service)
		        }
		        func __safeDI_service(tag: Tag?, logger: Logger) -> Service {
		            let middle: Middle = __safeDI_middle(tag: tag)
		            return Service(middle: middle, tag: tag, logger: logger)
		        }
		        func __safeDI_middle(tag: Tag?) -> Middle {
		            let logger = Logger()
		            let officeBuilder = Instantiator<Office> {
		                __safeDI_officeBuilder(tag: tag, logger: logger)
		            }
		            let relayBuilder = Instantiator<Relay> {
		                __safeDI_relayBuilder(tag: tag)
		            }
		            return Middle(logger: logger, officeBuilder: officeBuilder, relayBuilder: relayBuilder)
		        }
		        func __safeDI_officeBuilder(tag: Tag?, logger: Logger) -> Office {
		            let ownerBuilder = Instantiator<Owner> {
		                __safeDI_ownerBuilder(tag: tag, logger: logger)
		            }
		            let screenBuilder = Instantiator<Screen> {
		                __safeDI_screenBuilder(tag: $0, logger: logger)
		            }
		            return Office(ownerBuilder: ownerBuilder, screenBuilder: screenBuilder, tag: tag, logger: logger)
		        }
		        func __safeDI_screenBuilder(tag: Tag, logger: Logger) -> Screen {
		            let service: Service = __safeDI_service(tag: tag, logger: logger)
		            return Screen(tag: tag, service: service)
		        }
		        func __safeDI_relayBuilder(tag: Tag?) -> Relay {
		            let logger = Logger()
		            let officeBuilder = Instantiator<Office> {
		                __safeDI_officeBuilder(tag: tag, logger: logger)
		            }
		            return Relay(logger: logger, officeBuilder: officeBuilder)
		        }
		        func __safeDI_screenBuilder_(tag: Tag, logger: Logger) -> Screen {
		            let service: Service = __safeDI_service_(tag: tag, logger: logger)
		            return Screen(tag: tag, service: service)
		        }
		        func __safeDI_service_(tag: Tag?, logger: Logger) -> Service {
		            let middle: Middle = __safeDI_middle_(tag: tag)
		            return Service(middle: middle, tag: tag, logger: logger)
		        }
		        func __safeDI_middle_(tag: Tag?) -> Middle {
		            let logger = Logger()
		            let officeBuilder = Instantiator<Office> {
		                __safeDI_officeBuilder_(tag: tag, logger: logger)
		            }
		            let relayBuilder = Instantiator<Relay> {
		                __safeDI_relayBuilder_(tag: tag)
		            }
		            return Middle(logger: logger, officeBuilder: officeBuilder, relayBuilder: relayBuilder)
		        }
		        func __safeDI_officeBuilder_(tag: Tag?, logger: Logger) -> Office {
		            let ownerBuilder = Instantiator<Owner> {
		                __safeDI_ownerBuilder_(logger: logger, tag: tag)
		            }
		            let screenBuilder = Instantiator<Screen> {
		                __safeDI_screenBuilder_(tag: $0, logger: logger)
		            }
		            return Office(ownerBuilder: ownerBuilder, screenBuilder: screenBuilder, tag: tag, logger: logger)
		        }
		        func __safeDI_ownerBuilder_(logger: Logger, tag: Tag?) -> Owner {
		            let service: Service = __safeDI_service_(tag: tag, logger: logger)
		            return Owner(service: service)
		        }
		        func __safeDI_relayBuilder_(tag: Tag?) -> Relay {
		            let logger = Logger()
		            let officeBuilder = Instantiator<Office> {
		                __safeDI_officeBuilder_(tag: tag, logger: logger)
		            }
		            return Relay(logger: logger, officeBuilder: officeBuilder)
		        }
		        func __safeDI_office() -> Office {
		            let ownerBuilder = Instantiator<Owner> {
		                __safeDI_ownerBuilder(tag: nil, logger: logger)
		            }
		            let screenBuilder = Instantiator<Screen> {
		                __safeDI_screenBuilder_(tag: $0, logger: logger)
		            }
		            return Office(ownerBuilder: ownerBuilder, screenBuilder: screenBuilder, tag: nil, logger: logger)
		        }
		        let office: Office = __safeDI_office()
		        self.init(logger: logger, office: office)
		    }
		}
		"""
}
