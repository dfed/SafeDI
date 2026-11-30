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

/// When several types in a mock's tree create a dependency the mock cannot build, `mock()` takes one value and hands it
/// to each, which its documentation says at that parameter: the types that create the dependency, and how to give each
/// its own instance.
struct SafeDIToolMockSharedParameterDocumentationTests: ~Copyable {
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

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_documentsParameterWithTheTypesThatCreateIt_whenTwoTypesCreateDependencyMockCannotBuild() async throws {
		// `Zebra` and `Apple` each create a `userService` the mock cannot build, so `mock()` takes one value, hands it to both,
		// and says so, listing them as `Screen` declares them rather than by name.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				public protocol UserService {}
				public struct AnyUserService: UserService {
				    public init(_ service: some UserService) {}
				}
				@Instantiable(generateMock: true)
				public struct Screen: Instantiable {
				    public init(zebra: Zebra, apple: Apple) { self.zebra = zebra; self.apple = apple }
				    @Instantiated let zebra: Zebra
				    @Instantiated let apple: Apple
				}
				""",
				"""
				@Instantiable
				public struct Zebra: Instantiable {
				    public init(userService: AnyUserService) { self.userService = userService }
				    @Instantiated(fulfilledByType: "DefaultUserService", erasedToConcreteExistential: true) let userService: AnyUserService
				}
				""",
				"""
				@Instantiable
				public struct Apple: Instantiable {
				    public init(userService: AnyUserService) { self.userService = userService }
				    @Instantiated(fulfilledByType: "DefaultUserService", erasedToConcreteExistential: true) let userService: AnyUserService
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.mockFiles["Screen+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            zebra: ((AnyUserService) -> Zebra)? = nil,
		            apple: ((AnyUserService) -> Apple)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                zebra: zebra,
		                apple: apple
		            )
		        }

		        var zebra: ((AnyUserService) -> Zebra)? { __safeDI_storage.zebra }
		        var apple: ((AnyUserService) -> Apple)? { __safeDI_storage.apple }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                zebra: ((AnyUserService) -> Zebra)?,
		                apple: ((AnyUserService) -> Apple)?
		            ) {
		                self.zebra = zebra
		                self.apple = apple
		            }

