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

/// A loop of builders whose home is the mock root, built again beneath a level of another type whose function takes
/// its own `safeDIOverrides` parameter: the field of the loop's overrides that only `mock()`'s own overrides hold is read
/// through the name `mock()` binds them under first (`ReservedName.mockOwnOverridesName`), which no parameter hides.
/// Each mock compiles, as 2.4.5's does.
struct SafeDIToolMockLoopOwnOverridesApartTests: ~Copyable {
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

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_readsMockOwnOverridesApart_whenLevelOfAnotherTypeTakesItsOwnOverrides() async throws {
		// `Folder`'s function takes `safeDIOverrides: Folder.SafeDIMockConfiguration` and builds `noteBuilder`, a member of
		// the root's loop, whose `editorBuilder` field only `mock()`'s own overrides hold.
		let output = try await executeSafeDIToolTest(swiftFileContent: Self.fixture(noteAttributes: "", noteTakesStamp: false), buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.mockFiles["Root+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            noteBuilder: Note.SafeDIMockConfiguration = .init(),
		            editorBuilder: Editor.SafeDIMockConfiguration = .init(),
		            folder: Folder.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                noteBuilder: noteBuilder,
		                editorBuilder: editorBuilder,
		                folder: folder
		            )
		        }

		        var noteBuilder: Note.SafeDIMockConfiguration { __safeDI_storage.noteBuilder }
		        var editorBuilder: Editor.SafeDIMockConfiguration { __safeDI_storage.editorBuilder }
		        var folder: Folder.SafeDIMockConfiguration { __safeDI_storage.folder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                noteBuilder: Note.SafeDIMockConfiguration,
		                editorBuilder: Editor.SafeDIMockConfiguration,
		                folder: Folder.SafeDIMockConfiguration
		            ) {
		                self.noteBuilder = noteBuilder
		                self.editorBuilder = editorBuilder
		                self.folder = folder
		            }

		            let noteBuilder: Note.SafeDIMockConfiguration
		            let editorBuilder: Editor.SafeDIMockConfiguration
		            let folder: Folder.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let __safeDI_safeDIOverrides = safeDIOverrides
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_noteBuilder(__safeDI_entered: __safeDI_Entered<Note.SafeDIMockConfiguration>, __safeDI_Root_loopConfiguration: SafeDIOverrides) -> Note {
		            let editorBuilder = Instantiator<Editor> {
		                __safeDI_editorBuilder(safeDIOverrides: __safeDI_Root_loopConfiguration.editorBuilder, __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration)
		            }
		            let noteBuilder = Instantiator<Note> { __safeDI_noteBuilder(__safeDI_entered: __safeDI_entered.entering(0, Note.SafeDIMockConfiguration()), __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(noteBuilder, editorBuilder) } else { Note(noteBuilder: noteBuilder, editorBuilder: editorBuilder) }
		        }
		        func __safeDI_editorBuilder(safeDIOverrides: Editor.SafeDIMockConfiguration, __safeDI_Root_loopConfiguration: SafeDIOverrides) -> Editor {
		            let noteBuilder = Instantiator<Note> { __safeDI_noteBuilder(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_Root_loopConfiguration.noteBuilder), __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration) }
		            let spellChecker = if let safeDIBuilder = safeDIOverrides.spellChecker { safeDIBuilder() } else { SpellChecker() }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(noteBuilder, spellChecker) } else { Editor(noteBuilder: noteBuilder, spellChecker: spellChecker) }
		        }
		        let noteBuilder = Instantiator<Note> { __safeDI_noteBuilder(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.noteBuilder), __safeDI_Root_loopConfiguration: .init(noteBuilder: safeDIOverrides.noteBuilder, editorBuilder: __safeDI_safeDIOverrides.editorBuilder)) }
		        let editorBuilder = Instantiator<Editor> {
		            __safeDI_editorBuilder(safeDIOverrides: safeDIOverrides.editorBuilder, __safeDI_Root_loopConfiguration: safeDIOverrides)
		        }
		        func __safeDI_noteBuilder_(__safeDI_entered: __safeDI_Entered<Note.SafeDIMockConfiguration>, __safeDI_Root_loopConfiguration: SafeDIOverrides) -> Note {
		            let noteBuilder = Instantiator<Note> { __safeDI_noteBuilder_(__safeDI_entered: __safeDI_entered.entering(0, Note.SafeDIMockConfiguration()), __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(noteBuilder, editorBuilder) } else { Note(noteBuilder: noteBuilder, editorBuilder: editorBuilder) }
		        }
		        func __safeDI_folder(safeDIOverrides: Folder.SafeDIMockConfiguration) -> Folder {
		            let noteBuilder = Instantiator<Note> { __safeDI_noteBuilder_(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.noteBuilder), __safeDI_Root_loopConfiguration: .init(noteBuilder: safeDIOverrides.noteBuilder, editorBuilder: __safeDI_safeDIOverrides.editorBuilder)) }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(noteBuilder) } else { Folder(noteBuilder: noteBuilder) }
		        }
		        let folder: Folder = __safeDI_folder(safeDIOverrides: safeDIOverrides.folder)
		        return Root(noteBuilder: noteBuilder, editorBuilder: editorBuilder, folder: folder)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Root+SafeDIMock.swift"] ?? "")")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_readsMockOwnOverridesApartInLoopStruct_whenMemberTakesDefaultValuedArgument() async throws {
		// `Note`'s default-valued `stamp` makes the root hand its loop a struct of the members' fields, which `Folder` makes
		// of its own `noteBuilder` and `mock()`'s `editorBuilder`.
		let output = try await executeSafeDIToolTest(swiftFileContent: Self.fixture(noteAttributes: "", noteTakesStamp: true), buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.mockFiles["Root+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            noteBuilder: Note.SafeDIMockConfiguration = .init(),
		            editorBuilder: Editor.SafeDIMockConfiguration = .init(),
		            folder: Folder.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                noteBuilder: noteBuilder,
		                editorBuilder: editorBuilder,
		                folder: folder
		            )
		        }

		        var noteBuilder: Note.SafeDIMockConfiguration { __safeDI_storage.noteBuilder }
		        var editorBuilder: Editor.SafeDIMockConfiguration { __safeDI_storage.editorBuilder }
		        var folder: Folder.SafeDIMockConfiguration { __safeDI_storage.folder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                noteBuilder: Note.SafeDIMockConfiguration,
		                editorBuilder: Editor.SafeDIMockConfiguration,
		                folder: Folder.SafeDIMockConfiguration
		            ) {
		                self.noteBuilder = noteBuilder
		                self.editorBuilder = editorBuilder
		                self.folder = folder
		            }

		            let noteBuilder: Note.SafeDIMockConfiguration
		            let editorBuilder: Editor.SafeDIMockConfiguration
		            let folder: Folder.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let __safeDI_safeDIOverrides = safeDIOverrides
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        nonisolated struct __safeDI_Root_LoopOverrides {
		            let noteBuilder: Note.SafeDIMockConfiguration
		            let editorBuilder: Editor.SafeDIMockConfiguration
		        }
		        func __safeDI_noteBuilder(__safeDI_entered: __safeDI_Entered<Note.SafeDIMockConfiguration>, __safeDI_Root_loopConfiguration: __safeDI_Root_LoopOverrides) -> Note {
		            let editorBuilder = Instantiator<Editor> {
		                __safeDI_editorBuilder(safeDIOverrides: __safeDI_Root_loopConfiguration.editorBuilder, __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration)
		            }
		            let noteBuilder = Instantiator<Note> { __safeDI_noteBuilder(__safeDI_entered: __safeDI_entered.leavingOut.entering(0, Note.SafeDIMockConfiguration()), __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration) }
		            return if __safeDI_entered.isLeftOut { Note(noteBuilder: noteBuilder, editorBuilder: editorBuilder) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(noteBuilder, editorBuilder, __safeDI_entered.configuration.stamp) } else { Note(noteBuilder: noteBuilder, editorBuilder: editorBuilder, stamp: __safeDI_entered.configuration.stamp) }
		        }
		        func __safeDI_editorBuilder(safeDIOverrides: Editor.SafeDIMockConfiguration, __safeDI_Root_loopConfiguration: __safeDI_Root_LoopOverrides) -> Editor {
		            let noteBuilder = Instantiator<Note> { __safeDI_noteBuilder(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_Root_loopConfiguration.noteBuilder), __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration) }
		            let spellChecker = if let safeDIBuilder = safeDIOverrides.spellChecker { safeDIBuilder() } else { SpellChecker() }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(noteBuilder, spellChecker) } else { Editor(noteBuilder: noteBuilder, spellChecker: spellChecker) }
		        }
		        let noteBuilder = Instantiator<Note> { __safeDI_noteBuilder(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.noteBuilder), __safeDI_Root_loopConfiguration: __safeDI_Root_LoopOverrides(noteBuilder: safeDIOverrides.noteBuilder, editorBuilder: __safeDI_safeDIOverrides.editorBuilder)) }
		        let editorBuilder = Instantiator<Editor> {
		            __safeDI_editorBuilder(safeDIOverrides: safeDIOverrides.editorBuilder, __safeDI_Root_loopConfiguration: __safeDI_Root_LoopOverrides(noteBuilder: safeDIOverrides.noteBuilder, editorBuilder: __safeDI_safeDIOverrides.editorBuilder))
		        }
		        func __safeDI_noteBuilder_(__safeDI_entered: __safeDI_Entered<Note.SafeDIMockConfiguration>, __safeDI_Root_loopConfiguration: __safeDI_Root_LoopOverrides) -> Note {
		            let noteBuilder = Instantiator<Note> { __safeDI_noteBuilder_(__safeDI_entered: __safeDI_entered.leavingOut.entering(0, Note.SafeDIMockConfiguration()), __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration) }
		            return if __safeDI_entered.isLeftOut { Note(noteBuilder: noteBuilder, editorBuilder: editorBuilder) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(noteBuilder, editorBuilder, __safeDI_entered.configuration.stamp) } else { Note(noteBuilder: noteBuilder, editorBuilder: editorBuilder, stamp: __safeDI_entered.configuration.stamp) }
		        }
		        func __safeDI_folder(safeDIOverrides: Folder.SafeDIMockConfiguration) -> Folder {
		            let noteBuilder = Instantiator<Note> { __safeDI_noteBuilder_(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.noteBuilder), __safeDI_Root_loopConfiguration: __safeDI_Root_LoopOverrides(noteBuilder: safeDIOverrides.noteBuilder, editorBuilder: __safeDI_safeDIOverrides.editorBuilder)) }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(noteBuilder) } else { Folder(noteBuilder: noteBuilder) }
		        }
		        let folder: Folder = __safeDI_folder(safeDIOverrides: safeDIOverrides.folder)
		        return Root(noteBuilder: noteBuilder, editorBuilder: editorBuilder, folder: folder)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Root+SafeDIMock.swift"] ?? "")")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_keepsPublicMockOneExpression_whenLoopMemberHasPublicMock() async throws {
		// `Note`'s public `mock()` reads none of the root's overrides, so it stays one call of its `__safeDI_mock`, and only
		// the root's internal `mock()` binds its own overrides apart.
		let output = try await executeSafeDIToolTest(swiftFileContent: Self.fixture(noteAttributes: "(generateMock: .public)", noteTakesStamp: false), buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.mockFiles["Root+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            noteBuilder: Note.SafeDIMockConfiguration = .init(),
		            editorBuilder: Editor.SafeDIMockConfiguration = .init(),
		            folder: Folder.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                noteBuilder: noteBuilder,
		                editorBuilder: editorBuilder,
		                folder: folder
		            )
		        }

		        var noteBuilder: Note.SafeDIMockConfiguration { __safeDI_storage.noteBuilder }
		        var editorBuilder: Editor.SafeDIMockConfiguration { __safeDI_storage.editorBuilder }
		        var folder: Folder.SafeDIMockConfiguration { __safeDI_storage.folder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                noteBuilder: Note.SafeDIMockConfiguration,
		                editorBuilder: Editor.SafeDIMockConfiguration,
		                folder: Folder.SafeDIMockConfiguration
		            ) {
		                self.noteBuilder = noteBuilder
		                self.editorBuilder = editorBuilder
		                self.folder = folder
		            }

		            let noteBuilder: Note.SafeDIMockConfiguration
		            let editorBuilder: Editor.SafeDIMockConfiguration
		            let folder: Folder.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let __safeDI_safeDIOverrides = safeDIOverrides
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_noteBuilder(__safeDI_entered: __safeDI_Entered<Note.SafeDIMockConfiguration>, __safeDI_Root_loopConfiguration: SafeDIOverrides) -> Note {
		            let editorBuilder = Instantiator<Editor> {
		                __safeDI_editorBuilder(safeDIOverrides: __safeDI_Root_loopConfiguration.editorBuilder, __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration)
		            }
		            let noteBuilder = Instantiator<Note> { __safeDI_noteBuilder(__safeDI_entered: __safeDI_entered.entering(0, Note.SafeDIMockConfiguration()), __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(noteBuilder, editorBuilder) } else { Note(noteBuilder: noteBuilder, editorBuilder: editorBuilder) }
		        }
		        func __safeDI_editorBuilder(safeDIOverrides: Editor.SafeDIMockConfiguration, __safeDI_Root_loopConfiguration: SafeDIOverrides) -> Editor {
		            let noteBuilder = Instantiator<Note> { __safeDI_noteBuilder(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_Root_loopConfiguration.noteBuilder), __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration) }
		            let spellChecker = if let safeDIBuilder = safeDIOverrides.spellChecker { safeDIBuilder() } else { SpellChecker() }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(noteBuilder, spellChecker) } else { Editor(noteBuilder: noteBuilder, spellChecker: spellChecker) }
		        }
		        let noteBuilder = Instantiator<Note> { __safeDI_noteBuilder(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.noteBuilder), __safeDI_Root_loopConfiguration: .init(noteBuilder: safeDIOverrides.noteBuilder, editorBuilder: __safeDI_safeDIOverrides.editorBuilder)) }
		        let editorBuilder = Instantiator<Editor> {
		            __safeDI_editorBuilder(safeDIOverrides: safeDIOverrides.editorBuilder, __safeDI_Root_loopConfiguration: safeDIOverrides)
		        }
		        func __safeDI_noteBuilder_(__safeDI_entered: __safeDI_Entered<Note.SafeDIMockConfiguration>, __safeDI_Root_loopConfiguration: SafeDIOverrides) -> Note {
		            let noteBuilder = Instantiator<Note> { __safeDI_noteBuilder_(__safeDI_entered: __safeDI_entered.entering(0, Note.SafeDIMockConfiguration()), __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(noteBuilder, editorBuilder) } else { Note(noteBuilder: noteBuilder, editorBuilder: editorBuilder) }
		        }
		        func __safeDI_folder(safeDIOverrides: Folder.SafeDIMockConfiguration) -> Folder {
		            let noteBuilder = Instantiator<Note> { __safeDI_noteBuilder_(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.noteBuilder), __safeDI_Root_loopConfiguration: .init(noteBuilder: safeDIOverrides.noteBuilder, editorBuilder: __safeDI_safeDIOverrides.editorBuilder)) }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(noteBuilder) } else { Folder(noteBuilder: noteBuilder) }
		        }
		        let folder: Folder = __safeDI_folder(safeDIOverrides: safeDIOverrides.folder)
		        return Root(noteBuilder: noteBuilder, editorBuilder: editorBuilder, folder: folder)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Root+SafeDIMock.swift"] ?? "")")
		#expect(output.mockFiles["Note+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Note {
		    /// Overrides for the mock dependency tree.
		    nonisolated public struct SafeDIOverrides {
		        public init(
		            noteBuilder: __safeDI_Note_MockConfiguration = .init(),
		            editorBuilder: __safeDI_Editor_MockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                noteBuilder: noteBuilder,
		                editorBuilder: editorBuilder
		            )
		        }

		        public var noteBuilder: __safeDI_Note_MockConfiguration { __safeDI_storage.noteBuilder }
		        public var editorBuilder: __safeDI_Editor_MockConfiguration { __safeDI_storage.editorBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                noteBuilder: __safeDI_Note_MockConfiguration,
		                editorBuilder: __safeDI_Editor_MockConfiguration
		            ) {
		                self.noteBuilder = noteBuilder
		                self.editorBuilder = editorBuilder
		            }

		            let noteBuilder: __safeDI_Note_MockConfiguration
		            let editorBuilder: __safeDI_Editor_MockConfiguration
		        }
		    }

		    public static func mock(
		        editorBuilder: Instantiator<Editor>? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Note {
		        Note.__safeDI_mock(editorBuilder: editorBuilder, safeDIOverrides: safeDIOverrides)
		    }

		    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
		    public static func __safeDI_mock(
		        editorBuilder: Instantiator<Editor>? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Note {
		        final class __safeDI_Made<Configuration> {
		            init(_ make: @escaping () -> Configuration) {
		                self.make = make
		            }
		            lazy var configuration: Configuration = make()
		            let make: () -> Configuration
		        }
		        struct __safeDI_Configured<Configuration> {
		            let made: __safeDI_Made<Configuration>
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
		            init(configuration: @autoclosure @escaping () -> Configuration, top: __safeDI_Place? = nil) {
		                self.init(made: __safeDI_Made(configuration), top: top)
		            }
		            init(made: __safeDI_Made<Configuration>, top: __safeDI_Place?) {
		                self.made = made
		                self.top = top
		            }
		            let made: __safeDI_Made<Configuration>
		            var configuration: Configuration { made.configuration }
		            let top: __safeDI_Place?
		            func nearest<Handed>(_: Handed.Type) -> __safeDI_Made<Handed>? {
		                let type = ObjectIdentifier(__safeDI_Configured<Handed>.self)
		                var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		                if let candidate = place, candidate.configuredType != type {
		                    place = candidate.nearestOfEachTypeAbove[type]
		                }
		                guard let place, let found = place.configured as? __safeDI_Configured<Handed> else { return nil }
		                return found.made
		            }
		            func entering<Handed>(_ slot: Int, _ handed: @autoclosure @escaping () -> Handed, nearestOfType: Bool = false) -> __safeDI_Entered<Handed> {
		                if var place = top, place.has(slot) {
		                    while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {
		                        place = next
		                    }
		                    if let found = place.configured as? __safeDI_Configured<Handed> {
		                        return .init(made: found.made, top: place)
		                    }
		                }
		                if nearestOfType, let nearest = nearest(Handed.self) {
		                    return .init(made: nearest, top: __safeDI_Place(slot: slot, isNearestOfType: true, configured: __safeDI_Configured(made: nearest), above: top))
		                }
		                let made = __safeDI_Made(handed)
		                return .init(made: made, top: __safeDI_Place(slot: slot, isNearestOfType: nearestOfType, configured: __safeDI_Configured(made: made), above: top))
		            }
		        }
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_noteBuilder(__safeDI_entered: __safeDI_Entered<__safeDI_Note_MockConfiguration>, __safeDI_Note_loopConfiguration: SafeDIOverrides) -> Note {
		            let editorBuilder = if let editorBuilder { editorBuilder } else { Instantiator<Editor> {
		                __safeDI_editorBuilder(safeDIOverrides: __safeDI_Note_loopConfiguration.editorBuilder, __safeDI_Note_loopConfiguration: __safeDI_Note_loopConfiguration)
		            } }
		            let noteBuilder = Instantiator<Note> { __safeDI_noteBuilder(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_Note_MockConfiguration()), __safeDI_Note_loopConfiguration: __safeDI_Note_loopConfiguration) }
		            return Note.__safeDI_init(noteBuilder: noteBuilder, editorBuilder: editorBuilder, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		        }
		        func __safeDI_editorBuilder(safeDIOverrides: __safeDI_Editor_MockConfiguration, __safeDI_Note_loopConfiguration: SafeDIOverrides) -> Editor {
		            let noteBuilder = Instantiator<Note> { __safeDI_noteBuilder(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_Note_loopConfiguration.noteBuilder), __safeDI_Note_loopConfiguration: __safeDI_Note_loopConfiguration) }
		            let spellChecker = if let safeDIBuilder = safeDIOverrides.spellChecker { safeDIBuilder() } else { SpellChecker() }
		            return Editor.__safeDI_init(noteBuilder: noteBuilder, spellChecker: spellChecker, safeDIBuilder: safeDIOverrides.safeDIBuilder)
		        }
		        let noteBuilder = Instantiator<Note> { __safeDI_noteBuilder(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.noteBuilder), __safeDI_Note_loopConfiguration: safeDIOverrides) }
		        let editorBuilder = if let editorBuilder { editorBuilder } else { Instantiator<Editor> {
		            __safeDI_editorBuilder(safeDIOverrides: safeDIOverrides.editorBuilder, __safeDI_Note_loopConfiguration: safeDIOverrides)
		        } }
		        return Note(noteBuilder: noteBuilder, editorBuilder: editorBuilder)
		    }
		}

		extension Note {
		    public enum __safeDI_Note_mock_990538B51A5CDD8A {}
		}
		#endif

		#if DEBUG
		extension Note {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            _ safeDIBuilder: ((Instantiator<Note>, Instantiator<Editor>) -> Note)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Instantiator<Note>, Instantiator<Editor>) -> Note)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                safeDIBuilder: ((Instantiator<Note>, Instantiator<Editor>) -> Note)?
		            ) {
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let safeDIBuilder: ((Instantiator<Note>, Instantiator<Editor>) -> Note)?
		        }
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Note+SafeDIMock.swift"] ?? "")")
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// The root builds `noteBuilder`, `editorBuilder` and `folder`; `Note` builds itself again and receives
	/// `editorBuilder`, `Editor` receives `noteBuilder` and builds `spellChecker`, and `Folder` builds `noteBuilder`.
	/// The nodes `generate` steps from to find the loop's levels that hide `mock()`'s overrides
	/// (`GenerationWork.Step.findingLevelsHidingMockOverrides`), with `folderCount` folders, each a level of the root's loop
	/// whose function builds `noteBuilder`, at the end of a chain `chainDepth` types deep beneath the root. Where
	/// `isSendable`, the loop's builders and the root's `chain0` are `SendableInstantiator`s, so the chain's types are built
	/// in a `@Sendable` function and each climbs to its parent's overrides. Each node keeps the answer a climb finds, so
	/// the steps grow with the folders and the chain's types the climbs share, never with their product.
	@Test(arguments: [(1, 16, false), (16, 1, false), (16, 16, false), (1, 16, true), (16, 1, true), (16, 16, true)])
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func mock_stepsFromEachNodeOnce_whenFoldersBeneathChainAreLevelsOfLoop(folderCount: Int, chainDepth: Int, isSendable: Bool) async throws {
		let builder = isSendable ? "SendableInstantiator" : "Instantiator"
		let folders = (0..<folderCount).map { "Folder\($0)" }
		var fixture = [
			"""
			@Instantiable(isRoot: true, generateMock: true)
			public final class Root: Instantiable {
			    public init(noteBuilder: \(builder)<Note>, editorBuilder: \(builder)<Editor>, chain0: \(isSendable ? "SendableInstantiator<Chain0>" : "Chain0")) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    @Instantiated let noteBuilder: \(builder)<Note>
			    @Instantiated let editorBuilder: \(builder)<Editor>
			    @Instantiated let chain0: \(isSendable ? "SendableInstantiator<Chain0>" : "Chain0")
			}
			""",
			"""
			@Instantiable
			public final class Note: Instantiable {
			    public init(noteBuilder: \(builder)<Note>, editorBuilder: \(builder)<Editor>) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    @Instantiated let noteBuilder: \(builder)<Note>
			    @Received let editorBuilder: \(builder)<Editor>
			}
			""",
			"""
			@Instantiable
			public final class Editor: Instantiable {
			    public init(noteBuilder: \(builder)<Note>) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    @Received let noteBuilder: \(builder)<Note>
			}
			""",
		]
		for depth in 0..<chainDepth {
			let children = depth + 1 < chainDepth ? [("chain\(depth + 1)", "Chain\(depth + 1)")] : folders.map { ("child\($0)", $0) }
			fixture.append("""
			@Instantiable
			public final class Chain\(depth): Instantiable {
			    public init(\(children.map { "\($0.0): \($0.1)" }.joined(separator: ", "))) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			\(children.map { "    @Instantiated let \($0.0): \($0.1)" }.joined(separator: "\n"))
			}
			""")
		}
		for folder in folders {
			fixture.append("""
			@Instantiable
			public final class \(folder): Instantiable {
			    public init(noteBuilder: \(builder)<Note>) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    @Instantiated let noteBuilder: \(builder)<Note>
			}
			""")
		}
		let workLog = GenerationWorkLog(of: [.findingLevelsHidingMockOverrides])
		_ = try await GenerationWork.$observer.withValue(workLog.observer) {
			try await executeSafeDIToolTest(swiftFileContent: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		var steps = [Int]()
		for counted in workLog.recorded where counted.step == .findingLevelsHidingMockOverrides {
			steps.append(counted.elementCount)
		}
		// The production world has no loop of builders and steps from none. In the mock's world each folder steps from
		// itself; where the chain is built in a `@Sendable` function, the first folder's climb steps from each type of the
		// chain too, and every later folder's climb stops at the chain's last type, which keeps its answer. Climbing each
		// level's chain apart stepped from `folderCount * (chainDepth + 1)` nodes there.
		#expect(steps == [0, folderCount + (isSendable ? chainDepth : 0)])
	}

	private static func fixture(noteAttributes: String, noteTakesStamp: Bool) -> [String] {
		[
			"""
			public final class Stamp {
			    public init() {}
			}
			""",
			"""
			@Instantiable(isRoot: true, generateMock: true)
			public final class Root: Instantiable {
			    public init(noteBuilder: Instantiator<Note>, editorBuilder: Instantiator<Editor>, folder: Folder) {
			        self.noteBuilder = noteBuilder
			        self.editorBuilder = editorBuilder
			        self.folder = folder
			    }

			    @Instantiated let noteBuilder: Instantiator<Note>
			    @Instantiated let editorBuilder: Instantiator<Editor>
			    @Instantiated let folder: Folder
			}
			""",
			"""
			@Instantiable
			public final class Folder: Instantiable {
			    public init(noteBuilder: Instantiator<Note>) {
			        self.noteBuilder = noteBuilder
			    }

			    @Instantiated let noteBuilder: Instantiator<Note>
			}
			""",
			"""
			@Instantiable\(noteAttributes)
			public final class Note: Instantiable {
			    public init(noteBuilder: Instantiator<Note>, editorBuilder: Instantiator<Editor>\(noteTakesStamp ? ", stamp: Stamp = Stamp()" : "")) {
			        self.noteBuilder = noteBuilder
			        self.editorBuilder = editorBuilder
			    }

			    @Instantiated let noteBuilder: Instantiator<Note>
			    @Received let editorBuilder: Instantiator<Editor>
			}
			""",
			"""
			@Instantiable
			public final class Editor: Instantiable {
			    public init(noteBuilder: Instantiator<Note>, spellChecker: SpellChecker) {
			        self.noteBuilder = noteBuilder
			        self.spellChecker = spellChecker
			    }

			    @Received let noteBuilder: Instantiator<Note>
			    @Instantiated let spellChecker: SpellChecker
			}
			""",
			"""
			@Instantiable
			public final class SpellChecker: Instantiable {
			    public init() {}
			}
			""",
		]
	}
}
