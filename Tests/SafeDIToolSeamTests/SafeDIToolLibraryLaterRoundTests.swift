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

/// Loops through three library types of three modules that lead back through a `Sendable` builder, with a place built only
/// if available that the app’s module fills: every round around the loop has to hold what one module’s round holds. An
/// app of this suite is judged as those of `SafeDIToolLibraryOwnTreeAgainstOneModuleTests` are.
struct SafeDIToolLibraryLaterRoundTests: ~Copyable {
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

	@Test(arguments: loopsThroughThreeLibraries, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsThePlaceInEveryRound_whenLoopThroughThreeLibrariesLeadsBackThroughSendableBuilder(app: LibraryOwnTreeApp, reversed: Bool) async throws {
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: app.oneModule(reversed: reversed), probe: app.probe, filesToDelete: &filesToDelete)
	}

	@Test(arguments: loopsWithTwoWaysBack, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsThePlaceOnEveryWayAround_whenSecondAndThirdLibraryOfLoopAlsoBuildTheFirstDirectly(app: LibraryOwnTreeApp, reversed: Bool) async throws {
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: app.oneModule(reversed: reversed), probe: app.probe, filesToDelete: &filesToDelete)
	}

	// MARK: Apps

	/// `A` leads to `B` of the first module, whose place `c` is filled with `C`, whose builder leads back to `A`. `C` holds
	/// `gone`, and in two apps `A` holds a second `gone`.
	private static let loopsThroughThreeLibraries = [
		app("service-between", readingC: "$0.d.b.c"),
		app("lazy-place-and-service-between", readingC: "$0.d.b.c.instance"),
		app("library-built-directly", readingC: "$0.b.c"),
		app("library-behind-plain-builder", readingC: "$0.d.b.instantiate().c"),
		app("sendable-builder-of-the-first-library", readingC: "$0.b.instantiate().c", alsoHolding: "$0.gone"),
		app("optional-place-declared-first", readingC: "$0.d.b.c"),
		app("lazy-library-and-second-optional-place", readingC: "$0.b.instance.c", alsoHolding: "$0.gone"),
		app("lazy-place", readingC: "$0.b.c.instance"),
	]

	/// `A` builds `B`, `B` builds `C` and `C` builds `A`, each behind a builder, and `B` and `C` build `A` directly too, so
	/// types of the loop are missing above a scope only together with others. `C` holds the place `gone`. In the last app `C`
	/// receives the user as well: across three modules SafeDI asks for that.
	private static let loopsWithTwoWaysBack = [
		appWithTwoWaysBack("two-ways-back", forwardsUser: false),
		appWithTwoWaysBack("two-ways-back-and-forwarded-user", forwardsUser: true),
		appWithTwoWaysBack("two-ways-back-through-three-modules", forwardsUser: false),
		appWithTwoWaysBack("two-ways-back-through-three-modules-and-forwarded-user", forwardsUser: true),
	]

	/// Compares each `C` of four rounds, on every way through the `A` of each round’s `B`, the `A` of its `C` and one that
	/// `C`’s builder makes.
	///
	/// - Parameter forwardsUser: Whether `B` is forwarded a user, which `gone` receives. Each `B` takes one of its own.
	private static func appWithTwoWaysBack(_ name: String, forwardsUser: Bool) -> LibraryOwnTreeApp {
		LibraryOwnTreeApp(
			name: name,
			text: libraryLaterRoundSources[name]!,
			openAsWrittenUntil: nil,
			openReversedUntil: nil,
			rejection: nil,
			reversedRejection: nil,
			openedValues: """
			{
				var firstTypes = [Root().a]
				var places = [(any Gone)?]()
				for _ in 0..<4 {
					var nextFirstTypes = [A]()
					for a in firstTypes {
						let b = a.bBuilder.instantiate(\(forwardsUser ? "User(number: places.count)" : ""))
						let c = b.cBuilder.instantiate()
						places.append(c.gone)
						nextFirstTypes += [b.a as! A, c.a as! A, c.aBuilder.instantiate() as! A]
					}
					firstTypes = nextFirstTypes
				}
				return places
			}()
			""",
		)
	}

	/// - Parameters:
	///   - placeOfC: The `C` of the round whose `A` is `$0`.
	///   - secondPlace: A second place that the round of `$0` holds.
	private static func app(_ name: String, readingC placeOfC: String, alsoHolding secondPlace: String? = nil) -> LibraryOwnTreeApp {
		LibraryOwnTreeApp(
			name: name,
			text: libraryLaterRoundSources[name]!,
			openAsWrittenUntil: nil,
			openReversedUntil: nil,
			rejection: nil,
			reversedRejection: nil,
			openedValues: """
			{
				let c: (A) -> C = { \(placeOfC) as! C }
				let secondPlace: (A) -> (any Gone)? = { \(secondPlace ?? "_ in nil") }
				let first = Root().a
				let second = c(first).aBuilder.instantiate() as! A
				let third = c(second).aBuilder.instantiate() as! A
				let fourth = c(third).aBuilder.instantiate() as! A
				return [first, second, third, fourth].map { [c($0).gone, secondPlace($0)] }
			}()
			""",
		)
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
