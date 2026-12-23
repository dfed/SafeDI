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

/// A builder in a mock's overrides that replaces how a type is built is typed with those of the type's `mockAttributes` that
/// its construction spells too, so a closure a caller writes for it, such as a preview's `.init({ .mock() })`, is isolated
/// as that construction is, also where the configuration takes the `Sendable` form because an actor's mock builds the type
/// for its initializer. A construction that spells no isolation, such as a `nonisolated` initializer a `SendableInstantiator`
/// calls inside a `@Sendable` function, keeps a builder without attributes, which that function can call.
struct SafeDIToolMockBuilderIsolationTests: ~Copyable {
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
	mutating func mock_typesBuilderWithMockAttributes_whenActorMockMakesConfigurationSendable() async throws {
		// `ProfileStore`'s mock builds `PhotoLoader` for the actor's initializer, which makes `PhotoLoader`'s configuration
		// take the `Sendable` form in every mock of the module. `GalleryScreen`'s preview overrides its `PhotoLoader` with
		// the main-actor hand-written mock, which compiles only where the builder is isolated to the main actor: both mocks
		// that build `PhotoLoader` spell `PhotoLoader`'s `mockAttributes`, so its builder does too.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable
				public final class Thumbnails: Instantiable, Sendable {
				    public init() {}
				}
				""",
				"""
				@Instantiable(mockAttributes: "@MainActor")
				public final class PhotoLoader: Instantiable, Sendable {
				    public init(thumbnails: Thumbnails) {
				        self.thumbnails = thumbnails
				    }

				    @MainActor public static func mock(thumbnails: Thumbnails) -> PhotoLoader {
				        PhotoLoader(thumbnails: thumbnails)
				    }

				    @Instantiated let thumbnails: Thumbnails
				}
				""",
				"""
				@Instantiable(mockAttributes: "@MainActor", generateMock: true)
				public actor ProfileStore: Instantiable {
				    @MainActor public init(photoLoader: PhotoLoader) {
				        self.photoLoader = photoLoader
				    }

				    @Instantiated let photoLoader: PhotoLoader
				}
				""",
				"""
				@MainActor
				@Instantiable(mockAttributes: "@MainActor", generateMock: true)
				public final class GalleryScreen: Instantiable {
				    public init(photoLoader: PhotoLoader) {
				        self.photoLoader = photoLoader
				    }

				    @Instantiated let photoLoader: PhotoLoader
				}
				""",
				"""
				#if DEBUG
				@MainActor
				func galleryPreview() -> GalleryScreen {
				    GalleryScreen.mock(safeDIOverrides: .init(photoLoader: .init({ thumbnails in .mock(thumbnails: thumbnails) })))
				}
				#endif
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.generatedFiles == [
			"GalleryScreen+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension GalleryScreen {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            photoLoader: PhotoLoader.SafeDIMockConfiguration = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                photoLoader: photoLoader
			            )
			        }

