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

import ArgumentParser
import Foundation
import Testing
@testable import SafeDICore
@testable import SafeDIToolLibrary
@testable import SafeDIToolTestSupport

/// The `query` subcommand, which reports what a type needs: the modules whose declarations build it and its
/// dependencies, the values a caller passes, and, when the type has a mock, what that mock needs.
struct Old412SafeDIToolQueryTests: ~Copyable {
	// MARK: Initialization

	init() throws {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try! FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: Tests

	// MARK: Module info files

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func query_refusesToNameMockRootFromWorld_whenComponentTooLargeToSearchHoldsDeclarationOfLabelOnSomePathsToCreator() async throws {
		var messages = [String]()
		do {
			_ = try await executeSafeDIToolQuery(
				typeName: "Root",
				modules: [
					QueryTestModule("CycleModule", [
						"""
						@Instantiable
						public final class Root: Instantiable {
						    public init(one: Instantiator<One>, three: Instantiator<Three>) {
						        self.one = one
						        self.three = three
						    }
						    @Instantiated let one: Instantiator<One>
						    @Instantiated let three: Instantiator<Three>
						}
						""",
						"""
						public final class Engine {}

						@Instantiable
						public final class One: Instantiable {
						    public init(two: Instantiator<Two>, engine: Engine) {
						        self.two = two
						        self.engine = engine
						    }
						    @Instantiated let two: Instantiator<Two>
						    @Instantiated let engine: Engine
						}
						""",
						"""
						@Instantiable
						public final class Two: Instantiable {
						    public init(two: Instantiator<Two>, three: Instantiator<Three>, engine: Toolbox) {
						        self.two = two
						        self.three = three
						        self.engine = engine
						    }
						    @Instantiated let two: Instantiator<Two>
						    @Instantiated let three: Instantiator<Three>
						    @Instantiated let engine: Toolbox
						}
						""",
						"""
						@Instantiable
						public final class Three: Instantiable {
						    public init(one: Instantiator<One>, two: Instantiator<Two>, p1: Instantiator<P1>) {
						        self.one = one
						        self.two = two
						        self.p1 = p1
						    }
						    @Instantiated let one: Instantiator<One>
						    @Instantiated let two: Instantiator<Two>
						    @Instantiated let p1: Instantiator<P1>
						}
						""",
						"""
						@Instantiable
						public final class Toolbox: Instantiable {
						    public init() {}
						}
						""",
						"""
						@Instantiable
						public final class P1: Instantiable {
						    public init(p2: Instantiator<P2>, three: Instantiator<Three>, one: Instantiator<One>) {
						        self.one = one
						        self.p2 = p2
						        self.three = three
						    }
						    @Instantiated let p2: Instantiator<P2>
						    @Instantiated let three: Instantiator<Three>
						    @Instantiated let one: Instantiator<One>
						}
						""",
						"""
						@Instantiable
						public final class P2: Instantiable {
						    public init(p3: Instantiator<P3>, three: Instantiator<Three>, one: Instantiator<One>) {
						        self.one = one
						        self.p3 = p3
						        self.three = three
						    }
						    @Instantiated let p3: Instantiator<P3>
						    @Instantiated let three: Instantiator<Three>
						    @Instantiated let one: Instantiator<One>
						}
						""",
						"""
						@Instantiable
						public final class P3: Instantiable {
						    public init(p4: Instantiator<P4>, three: Instantiator<Three>, one: Instantiator<One>) {
						        self.one = one
						        self.p4 = p4
						        self.three = three
						    }
						    @Instantiated let p4: Instantiator<P4>
						    @Instantiated let three: Instantiator<Three>
						    @Instantiated let one: Instantiator<One>
						}
						""",
						"""
						@Instantiable
						public final class P4: Instantiable {
						    public init(p5: Instantiator<P5>, three: Instantiator<Three>, one: Instantiator<One>) {
						        self.one = one
						        self.p5 = p5
						        self.three = three
						    }
						    @Instantiated let p5: Instantiator<P5>
						    @Instantiated let three: Instantiator<Three>
						    @Instantiated let one: Instantiator<One>
						}
						""",
						"""
						@Instantiable
						public final class P5: Instantiable {
						    public init(p6: Instantiator<P6>, three: Instantiator<Three>, one: Instantiator<One>) {
						        self.one = one
						        self.p6 = p6
						        self.three = three
						    }
						    @Instantiated let p6: Instantiator<P6>
						    @Instantiated let three: Instantiator<Three>
						    @Instantiated let one: Instantiator<One>
						}
						""",
						"""
						@Instantiable
						public final class P6: Instantiable {
						    public init(p7: Instantiator<P7>, three: Instantiator<Three>, one: Instantiator<One>) {
						        self.one = one
						        self.p7 = p7
						        self.three = three
						    }
						    @Instantiated let p7: Instantiator<P7>
						    @Instantiated let three: Instantiator<Three>
						    @Instantiated let one: Instantiator<One>
						}
						""",
						"""
						@Instantiable
						public final class P7: Instantiable {
						    public init(p8: Instantiator<P8>, three: Instantiator<Three>, one: Instantiator<One>) {
						        self.one = one
						        self.p8 = p8
						        self.three = three
						    }
						    @Instantiated let p8: Instantiator<P8>
						    @Instantiated let three: Instantiator<Three>
						    @Instantiated let one: Instantiator<One>
						}
						""",
						"""
						@Instantiable
						public final class P8: Instantiable {
						    public init(p9: Instantiator<P9>, three: Instantiator<Three>, one: Instantiator<One>) {
						        self.one = one
						        self.p9 = p9
						        self.three = three
						    }
						    @Instantiated let p9: Instantiator<P9>
						    @Instantiated let three: Instantiator<Three>
						    @Instantiated let one: Instantiator<One>
						}
						""",
						"""
						@Instantiable
						public final class P9: Instantiable {
						    public init(three: Instantiator<Three>, one: Instantiator<One>) {
						        self.one = one
						        self.three = three
						    }
						    @Instantiated let three: Instantiator<Three>
						    @Instantiated let one: Instantiator<One>
						}
						""",
					]),
				],
				filesToDelete: &filesToDelete,
			)
		} catch {
			messages = "\(error)".split(separator: "\n").map { line in
				line.components(separatedBy: ": error: ").last ?? String(line)
			}
		}

		// `Two`, on the cycle of `One`, `Two` and `Three`, declares `engine` as a `Toolbox`, and `One` instantiates an `Engine`
		// under the same label that nothing fulfills, and `Three` builds a chain of nine types, each of which builds it and
		// `One` again, so a path leaves the chain at either:
		// whether a builder function around `One` declares `engine` depends on the path to `One`, the world's bounds differ,
		// and the component, which no chain shortens, is larger than the world searches exactly, so it refuses to name the
		// root (`MockTreeNamesFromWorld.Refusal.hiddenOnCycle`).
		#expect(messages == ["SafeDI cannot yet generate code for `Root`: mock keeps tree (treeNames). Please file an issue with this graph."])
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// Each fallback to a tree (`TreeFallback`) `body` records, as `<root>: <kind>`, and the count of each list of nodes
	/// it reads from a mock root's world (`GenerationWork.Step.readingMockRootBuiltNodes`), each in the order recorded, the
	/// record facts it made (`makingRecordFacts`), and the stores of record facts its runs made (`makingRecordFactsStoreOfARun`).
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private static func treeReads(_ body: () async throws -> Void) async throws -> (fallbacks: [String], builtNodeCounts: [Int], recordFactsMade: Int, recordFactsStoresMade: Int) {
		let (fallbackStream, fallbackContinuation) = AsyncStream.makeStream(of: String.self)
		let workLog = GenerationWorkLog(of: [.readingMockRootBuiltNodes])
		let recordFactsCount = GenerationWorkCount(of: [.makingRecordFacts])
		let storesCount = GenerationWorkCount(of: [.makingRecordFactsStoreOfARun])
		try await TreeFallbackObservation.$observer.withValue(TaskLocalFunction { root, fallback in
			fallbackContinuation.yield("\(root): \(fallback.kind)" + (fallback.reason.isEmpty ? "" : " (\(fallback.reason))"))
		}) {
			try await GenerationWork.$observer.withValue(TaskLocalFunction { work in
				workLog.observer.function(work)
				recordFactsCount.observer.function(work)
				storesCount.observer.function(work)
			}) {
				try await body()
			}
		}
		fallbackContinuation.finish()
		var fallbacks = [String]()
		for await fallback in fallbackStream {
			fallbacks.append(fallback)
		}
		return (fallbacks, workLog.recorded.map(\.elementCount), recordFactsCount.elementCount, storesCount.elementCount)
	}

	/// A new directory for one module's fixtures, removed when the test ends.
	private mutating func temporaryModuleDirectory() throws -> URL {
		let directory = TestTemporaryDirectory.root.appendingPathComponent(UUID().uuidString)
		try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
		filesToDelete.append(directory)
		return directory
	}

	/// Makes the view of the module info file at `url`, which the file holds last, claim more modules than the file
	/// holds, and records the body's checksum again, so that only a reader of the view finds the file malformed.
	private static func corruptView(ofModuleInfoFileAt url: URL) throws {
		var data = try Data(contentsOf: url)
		// The header's 30 bytes end with the body's checksum; the body ends with the count of the view's declarations,
		// zero in a file whose view is empty.
		let headerLength = 30
		data[data.count - 1] = 0x7F
		let checksum = data[headerLength...].withUnsafeBytes { BinaryFile.checksum(of: $0) }
		withUnsafeBytes(of: checksum.littleEndian) { data.replaceSubrange(22..<headerLength, with: $0) }
		try data.write(to: url)
	}

	/// A feature that instantiates a service and receives a logger, across three modules.
	/// A module in which `Middle` declares `service`, which hides the `service` that `Leaf`, beneath it, receives.
	private static func hiddenServiceModules(topIsRoot: Bool) -> [QueryTestModule] {
		[
			QueryTestModule("HiddenModule", [
				"""
				@Instantiable
				public final class Cache: Instantiable {
				    public init() {}
				}
				""",
				"""
				@Instantiable\(topIsRoot ? "(isRoot: true)" : "")
				public final class Top: Instantiable {
				    public init(middle: Middle) { self.middle = middle }
				    @Instantiated let middle: Middle
				}
				""",
				"""
				@Instantiable
				public final class Middle: Instantiable {
				    public init(service: ServiceA, leaf: Leaf) { self.service = service; self.leaf = leaf }
				    @Instantiated let service: ServiceA
				    @Instantiated let leaf: Leaf
				}
				""",
				"""
				@Instantiable
				public final class Leaf: Instantiable {
				    public init(service: ServiceB) { self.service = service }
				    @Received let service: ServiceB
				}
				""",
				"""
				@Instantiable
				public final class ServiceA: Instantiable {
				    public init() {}
				}
				""",
				"""
				@Instantiable
				public final class ServiceB: Instantiable {
				    public init() {}
				}
				""",
			]),
		]
	}

	private static func hiddenServiceDiagnostics(_ moduleFiles: [String: [URL]]) -> String {
		"""
		\(moduleFiles["HiddenModule"]![3].path):4:5: error: @Received property `service: ServiceB` is hidden in chain: Top -> Middle -> Leaf. `Middle` declares `service: ServiceA` with the same label, so the types below `Middle` receive `service: ServiceA` instead. Give `service: ServiceA` on `Middle` a different label to fix.
		\(moduleFiles["HiddenModule"]![2].path):4:5: note: `service: ServiceA` is declared here
		"""
	}

	private static let featureModules = [
		QueryTestModule("FeatureModule", [
			"""
			@Instantiable
			public final class Feature: Instantiable {
			    public init(service: Service, logger: Logger) {
			        self.service = service
			        self.logger = logger
			    }
			    @Instantiated private let service: Service
			    @Received private let logger: Logger
			}
			""",
		]),
		QueryTestModule("ServicesModule", [
			"""
			@Instantiable
			public final class Service: Instantiable {
			    public init(cache: Cache, logger: Logger) {
			        self.cache = cache
			        self.logger = logger
			    }
			    @Instantiated private let cache: Cache
			    @Received private let logger: Logger
			}
			""",
		]),
		QueryTestModule("FoundationModule", [
			"""
			@Instantiable
			public final class Cache: Instantiable {
			    public init() {}
			}
			""",
			"""
			@Instantiable
			public final class Logger: Instantiable {
			    public init() {}
			}
			""",
		]),
	]

	private static let standaloneFeature = """
	@Instantiable
	public final class Feature: Instantiable {
	    public init() {}
	}
	"""

	private static let handWrittenFeatureMock = """
	@Instantiable(mockOnly: true)
	extension Feature {
	    public static func mock() -> Feature {
	        Feature()
	    }
	}
	"""

	private static let featureReceivingAnyUserService = """
	@Instantiable
	public final class Feature: Instantiable {
	    public init(userService: AnyUserService) {
	        self.userService = userService
	    }
	    @Received private let userService: AnyUserService
	}
	"""

	private static let anyUserService = """
	public protocol UserService {}

	public struct AnyUserService: UserService {
	    public init(_ userService: some UserService) {}
	}
	"""

	private static let defaultUserService = """
	@Instantiable
	public final class DefaultUserService: UserService, Instantiable {
	    public init() {}
	}
	"""

	private static let featureInstantiatingCache = """
	@Instantiable
	public final class Feature: Instantiable {
	    public init(cache: Cache) {
	        self.cache = cache
	    }
	    @Instantiated private let cache: Cache
	}
	"""

	private static let cache = """
	@Instantiable
	public final class Cache: Instantiable {
	    public init() {}
	}
	"""
}
