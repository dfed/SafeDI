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
@testable import SafeDIToolTestSupport

/// The public mock of a type that is an `actor` and generates its own tree. The mock takes the places’ builders from a test and hands
/// the `actor`’s initializer wrappers made from them, so it reads each before the closure of a wrapper, which would otherwise
/// capture what the test holds: Swift 6 would refuse the mock (“sending 'jobBuilder' risks causing data races”).
struct SafeDIToolPublicMockOfActorTests: ~Copyable {
	// MARK: Initialization

	init() throws {
		filesToDelete = [URL]()
	}

	deinit {
		for file in filesToDelete {
			try? FileManager.default.removeItem(at: file)
		}
	}

	// MARK: Tests

	/// Each print is release 2.4.6’s, in both orders and both language modes. A builder that a test passes may capture what the
	/// test keeps alive, so the mock keeps none longer than 2.4.6’s does.
	@Test(.enabled(if: compileVerificationIsEnabled, "Compiles and runs generated code"), arguments: Hold.allCases, [
		(isReversed: false, swiftLanguageMode: "5"),
		(isReversed: false, swiftLanguageMode: "6"),
		(isReversed: true, swiftLanguageMode: "5"),
		(isReversed: true, swiftLanguageMode: "6"),
	])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_makesAndFreesWhatSafeDI246Does_whenTypeIsActorWithPlaces(hold: Hold, form: (isReversed: Bool, swiftLanguageMode: String)) async throws {
		let modules = [
			ModuleFixture(
				name: "Library",
				packageName: "Library",
				swiftFileContentByFilePath: ["Library.swift": Self.libraryContent(hold: hold, isReversed: form.isReversed)],
				compilerSettings: VerificationCompilerSettings(swiftLanguageMode: form.swiftLanguageMode),
			),
		]
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		let printed = try await DifferentialValueOracle.output(
			of: DifferentialValuePath(output: output, modules: modules),
			running: Self.program,
			filesToDelete: &filesToDelete,
		)
		#expect(printed == hold.printed(isReversed: form.isReversed))
	}

	/// The builder of `Job` is handed a level that the mock read first: a closure that read it itself would capture the member of
	/// the test’s builder, which the mock doesn’t hold.
	@Test
	mutating func mock_readsLevelBeforeBuilderOfActor_whenBuilderIsMadeBeforeOtherPlace() async throws {
		let modules = [
			ModuleFixture(
				name: "Library",
				packageName: "Library",
				swiftFileContentByFilePath: ["Library.swift": Self.libraryContent(hold: .instantiator, isReversed: true)],
			),
		]
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)