			        var photoLoader: PhotoLoader.SafeDIMockConfiguration { __safeDI_storage.photoLoader }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage: Sendable {
			            init(
			                photoLoader: PhotoLoader.SafeDIMockConfiguration
			            ) {
			                self.photoLoader = photoLoader
			            }

			            let photoLoader: PhotoLoader.SafeDIMockConfiguration
			        }
			    }

			    @MainActor static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> GalleryScreen {
			        func __safeDI_photoLoader(safeDIOverrides: PhotoLoader.SafeDIMockConfiguration) -> PhotoLoader {
			            let thumbnails = if let safeDIBuilder = safeDIOverrides.thumbnails { safeDIBuilder() } else { Thumbnails() }
			            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(thumbnails) } else { PhotoLoader.mock(thumbnails: thumbnails) }
			        }
			        let photoLoader: PhotoLoader = __safeDI_photoLoader(safeDIOverrides: safeDIOverrides.photoLoader)
			        return GalleryScreen(photoLoader: photoLoader)
			    }
			}
			#endif
			""",
			"ProfileStore+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension ProfileStore {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            photoLoader: PhotoLoader.SafeDIMockConfiguration = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                photoLoader: photoLoader
			            )
			        }

			        var photoLoader: PhotoLoader.SafeDIMockConfiguration { __safeDI_storage.photoLoader }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage: Sendable {
			            init(
			                photoLoader: PhotoLoader.SafeDIMockConfiguration
			            ) {
			                self.photoLoader = photoLoader
			            }

			            let photoLoader: PhotoLoader.SafeDIMockConfiguration
			        }
			    }

			    @MainActor static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> ProfileStore {
			        func __safeDI_photoLoader(safeDIOverrides: PhotoLoader.SafeDIMockConfiguration) -> PhotoLoader {
			            let thumbnails = if let safeDIBuilder = safeDIOverrides.thumbnails { safeDIBuilder() } else { Thumbnails() }
			            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(thumbnails) } else { PhotoLoader.mock(thumbnails: thumbnails) }
			        }
			        let photoLoader: PhotoLoader = __safeDI_photoLoader(safeDIOverrides: safeDIOverrides.photoLoader)
			        return ProfileStore(photoLoader: photoLoader)
			    }
			}
			#endif
			""",
			"SafeDIMockConfiguration.swift": generatedFileHeader + """
			#if DEBUG
			extension PhotoLoader {
			    /// Configuration for how this type is constructed within a mock tree.
			    nonisolated struct SafeDIMockConfiguration: Sendable {
			        init(
			            thumbnails: (@Sendable () -> Thumbnails)? = nil,
			            _ safeDIBuilder: (@Sendable @MainActor (Thumbnails) -> PhotoLoader)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                thumbnails: thumbnails,
			                safeDIBuilder: safeDIBuilder
			            )
			        }

			        var thumbnails: (@Sendable () -> Thumbnails)? { __safeDI_storage.thumbnails }
			        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
			        var safeDIBuilder: (@Sendable @MainActor (Thumbnails) -> PhotoLoader)? { __safeDI_storage.safeDIBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage: Sendable {
			            init(
			                thumbnails: (@Sendable () -> Thumbnails)?,
			                safeDIBuilder: (@Sendable @MainActor (Thumbnails) -> PhotoLoader)?
			            ) {
			                self.thumbnails = thumbnails
			                self.safeDIBuilder = safeDIBuilder
			            }

			            let thumbnails: (@Sendable () -> Thumbnails)?
			            let safeDIBuilder: (@Sendable @MainActor (Thumbnails) -> PhotoLoader)?
			        }
			    }
			}
			#endif

			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_typesBuilderWithClosureAttributesOfMockAttributes_whenMainActorTypeIsBuiltForActorMock() async throws {
		// A real adopter's shape: `Loader` is a main-actor class whose `mockAttributes` spell the main actor, and an actor's
		// main-actor mock builds it, which makes the override of `Loader` `@Sendable`. The preview's closure touches
		// main-actor state and calls `Loader`'s main-actor initializer, which compiles only where the builder is isolated
		// to the main actor. `@available(…)`, which a closure type cannot take, stays on the declarations.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				public final class Shelf: Sendable {
				    public init() {}
				}

				@MainActor
				public final class Painter {
				    public init() {}
				    public func paint() -> Int { 1 }
				}
				""",
				"""
				@MainActor
				@Instantiable(mockAttributes: "@MainActor @available(macOS 10.15, *)")
				public final class Loader: Instantiable {
				    public init(shelf: Shelf) {
				        self.shelf = shelf
				    }

				    @Received let shelf: Shelf
				}
				""",
				"""
				@Instantiable(mockAttributes: "@MainActor", generateMock: true)
				public actor Library: Instantiable {
				    @MainActor public init(loader: Loader, shelf: Shelf) {
				        self.loader = loader
				        self.shelf = shelf
				    }

				    @Instantiated let loader: Loader
				    @Received let shelf: Shelf
				}
				""",
				"""
				#if DEBUG
				@MainActor
				func libraryPreview() -> Library {
				    let painter = Painter()
				    return Library.mock(shelf: Shelf(), safeDIOverrides: .init(loader: { shelf in
				        _ = painter.paint()
				        return Loader(shelf: shelf)
				    }))
				}
				#endif
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.generatedFiles == [
			"Library+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension Library {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            loader: (@Sendable @MainActor (Shelf) -> Loader)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                loader: loader
			            )
			        }

			        var loader: (@Sendable @MainActor (Shelf) -> Loader)? { __safeDI_storage.loader }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage: Sendable {
			            init(
			                loader: (@Sendable @MainActor (Shelf) -> Loader)?
			            ) {
			                self.loader = loader
			            }

			            let loader: (@Sendable @MainActor (Shelf) -> Loader)?
			        }
			    }

			    @MainActor static func mock(
			        shelf: Shelf,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Library {
			        let loader = if let safeDIBuilder = safeDIOverrides.loader { safeDIBuilder(shelf) } else { Loader(shelf: shelf) }
			        return Library(loader: loader, shelf: shelf)
			    }
			}
			#endif
			""",
			"SafeDIMockConfiguration.swift": generatedFileHeader,
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_typesBuilderWithMockAttributesTheConstructionSpells_whenCallerIsIsolatedOnlyBySuperclass() async throws {
		// A real adopter's shape: `ProfileScreen`'s mock is main-actor only through its superclass and spells no
		// `mockAttributes`, so not every mock that builds `Loader` spells `@MainActor`, while an actor's main-actor mock
		// makes the override of `Loader` `@Sendable`. `Loader`'s initializer and hand-written mock both spell the main
		// actor, so every place that calls the builder already calls a main-actor construction, and the builder takes the
		// main actor too: the preview's closure, which touches main-actor state, compiles.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				public final class Shelf: Sendable {
				    public init() {}
				}

				@MainActor
				public final class Painter {
				    public init() {}
				    public func paint() -> Int { 1 }
				}

				@MainActor
				open class ScreenBase {
				    public init() {}
				}
				""",
				"""
				@MainActor
				@Instantiable(mockAttributes: "@MainActor")
				public final class Loader: Instantiable {
				    @MainActor public init(shelf: Shelf) {
				        self.shelf = shelf
				    }

				    @MainActor public static func mock(shelf: Shelf) -> Loader {
				        Loader(shelf: shelf)
				    }

				    @Received let shelf: Shelf
				}
				""",
				"""
				@Instantiable(mockAttributes: "@MainActor", generateMock: true)
				public actor Library: Instantiable {
				    @MainActor public init(loader: Loader, shelf: Shelf) {
				        self.loader = loader
				        self.shelf = shelf
				    }

				    @Instantiated let loader: Loader
				    @Received let shelf: Shelf
				}
				""",
				"""
				@Instantiable(generateMock: true)
				public final class ProfileScreen: ScreenBase, Instantiable {
				    public init(loader: Loader, shelf: Shelf) {
				        self.loader = loader
				        self.shelf = shelf
				        super.init()
				    }

				    @Instantiated let loader: Loader
				    @Received let shelf: Shelf
				}
				""",
				"""
				#if DEBUG
				@MainActor
				func profilePreview() -> (Library, ProfileScreen) {
				    let painter = Painter()
				    let library = Library.mock(shelf: Shelf(), safeDIOverrides: .init(loader: { shelf in
				        _ = painter.paint()
				        return .mock(shelf: shelf)
				    }))
				    let profileScreen = ProfileScreen.mock(shelf: Shelf(), safeDIOverrides: .init(loader: { shelf in
				        _ = painter.paint()
				        return .mock(shelf: shelf)
				    }))
				    return (library, profileScreen)
				}
				#endif
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.generatedFiles == [
			"Library+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension Library {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            loader: (@Sendable @MainActor (Shelf) -> Loader)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                loader: loader
			            )
			        }

			        var loader: (@Sendable @MainActor (Shelf) -> Loader)? { __safeDI_storage.loader }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage: Sendable {
			            init(
			                loader: (@Sendable @MainActor (Shelf) -> Loader)?
			            ) {
			                self.loader = loader
			            }

			            let loader: (@Sendable @MainActor (Shelf) -> Loader)?
			        }
			    }

			    @MainActor static func mock(
			        shelf: Shelf,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Library {
			        let loader = if let safeDIBuilder = safeDIOverrides.loader { safeDIBuilder(shelf) } else { Loader.mock(shelf: shelf) }
			        return Library(loader: loader, shelf: shelf)
			    }
			}
			#endif
			""",
			"ProfileScreen+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension ProfileScreen {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            loader: (@MainActor (Shelf) -> Loader)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                loader: loader
			            )
			        }

			        var loader: (@MainActor (Shelf) -> Loader)? { __safeDI_storage.loader }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                loader: (@MainActor (Shelf) -> Loader)?
			            ) {
			                self.loader = loader
			            }

			            let loader: (@MainActor (Shelf) -> Loader)?
			        }
			    }

			    static func mock(
			        shelf: Shelf,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> ProfileScreen {
			        let loader = if let safeDIBuilder = safeDIOverrides.loader { safeDIBuilder(shelf) } else { Loader.mock(shelf: shelf) }
			        return ProfileScreen(loader: loader, shelf: shelf)
			    }
			}
			#endif
			""",
			"SafeDIMockConfiguration.swift": generatedFileHeader,
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_keepsBuilderWithoutMockAttributes_whenSendableInstantiatorBuildsTypeWithNonisolatedInitializer() async throws {
		// `PhotoLoader` spells `mockAttributes: "@MainActor"`, but its initializer spells no isolation, so `Gallery`'s
		// `SendableInstantiator` may build it in a `@Sendable` function, which calls its builder there: a builder isolated
		// to the main actor could not be called, so it takes none of the attributes.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable
				public final class Thumbnails: Instantiable, Sendable {
				    public init() {}
				}
				""",
				"""
				@Instantiable(mockAttributes: "@MainActor", generateMock: true)
				public final class PhotoLoader: Instantiable, Sendable {
				    public init(thumbnails: Thumbnails) {
				        self.thumbnails = thumbnails
				    }

				    @Instantiated let thumbnails: Thumbnails
				}
				""",
				"""
				@Instantiable(generateMock: true)
				public final class Gallery: Instantiable, Sendable {
				    public init(photoLoaderBuilder: SendableInstantiator<PhotoLoader>) {
				        self.photoLoaderBuilder = photoLoaderBuilder
				    }

				    @Instantiated let photoLoaderBuilder: SendableInstantiator<PhotoLoader>
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.generatedFiles == [
			"Gallery+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension Gallery {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            photoLoaderBuilder: PhotoLoader.SafeDIMockConfiguration = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                photoLoaderBuilder: photoLoaderBuilder
			            )
			        }

			        var photoLoaderBuilder: PhotoLoader.SafeDIMockConfiguration { __safeDI_storage.photoLoaderBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage: Sendable {
			            init(
			                photoLoaderBuilder: PhotoLoader.SafeDIMockConfiguration
			            ) {
			                self.photoLoaderBuilder = photoLoaderBuilder
			            }

			            let photoLoaderBuilder: PhotoLoader.SafeDIMockConfiguration
			        }
			    }

			    static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Gallery {
			        @Sendable nonisolated func __safeDI_photoLoaderBuilder(safeDIOverrides: PhotoLoader.SafeDIMockConfiguration) -> PhotoLoader {
			            let thumbnails = if let safeDIBuilder = safeDIOverrides.thumbnails { safeDIBuilder() } else { Thumbnails() }
			            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(thumbnails) } else { PhotoLoader(thumbnails: thumbnails) }
			        }
			        let __safeDI_photoLoaderBuilder__overrides = safeDIOverrides.photoLoaderBuilder
			        let photoLoaderBuilder = SendableInstantiator<PhotoLoader> {
			            __safeDI_photoLoaderBuilder(safeDIOverrides: __safeDI_photoLoaderBuilder__overrides)
			        }
			        return Gallery(photoLoaderBuilder: photoLoaderBuilder)
			    }
			}
			#endif
			""",
			"PhotoLoader+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension PhotoLoader {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            thumbnails: (() -> Thumbnails)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                thumbnails: thumbnails
			            )
			        }

			        var thumbnails: (() -> Thumbnails)? { __safeDI_storage.thumbnails }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                thumbnails: (() -> Thumbnails)?
			            ) {
			                self.thumbnails = thumbnails
			            }

			            let thumbnails: (() -> Thumbnails)?
			        }
			    }

			    @MainActor static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> PhotoLoader {
			        let thumbnails = if let safeDIBuilder = safeDIOverrides.thumbnails { safeDIBuilder() } else { Thumbnails() }
			        return PhotoLoader(thumbnails: thumbnails)
			    }
			}
			#endif

			#if DEBUG
			extension PhotoLoader {
			    /// Configuration for how this type is constructed within a mock tree.
			    nonisolated struct SafeDIMockConfiguration: Sendable {
			        init(
			            thumbnails: (@Sendable () -> Thumbnails)? = nil,
			            _ safeDIBuilder: (@Sendable (Thumbnails) -> PhotoLoader)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                thumbnails: thumbnails,
			                safeDIBuilder: safeDIBuilder
			            )
			        }

			        var thumbnails: (@Sendable () -> Thumbnails)? { __safeDI_storage.thumbnails }
			        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
			        var safeDIBuilder: (@Sendable (Thumbnails) -> PhotoLoader)? { __safeDI_storage.safeDIBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage: Sendable {
			            init(
			                thumbnails: (@Sendable () -> Thumbnails)?,
			                safeDIBuilder: (@Sendable (Thumbnails) -> PhotoLoader)?
			            ) {
			                self.thumbnails = thumbnails
			                self.safeDIBuilder = safeDIBuilder
			            }

			            let thumbnails: (@Sendable () -> Thumbnails)?
			            let safeDIBuilder: (@Sendable (Thumbnails) -> PhotoLoader)?
			        }
			    }
			}
			#endif
			""",
			"SafeDIMockConfiguration.swift": generatedFileHeader,
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_typesBuilderWithMockAttributes_whenSendableInstantiatorBuildsTypeWithMainActorHandWrittenMock() async throws {
		// `SendableInstantiator` requires every construction in its subtree, a hand-written mock's included, to be callable
		// outside any actor, which `PhotoLoader`'s main-actor hand-written mock is not: the generated `@Sendable` function
		// that calls it does not compile, in every release, so this test checks the generated code without compiling it.
		// The builder is typed with the main actor, as the hand-written mock it replaces is, so the configuration is
		// isolated as the construction is; the shape is one `SendableInstantiator` does not support.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable
				public final class Thumbnails: Instantiable, Sendable {
				    public init() {}
				}
				""",
				"""
				@Instantiable(mockAttributes: "@MainActor")
				public final class PhotoLoader: Instantiable, Sendable {
				    public init(thumbnails: Thumbnails) {
				        self.thumbnails = thumbnails
				    }

				    @MainActor public static func mock(thumbnails: Thumbnails) -> PhotoLoader {
				        PhotoLoader(thumbnails: thumbnails)
				    }

				    @Instantiated let thumbnails: Thumbnails
				}
				""",
				"""
				@Instantiable(mockAttributes: "@MainActor", generateMock: true)
				public final class Gallery: Instantiable, Sendable {
				    public init(photoLoaderBuilder: SendableInstantiator<PhotoLoader>) {
				        self.photoLoaderBuilder = photoLoaderBuilder
				    }

				    @Instantiated let photoLoaderBuilder: SendableInstantiator<PhotoLoader>
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
			skipCompileVerification: true,
		)

		#expect(output.generatedFiles == [
			"Gallery+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension Gallery {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            photoLoaderBuilder: PhotoLoader.SafeDIMockConfiguration = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                photoLoaderBuilder: photoLoaderBuilder
			            )
			        }

			        var photoLoaderBuilder: PhotoLoader.SafeDIMockConfiguration { __safeDI_storage.photoLoaderBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage: Sendable {
			            init(
			                photoLoaderBuilder: PhotoLoader.SafeDIMockConfiguration
			            ) {
			                self.photoLoaderBuilder = photoLoaderBuilder
			            }

			            let photoLoaderBuilder: PhotoLoader.SafeDIMockConfiguration
			        }
			    }

			    @MainActor static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Gallery {
			        @Sendable nonisolated func __safeDI_photoLoaderBuilder(safeDIOverrides: PhotoLoader.SafeDIMockConfiguration) -> PhotoLoader {
			            let thumbnails = if let safeDIBuilder = safeDIOverrides.thumbnails { safeDIBuilder() } else { Thumbnails() }
			            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(thumbnails) } else { PhotoLoader.mock(thumbnails: thumbnails) }
			        }
			        let __safeDI_photoLoaderBuilder__overrides = safeDIOverrides.photoLoaderBuilder
			        let photoLoaderBuilder = SendableInstantiator<PhotoLoader> {
			            __safeDI_photoLoaderBuilder(safeDIOverrides: __safeDI_photoLoaderBuilder__overrides)
			        }
			        return Gallery(photoLoaderBuilder: photoLoaderBuilder)
			    }
			}
			#endif
			""",
			"SafeDIMockConfiguration.swift": generatedFileHeader + """
			#if DEBUG
			extension PhotoLoader {
			    /// Configuration for how this type is constructed within a mock tree.
			    nonisolated struct SafeDIMockConfiguration: Sendable {
			        init(
			            thumbnails: (@Sendable () -> Thumbnails)? = nil,
			            _ safeDIBuilder: (@Sendable (Thumbnails) -> PhotoLoader)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                thumbnails: thumbnails,
			                safeDIBuilder: safeDIBuilder
			            )
			        }

			        var thumbnails: (@Sendable () -> Thumbnails)? { __safeDI_storage.thumbnails }
			        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
			        var safeDIBuilder: (@Sendable (Thumbnails) -> PhotoLoader)? { __safeDI_storage.safeDIBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage: Sendable {
			            init(
			                thumbnails: (@Sendable () -> Thumbnails)?,
			                safeDIBuilder: (@Sendable (Thumbnails) -> PhotoLoader)?
			            ) {
			                self.thumbnails = thumbnails
			                self.safeDIBuilder = safeDIBuilder
			            }

			            let thumbnails: (@Sendable () -> Thumbnails)?
			            let safeDIBuilder: (@Sendable (Thumbnails) -> PhotoLoader)?
			        }
			    }
			}
			#endif

			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_keepsBuilderWithoutMockAttributes_whenMockOfTypeWithoutAttributesBuildsTypeItReceives() async throws {
		// `Leaf` spells `mockAttributes: "@MainActor"`, and its initializer spells no isolation. `Host`'s mock spells no
		// attributes and builds the `Leaf` it receives, which nothing provides, from its own nonisolated `mock()`: a
		// builder isolated to the main actor could not be called there, so it takes none of the attributes.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(mockAttributes: "@MainActor", generateMock: true)
				public final class Leaf: Instantiable {
				    public init() {}
				}
				""",
				"""
				@Instantiable(generateMock: true)
				public final class Host: Instantiable {
				    public init(leaf: Leaf) {
				        self.leaf = leaf
				    }

				    @Received let leaf: Leaf
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)
		#expect(output.generatedFiles == [
			"Host+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension Host {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            leaf: (() -> Leaf)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                leaf: leaf
			            )
			        }

			        var leaf: (() -> Leaf)? { __safeDI_storage.leaf }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                leaf: (() -> Leaf)?
			            ) {
			                self.leaf = leaf
			            }

			            let leaf: (() -> Leaf)?
			        }
			    }

			    static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Host {
			        let leaf = if let safeDIBuilder = safeDIOverrides.leaf { safeDIBuilder() } else { Leaf() }
			        return Host(leaf: leaf)
			    }
			}
			#endif
			""",
			"Leaf+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension Leaf {
			    @MainActor static func mock() -> Leaf {
			        Leaf()
			    }
			}
			#endif
			""",
			"SafeDIMockConfiguration.swift": generatedFileHeader,
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_keepsBuilderWithoutMockAttributes_whenMockOfTypeWithoutAttributesBuildsTypeItReceivesUnderAnotherName() async throws {
		// `Host` receives `Leaf` under another name, which its mock builds as `leaf` where nothing provides it, as it does an
		// unrenamed receive: the builder takes none of `Leaf`'s attributes.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(mockAttributes: "@MainActor", generateMock: true)
				public final class Leaf: Instantiable {
				    public init() {}
				}
				""",
				"""
				@Instantiable(generateMock: true)
				public final class Host: Instantiable {
				    public init(renamed: Leaf) {
				        self.renamed = renamed
				    }

				    @Received(fulfilledByDependencyNamed: "leaf", ofType: Leaf.self) let renamed: Leaf
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)
		#expect(output.generatedFiles == [
			"Host+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension Host {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            leaf: (() -> Leaf)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                leaf: leaf
			            )
			        }

			        var leaf: (() -> Leaf)? { __safeDI_storage.leaf }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                leaf: (() -> Leaf)?
			            ) {
			                self.leaf = leaf
			            }

			            let leaf: (() -> Leaf)?
			        }
			    }

			    static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Host {
			        let leaf = if let safeDIBuilder = safeDIOverrides.leaf { safeDIBuilder() } else { Leaf() }
			        let renamed: Leaf = leaf // Declared as Host.renamed
			        return Host(renamed: renamed)
			    }
			}
			#endif
			""",
			"Leaf+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension Leaf {
			    @MainActor static func mock() -> Leaf {
			        Leaf()
			    }
			}
			#endif
			""",
			"SafeDIMockConfiguration.swift": generatedFileHeader,
		])
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
