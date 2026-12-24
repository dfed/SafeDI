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

import Testing
@testable import SafeDICore
@testable import SafeDIToolTestSupport

/// The parameters `MockParameterFacts` works out for `mock()` from the facts of a module, one shape for each rule that
/// names, orders or types them. Each expected line is what SafeDI 2.4.6 generates, so a hand-written call keeps compiling.
struct SafeDIToolMockParameterFactsTests {
	// MARK: Tests

	@Test
	func mockParameterFacts_namesOneParameterAfterItsLabel_whenRequiredReceiverAboveNeedsAnotherFormThanAnAlias() async throws {
		let parameters = try await MockParameterFactsAnswers.parameters(ofMocksIn: """
		public protocol Parsing {}

		@Instantiable(generateMock: true)
		public final class Screen: Instantiable {
		    public init(parser: (any Parsing)?, editorBuilder: Instantiator<Editor>) {
		        self.parser = parser
		        self.editorBuilder = editorBuilder
		    }
		    @Received let parser: (any Parsing)?
		    @Instantiated let editorBuilder: Instantiator<Editor>
		}

		@Instantiable
		public final class Editor: Instantiable {
		    public init(parser: (any Parsing)?) {
		        self.parser = parser
		    }
		    @Received(fulfilledByDependencyNamed: "parser", ofType: TextParser.self, onlyIfAvailable: true) let parser: (any Parsing)?
		}

		public final class TextParser: Parsing {}
		""")

		#expect(parameters == [
			"Screen": [
				"parser: (any Parsing)?",
			],
		])
	}

	@Test
	func mockParameterFacts_namesParameterApart_whenASiblingReadsAnotherFormOnlyIfAvailable() async throws {
		let parameters = try await MockParameterFactsAnswers.parameters(ofMocksIn: """
		public protocol Parsing {}

		@Instantiable(generateMock: true)
		public final class Screen: Instantiable {
		    public init(reader: Reader, editor: Editor) {
		        self.reader = reader
		        self.editor = editor
		    }
		    @Instantiated let reader: Reader
		    @Instantiated let editor: Editor
		}

		@Instantiable
		public final class Reader: Instantiable {
		    public init(parser: (any Parsing)?) {
		        self.parser = parser
		    }
		    @Received let parser: (any Parsing)?
		}

		@Instantiable
		public final class Editor: Instantiable {
		    public init(parser: (any Parsing)?) {
		        self.parser = parser
		    }
		    @Received(fulfilledByDependencyNamed: "parser", ofType: TextParser.self, onlyIfAvailable: true) let parser: (any Parsing)?
		}

		public final class TextParser: Parsing {}
		""")

		#expect(parameters == [
			"Screen": [
				"parser_Parsing: (any Parsing)?",
			],
		])
	}

	@Test
	func mockParameterFacts_namesParametersApart_whenSiblingsInstantiateOneLabelInTwoTypes() async throws {
		let parameters = try await MockParameterFactsAnswers.parameters(ofMocksIn: """
		@Instantiable(generateMock: true)
		public final class Screen: Instantiable {
		    public init(title: Title, price: Price) {
		        self.title = title
		        self.price = price
		    }
		    @Instantiated let title: Title
		    @Instantiated let price: Price
		}

		@Instantiable
		public final class Title: Instantiable {
		    public init(value: String) {
		        self.value = value
		    }
		    @Instantiated let value: String
		}

		@Instantiable
		public final class Price: Instantiable {
		    public init(value: Int) {
		        self.value = value
		    }
		    @Instantiated let value: Int
		}
		""")

		#expect(parameters == [
			"Screen": [
				"value_String: String",
				"value_Int: Int",
			],
		])
	}

	@Test
	func mockParameterFacts_takesPlainValue_whenAnInstantiatorClosesACycle() async throws {
		let parameters = try await MockParameterFactsAnswers.parameters(ofMocksIn: """
		@Instantiable(generateMock: true)
		public final class Screen: Instantiable {
		    public init(pageBuilder: Instantiator<Page>) {
		        self.pageBuilder = pageBuilder
		    }
		    @Instantiated let pageBuilder: Instantiator<Page>
		}

		@Instantiable
		public final class Page: Instantiable {
		    public init(row: Row) {
		        self.row = row
		    }
		    @Instantiated let row: Row
		}

		@Instantiable
		public final class Row: Instantiable {
		    public init(pageBuilder: Instantiator<Page>, theme: Theme, locale: Locale) {
		        self.pageBuilder = pageBuilder
		        self.theme = theme
		        self.locale = locale
		    }
		    @Instantiated let pageBuilder: Instantiator<Page>
		    @Instantiated let theme: Theme
		    @Received let locale: Locale
		}

		public struct Theme {}

		public struct Locale {}
		""")

		#expect(parameters == [
			"Screen": [
				"locale: Locale",
				"theme: Theme",
			],
		])
	}

	@Test
	func mockParameterFacts_takesSendableClosure_whenASendableInstantiatorClosesACycle() async throws {
		let parameters = try await MockParameterFactsAnswers.parameters(ofMocksIn: """
		@Instantiable(generateMock: true)
		public final class Screen: Instantiable {
		    public init(pageBuilder: SendableInstantiator<Page>) {
		        self.pageBuilder = pageBuilder
		    }
		    @Instantiated let pageBuilder: SendableInstantiator<Page>
		}

		@Instantiable
		public final class Page: Instantiable {
		    public init(row: Row) {
		        self.row = row
		    }
		    @Instantiated let row: Row
		}

		@Instantiable
		public final class Row: Instantiable {
		    public init(pageBuilder: SendableInstantiator<Page>, theme: Theme, locale: Locale) {
		        self.pageBuilder = pageBuilder
		        self.theme = theme
		        self.locale = locale
		    }
		    @Instantiated let pageBuilder: SendableInstantiator<Page>
		    @Instantiated let theme: Theme
		    @Received let locale: Locale
		}

		public struct Theme {}

		public struct Locale {}
		""")

		#expect(parameters == [
			"Screen": [
				"locale: Locale",
				"theme: @autoclosure @escaping @Sendable () -> Theme",
			],
		])
	}

	@Test
	func mockParameterFacts_namesParameterApart_whenATypeOnACycleDeclaresItsLabel() async throws {
		let parameters = try await MockParameterFactsAnswers.parameters(ofMocksIn: """
		@Instantiable(generateMock: true)
		public final class Screen: Instantiable {
		    public init(pageBuilder: Instantiator<Page>) {
		        self.pageBuilder = pageBuilder
		    }
		    @Instantiated let pageBuilder: Instantiator<Page>
		}

		@Instantiable
		public final class Page: Instantiable {
		    public init(value: Theme, row: Row) {
		        self.value = value
		        self.row = row
		    }
		    @Instantiated let value: Theme
		    @Instantiated let row: Row
		}

		@Instantiable
		public final class Row: Instantiable {
		    public init(value: Locale, pageBuilder: Instantiator<Page>) {
		        self.value = value
		        self.pageBuilder = pageBuilder
		    }
		    @Instantiated let value: Locale
		    @Received let pageBuilder: Instantiator<Page>
		}

		public struct Locale {}

		@Instantiable
		public struct Theme: Instantiable {
		    public init() {
		    }
		}
		""")

		#expect(parameters == [
			"Screen": [
				"value_Locale: Locale",
			],
		])
	}

	@Test
	func mockParameterFacts_listsDefaultedArgumentsOfMockedTypeFirst_whenItDeclaresThem() async throws {
		let parameters = try await MockParameterFactsAnswers.parameters(ofMocksIn: """
		@Instantiable(generateMock: true)
		public final class Screen: Instantiable {
		    public init(header: Header, retries: Int = 3) {
		        self.header = header
		    }
		    @Instantiated let header: Header
		}

		@Instantiable
		public final class Header: Instantiable {
		    public init(theme: Theme, animates: Bool = true) {
		        self.theme = theme
		    }
		    @Received let theme: Theme
		}

		public struct Theme {}
		""")

		#expect(parameters == [
			"Screen": [
				"retries: Int = 3",
				"theme: Theme",
			],
		])
	}

	@Test
	func mockParameterFacts_takesValueARenameReads_whenNothingDeclaresIt() async throws {
		let parameters = try await MockParameterFactsAnswers.parameters(ofMocksIn: """
		@Instantiable(generateMock: true)
		public final class Screen: Instantiable {
		    public init(header: Header) {
		        self.header = header
		    }
		    @Instantiated let header: Header
		}

		@Instantiable
		public final class Header: Instantiable {
		    public init(theme: any Theming) {
		        self.theme = theme
		    }
		    @Received(fulfilledByDependencyNamed: "mainTheme", ofType: Theme.self) let theme: any Theming
		}

		public protocol Theming {}

		public struct Theme: Theming {}
		""")

		#expect(parameters == [
			"Screen": [
				"mainTheme: Theme",
			],
		])
	}

	@Test
	func mockParameterFacts_takesInstance_whenLazyValueIsReceivedBesideIt() async throws {
		let parameters = try await MockParameterFactsAnswers.parameters(ofMocksIn: """
		@Instantiable(generateMock: true)
		public final class Screen: Instantiable {
		    public init(store: LazilyInstantiated<Store>, header: Header) {
		        self.store = store
		        self.header = header
		    }
		    @Received let store: LazilyInstantiated<Store>
		    @Instantiated let header: Header
		}

		@Instantiable
		public final class Header: Instantiable {
		    public init(store: Store) {
		        self.store = store
		    }
		    @Received let store: Store
		}

		public final class Store {}
		""")

		#expect(parameters == [
			"Screen": [
				"store: Store",
			],
		])
	}

	@Test
	func mockParameterFacts_takesForwardedValueOnce_whenATypeBeneathForwardsItsLabel() async throws {
		let parameters = try await MockParameterFactsAnswers.parameters(ofMocksIn: """
		@Instantiable(generateMock: true)
		public final class Screen: Instantiable {
		    public init(user: User, profileBuilder: Instantiator<Profile>) {
		        self.user = user
		        self.profileBuilder = profileBuilder
		    }
		    @Forwarded let user: User
		    @Instantiated let profileBuilder: Instantiator<Profile>
		}

		@Instantiable
		public final class Profile: Instantiable {
		    public init(user: User, picture: Picture) {
		        self.user = user
		        self.picture = picture
		    }
		    @Forwarded let user: User
		    @Instantiated let picture: Picture
		}

		public struct User {}

		public final class Picture {}
		""")

		#expect(parameters == [
			"Screen": [
				"user: User",
				"picture: Picture",
			],
		])
	}

	@Test
	func mockParameterFacts_takesValuesInBuildOrder_whenAReceivedDependencyReceivesAnother() async throws {
		let parameters = try await MockParameterFactsAnswers.parameters(ofMocksIn: """
		@Instantiable(generateMock: true)
		public final class Screen: Instantiable {
		    public init(session: Session) {
		        self.session = session
		    }
		    @Received let session: Session
		}

		@Instantiable
		public final class Session: Instantiable {
		    public init(client: Client, token: Token) {
		        self.client = client
		        self.token = token
		    }
		    @Received let client: Client
		    @Instantiated let token: Token
		}

		@Instantiable
		public final class Client: Instantiable {
		    public init(endpoint: Endpoint) {
		        self.endpoint = endpoint
		    }
		    @Received let endpoint: Endpoint
		}

		public struct Token {}

		public struct Endpoint {}
		""")

		#expect(parameters == [
			"Screen": [
				"endpoint: Endpoint",
				"token: Token",
			],
		])
	}

	@Test
	func mockParameterFacts_namesParameterApart_whenALoopAlsoInstantiatesItOnlyIfAvailable() async throws {
		let parameters = try await MockParameterFactsAnswers.parameters(ofMocksIn: """
		@Instantiable(generateMock: true)
		public final class Screen: Instantiable {
		    public init(pageBuilder: Instantiator<Page>) {
		        self.pageBuilder = pageBuilder
		    }
		    @Instantiated let pageBuilder: Instantiator<Page>
		}

		@Instantiable
		public final class Page: Instantiable {
		    public init(badge: Badge?, row: Row) {
		        self.badge = badge
		        self.row = row
		    }
		    @Instantiated(onlyIfAvailable: true) let badge: Badge?
		    @Instantiated let row: Row
		}

		@Instantiable(generateMock: true)
		public final class Row: Instantiable {
		    public init(badge: Badge, pageBuilder: Instantiator<Page>) {
		        self.badge = badge
		        self.pageBuilder = pageBuilder
		    }
		    @Instantiated let badge: Badge
		    @Instantiated let pageBuilder: Instantiator<Page>
		}

		public struct Badge {}
		""")

		#expect(parameters == [
			"Screen": [
				"badge_Badge: Badge",
			],
			"Row": [
				"badge_Badge: Badge",
			],
		])
	}

	@Test
	func mockParameterFacts_takesOptionalValueLast_whenAPublicMockReceivesItOnlyIfAvailable() async throws {
		let parameters = try await MockParameterFactsAnswers.parameters(ofMocksIn: """
		@Instantiable(generateMock: .public)
		public final class Store: Instantiable {
		    public init(locale: Locale, theme: Theme?, disk: Disk) {
		        self.locale = locale
		        self.theme = theme
		        self.disk = disk
		    }
		    @Received let locale: Locale
		    @Received(onlyIfAvailable: true) let theme: Theme?
		    @Instantiated let disk: Disk
		}

		@Instantiable
		public final class Disk: Instantiable {
		    public init(path: Path) {
		        self.path = path
		    }
		    @Received let path: Path
		}

		public struct Path {}

		public struct Locale {}

		public struct Theme {}
		""")

		#expect(parameters == [
			"Store": [
				"locale: Locale",
				"path: Path",
				"theme: Theme? = nil",
				"safeDIOverrides: SafeDIOverrides = .init()",
			],
		])
	}

	@Test
	func mockParameterFacts_takesNoParameterForARename_whenAChildRequiresItsLabelInAnotherForm() async throws {
		let parameters = try await MockParameterFactsAnswers.parameters(ofMocksIn: """
		public protocol Parsing {}

		public final class TextParser: Parsing {}

		@Instantiable(generateMock: .public)
		public final class Cache: Instantiable {
		    public init(parser: (any Parsing)?, loader: Loader) {
		        self.parser = parser
		        self.loader = loader
		    }
		    @Received(fulfilledByDependencyNamed: "parser", ofType: TextParser.self, onlyIfAvailable: true) let parser: (any Parsing)?
		    @Instantiated let loader: Loader
		}

		@Instantiable
		public final class Loader: Instantiable {
		    public init(parser: (any Parsing)?) {
		        self.parser = parser
		    }
		    @Received let parser: (any Parsing)?
		}
		""")

		#expect(parameters == [
			"Cache": [
				"safeDIOverrides: SafeDIOverrides = .init()",
			],
		])
	}

	/// Each size doubles the last, and so may the work, give or take what does not grow.
	@Test(arguments: Shape.allCases)
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	func mockParameterFacts_workGrowsNoFasterThanTheModule_whenTheModuleDoubles(shape: Shape) async throws {
		var counts = [Int]()
		for size in [32, 64, 128] {
			let count = GenerationWorkCount(of: [.workingOutMockParameters])
			let parameters = try await GenerationWork.$observer.withValue(count.observer) {
				try await MockParameterFactsAnswers.parameters(ofMocksIn: shape.source(size: size))
			}
			#expect(parameters.count == shape.mockCount(size: size))
			counts.append(count.elementCount)
		}
		#expect(counts[0] > 0)
		#expect(counts[1] * 10 <= counts[0] * 21, "\(counts)")
		#expect(counts[2] * 10 <= counts[1] * 21, "\(counts)")
	}

	/// A module that grows in one dimension.
	enum Shape: CaseIterable {
		/// A chain of types that each mock, the last of which leaves a value to every mock above it.
		case chainOfMockedTypes
		/// Mocked types that share one tree.
		case mocksOverOneTree
		/// A cycle of types that each mock, one of which leaves a value to every mock.
		case cycleOfMockedTypes

		func mockCount(size: Int) -> Int {
			size
		}

		func source(size: Int) -> String {
			func type(_ index: Int, building child: String?) -> String {
				let name = "Type\(index)"
				let parameters = ["theme: Theme"] + (child.map { ["child: \($0)"] } ?? ["value: Value"])
				return """
				@Instantiable(generateMock: true)
				public final class \(name): Instantiable {
				    public init(\(parameters.joined(separator: ", "))) {}
				    @Received let theme: Theme
				    @Instantiated let \(parameters[1])
				}
				"""
			}
			switch self {
			case .chainOfMockedTypes:
				return (0..<size).map { type($0, building: $0 + 1 < size ? "Type\($0 + 1)" : nil) }.joined(separator: "\n")
			case .mocksOverOneTree:
				let shared = """
				@Instantiable
				public final class Shared: Instantiable {
				    public init(value: Value) {}
				    @Instantiated let value: Value
				}
				"""
				return ([shared] + (0..<size).map { type($0, building: "Shared") }).joined(separator: "\n")
			case .cycleOfMockedTypes:
				let leaf = """
				@Instantiable
				public final class Leaf: Instantiable {
				    public init(value: Value, firstBuilder: Instantiator<Type0>) {}
				    @Instantiated let value: Value
				    @Instantiated let firstBuilder: Instantiator<Type0>
				}
				"""
				return ([leaf] + (0..<size).map { type($0, building: $0 + 1 < size ? "Type\($0 + 1)" : "Leaf") }).joined(separator: "\n")
			}
		}
	}
}
