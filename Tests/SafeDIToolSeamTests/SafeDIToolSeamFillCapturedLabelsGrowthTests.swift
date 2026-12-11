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

/// A seam call's fill that captures `count` of its caller's declarations, each received only if available beneath it, is
/// laid out once, whatever `count` is: the call's function binds each label again at its top, to the value its place sees
/// or to `nil` where its place is built before the caller's declaration (`InPlaceCall.declarationsCapturedOnlyIfAvailable`).
/// `Screen` builds `wrapper`, then `count` labels, each of which receives `wrapper`, then `holder`; `Wrapper` and `Holder`
/// each call `Service`, whose fill builds `Cache`, whose `TokenCache` receives every label only if available.
struct SafeDIToolSeamFillCapturedLabelsGrowthTests: ~Copyable {
	init() {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try! FileManager.default.removeItem(at: fileToDelete)
		}
	}

	@Test(arguments: [1, 2, 4, 8])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutFillOnceAndBindsEachCapturedLabelOncePerPlace_whenFillCapturesLabelsReceivedOnlyIfAvailable(count: Int) async throws {
		let output = try await executeSafeDIToolMultiModuleTest(
			modules: [
				ModuleFixture(name: "Core", packageName: "Shop", swiftFileContentByFilePath: ["Core.swift": Self.core(count: count)]),
				ModuleFixture(name: "App", packageName: "Shop", swiftFileContentByFilePath: ["App.swift": Self.app(count: count)], dependencies: ["Core"]),
			],
			integration: .moduleInfo,
			filesToDelete: &filesToDelete,
		)
		let lines = try #require(output.modules["App"]?.generatedFiles["App.swift"]).split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }
		// One `Cache` per place of the call: the fill's text is written once per place, never once per set of labels.
		#expect(lines.count(where: { $0.hasPrefix("return Cache(") }) == 2)
		for index in 0..<count {
			// `wrapper` is built before every label, and `holder` after them all.
			#expect(lines.count(where: { $0 == "let __safeDI_onlyIfAvailable_label\(index): (any Label\(index)Protocol)? = nil" }) == 1)
			#expect(lines.count(where: { $0 == "let __safeDI_onlyIfAvailable_label\(index): (any Label\(index)Protocol)? = label\(index)" }) == 1)
			// The fill binds the label to that name in each place, and nothing else binds it.
			#expect(lines.count(where: { $0 == "let label\(index) = __safeDI_onlyIfAvailable_label\(index)" }) == 2)
		}
		// The rest of the output does not grow with the labels beyond each label's own lines.
		#expect(lines.count <= 60 + 8 * count, "\(lines.count) lines for \(count) labels")
	}

	// MARK: Private

	private var filesToDelete: [URL]

	private static func core(count: Int) -> String {
		let labels = (0..<count)
		return """
		import SafeDI
		\(labels.map { "public protocol Label\($0)Protocol {}" }.joined(separator: "\n"))

		@Instantiable
		public final class TokenCache: Instantiable {
		    public init(\(labels.map { "label\($0): (any Label\($0)Protocol)?" }.joined(separator: ", "))) {
		\(labels.map { "        self.label\($0) = label\($0)" }.joined(separator: "\n"))
		    }

		\(labels.map { "    @Received(onlyIfAvailable: true) let label\($0): (any Label\($0)Protocol)?" }.joined(separator: "\n"))
		}

		@Instantiable(generateDependencyTree: true)
		public final class Cache: Instantiable {
		    public init(tokenCache: TokenCache) {
		        self.tokenCache = tokenCache
		    }

		    @Instantiated let tokenCache: TokenCache
		}

		public protocol UserService {}

		public struct AnyUserService: UserService {
		    public init(_ value: any UserService) {
		        self.value = value
		    }

		    public let value: any UserService
		}

		@Instantiable(generateDependencyTree: true)
		public final class Service: Instantiable {
		    public init(userService: AnyUserService) {
		        self.userService = userService
		    }

		    @Instantiated(fulfilledByType: "DefaultUserService", erasedToConcreteExistential: true) let userService: AnyUserService
		}
		"""
	}

	private static func app(count: Int) -> String {
		let labels = (0..<count)
		return """
		import SafeDI
		import Core

		@Instantiable(isRoot: true)
		public final class Screen: Instantiable {
		    public init(wrapper: Wrapper, \(labels.map { "label\($0): any Label\($0)Protocol" }.joined(separator: ", ")), holder: Holder) {
		        self.wrapper = wrapper
		\(labels.map { "        self.label\($0) = label\($0)" }.joined(separator: "\n"))
		        self.holder = holder
		    }

		    @Instantiated let wrapper: Wrapper
		\(labels.map { "    @Instantiated let label\($0): any Label\($0)Protocol" }.joined(separator: "\n"))
		    @Instantiated let holder: Holder
		}
		\(labels.map { """

		@Instantiable(fulfillingAdditionalTypes: [Label\($0)Protocol.self])
		public final class AppLabel\($0): Instantiable, Label\($0)Protocol {
		    public init(wrapper: Wrapper) {
		        self.wrapper = wrapper
		    }

		    @Received let wrapper: Wrapper
		}
		""" }.joined(separator: "\n"))

		@Instantiable
		public final class DefaultUserService: Instantiable, UserService {
		    public init(cache: Cache) {
		        self.cache = cache
		    }

		    @Instantiated let cache: Cache
		}

		@Instantiable
		public final class Wrapper: Instantiable {
		    public init(service: Service) {
		        self.service = service
		    }

		    @Instantiated let service: Service
		}

		@Instantiable
		public final class Holder: Instantiable {
		    public init(service: Service) {
		        self.service = service
		    }

		    @Instantiated let service: Service
		}
		"""
	}
}