		            let zebra: ((AnyUserService) -> Zebra)?
		            let apple: ((AnyUserService) -> Apple)?
		        }
		    }

		    /// - Parameter userService: Passed to every type that creates this dependency:
		    ///   `Zebra.userService` and `Apple.userService`. The app creates one for each.
		    ///   To give each its own, declare a `mockOnly` fake.
		    static func mock(
		        userService: AnyUserService,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        let zebra = if let safeDIBuilder = safeDIOverrides.zebra { safeDIBuilder(userService) } else { Zebra(userService: userService) }
		        let apple = if let safeDIBuilder = safeDIOverrides.apple { safeDIBuilder(userService) } else { Apple(userService: userService) }
		        return Screen(zebra: zebra, apple: apple)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Screen+SafeDIMock.swift"] ?? "")")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_listsCreatingTypesInDeclarationOrder_whenSixTypesCreateDependencyMockCannotBuild() async throws {
		// Six types whose names sort apart from their declaration order, so listing them in any other order fails.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				public protocol UserService {}
				public struct AnyUserService: UserService {
				    public init(_ service: some UserService) {}
				}
				@Instantiable(generateMock: true)
				public struct Screen: Instantiable {
				    public init(mango: Mango, apple: Apple, zebra: Zebra, kiwi: Kiwi, banana: Banana, lime: Lime) { self.mango = mango; self.apple = apple; self.zebra = zebra; self.kiwi = kiwi; self.banana = banana; self.lime = lime }
				    @Instantiated let mango: Mango
				    @Instantiated let apple: Apple
				    @Instantiated let zebra: Zebra
				    @Instantiated let kiwi: Kiwi
				    @Instantiated let banana: Banana
				    @Instantiated let lime: Lime
				}
				""",
				"""
				@Instantiable
				public struct Mango: Instantiable {
				    public init(userService: AnyUserService) { self.userService = userService }
				    @Instantiated(fulfilledByType: "DefaultUserService", erasedToConcreteExistential: true) let userService: AnyUserService
				}
				""",
				"""
				@Instantiable
				public struct Apple: Instantiable {
				    public init(userService: AnyUserService) { self.userService = userService }
				    @Instantiated(fulfilledByType: "DefaultUserService", erasedToConcreteExistential: true) let userService: AnyUserService
				}
				""",
				"""
				@Instantiable
				public struct Zebra: Instantiable {
				    public init(userService: AnyUserService) { self.userService = userService }
				    @Instantiated(fulfilledByType: "DefaultUserService", erasedToConcreteExistential: true) let userService: AnyUserService
				}
				""",
				"""
				@Instantiable
				public struct Kiwi: Instantiable {
				    public init(userService: AnyUserService) { self.userService = userService }
				    @Instantiated(fulfilledByType: "DefaultUserService", erasedToConcreteExistential: true) let userService: AnyUserService
				}
				""",
				"""
				@Instantiable
				public struct Banana: Instantiable {
				    public init(userService: AnyUserService) { self.userService = userService }
				    @Instantiated(fulfilledByType: "DefaultUserService", erasedToConcreteExistential: true) let userService: AnyUserService
				}
				""",
				"""
				@Instantiable
				public struct Lime: Instantiable {
				    public init(userService: AnyUserService) { self.userService = userService }
				    @Instantiated(fulfilledByType: "DefaultUserService", erasedToConcreteExistential: true) let userService: AnyUserService
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.mockFiles["Screen+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            mango: ((AnyUserService) -> Mango)? = nil,
		            apple: ((AnyUserService) -> Apple)? = nil,
		            zebra: ((AnyUserService) -> Zebra)? = nil,
		            kiwi: ((AnyUserService) -> Kiwi)? = nil,
		            banana: ((AnyUserService) -> Banana)? = nil,
		            lime: ((AnyUserService) -> Lime)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                mango: mango,
		                apple: apple,
		                zebra: zebra,
		                kiwi: kiwi,
		                banana: banana,
		                lime: lime
		            )
		        }

		        var mango: ((AnyUserService) -> Mango)? { __safeDI_storage.mango }
		        var apple: ((AnyUserService) -> Apple)? { __safeDI_storage.apple }
		        var zebra: ((AnyUserService) -> Zebra)? { __safeDI_storage.zebra }
		        var kiwi: ((AnyUserService) -> Kiwi)? { __safeDI_storage.kiwi }
		        var banana: ((AnyUserService) -> Banana)? { __safeDI_storage.banana }
		        var lime: ((AnyUserService) -> Lime)? { __safeDI_storage.lime }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                mango: ((AnyUserService) -> Mango)?,
		                apple: ((AnyUserService) -> Apple)?,
		                zebra: ((AnyUserService) -> Zebra)?,
		                kiwi: ((AnyUserService) -> Kiwi)?,
		                banana: ((AnyUserService) -> Banana)?,
		                lime: ((AnyUserService) -> Lime)?
		            ) {
		                self.mango = mango
		                self.apple = apple
		                self.zebra = zebra
		                self.kiwi = kiwi
		                self.banana = banana
		                self.lime = lime
		            }

		            let mango: ((AnyUserService) -> Mango)?
		            let apple: ((AnyUserService) -> Apple)?
		            let zebra: ((AnyUserService) -> Zebra)?
		            let kiwi: ((AnyUserService) -> Kiwi)?
		            let banana: ((AnyUserService) -> Banana)?
		            let lime: ((AnyUserService) -> Lime)?
		        }
		    }

		    /// - Parameter userService: Passed to every type that creates this dependency:
		    ///   `Mango.userService`, `Apple.userService`, `Zebra.userService`, `Kiwi.userService`, `Banana.userService`, and `Lime.userService`. The app creates one for each.
		    ///   To give each its own, declare a `mockOnly` fake.
		    static func mock(
		        userService: AnyUserService,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        let mango = if let safeDIBuilder = safeDIOverrides.mango { safeDIBuilder(userService) } else { Mango(userService: userService) }
		        let apple = if let safeDIBuilder = safeDIOverrides.apple { safeDIBuilder(userService) } else { Apple(userService: userService) }
		        let zebra = if let safeDIBuilder = safeDIOverrides.zebra { safeDIBuilder(userService) } else { Zebra(userService: userService) }
		        let kiwi = if let safeDIBuilder = safeDIOverrides.kiwi { safeDIBuilder(userService) } else { Kiwi(userService: userService) }
		        let banana = if let safeDIBuilder = safeDIOverrides.banana { safeDIBuilder(userService) } else { Banana(userService: userService) }
		        let lime = if let safeDIBuilder = safeDIOverrides.lime { safeDIBuilder(userService) } else { Lime(userService: userService) }
		        return Screen(mango: mango, apple: apple, zebra: zebra, kiwi: kiwi, banana: banana, lime: lime)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Screen+SafeDIMock.swift"] ?? "")")
	}

	@Test(.mockEndState)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_listsMockedTypeThenTreeDepthFirst_whenMockedTypeAndNestedTypesCreateDependencyMockCannotBuild() async throws {
		// The mocked type comes first, and a type `Zebra` builds comes before `Zebra`'s sibling.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				public protocol UserService {}
				public struct AnyUserService: UserService {
				    public init(_ service: some UserService) {}
				}
				@Instantiable(generateMock: true)
				public struct Screen: Instantiable {
				    public init(userService: AnyUserService, zebra: Zebra, apple: Apple) { self.userService = userService; self.zebra = zebra; self.apple = apple }
				    @Instantiated(fulfilledByType: "DefaultUserService", erasedToConcreteExistential: true) let userService: AnyUserService
				    @Instantiated let zebra: Zebra
				    @Instantiated let apple: Apple
				}
				""",
				"""
				@Instantiable
				public struct Zebra: Instantiable {
				    public init(deep: Deep, userService: AnyUserService) { self.deep = deep; self.userService = userService }
				    @Instantiated let deep: Deep
				    @Instantiated(fulfilledByType: "DefaultUserService", erasedToConcreteExistential: true) let userService: AnyUserService
				}
				""",
				"""
				@Instantiable
				public struct Deep: Instantiable {
				    public init(userService: AnyUserService) { self.userService = userService }
				    @Instantiated(fulfilledByType: "DefaultUserService", erasedToConcreteExistential: true) let userService: AnyUserService
				}
				""",
				"""
				@Instantiable
				public struct Apple: Instantiable {
				    public init(userService: AnyUserService) { self.userService = userService }
				    @Instantiated(fulfilledByType: "DefaultUserService", erasedToConcreteExistential: true) let userService: AnyUserService
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.mockFiles["Screen+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            zebra: Zebra.SafeDIMockConfiguration = .init(),
		            apple: ((AnyUserService) -> Apple)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                zebra: zebra,
		                apple: apple
		            )
		        }

		        var zebra: Zebra.SafeDIMockConfiguration { __safeDI_storage.zebra }
		        var apple: ((AnyUserService) -> Apple)? { __safeDI_storage.apple }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                zebra: Zebra.SafeDIMockConfiguration,
		                apple: ((AnyUserService) -> Apple)?
		            ) {
		                self.zebra = zebra
		                self.apple = apple
		            }

		            let zebra: Zebra.SafeDIMockConfiguration
		            let apple: ((AnyUserService) -> Apple)?
		        }
		    }

		    /// - Parameter userService: Passed to every type that creates this dependency:
		    ///   `Screen.userService`, `Zebra.userService`, `Deep.userService`, and `Apple.userService`. The app creates one for each.
		    ///   To give each its own, declare a `mockOnly` fake.
		    static func mock(
		        userService: AnyUserService,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        func __safeDI_zebra(safeDIOverrides: Zebra.SafeDIMockConfiguration) -> Zebra {
		            let deep = if let safeDIBuilder = safeDIOverrides.deep { safeDIBuilder(userService) } else { Deep(userService: userService) }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(deep, userService) } else { Zebra(deep: deep, userService: userService) }
		        }
		        let zebra: Zebra = __safeDI_zebra(safeDIOverrides: safeDIOverrides.zebra)
		        let apple = if let safeDIBuilder = safeDIOverrides.apple { safeDIBuilder(userService) } else { Apple(userService: userService) }
		        return Screen(userService: userService, zebra: zebra, apple: apple)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Screen+SafeDIMock.swift"] ?? "")")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_listsCreatingTypesInDeclarationOrder_whenTreeBuildsTypeDeclaredLaterFirst() async throws {
		// `Zebra` receives `apple`, so `apple` is built first, and `Screen` still declares `zebra` first.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				public protocol UserService {}
				public struct AnyUserService: UserService {
				    public init(_ service: some UserService) {}
				}
				@Instantiable(generateMock: true)
				public struct Screen: Instantiable {
				    public init(zebra: Zebra, apple: Apple) { self.zebra = zebra; self.apple = apple }
				    @Instantiated let zebra: Zebra
				    @Instantiated let apple: Apple
				}
				""",
				"""
				@Instantiable
				public struct Zebra: Instantiable {
				    public init(apple: Apple, userService: AnyUserService) { self.apple = apple; self.userService = userService }
				    @Received let apple: Apple
				    @Instantiated(fulfilledByType: "DefaultUserService", erasedToConcreteExistential: true) let userService: AnyUserService
				}
				""",
				"""
				@Instantiable
				public struct Apple: Instantiable {
				    public init(userService: AnyUserService) { self.userService = userService }
				    @Instantiated(fulfilledByType: "DefaultUserService", erasedToConcreteExistential: true) let userService: AnyUserService
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.mockFiles["Screen+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            apple: ((AnyUserService) -> Apple)? = nil,
		            zebra: ((Apple, AnyUserService) -> Zebra)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                apple: apple,
		                zebra: zebra
		            )
		        }

		        var apple: ((AnyUserService) -> Apple)? { __safeDI_storage.apple }
		        var zebra: ((Apple, AnyUserService) -> Zebra)? { __safeDI_storage.zebra }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                apple: ((AnyUserService) -> Apple)?,
		                zebra: ((Apple, AnyUserService) -> Zebra)?
		            ) {
		                self.apple = apple
		                self.zebra = zebra
		            }

		            let apple: ((AnyUserService) -> Apple)?
		            let zebra: ((Apple, AnyUserService) -> Zebra)?
		        }
		    }

		    /// - Parameter userService: Passed to every type that creates this dependency:
		    ///   `Zebra.userService` and `Apple.userService`. The app creates one for each.
		    ///   To give each its own, declare a `mockOnly` fake.
		    static func mock(
		        userService: AnyUserService,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        let apple = if let safeDIBuilder = safeDIOverrides.apple { safeDIBuilder(userService) } else { Apple(userService: userService) }
		        let zebra = if let safeDIBuilder = safeDIOverrides.zebra { safeDIBuilder(apple, userService) } else { Zebra(apple: apple, userService: userService) }
		        return Screen(zebra: zebra, apple: apple)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Screen+SafeDIMock.swift"] ?? "")")
	}

	@Test(.mockEndState)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_listsTypeOnce_whenTypeCreatesDependencyMockCannotBuildInTwoPlaces() async throws {
		// `Profile` is built beneath both `Zebra` and `Apple`: it is one type that creates the dependency, listed once beside `Settings`.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				public protocol UserService {}
				public struct AnyUserService: UserService {
				    public init(_ service: some UserService) {}
				}
				@Instantiable(generateMock: true)
				public struct Screen: Instantiable {
				    public init(zebra: Zebra, apple: Apple, settings: Settings) { self.zebra = zebra; self.apple = apple; self.settings = settings }
				    @Instantiated let zebra: Zebra
				    @Instantiated let apple: Apple
				    @Instantiated let settings: Settings
				}
				""",
				"""
				@Instantiable
				public struct Zebra: Instantiable {
				    public init(profile: Profile) { self.profile = profile }
				    @Instantiated let profile: Profile
				}
				""",
				"""
				@Instantiable
				public struct Apple: Instantiable {
				    public init(profile: Profile) { self.profile = profile }
				    @Instantiated let profile: Profile
				}
				""",
				"""
				@Instantiable
				public struct Profile: Instantiable {
				    public init(userService: AnyUserService) { self.userService = userService }
				    @Instantiated(fulfilledByType: "DefaultUserService", erasedToConcreteExistential: true) let userService: AnyUserService
				}
				""",
				"""
				@Instantiable
				public struct Settings: Instantiable {
				    public init(userService: AnyUserService) { self.userService = userService }
				    @Instantiated(fulfilledByType: "DefaultUserService", erasedToConcreteExistential: true) let userService: AnyUserService
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.mockFiles["Screen+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            zebra: Zebra.SafeDIMockConfiguration = .init(),
		            apple: Apple.SafeDIMockConfiguration = .init(),
		            settings: ((AnyUserService) -> Settings)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                zebra: zebra,
		                apple: apple,
		                settings: settings
		            )
		        }

		        var zebra: Zebra.SafeDIMockConfiguration { __safeDI_storage.zebra }
		        var apple: Apple.SafeDIMockConfiguration { __safeDI_storage.apple }
		        var settings: ((AnyUserService) -> Settings)? { __safeDI_storage.settings }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                zebra: Zebra.SafeDIMockConfiguration,
		                apple: Apple.SafeDIMockConfiguration,
		                settings: ((AnyUserService) -> Settings)?
		            ) {
		                self.zebra = zebra
		                self.apple = apple
		                self.settings = settings
		            }

		            let zebra: Zebra.SafeDIMockConfiguration
		            let apple: Apple.SafeDIMockConfiguration
		            let settings: ((AnyUserService) -> Settings)?
		        }
		    }

		    /// - Parameter userService: Passed to every type that creates this dependency:
		    ///   `Profile.userService` and `Settings.userService`. The app creates one for each.
		    ///   To give each its own, declare a `mockOnly` fake.
		    static func mock(
		        userService: AnyUserService,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        func __safeDI_zebra(safeDIOverrides: Zebra.SafeDIMockConfiguration) -> Zebra {
		            let profile = if let safeDIBuilder = safeDIOverrides.profile { safeDIBuilder(userService) } else { Profile(userService: userService) }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(profile) } else { Zebra(profile: profile) }
		        }
		        let zebra: Zebra = __safeDI_zebra(safeDIOverrides: safeDIOverrides.zebra)
		        func __safeDI_apple(safeDIOverrides: Apple.SafeDIMockConfiguration) -> Apple {
		            let profile = if let safeDIBuilder = safeDIOverrides.profile { safeDIBuilder(userService) } else { Profile(userService: userService) }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(profile) } else { Apple(profile: profile) }
		        }
		        let apple: Apple = __safeDI_apple(safeDIOverrides: safeDIOverrides.apple)
		        let settings = if let safeDIBuilder = safeDIOverrides.settings { safeDIBuilder(userService) } else { Settings(userService: userService) }
		        return Screen(zebra: zebra, apple: apple, settings: settings)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Screen+SafeDIMock.swift"] ?? "")")
	}

	@Test(.mockEndState)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_omitsDocumentation_whenOnlyOneTypeCreatesDependencyMockCannotBuildInTwoPlaces() async throws {
		// `Profile` is built beneath both `Zebra` and `Apple`, and is the only type that creates the dependency.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				public protocol UserService {}
				public struct AnyUserService: UserService {
				    public init(_ service: some UserService) {}
				}
				@Instantiable(generateMock: true)
				public struct Screen: Instantiable {
				    public init(zebra: Zebra, apple: Apple) { self.zebra = zebra; self.apple = apple }
				    @Instantiated let zebra: Zebra
				    @Instantiated let apple: Apple
				}
				""",
				"""
				@Instantiable
				public struct Zebra: Instantiable {
				    public init(profile: Profile) { self.profile = profile }
				    @Instantiated let profile: Profile
				}
				""",
				"""
				@Instantiable
				public struct Apple: Instantiable {
				    public init(profile: Profile) { self.profile = profile }
				    @Instantiated let profile: Profile
				}
				""",
				"""
				@Instantiable
				public struct Profile: Instantiable {
				    public init(userService: AnyUserService) { self.userService = userService }
				    @Instantiated(fulfilledByType: "DefaultUserService", erasedToConcreteExistential: true) let userService: AnyUserService
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.mockFiles["Screen+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            zebra: Zebra.SafeDIMockConfiguration = .init(),
		            apple: Apple.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                zebra: zebra,
		                apple: apple
		            )
		        }

		        var zebra: Zebra.SafeDIMockConfiguration { __safeDI_storage.zebra }
		        var apple: Apple.SafeDIMockConfiguration { __safeDI_storage.apple }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                zebra: Zebra.SafeDIMockConfiguration,
		                apple: Apple.SafeDIMockConfiguration
		            ) {
		                self.zebra = zebra
		                self.apple = apple
		            }

		            let zebra: Zebra.SafeDIMockConfiguration
		            let apple: Apple.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        userService: AnyUserService,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        func __safeDI_zebra(safeDIOverrides: Zebra.SafeDIMockConfiguration) -> Zebra {
		            let profile = if let safeDIBuilder = safeDIOverrides.profile { safeDIBuilder(userService) } else { Profile(userService: userService) }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(profile) } else { Zebra(profile: profile) }
		        }
		        let zebra: Zebra = __safeDI_zebra(safeDIOverrides: safeDIOverrides.zebra)
		        func __safeDI_apple(safeDIOverrides: Apple.SafeDIMockConfiguration) -> Apple {
		            let profile = if let safeDIBuilder = safeDIOverrides.profile { safeDIBuilder(userService) } else { Profile(userService: userService) }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(profile) } else { Apple(profile: profile) }
		        }
		        let apple: Apple = __safeDI_apple(safeDIOverrides: safeDIOverrides.apple)
		        return Screen(zebra: zebra, apple: apple)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Screen+SafeDIMock.swift"] ?? "")")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_documentsOnlyParametersSeveralTypesCreate_whenAnotherParameterIsCreatedOnce() async throws {
		// `userService` and `analytics` are each created twice and documented; `logger` is created once and is not.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				public protocol UserService {}
				public struct AnyUserService: UserService {
				    public init(_ service: some UserService) {}
				}
				public struct AnyAnalytics {
				    public init(_ value: some Any) {}
				}
				public struct AnyLogger {
				    public init(_ value: some Any) {}
				}
				@Instantiable(generateMock: true)
				public struct Screen: Instantiable {
				    public init(zebra: Zebra, apple: Apple) { self.zebra = zebra; self.apple = apple }
				    @Instantiated let zebra: Zebra
				    @Instantiated let apple: Apple
				}
				""",
				"""
				@Instantiable
				public struct Zebra: Instantiable {
				    public init(userService: AnyUserService, analytics: AnyAnalytics) { self.userService = userService; self.analytics = analytics }
				    @Instantiated(fulfilledByType: "DefaultUserService", erasedToConcreteExistential: true) let userService: AnyUserService
				    @Instantiated(fulfilledByType: "DefaultAnalytics", erasedToConcreteExistential: true) let analytics: AnyAnalytics
				}
				""",
				"""
				@Instantiable
				public struct Apple: Instantiable {
				    public init(userService: AnyUserService, logger: AnyLogger, analytics: AnyAnalytics) { self.userService = userService; self.logger = logger; self.analytics = analytics }
				    @Instantiated(fulfilledByType: "DefaultUserService", erasedToConcreteExistential: true) let userService: AnyUserService
				    @Instantiated(fulfilledByType: "DefaultLogger", erasedToConcreteExistential: true) let logger: AnyLogger
				    @Instantiated(fulfilledByType: "DefaultAnalytics", erasedToConcreteExistential: true) let analytics: AnyAnalytics
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.mockFiles["Screen+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            zebra: ((AnyUserService, AnyAnalytics) -> Zebra)? = nil,
		            apple: ((AnyUserService, AnyLogger, AnyAnalytics) -> Apple)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                zebra: zebra,
		                apple: apple
		            )
		        }

		        var zebra: ((AnyUserService, AnyAnalytics) -> Zebra)? { __safeDI_storage.zebra }
		        var apple: ((AnyUserService, AnyLogger, AnyAnalytics) -> Apple)? { __safeDI_storage.apple }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                zebra: ((AnyUserService, AnyAnalytics) -> Zebra)?,
		                apple: ((AnyUserService, AnyLogger, AnyAnalytics) -> Apple)?
		            ) {
		                self.zebra = zebra
		                self.apple = apple
		            }

		            let zebra: ((AnyUserService, AnyAnalytics) -> Zebra)?
		            let apple: ((AnyUserService, AnyLogger, AnyAnalytics) -> Apple)?
		        }
		    }

		    /// - Parameter userService: Passed to every type that creates this dependency:
		    ///   `Zebra.userService` and `Apple.userService`. The app creates one for each.
		    ///   To give each its own, declare a `mockOnly` fake.
		    /// - Parameter analytics: Passed to every type that creates this dependency:
		    ///   `Zebra.analytics` and `Apple.analytics`. The app creates one for each.
		    ///   To give each its own, declare a `mockOnly` fake.
		    static func mock(
		        userService: AnyUserService,
		        analytics: AnyAnalytics,
		        logger: AnyLogger,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        let zebra = if let safeDIBuilder = safeDIOverrides.zebra { safeDIBuilder(userService, analytics) } else { Zebra(userService: userService, analytics: analytics) }
		        let apple = if let safeDIBuilder = safeDIOverrides.apple { safeDIBuilder(userService, logger, analytics) } else { Apple(userService: userService, logger: logger, analytics: analytics) }
		        return Screen(zebra: zebra, apple: apple)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Screen+SafeDIMock.swift"] ?? "")")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_omitsDocumentation_whenSeveralTypesCreateDependencyMockCannotBuildAndParameterIsSendableAutoclosure() async throws {
		// A type beneath a `Sendable` wrapper makes the parameter a `@Sendable` autoclosure, which each type calls for its own
		// value, so nothing is shared.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				public protocol UserService {}
				public struct AnyUserService: UserService, Sendable {
				    public init(_ service: some UserService) {}
				}
				@Instantiable(generateMock: true)
				public struct Screen: Instantiable {
				    public init(zebraBuilder: SendableInstantiator<Zebra>, apple: Apple) { self.zebraBuilder = zebraBuilder; self.apple = apple }
				    @Instantiated let zebraBuilder: SendableInstantiator<Zebra>
				    @Instantiated let apple: Apple
				}
				""",
				"""
				@Instantiable
				public struct Zebra: Instantiable, Sendable {
				    public init(userService: AnyUserService) { self.userService = userService }
				    @Instantiated(fulfilledByType: "DefaultUserService", erasedToConcreteExistential: true) let userService: AnyUserService
				}
				""",
				"""
				@Instantiable
				public struct Apple: Instantiable {
				    public init(userService: AnyUserService) { self.userService = userService }
				    @Instantiated(fulfilledByType: "DefaultUserService", erasedToConcreteExistential: true) let userService: AnyUserService
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.mockFiles["Screen+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            zebraBuilder: (@Sendable (AnyUserService) -> Zebra)? = nil,
		            apple: ((AnyUserService) -> Apple)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                zebraBuilder: zebraBuilder,
		                apple: apple
		            )
		        }

		        var zebraBuilder: (@Sendable (AnyUserService) -> Zebra)? { __safeDI_storage.zebraBuilder }
		        var apple: ((AnyUserService) -> Apple)? { __safeDI_storage.apple }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                zebraBuilder: (@Sendable (AnyUserService) -> Zebra)?,
		                apple: ((AnyUserService) -> Apple)?
		            ) {
		                self.zebraBuilder = zebraBuilder
		                self.apple = apple
		            }

		            let zebraBuilder: (@Sendable (AnyUserService) -> Zebra)?
		            let apple: ((AnyUserService) -> Apple)?
		        }
		    }

		    static func mock(
		        userService: @autoclosure @escaping @Sendable () -> AnyUserService,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        let __safeDI_userService = userService
		        let __safeDI_zebraBuilder__safeDIBuilder = safeDIOverrides.zebraBuilder
		        @Sendable nonisolated func __safeDI_zebraBuilder() -> Zebra {
		            let userService = __safeDI_userService()
		            return if let safeDIBuilder = __safeDI_zebraBuilder__safeDIBuilder { safeDIBuilder(userService) } else { Zebra(userService: userService) }
		        }
		        let zebraBuilder = SendableInstantiator<Zebra>(__safeDI_zebraBuilder)
		        func __safeDI_apple() -> Apple {
		            let userService = __safeDI_userService()
		            return if let safeDIBuilder = safeDIOverrides.apple { safeDIBuilder(userService) } else { Apple(userService: userService) }
		        }
		        let apple: Apple = __safeDI_apple()
		        return Screen(zebraBuilder: zebraBuilder, apple: apple)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Screen+SafeDIMock.swift"] ?? "")")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_takesOneParameterHandedToBothTypes_whenOneTypeCreatingDependencyIsBeneathDeclarationOfItsLabelAndOtherIsInSendableFunction() async throws {
		// `Car` and `Truck` each instantiate an `Engine`, which no `@Instantiable` declaration fulfills. `Garage`, which
		// builds `Car`, instantiates an `engine` of its own, which would hide the parameter from `Car`, and `Truck` is built
		// inside a `Sendable` wrapper. `mock()` takes one value for both, named apart from `Garage`'s `engine` and taken as
		// a `@Sendable` autoclosure, which each type calls.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				public final class Engine: Sendable {}

				@Instantiable(generateMock: true)
				public struct Dashboard: Instantiable {
				    public init(garage: Garage, truckBuilder: SendableInstantiator<Truck>) { self.garage = garage; self.truckBuilder = truckBuilder }
				    @Instantiated let garage: Garage
				    @Instantiated let truckBuilder: SendableInstantiator<Truck>
				}
				""",
				"""
				@Instantiable
				public struct Garage: Instantiable {
				    public init(engine: Toolbox, car: Car) { self.engine = engine; self.car = car }
				    @Instantiated let engine: Toolbox
				    @Instantiated let car: Car
				}
				""",
				"""
				@Instantiable
				public struct Car: Instantiable {
				    public init(engine: Engine) { self.engine = engine }
				    @Instantiated let engine: Engine
				}
				""",
				"""
				@Instantiable
				public struct Truck: Instantiable, Sendable {
				    public init(engine: Engine) { self.engine = engine }
				    @Instantiated let engine: Engine
				}
				""",
				"""
				@Instantiable
				public struct Toolbox: Instantiable {
				    public init() {}
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.mockFiles["Dashboard+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Dashboard {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            garage: Garage.SafeDIMockConfiguration = .init(),
		            truckBuilder: (@Sendable (Engine) -> Truck)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                garage: garage,
		                truckBuilder: truckBuilder
		            )
		        }

		        var garage: Garage.SafeDIMockConfiguration { __safeDI_storage.garage }
		        var truckBuilder: (@Sendable (Engine) -> Truck)? { __safeDI_storage.truckBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                garage: Garage.SafeDIMockConfiguration,
		                truckBuilder: (@Sendable (Engine) -> Truck)?
		            ) {
		                self.garage = garage
		                self.truckBuilder = truckBuilder
		            }

		            let garage: Garage.SafeDIMockConfiguration
		            let truckBuilder: (@Sendable (Engine) -> Truck)?
		        }
		    }

		    static func mock(
		        engine_Engine: @autoclosure @escaping @Sendable () -> Engine,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Dashboard {
		        let __safeDI_engine_Engine = engine_Engine
		        func __safeDI_garage() -> Garage {
		            let engine = if let safeDIBuilder = safeDIOverrides.garage.engine { safeDIBuilder() } else { Toolbox() }
		            func __safeDI_car() -> Car {
		                let engine_Engine = __safeDI_engine_Engine()
		                return if let safeDIBuilder = safeDIOverrides.garage.car { safeDIBuilder(engine_Engine) } else { Car(engine: engine_Engine) }
		            }
		            let car: Car = __safeDI_car()
		            return if let safeDIBuilder = safeDIOverrides.garage.safeDIBuilder { safeDIBuilder(engine, car) } else { Garage(engine: engine, car: car) }
		        }
		        let garage: Garage = __safeDI_garage()
		        let __safeDI_truckBuilder__safeDIBuilder = safeDIOverrides.truckBuilder
		        @Sendable nonisolated func __safeDI_truckBuilder() -> Truck {
		            let engine_Engine = __safeDI_engine_Engine()
		            return if let safeDIBuilder = __safeDI_truckBuilder__safeDIBuilder { safeDIBuilder(engine_Engine) } else { Truck(engine: engine_Engine) }
		        }
		        let truckBuilder = SendableInstantiator<Truck>(__safeDI_truckBuilder)
		        return Dashboard(garage: garage, truckBuilder: truckBuilder)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Dashboard+SafeDIMock.swift"] ?? "")")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_spellsKeywordLabelWithoutBackticks_whenSeveralTypesCreateDependencyMockCannotBuildUnderKeywordLabel() async throws {
		// Swift's documentation parser reads a parameter's name as plain text, and a code span cannot hold a backtick.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				public protocol UserService {}
				public struct AnyUserService: UserService {
				    public init(_ service: some UserService) {}
				}
				@Instantiable(generateMock: true)
				public struct Screen: Instantiable {
				    public init(zebra: Zebra, apple: Apple) { self.zebra = zebra; self.apple = apple }
				    @Instantiated let zebra: Zebra
				    @Instantiated let apple: Apple
				}
				""",
				"""
				@Instantiable
				public struct Zebra: Instantiable {
				    public init(`class`: AnyUserService) { self.class = `class` }
				    @Instantiated(fulfilledByType: "DefaultUserService", erasedToConcreteExistential: true) let `class`: AnyUserService
				}
				""",
				"""
				@Instantiable
				public struct Apple: Instantiable {
				    public init(`class`: AnyUserService) { self.class = `class` }
				    @Instantiated(fulfilledByType: "DefaultUserService", erasedToConcreteExistential: true) let `class`: AnyUserService
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.mockFiles["Screen+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            zebra: ((AnyUserService) -> Zebra)? = nil,
		            apple: ((AnyUserService) -> Apple)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                zebra: zebra,
		                apple: apple
		            )
		        }

		        var zebra: ((AnyUserService) -> Zebra)? { __safeDI_storage.zebra }
		        var apple: ((AnyUserService) -> Apple)? { __safeDI_storage.apple }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                zebra: ((AnyUserService) -> Zebra)?,
		                apple: ((AnyUserService) -> Apple)?
		            ) {
		                self.zebra = zebra
		                self.apple = apple
		            }

		            let zebra: ((AnyUserService) -> Zebra)?
		            let apple: ((AnyUserService) -> Apple)?
		        }
		    }

		    /// - Parameter class: Passed to every type that creates this dependency:
		    ///   `Zebra.class` and `Apple.class`. The app creates one for each.
		    ///   To give each its own, declare a `mockOnly` fake.
		    static func mock(
		        `class`: AnyUserService,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        let zebra = if let safeDIBuilder = safeDIOverrides.zebra { safeDIBuilder(`class`) } else { Zebra(class: `class`) }
		        let apple = if let safeDIBuilder = safeDIOverrides.apple { safeDIBuilder(`class`) } else { Apple(class: `class`) }
		        return Screen(zebra: zebra, apple: apple)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Screen+SafeDIMock.swift"] ?? "")")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_namesParameterAsSignatureDoes_whenParameterSeveralTypesCreateIsNamedApart() async throws {
		// The mocked type forwards a `userService` of another type, so the parameter is named apart, and the documentation
		// names the parameter as the signature does and each property as its type declares it.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				public protocol UserService {}
				public struct AnyUserService: UserService {
				    public init(_ service: some UserService) {}
				}
				@Instantiable(generateMock: true)
				public struct Screen: Instantiable {
				    public init(userService: String, zebra: Zebra, apple: Apple) { self.userService = userService; self.zebra = zebra; self.apple = apple }
				    @Forwarded let userService: String
				    @Instantiated let zebra: Zebra
				    @Instantiated let apple: Apple
				}
				""",
				"""
				@Instantiable
				public struct Zebra: Instantiable {
				    public init(userService: AnyUserService) { self.userService = userService }
				    @Instantiated(fulfilledByType: "DefaultUserService", erasedToConcreteExistential: true) let userService: AnyUserService
				}
				""",
				"""
				@Instantiable
				public struct Apple: Instantiable {
				    public init(userService: AnyUserService) { self.userService = userService }
				    @Instantiated(fulfilledByType: "DefaultUserService", erasedToConcreteExistential: true) let userService: AnyUserService
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.mockFiles["Screen+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            zebra: ((AnyUserService) -> Zebra)? = nil,
		            apple: ((AnyUserService) -> Apple)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                zebra: zebra,
		                apple: apple
		            )
		        }

		        var zebra: ((AnyUserService) -> Zebra)? { __safeDI_storage.zebra }
		        var apple: ((AnyUserService) -> Apple)? { __safeDI_storage.apple }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                zebra: ((AnyUserService) -> Zebra)?,
		                apple: ((AnyUserService) -> Apple)?
		            ) {
		                self.zebra = zebra
		                self.apple = apple
		            }

		            let zebra: ((AnyUserService) -> Zebra)?
		            let apple: ((AnyUserService) -> Apple)?
		        }
		    }

		    /// - Parameter userService_AnyUserService: Passed to every type that creates this dependency:
		    ///   `Zebra.userService` and `Apple.userService`. The app creates one for each.
		    ///   To give each its own, declare a `mockOnly` fake.
		    static func mock(
		        userService: String,
		        userService_AnyUserService: AnyUserService,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        let zebra = if let safeDIBuilder = safeDIOverrides.zebra { safeDIBuilder(userService_AnyUserService) } else { Zebra(userService: userService_AnyUserService) }
		        let apple = if let safeDIBuilder = safeDIOverrides.apple { safeDIBuilder(userService_AnyUserService) } else { Apple(userService: userService_AnyUserService) }
		        return Screen(userService: userService, zebra: zebra, apple: apple)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Screen+SafeDIMock.swift"] ?? "")")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_documentsParameter_whenSeveralTypesLazilyInstantiateDependencyMockCannotBuild() async throws {
		// Two types that each lazily instantiate a dependency share the one wrapper `mock()` takes.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				public struct Engine {}
				@Instantiable(generateMock: true)
				public struct Screen: Instantiable {
				    public init(zebra: Zebra, apple: Apple) { self.zebra = zebra; self.apple = apple }
				    @Instantiated let zebra: Zebra
				    @Instantiated let apple: Apple
				}
				""",
				"""
				@Instantiable
				public struct Zebra: Instantiable {
				    public init(engine: LazilyInstantiated<Engine>) { self.engine = engine }
				    @Instantiated let engine: LazilyInstantiated<Engine>
				}
				""",
				"""
				@Instantiable
				public struct Apple: Instantiable {
				    public init(engine: LazilyInstantiated<Engine>) { self.engine = engine }
				    @Instantiated let engine: LazilyInstantiated<Engine>
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.mockFiles["Screen+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            zebra: ((LazilyInstantiated<Engine>) -> Zebra)? = nil,
		            apple: ((LazilyInstantiated<Engine>) -> Apple)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                zebra: zebra,
		                apple: apple
		            )
		        }

		        var zebra: ((LazilyInstantiated<Engine>) -> Zebra)? { __safeDI_storage.zebra }
		        var apple: ((LazilyInstantiated<Engine>) -> Apple)? { __safeDI_storage.apple }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                zebra: ((LazilyInstantiated<Engine>) -> Zebra)?,
		                apple: ((LazilyInstantiated<Engine>) -> Apple)?
		            ) {
		                self.zebra = zebra
		                self.apple = apple
		            }

		            let zebra: ((LazilyInstantiated<Engine>) -> Zebra)?
		            let apple: ((LazilyInstantiated<Engine>) -> Apple)?
		        }
		    }

		    /// - Parameter engine: Passed to every type that creates this dependency:
		    ///   `Zebra.engine` and `Apple.engine`. The app creates one for each.
		    ///   To give each its own, declare a `mockOnly` fake.
		    static func mock(
		        engine: LazilyInstantiated<Engine>,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        let zebra = if let safeDIBuilder = safeDIOverrides.zebra { safeDIBuilder(engine) } else { Zebra(engine: engine) }
		        let apple = if let safeDIBuilder = safeDIOverrides.apple { safeDIBuilder(engine) } else { Apple(engine: engine) }
		        return Screen(zebra: zebra, apple: apple)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Screen+SafeDIMock.swift"] ?? "")")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_qualifiesCreatingTypes_whenNestedTypesCreateDependencyMockCannotBuild() async throws {
		// A nested type is named as a caller names it.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				public protocol UserService {}
				public struct AnyUserService: UserService {
				    public init(_ service: some UserService) {}
				}
				@Instantiable(generateMock: true)
				public struct Screen: Instantiable {
				    public init(zebra: Feature.Zebra, apple: Feature.Apple) { self.zebra = zebra; self.apple = apple }
				    @Instantiated let zebra: Feature.Zebra
				    @Instantiated let apple: Feature.Apple
				}
				""",
				"""
				public enum Feature {
				    @Instantiable
				    public struct Zebra: Instantiable {
				        public init(userService: AnyUserService) { self.userService = userService }
				        @Instantiated(fulfilledByType: "DefaultUserService", erasedToConcreteExistential: true) let userService: AnyUserService
				    }

				    @Instantiable
				    public struct Apple: Instantiable {
				        public init(userService: AnyUserService) { self.userService = userService }
				        @Instantiated(fulfilledByType: "DefaultUserService", erasedToConcreteExistential: true) let userService: AnyUserService
				    }
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.mockFiles["Screen+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            zebra: ((AnyUserService) -> Feature.Zebra)? = nil,
		            apple: ((AnyUserService) -> Feature.Apple)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                zebra: zebra,
		                apple: apple
		            )
		        }

		        var zebra: ((AnyUserService) -> Feature.Zebra)? { __safeDI_storage.zebra }
		        var apple: ((AnyUserService) -> Feature.Apple)? { __safeDI_storage.apple }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                zebra: ((AnyUserService) -> Feature.Zebra)?,
		                apple: ((AnyUserService) -> Feature.Apple)?
		            ) {
		                self.zebra = zebra
		                self.apple = apple
		            }

		            let zebra: ((AnyUserService) -> Feature.Zebra)?
		            let apple: ((AnyUserService) -> Feature.Apple)?
		        }
		    }

		    /// - Parameter userService: Passed to every type that creates this dependency:
		    ///   `Feature.Zebra.userService` and `Feature.Apple.userService`. The app creates one for each.
		    ///   To give each its own, declare a `mockOnly` fake.
		    static func mock(
		        userService: AnyUserService,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        let zebra = if let safeDIBuilder = safeDIOverrides.zebra { safeDIBuilder(userService) } else { Feature.Zebra(userService: userService) }
		        let apple = if let safeDIBuilder = safeDIOverrides.apple { safeDIBuilder(userService) } else { Feature.Apple(userService: userService) }
		        return Screen(zebra: zebra, apple: apple)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Screen+SafeDIMock.swift"] ?? "")")
	}

	@Test(.mockEndState)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsOneFakeForEachTypeAndTakesNoParameter_whenMockOnlyFakeFulfillsDependencySeveralTypesCreate() async throws {
		// The fake the documentation points at: the parameter goes away, each type that creates the dependency gets its own
		// fake, and each can be overridden at its place in the tree.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				public protocol UserService {}
				public struct AnyUserService: UserService {
				    public init(_ service: some UserService) {}
				}
				@Instantiable(generateMock: true)
				public struct Screen: Instantiable {
				    public init(zebra: Zebra, apple: Apple) { self.zebra = zebra; self.apple = apple }
				    @Instantiated let zebra: Zebra
				    @Instantiated let apple: Apple
				}
				""",
				"""
				@Instantiable
				public struct Zebra: Instantiable {
				    public init(userService: AnyUserService) { self.userService = userService }
				    @Instantiated(fulfilledByType: "DefaultUserService", erasedToConcreteExistential: true) let userService: AnyUserService
				}
				""",
				"""
				@Instantiable
				public struct Apple: Instantiable {
				    public init(userService: AnyUserService) { self.userService = userService }
				    @Instantiated(fulfilledByType: "DefaultUserService", erasedToConcreteExistential: true) let userService: AnyUserService
				}
				""",
				"""
				@Instantiable(fulfillingAdditionalTypes: [AnyUserService.self], mockOnly: true)
				public struct FakeUserService: UserService {
				    public static func mock() -> FakeUserService { FakeUserService() }
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.mockFiles["Screen+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            zebra: Zebra.SafeDIMockConfiguration = .init(),
		            apple: Apple.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                zebra: zebra,
		                apple: apple
		            )
		        }

		        var zebra: Zebra.SafeDIMockConfiguration { __safeDI_storage.zebra }
		        var apple: Apple.SafeDIMockConfiguration { __safeDI_storage.apple }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                zebra: Zebra.SafeDIMockConfiguration,
		                apple: Apple.SafeDIMockConfiguration
		            ) {
		                self.zebra = zebra
		                self.apple = apple
		            }

		            let zebra: Zebra.SafeDIMockConfiguration
		            let apple: Apple.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        func __safeDI_zebra(safeDIOverrides: Zebra.SafeDIMockConfiguration) -> Zebra {
		            let userService = if let safeDIBuilder = safeDIOverrides.userService { safeDIBuilder() } else { AnyUserService(FakeUserService.mock()) }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(userService) } else { Zebra(userService: userService) }
		        }
		        let zebra: Zebra = __safeDI_zebra(safeDIOverrides: safeDIOverrides.zebra)
		        func __safeDI_apple(safeDIOverrides: Apple.SafeDIMockConfiguration) -> Apple {
		            let userService = if let safeDIBuilder = safeDIOverrides.userService { safeDIBuilder() } else { AnyUserService(FakeUserService.mock()) }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(userService) } else { Apple(userService: userService) }
		        }
		        let apple: Apple = __safeDI_apple(safeDIOverrides: safeDIOverrides.apple)
		        return Screen(zebra: zebra, apple: apple)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Screen+SafeDIMock.swift"] ?? "")")
	}

	@Test(.mockEndState)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_pointsOnlyAtFake_whenTypeBeneathCreatingTypeReceivesDependencyMockCannotBuild() async throws {
		// An override of `Apple` would leave `reader` holding the parameter where the app hands it `Apple`'s own, so the
		// documentation does not offer one.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				public struct Engine {
				    public init() {}
				}
				@Instantiable(generateMock: true)
				public struct Screen: Instantiable {
				    public init(zebra: Zebra, apple: Apple) { self.zebra = zebra; self.apple = apple }
				    @Instantiated let zebra: Zebra
				    @Instantiated let apple: Apple
				}
				""",
				"""
				@Instantiable
				public struct Zebra: Instantiable {
				    public init(engine: Engine) { self.engine = engine }
				    @Instantiated let engine: Engine
				}
				""",
				"""
				@Instantiable
				public struct Apple: Instantiable {
				    public init(engine: Engine, reader: Reader) { self.engine = engine; self.reader = reader }
				    @Instantiated let engine: Engine
				    @Instantiated let reader: Reader
				}
				""",
				"""
				@Instantiable
				public struct Reader: Instantiable {
				    public init(engine: Engine) { self.engine = engine }
				    @Received let engine: Engine
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.mockFiles["Screen+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            zebra: ((Engine) -> Zebra)? = nil,
		            apple: Apple.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                zebra: zebra,
		                apple: apple
		            )
		        }

		        var zebra: ((Engine) -> Zebra)? { __safeDI_storage.zebra }
		        var apple: Apple.SafeDIMockConfiguration { __safeDI_storage.apple }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                zebra: ((Engine) -> Zebra)?,
		                apple: Apple.SafeDIMockConfiguration
		            ) {
		                self.zebra = zebra
		                self.apple = apple
		            }

		            let zebra: ((Engine) -> Zebra)?
		            let apple: Apple.SafeDIMockConfiguration
		        }
		    }

		    /// - Parameter engine: Passed to every type that creates this dependency:
		    ///   `Zebra.engine` and `Apple.engine`. The app creates one for each.
		    ///   To give each its own, declare a `mockOnly` fake.
		    static func mock(
		        engine: Engine,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        let zebra = if let safeDIBuilder = safeDIOverrides.zebra { safeDIBuilder(engine) } else { Zebra(engine: engine) }
		        func __safeDI_apple(safeDIOverrides: Apple.SafeDIMockConfiguration) -> Apple {
		            let reader = if let safeDIBuilder = safeDIOverrides.reader { safeDIBuilder(engine) } else { Reader(engine: engine) }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(engine, reader) } else { Apple(engine: engine, reader: reader) }
		        }
		        let apple: Apple = __safeDI_apple(safeDIOverrides: safeDIOverrides.apple)
		        return Screen(zebra: zebra, apple: apple)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Screen+SafeDIMock.swift"] ?? "")")
	}

	@Test(.mockEndState)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_pointsOnlyAtFake_whenCreatingTypeIsBuiltWhereDependencyCycleLeavesNoOverride() async throws {
		// `B.SafeDIMockConfiguration` has no entry for `y`, the dependency that closes the cycle, so nothing in
		// `safeDIOverrides` reaches `A`; the `B` the cycle builds again reads the overrides of the `B` above it.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				public struct Engine {
				    public init() {}
				}
				@Instantiable(generateMock: true)
				public struct Screen: Instantiable {
				    public init(b: Instantiator<B>, kiwi: Kiwi) { self.b = b; self.kiwi = kiwi }
				    @Instantiated let b: Instantiator<B>
				    @Instantiated let kiwi: Kiwi
				}
				""",
				"""
				@Instantiable
				public struct B: Instantiable {
				    public init(y: Instantiator<A>) { self.y = y }
				    @Instantiated let y: Instantiator<A>
				}
				""",
				"""
				@Instantiable
				public struct A: Instantiable {
				    public init(z: Instantiator<B>, engine: Engine) { self.z = z; self.engine = engine }
				    @Instantiated let z: Instantiator<B>
				    @Instantiated let engine: Engine
				}
				""",
				"""
				@Instantiable
				public struct Kiwi: Instantiable {
				    public init(engine: Engine) { self.engine = engine }
				    @Instantiated let engine: Engine
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.mockFiles["Screen+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            b: B.SafeDIMockConfiguration = .init(),
		            kiwi: ((Engine) -> Kiwi)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                b: b,
		                kiwi: kiwi
		            )
		        }

		        var b: B.SafeDIMockConfiguration { __safeDI_storage.b }
		        var kiwi: ((Engine) -> Kiwi)? { __safeDI_storage.kiwi }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                b: B.SafeDIMockConfiguration,
		                kiwi: ((Engine) -> Kiwi)?
		            ) {
		                self.b = b
		                self.kiwi = kiwi
		            }

		            let b: B.SafeDIMockConfiguration
		            let kiwi: ((Engine) -> Kiwi)?
		        }
		    }

		    /// - Parameter engine: Passed to every type that creates this dependency:
		    ///   `A.engine` and `Kiwi.engine`. The app creates one for each.
		    ///   To give each its own, declare a `mockOnly` fake.
		    static func mock(
		        engine: Engine,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        struct __safeDI_Configured<Configuration> {
		            let configuration: Configuration
		        }
		        final class __safeDI_Place {
		            let slot: Int?
		            let isNearestOfType: Bool
		            let configured: Any
		            let above: __safeDI_Place?
		            let jump: __safeDI_Place?
		            let nearestOfTypeAbove: __safeDI_Place?
		            let configuredType: ObjectIdentifier
		            let nearestOfEachTypeAbove: [ObjectIdentifier: __safeDI_Place]
		            let depth: Int
		            let entered0: UInt64
		            init(slot: Int?, isNearestOfType: Bool, configured: Any, above: __safeDI_Place?) {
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
		        struct __safeDI_Entered<Configuration> {
		            let configuration: Configuration
		            var top: __safeDI_Place?
		            func nearest<Handed>(_: Handed.Type) -> Handed? {
		                let type = ObjectIdentifier(__safeDI_Configured<Handed>.self)
		                var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		                if let candidate = place, candidate.configuredType != type {
		                    place = candidate.nearestOfEachTypeAbove[type]
		                }
		                guard let place, let found = place.configured as? __safeDI_Configured<Handed> else { return nil }
		                return found.configuration
		            }
		            func entering<Handed>(_ slot: Int, _ handed: @autoclosure () -> Handed, nearestOfType: Bool = false) -> __safeDI_Entered<Handed> {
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
		            func enteringNearest<Handed>(_ handed: Handed) -> __safeDI_Entered<Handed> {
		                .init(configuration: handed, top: __safeDI_Place(slot: nil, isNearestOfType: true, configured: __safeDI_Configured(configuration: handed), above: top))
		            }
		        }
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_b(__safeDI_entered: __safeDI_Entered<B.SafeDIMockConfiguration>) -> B {
		            let y = Instantiator<A> { __safeDI_y(__safeDI_entered: __safeDI_entered.entering(0, A.SafeDIMockConfiguration())) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(y) } else { B(y: y) }
		        }
		        func __safeDI_y(__safeDI_entered: __safeDI_Entered<A.SafeDIMockConfiguration>) -> A {
		            let z = Instantiator<B> { __safeDI_b(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.z, nearestOfType: true)) }
		            return A(z: z, engine: engine)
		        }
		        let b = Instantiator<B> { __safeDI_b(__safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.b)) }
		        let kiwi = if let safeDIBuilder = safeDIOverrides.kiwi { safeDIBuilder(engine) } else { Kiwi(engine: engine) }
		        return Screen(b: b, kiwi: kiwi)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Screen+SafeDIMock.swift"] ?? "")")
	}

	@Test(.mockEndState)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsEachCreatingTypesFakeToTypesBeneathIt_whenMockOnlyFakeFulfillsDependencyMockedTypeAlsoCreates() async throws {
		// The route the documentation offers holds where an override does not: the mocked type's own fake can be replaced,
		// and `reader` is handed the fake of the `Apple` it is built inside, as the app hands it `Apple`'s own.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				public protocol UserService {}
				public struct AnyUserService: UserService {
				    public init(_ service: some UserService) {}
				}
				@Instantiable(generateMock: true)
				public struct Screen: Instantiable {
				    public init(userService: AnyUserService, zebra: Zebra, apple: Apple) { self.userService = userService; self.zebra = zebra; self.apple = apple }
				    @Instantiated(fulfilledByType: "DefaultUserService", erasedToConcreteExistential: true) let userService: AnyUserService
				    @Instantiated let zebra: Zebra
				    @Instantiated let apple: Apple
				}
				""",
				"""
				@Instantiable
				public struct Zebra: Instantiable {
				    public init(userService: AnyUserService) { self.userService = userService }
				    @Instantiated(fulfilledByType: "DefaultUserService", erasedToConcreteExistential: true) let userService: AnyUserService
				}
				""",
				"""
				@Instantiable
				public struct Apple: Instantiable {
				    public init(userService: AnyUserService, reader: Reader) { self.userService = userService; self.reader = reader }
				    @Instantiated(fulfilledByType: "DefaultUserService", erasedToConcreteExistential: true) let userService: AnyUserService
				    @Instantiated let reader: Reader
				}
				""",
				"""
				@Instantiable
				public struct Reader: Instantiable {
				    public init(userService: AnyUserService) { self.userService = userService }
				    @Received let userService: AnyUserService
				}
				""",
				"""
				@Instantiable(fulfillingAdditionalTypes: [AnyUserService.self], mockOnly: true)
				public struct FakeUserService: UserService {
				    public static func mock() -> FakeUserService { FakeUserService() }
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.mockFiles["Screen+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            userService: (() -> AnyUserService)? = nil,
		            zebra: Zebra.SafeDIMockConfiguration = .init(),
		            apple: Apple.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                userService: userService,
		                zebra: zebra,
		                apple: apple
		            )
		        }

		        var userService: (() -> AnyUserService)? { __safeDI_storage.userService }
		        var zebra: Zebra.SafeDIMockConfiguration { __safeDI_storage.zebra }
		        var apple: Apple.SafeDIMockConfiguration { __safeDI_storage.apple }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                userService: (() -> AnyUserService)?,
		                zebra: Zebra.SafeDIMockConfiguration,
		                apple: Apple.SafeDIMockConfiguration
		            ) {
		                self.userService = userService
		                self.zebra = zebra
		                self.apple = apple
		            }

		            let userService: (() -> AnyUserService)?
		            let zebra: Zebra.SafeDIMockConfiguration
		            let apple: Apple.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        let userService = if let safeDIBuilder = safeDIOverrides.userService { safeDIBuilder() } else { AnyUserService(FakeUserService.mock()) }
		        func __safeDI_zebra(safeDIOverrides: Zebra.SafeDIMockConfiguration) -> Zebra {
		            let userService = if let safeDIBuilder = safeDIOverrides.userService { safeDIBuilder() } else { AnyUserService(FakeUserService.mock()) }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(userService) } else { Zebra(userService: userService) }
		        }
		        let zebra: Zebra = __safeDI_zebra(safeDIOverrides: safeDIOverrides.zebra)
		        func __safeDI_apple(safeDIOverrides: Apple.SafeDIMockConfiguration) -> Apple {
		            let userService = if let safeDIBuilder = safeDIOverrides.userService { safeDIBuilder() } else { AnyUserService(FakeUserService.mock()) }
		            let reader = if let safeDIBuilder = safeDIOverrides.reader { safeDIBuilder(userService) } else { Reader(userService: userService) }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(userService, reader) } else { Apple(userService: userService, reader: reader) }
		        }
		        let apple: Apple = __safeDI_apple(safeDIOverrides: safeDIOverrides.apple)
		        return Screen(userService: userService, zebra: zebra, apple: apple)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Screen+SafeDIMock.swift"] ?? "")")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func publicMock_documentsParameterOnEachTier_whenSeveralTypesCreateDependencyMockCannotBuild() async throws {
		// A public mock takes a builder for each site of a type nothing fulfills, which shares nothing; a dependency of a
		// type only hand-written code could build, such as an array, is still one value. A public mock declares a `mock()`
		// for each access level its parameters need, and a caller reads the one it can see.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				struct Token {}

				@Instantiable(generateMock: .public)
				public struct Screen: Instantiable {
				    init(zebra: Zebra, apple: Apple, token: Token?) { self.zebra = zebra; self.apple = apple; self.token = token }
				    @Instantiated let zebra: Zebra
				    @Instantiated let apple: Apple
				    @Received(onlyIfAvailable: true) let token: Token?
				}
				""",
				"""
				@Instantiable
				public struct Zebra: Instantiable {
				    public init(tags: [String]) { self.tags = tags }
				    @Instantiated let tags: [String]
				}
				""",
				"""
				@Instantiable
				public struct Apple: Instantiable {
				    public init(tags: [String]) { self.tags = tags }
				    @Instantiated let tags: [String]
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.mockFiles["Screen+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    nonisolated public struct SafeDIOverrides {
		        public init(
		            zebra: (([String]) -> Zebra)? = nil,
		            apple: (([String]) -> Apple)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                zebra: zebra,
		                apple: apple
		            )
		        }

		        public var zebra: (([String]) -> Zebra)? { __safeDI_storage.zebra }
		        public var apple: (([String]) -> Apple)? { __safeDI_storage.apple }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                zebra: (([String]) -> Zebra)?,
		                apple: (([String]) -> Apple)?
		            ) {
		                self.zebra = zebra
		                self.apple = apple
		            }

		            let zebra: (([String]) -> Zebra)?
		            let apple: (([String]) -> Apple)?
		        }
		    }

		    /// - Parameter tags: Passed to every type that creates this dependency:
		    ///   `Zebra.tags` and `Apple.tags`. The app creates one for each.
		    ///   To give each its own, declare a `mockOnly` fake.
		    public static func mock(
		        tags: [String],
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        Screen.__safeDI_mock(tags: tags, safeDIOverrides: safeDIOverrides)
		    }

		    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
		    public static func __safeDI_mock(
		        tags: [String],
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        Screen.__safeDI_mock(tags: tags, token: nil, safeDIOverrides: safeDIOverrides)
		    }

		    /// - Parameter tags: Passed to every type that creates this dependency:
		    ///   `Zebra.tags` and `Apple.tags`. The app creates one for each.
		    ///   To give each its own, declare a `mockOnly` fake.
		    static func mock(
		        tags: [String],
		        token: Token? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        Screen.__safeDI_mock(tags: tags, token: token, safeDIOverrides: safeDIOverrides)
		    }

		    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
		    static func __safeDI_mock(
		        tags: [String],
		        token: Token? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        let zebra = if let safeDIBuilder = safeDIOverrides.zebra { safeDIBuilder(tags) } else { Zebra(tags: tags) }
		        let apple = if let safeDIBuilder = safeDIOverrides.apple { safeDIBuilder(tags) } else { Apple(tags: tags) }
		        return Screen(zebra: zebra, apple: apple, token: token)
		    }
		}

		extension Screen {
		    public enum __safeDI_Screen_mock_045FF2CD9665F376 {}
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Screen+SafeDIMock.swift"] ?? "")")
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
