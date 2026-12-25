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
@testable import SafeDICore
@testable import SafeDIToolLibrary
@testable import SafeDIToolTestSupport

/// The `inner-place-*` apps read where the value ends: `Screen` forwards a user and builds `Section`, a library type of its
/// own module, and the last type the fills beneath `Section`’s place build reads that user. The app opens two screens, each
/// for a user of its own, and follows every builder down to that type. A comparison that starts at `Root()` alone never opens a
/// screen, and one of the screens alone doesn’t open the builders beneath them, so neither sees which user was read.
struct SafeDIToolLibraryInnerPlaceValueTests: ~Copyable {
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

	/// Nothing above `Screen` has a user.
	@Test(arguments: apps(withUserAboveScreen: false), [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsLastFillTheUserOfItsScreen_whenNothingAboveTheScreenHasAUser(app: LibraryOwnTreeApp, reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(app, reversed: reversed)
	}

	/// The shell that holds the screens’ builder forwards a user too, which is a third.
	@Test(arguments: apps(withUserAboveScreen: true), [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsLastFillTheUserOfItsScreen_whenShellForwardsAUserToo(app: LibraryOwnTreeApp, reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(app, reversed: reversed)
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_storesWhatScreenHandsWithItsCallOfSection_whenOnlyModuleFurtherOutReadsIt(reversed: Bool) async throws {
		// A caller reads from the library’s file what each member hands, so the user has to be in it, not in the library’s code alone.
		let name = "inner-place-t1-n2-ifAvailable-none-builder"
		let app = try #require(Self.apps(withUserAboveScreen: false).first { $0.name == name })
		let library = app.modules(reversed: reversed)[0]
		let output = try await executeSafeDIToolMultiModuleTest(modules: [library], integration: .moduleInfo, filesToDelete: &filesToDelete)
		let stored = try #require(output.modules[library.name]?.moduleInfoFile).seamSignatures.decoded
		let cases = stored.flatMap { signature in
			(signature.signature?.reading(librariesBeneath: LibrariesBeneath()).scopeEnums ?? []).filter { !$0.key.isSendable }.flatMap { scopeEnum in
				scopeEnum.cases.map { "\(signature.seamType.asSource): \($0.name)(\($0.values.map { $0.fields.map(\.property.asSource).joined(separator: ", ") } ?? "nothing"))" }
			}
		}
		// `Screen`’s signature holds its own level and, beneath the call, `Section`’s.
		#expect(cases == ["Screen: section(user: User)", "Screen: detail()", "Section: detail()"])
	}

	// MARK: Apps

	/// The apps whose last fill another test doesn’t reach: those without a user above the screen, and those with one whose
	/// fills hold builders (`SafeDIToolLibraryOwnTreeBlockerTests` reads the ones whose fills hold values).
	private static func apps(withUserAboveScreen: Bool) -> [LibraryOwnTreeApp] {
		libraryOwnTreeAppSources.keys
			.filter { $0.hasPrefix("inner-place-") && (withUserAboveScreen ? $0.contains("-forwarded-builder") : $0.contains("-none-")) }
			.sorted()
			.map { name in
				// `inner-place-t<libraries around the screen>-n<fills beneath DefaultDetail>-…`
				let words = name.split(separator: "-")
				let (libraries, fills) = (Int(words[2].dropFirst())!, Int(words[3].dropFirst())!)
				let next = name.hasSuffix("-builder") ? ".next.instantiate()" : ".next"
				let lastFill = (0..<fills).reduce("screen.section.detail as! DefaultDetail") { fill, index in "(\(fill))\(next) as! D\(index)" }
				return LibraryOwnTreeApp(
					name: name,
					text: libraryOwnTreeAppSources[name]!,
					openAsWrittenUntil: nil,
					openReversedUntil: nil,
					rejection: nil,
					reversedRejection: nil,
					openedValues: """
					{
						let screenBuilder = Root().shellBuilder.instantiate(\(withUserAboveScreen ? "User(name: \"Shell\")" : "")).outer\(String(repeating: ".opened", count: libraries))
						return [screenBuilder.instantiate(User(name: "A")), screenBuilder.instantiate(User(name: "B"))].map { screen in \(lastFill) }
					}()
					""",
				)
			}
	}

	// MARK: Private

	private var filesToDelete: [URL]

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectSameValuesAsOneModule(_ app: LibraryOwnTreeApp, reversed: Bool) async throws {
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: app.oneModule(reversed: reversed), probe: app.probe, filesToDelete: &files)
	}
}
