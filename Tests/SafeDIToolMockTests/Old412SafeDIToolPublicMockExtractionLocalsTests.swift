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

struct Old412SafeDIToolPublicMockExtractionLocalsTests: ~Copyable {
	// MARK: Initialization

	init() {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try! FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: Tests – a local each body that places a node binds

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_refusesRoot_whenCallOfAnotherModulesPublicMockFillsPlaceBeneathTypeBuiltOutsideExtraction() async throws {
		// `X`, the actor `A1`'s argument, is built by `B1` too, outside `A1`'s extraction, and calls `Badge`'s public mock, whose
		// place of `Api` `Live` fills from `App`. The call's fill reads a local of `A1`'s extraction that no body placing `Live`
		// binds, so the mock is refused rather than spelled `nil` (line 374 wrote `if let safeDIBuilder = nil`, which does not
		// compile; 2.4.5 generated it). Once that body binds the read, this test expects generated code.
		let modules = [
			ModuleFixture(name: "Feature", packageName: "featurepkg", swiftFileContentByFilePath: ["Feature.swift": """
			import SafeDI

			public protocol Api: AnyObject, Sendable {}

			@Instantiable(generateMock: .public)
			public final class Badge: Instantiable, @unchecked Sendable {
			    init(api: any Api) { self.api = api }
			    @Instantiated let api: any Api
			}
			"""]),
			ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: ["App.swift": """
			import Feature
			import SafeDI

			@Instantiable(fulfillingAdditionalTypes: [Api.self])
			public final class Live: Api, Instantiable {
			    public init() {}
			}

			@Instantiable(generateMock: .public)
			public final class Root: Instantiable, @unchecked Sendable {
			    public init(a1: A1, b1: B1) { self.a1 = a1; self.b1 = b1 }
			    @Instantiated let a1: A1
			    @Instantiated let b1: B1
			}

			@Instantiable
			public actor A1: Instantiable {
			    public init(x: X) { self.x = x }
			    @Instantiated let x: X
			}

			@Instantiable
			public final class B1: Instantiable {
			    public init(x: Instantiator<X>) { self.x = x }
			    @Instantiated let x: Instantiator<X>
			}

			@Instantiable
			public final class X: Instantiable, @unchecked Sendable {
			    public init(badge: Badge) { self.badge = badge }
			    @Instantiated let badge: Badge
			}
			"""], dependencies: ["Feature"]),
		]
		do {
			_ = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
			Issue.record("Did not throw error!")
		} catch let error as SafeDIToolMultiModuleTestError {
			#expect(error.moduleName == "App")
			#expect(Self.firstLineFromSourceFile(of: error) == "App.swift:9:1: error: SafeDI cannot yet generate code for `Root`: mock built after records refused (notLaidOut). Please file an issue with this graph.")
		}
	}

	// MARK: Tests – a read no body binds

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_refusesRoot_whenActorArgumentInsideSendableCycleReadsLocalNoBodyBinds() async throws {
		// `Panel` builds itself again through a `SendableInstantiator`, a lazy cycle whose function is `@Sendable`, and the actor
		// `Station`, whose argument `Badge` calls another module's public mock: the call reads a local of the actor's extraction
		// that no statement of the cycle's slot binds. Spelled `nil`, the read compiled nowhere (line 374: "'nil' requires a
		// contextual type"), so the layout fails and the mock is refused. Once the cycle's slot binds it, this test expects
		// generated code.
		let modules = [
			ModuleFixture(name: "Feature", packageName: "featurepkg", swiftFileContentByFilePath: ["Feature.swift": """
			import SafeDI
			@Instantiable(generateMock: .public)
			public final class Badge: Instantiable, @unchecked Sendable {
			    init(flag: Bool = true) {}
			}
			"""]),
			ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: ["App.swift": """
			import Feature
			import SafeDI
			@Instantiable(generateMock: .public)
			public final class Panel: Instantiable, @unchecked Sendable {
			    public init(panelBuilder: SendableInstantiator<Panel>, station: Station) { self.panelBuilder = panelBuilder; self.station = station }
			    @Instantiated let panelBuilder: SendableInstantiator<Panel>
			    @Instantiated let station: Station
			}
			@Instantiable
			public actor Station: Instantiable {
			    public init(badge: Badge) { self.badge = badge }
			    @Instantiated let badge: Badge
			}
			"""], dependencies: ["Feature"]),
		]
		do {
			_ = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
			Issue.record("Did not throw error!")
		} catch let error as SafeDIToolMultiModuleTestError {
			#expect(error.moduleName == "App")
			#expect(Self.firstLineFromSourceFile(of: error) == "App.swift:3:1: error: SafeDI cannot yet generate code for `Panel`: mock built after records refused (notLaidOut). Please file an issue with this graph.")
		}
	}

	// MARK: Tests – growth

	// MARK: Private

	private var filesToDelete: [URL]

	/// The first line of the error, from the name of the file it names on, so that it does not depend on where the checkout lives.
	private static func firstLineFromSourceFile(of error: SafeDIToolMultiModuleTestError) -> String? {
		guard let firstLine = "\(error.underlyingError)".split(separator: "\n").first,
		      let fileStart = firstLine.range(of: "App.swift:")
		else { return nil }
		return String(firstLine[fileStart.lowerBound...])
	}

	/// `Root` builds `X` beneath the actor `A1` and beneath each of `B1` … `B<outsideParents>`, and `X` the chain `Link1` …
	/// `Link<length>`.
	private static func chainFixture(length: Int, outsideParents: Int = 1) -> [String] {
		let outside = (1...outsideParents).map { "b\($0)" }
		var fixture = [
			"""
			@Instantiable(generateMock: .public)
			public final class Root: Instantiable {
			    public init(a1: A1, \(outside.map { "\($0): B\($0.dropFirst())" }.joined(separator: ", "))) { self.a1 = a1; \(outside.map { "self.\($0) = \($0)" }.joined(separator: "; ")) }
			    @Instantiated let a1: A1
			\(outside.map { "    @Instantiated let \($0): B\($0.dropFirst())" }.joined(separator: "\n"))
			}
			""",
			"""
			@Instantiable
			public actor A1: Instantiable {
			    public init(x: X) { self.x = x }
			    @Instantiated let x: X
			}
			""",
		]
		for parent in outside {
			fixture.append("""
			@Instantiable
			public final class B\(parent.dropFirst()): Instantiable {
			    public init(x: Instantiator<X>) { self.x = x }
			    @Instantiated let x: Instantiator<X>
			}
			""")
		}
		fixture += [
			"""
			@Instantiable
			public final class X: Instantiable, Sendable {
			    public init(link1: Link1) { self.link1 = link1 }
			    @Instantiated let link1: Link1
			}
			""",
		]
		for index in 1...length {
			fixture.append(index == length ? """
			@Instantiable
			public final class Link\(index): Instantiable, Sendable {
			    public init() {}
			}
			""" : """
			@Instantiable
			public final class Link\(index): Instantiable, Sendable {
			    public init(link\(index + 1): Link\(index + 1)) { self.link\(index + 1) = link\(index + 1) }
			    @Instantiated let link\(index + 1): Link\(index + 1)
			}
			""")
		}
		return fixture
	}
}