		#expect(output.mockFiles["JobQueue+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension JobQueue {
		    nonisolated public enum SafeDIMockScope_Cover {
		        nonisolated public struct cover_Values {
		            public let jobBuilder: Instantiator<Job>
		        }

		        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		            public let cover: (cover_Values) -> __safeDI_Built

		            public init(cover: @escaping (cover_Values) -> __safeDI_Built) {
		                self.cover = cover
		            }

		            public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
		                self.init(cover: { _ in __safeDI_builder() })
		            }
		        }
		    }

		    nonisolated public enum SafeDIMockScope_Encoder {
		        nonisolated public struct jobBuilder_Values {}

		        nonisolated public enum Job_Scope {
		            nonisolated public struct encoder_Values {}

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		                public let encoder: (encoder_Values) -> __safeDI_Built

		                public init(encoder: @escaping (encoder_Values) -> __safeDI_Built) {
		                    self.encoder = encoder
		                }

		                public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
		                    self.init(encoder: { _ in __safeDI_builder() })
		                }
		            }
		        }

		        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		            public let jobBuilder: (jobBuilder_Values) -> SafeDIMockScope_Encoder.Job_Scope.__safeDI_Builder<__safeDI_Built>

		            public init(jobBuilder: @escaping (jobBuilder_Values) -> SafeDIMockScope_Encoder.Job_Scope.__safeDI_Builder<__safeDI_Built>) {
		                self.jobBuilder = jobBuilder
		            }

		            public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
		                self.init(jobBuilder: { _ in .init(__safeDI_noScope: __safeDI_builder) })
		            }
		        }
		    }

		    /// Overrides for the mock dependency tree.
		    nonisolated public struct SafeDIOverrides {
		        public init(
		            jobBuilder: (@Sendable (any Encoder) -> Job)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                jobBuilder: jobBuilder
		            )
		        }

		        public var jobBuilder: (@Sendable (any Encoder) -> Job)? { __safeDI_storage.jobBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                jobBuilder: (@Sendable (any Encoder) -> Job)?
		            ) {
		                self.jobBuilder = jobBuilder
		            }

		            let jobBuilder: (@Sendable (any Encoder) -> Job)?
		        }
		    }

		    public static func mock(
		        coverBuilder: @escaping () -> any Cover,
		        encoderBuilder: @escaping () -> any Encoder,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> JobQueue {
		        JobQueue.__safeDI_mock(coverBuilder: .init(__safeDI_noScope: coverBuilder), encoderBuilder: .init(__safeDI_noScope: encoderBuilder), safeDIOverrides: safeDIOverrides)
		    }

		    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
		    public static func __safeDI_mock(
		        coverBuilder __safeDI_coverBuilder: JobQueue.SafeDIMockScope_Cover.__safeDI_Builder<any Cover>,
		        encoderBuilder __safeDI_encoderBuilder: JobQueue.SafeDIMockScope_Encoder.__safeDI_Builder<any Encoder>,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> JobQueue {
		        func __safeDI_jobBuilder(up: SafeDIMockScope_Encoder.Job_Scope.__safeDI_Builder<any Encoder>, safeDIBuilder: ((any Encoder) -> Job)?) -> Job {
		            let encoder: any Encoder = up.encoder(SafeDIMockScope_Encoder.Job_Scope.encoder_Values())
		            return if let safeDIBuilder { safeDIBuilder(encoder) } else { Job(encoder: encoder) }
		        }
		        let __safeDI_jobBuilder__overrides = safeDIOverrides.jobBuilder
		        let __safeDI_encoderBuilder_jobBuilder = __safeDI_encoderBuilder.jobBuilder(SafeDIMockScope_Encoder.jobBuilder_Values())
		        let jobBuilder = Instantiator<Job> {
		            __safeDI_jobBuilder(up: __safeDI_encoderBuilder_jobBuilder, safeDIBuilder: __safeDI_jobBuilder__overrides)
		        }
		        let cover: any Cover = __safeDI_coverBuilder.cover(SafeDIMockScope_Cover.cover_Values(jobBuilder: jobBuilder))
		        return JobQueue(cover: cover, jobBuilder: jobBuilder)
		    }
		}

		extension JobQueue {
		    public enum __safeDI_JobQueue_mock_734005C2E3931186 {}
		}
		#endif
		""", "Unexpected output \(output.mockFiles["JobQueue+SafeDIMock.swift"] ?? "")")
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// How the `actor` holds its `Job`.
	enum Hold: CaseIterable {
		case value
		case instantiator
		case lazilyInstantiated

		/// The type of the `actor`’s property.
		var type: String {
			switch self {
			case .value: "Job"
			case .instantiator: "Instantiator<Job>"
			case .lazilyInstantiated: "LazilyInstantiated<Job>"
			}
		}

		var label: String {
			switch self {
			case .value, .lazilyInstantiated: "job"
			case .instantiator: "jobBuilder"
			}
		}

		var read: String {
			switch self {
			case .value: "job"
			case .instantiator: "jobBuilder.instantiate()"
			case .lazilyInstantiated: "job.instance"
			}
		}

		func printed(isReversed: Bool) -> String {
			// The objects are numbered in the order they are made, and the properties made with the queue follow the declared order.
			let numbers = isReversed ? "cover 2, encoders 1 and 1" : "cover 1, encoders 2 and 2"
			return switch self {
			case .value: """
				\(numbers)
				while the queue lives: keeps the cover’s builder false, the encoder’s builder false
				\(numbers)
				after it: keeps the queue false, the cover’s builder false, the encoder’s builder false

				"""
			case .instantiator: """
				cover 1, encoders 2 and 3
				while the queue lives: keeps the cover’s builder false, the encoder’s builder true
				cover 1, encoders 4 and 5
				after it: keeps the queue false, the cover’s builder false, the encoder’s builder false

				"""
			case .lazilyInstantiated: """
				cover 1, encoders 2 and 2
				while the queue lives: keeps the cover’s builder false, the encoder’s builder false
				cover 1, encoders 2 and 2
				after it: keeps the queue false, the cover’s builder false, the encoder’s builder false

				"""
			}
		}
	}

	private static func libraryContent(hold: Hold, isReversed: Bool) -> String {
		let properties = ["@Instantiated public let cover: any Cover", "@Instantiated public let \(hold.label): \(hold.type)"]
		return """
		public protocol Encoder: AnyObject { var number: Int { get } }
		public protocol Cover: AnyObject { var number: Int { get } }

		@Instantiable
		public final class Job: Instantiable {
		    public init(encoder: any Encoder) { self.encoder = encoder }
		    @Instantiated public let encoder: any Encoder
		}

		@Instantiable(generateDependencyTree: true, generateMock: .public)
		public actor JobQueue: Instantiable {
		    public init(cover: any Cover, \(hold.label): \(hold.type)) {
		        self.cover = cover
		        self.\(hold.label) = \(hold.label)
		    }
		    \((isReversed ? properties.reversed() : properties).joined(separator: "\n    "))
		    public func read() -> String {
		        let (first, second) = (\(hold.read), \(hold.read))
		        return "cover \\(cover.number), encoders \\(first.encoder.number) and \\(second.encoder.number)"
		    }
		}
		"""
	}

	/// Passes two builders that each capture a `Mark` of their own, and prints what the queue reads and which marks still live.
	private static let program = """
	final class Numbered: Encoder, Cover {
	    init(_ number: Int) { self.number = number }
	    let number: Int
	}
	final class Mark {}
	final class Count { var value = 0 }

	func run() async {
	    weak var coverMark: Mark?
	    weak var encoderMark: Mark?
	    weak var kept: JobQueue?
	    do {
	        let queue = { () -> JobQueue in
	            let (forCover, forEncoder, count) = (Mark(), Mark(), Count())
	            (coverMark, encoderMark) = (forCover, forEncoder)
	            return JobQueue.mock(
	                coverBuilder: { _ = forCover; count.value += 1; return Numbered(count.value) },
	                encoderBuilder: { _ = forEncoder; count.value += 1; return Numbered(count.value) }
	            )
	        }()
	        kept = queue
	        print(await queue.read())
	        print("while the queue lives: keeps the cover’s builder \\(coverMark != nil), the encoder’s builder \\(encoderMark != nil)")
	        print(await queue.read())
	    }
	    print("after it: keeps the queue \\(kept != nil), the cover’s builder \\(coverMark != nil), the encoder’s builder \\(encoderMark != nil)")
	}
	await run()
	"""
}
