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
import SafeDICore
import Testing
@testable import SafeDIToolLibrary
@testable import SafeDIToolTestSupport

struct SafeDIToolCodeGenerationErrorTests: ~Copyable {
	// MARK: Initialization

	init() throws {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try! FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: Error Tests

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_onCodeWithPropertyWithUnknownFulfilledType_throwsError() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["RootViewController.swift"]):5:5: error: No @Instantiable type or extension fulfills `DoesNotExist`, which @Instantiated property `networkService: NetworkService` instantiates. Decorate `DoesNotExist`, or an extension of it, with @Instantiable, or list `DoesNotExist` in the `fulfillingAdditionalTypes` of an @Instantiable type that conforms to it. \(fulfillingDeclarationInTargetNotReadRemedy(for: "DoesNotExist"))
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					import UIKit

					@Instantiable(isRoot: true)
					public final class RootViewController: UIViewController, Instantiable {
					    @Instantiated(fulfilledByType: "DoesNotExist")
					    let networkService: NetworkService
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_onCodeWithPropertyWithUnknownTypeWithDotSuffixOfFulfillableType_throwsError() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Grandchild.swift"]):5:5: error: @Received property `value: NestedType` is not @Instantiated or @Forwarded in chain: Root -> Instantiator<Child> -> Grandchild. Did you mean `value: Outer.NestedType`?
				\(fixtures["Grandchild.swift"]):5:26-5:36: fixit: Outer.NestedType
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					import SafeDI

					@Instantiable(isRoot: true)
					public final class Root: Instantiable {
					    @Instantiated let childBuilder: Instantiator<Child>
					}
					""",
					"""
					import SafeDI

					public enum Outer {
					    public struct NestedType {}
					}

					@Instantiable
					public final class Child: Instantiable {
					    @Forwarded let value: Outer.NestedType
					    @Instantiated let grandchild: Grandchild
					}
					""",
					"""
					import SafeDI

					@Instantiable
					public final class Grandchild: Instantiable {
					    @Received let value: NestedType
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_onCodeWithPropertyWithUnknownTypeWithDotPrefixOfFulfillableType_throwsError() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Grandchild.swift"]):5:5: error: @Received property `value: Root.NestedType` is not @Instantiated or @Forwarded in chain: Root -> Instantiator<Child> -> Grandchild. Did you mean `value: Child.NestedType`?
				\(fixtures["Grandchild.swift"]):5:26-5:41: fixit: Child.NestedType
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					import SafeDI

					@Instantiable(isRoot: true)
					public final class Root: Instantiable {
					    @Instantiated let childBuilder: Instantiator<Child>
					}
					""",
					"""
					import SafeDI

					@Instantiable
					public final class Child: Instantiable {
					    public struct NestedType {}
					    @Forwarded let value: NestedType
					    @Instantiated let grandchild: Grandchild
					}
					""",
					"""
					import SafeDI

					@Instantiable
					public final class Grandchild: Instantiable {
					    @Received let value: Root.NestedType
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_onCodeWithMultipleInstantiateMethodsForTheSameTypeWithSameParameters_throwsError() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["File_2.swift"]):1:1: error: Found multiple @Instantiable types or extensions that fulfill `Container<Int>`. Each type can be fulfilled by only one @Instantiable declaration, across all modules. If `Container<Int>` names different types, rename one. If it names one type, keep one, and remove `Container<Int>` from the others’ `fulfillingAdditionalTypes` or remove their @Instantiable.
				\(fixtures["File_3.swift"]):1:1: error: Found multiple @Instantiable types or extensions that fulfill `Container<Int>`. Each type can be fulfilled by only one @Instantiable declaration, across all modules. If `Container<Int>` names different types, rename one. If it names one type, keep one, and remove `Container<Int>` from the others’ `fulfillingAdditionalTypes` or remove their @Instantiable.
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					extension Container: Instantiable {}
					""",
					"""
					@Instantiable(conformsElsewhere: true)
					extension Array {
					    public static func instantiate() -> Container<Int> {
					        .init(0)
					    }
					}
					""",
					"""
					@Instantiable(conformsElsewhere: true)
					extension Array {
					    public static func instantiate() -> Container<Int> {
					        .init(0)
					    }
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_onCodeWithMultipleInstantiateMethodsForTheSameTypeWithDifferentParameters_throwsError() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["File_2.swift"]):1:1: error: Found multiple @Instantiable types or extensions that fulfill `Container<Int>`. Each type can be fulfilled by only one @Instantiable declaration, across all modules. If `Container<Int>` names different types, rename one. If it names one type, keep one, and remove `Container<Int>` from the others’ `fulfillingAdditionalTypes` or remove their @Instantiable.
				\(fixtures["File_3.swift"]):1:1: error: Found multiple @Instantiable types or extensions that fulfill `Container<Int>`. Each type can be fulfilled by only one @Instantiable declaration, across all modules. If `Container<Int>` names different types, rename one. If it names one type, keep one, and remove `Container<Int>` from the others’ `fulfillingAdditionalTypes` or remove their @Instantiable.
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					extension Container: Instantiable {}
					""",
					"""
					@Instantiable(conformsElsewhere: true)
					extension Array {
					    public static func instantiate() -> Container<Int> {
					        .init(0)
					    }
					}
					""",
					"""
					@Instantiable(conformsElsewhere: true)
					extension Array {
					    public static func instantiate(intValue: Int) -> Container<Int> {
					        .init(intValue)
					    }
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_onCodeWithUnfulfillableInstantiatedProperty_throwsError() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["DefaultNetworkService.swift"]):7:5: error: No @Instantiable type or extension fulfills `URLSession`, which @Instantiated property `urlSession: URLSession` instantiates. Decorate `URLSession`, or an extension of it, with @Instantiable, or list `URLSession` in the `fulfillingAdditionalTypes` of an @Instantiable type that conforms to it. \(fulfillingDeclarationInTargetNotReadRemedy(for: "URLSession"))
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					import Foundation

					public protocol NetworkService {}

					@Instantiable(fulfillingAdditionalTypes: [NetworkService.self])
					public final class DefaultNetworkService: NetworkService, Instantiable {
					    @Instantiated let urlSession: URLSession // URLSession is not `@Instantiable`! This will fail!
					}
					""",
					"""
					import UIKit

					@Instantiable(isRoot: true)
					public final class RootViewController: UIViewController, Instantiable {
					    @Instantiated let networkService: NetworkService
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_onCodeWithUnfulfillableReceivedProperty_throwsError() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["DefaultNetworkService.swift"]):7:5: error: @Received property `urlSession: URLSession` is not @Instantiated or @Forwarded in chain: RootViewController -> DefaultNetworkService. No @Instantiable declaration fulfills `URLSession`, so SafeDI cannot instantiate it. Decorate `URLSession`, or an extension of it, with @Instantiable, or list `URLSession` in the `fulfillingAdditionalTypes` of an @Instantiable type that conforms to it, and declare `@Instantiated let urlSession: URLSession` on `RootViewController` or on another type in the chain to fix. Or declare `@Forwarded let urlSession: URLSession` on a type below `RootViewController` in the chain, and pass the value to the `Instantiator` that builds that type.
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					import Foundation

					public protocol NetworkService {}

					@Instantiable(fulfillingAdditionalTypes: [NetworkService.self])
					public final class DefaultNetworkService: NetworkService, Instantiable {
					    @Received let urlSession: URLSession // URLSession is not `@Instantiable`! This will fail!
					}
					""",
					"""
					import UIKit

					@Instantiable(isRoot: true)
					public final class RootViewController: UIViewController, Instantiable {
					    @Instantiated let networkService: NetworkService
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_onCodeWithUnfulfillableReceivedPropertyDueToUnexpectedForceUnwrap_throwsError() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Child.swift"]):5:5: error: @Received property `thing: Thing!` is not @Instantiated or @Forwarded in chain: Root -> Child. Did you mean `thing: Thing`?
				\(fixtures["Child.swift"]):5:26-5:32: fixit: Thing
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					import SafeDI

					@Instantiable(isRoot: true)
					public final class Root: Instantiable {
					    @Instantiated let thing: Thing
					    @Instantiated let child: Child
					}
					""",
					"""
					import SafeDI

					@Instantiable
					public final class Thing: Instantiable {}
					""",
					"""
					import SafeDI

					@Instantiable
					public final class Child: Instantiable {
					    @Received let thing: Thing!
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_onCodeWithUnfulfillableReceivedPropertyDueToDroppedForceUnwrap_throwsError() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Child.swift"]):5:5: error: @Received property `thing: Thing` is not @Instantiated or @Forwarded in chain: Root -> Instantiator<Parent> -> Child. Did you mean `thing: Thing!`?
				\(fixtures["Child.swift"]):5:26-5:31: fixit: Thing!
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					import SafeDI

					@Instantiable(isRoot: true)
					public final class Root: Instantiable {
					    @Instantiated let parentBuilder: Instantiator<Parent>
					}
					""",
					"""
					import SafeDI

					@Instantiable
					public final class Parent: Instantiable {
					    @Forwarded let thing: Thing!
					    @Instantiated let child: Child
					}
					""",
					"""
					import SafeDI

					public final class Thing {}
					""",
					"""
					import SafeDI

					@Instantiable
					public final class Child: Instantiable {
					    @Received let thing: Thing
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_onCodeWithUnfulfillableReceivedPropertyDueToUnexpectedOptional_throwsError() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Child.swift"]):5:5: error: @Received property `thing: Thing?` is not @Instantiated or @Forwarded in chain: Root -> Child. The non-optional `thing: Thing` is available in chain. Did you mean to decorate this property with `@Received(onlyIfAvailable: true)`?
				\(fixtures["Child.swift"]):5:5-5:14: fixit: @Received(onlyIfAvailable: true)
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					import SafeDI

					@Instantiable(isRoot: true)
					public final class Root: Instantiable {
					    @Instantiated let thing: Thing
					    @Instantiated let child: Child
					}
					""",
					"""
					import SafeDI

					@Instantiable
					public final class Thing: Instantiable {}
					""",
					"""
					import SafeDI

					@Instantiable
					public final class Child: Instantiable {
					    @Received let thing: Thing?
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_onCodeWithUnfulfillableReceivedPropertyDueToDroppedOptional_throwsError() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Child.swift"]):5:5: error: @Received property `thing: Thing` is not @Instantiated or @Forwarded in chain: Root -> Instantiator<Parent> -> Child. Did you mean `thing: Thing?`?
				\(fixtures["Child.swift"]):5:26-5:31: fixit: Thing?
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					import SafeDI

					@Instantiable(isRoot: true)
					public final class Root: Instantiable {
					    @Instantiated let parentBuilder: Instantiator<Parent>
					}
					""",
					"""
					import SafeDI

					@Instantiable
					public final class Parent: Instantiable {
					    @Forwarded let thing: Thing?
					    @Instantiated let child: Child
					}
					""",
					"""
					import SafeDI

					public final class Thing {}
					""",
					"""
					import SafeDI

					@Instantiable
					public final class Child: Instantiable {
					    @Received let thing: Thing
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_onCodeWithUnfulfillableReceivedPropertyDueToIncorrectType_throwsError() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Child.swift"]):5:5: error: @Received property `thing: OtherThing` is not @Instantiated or @Forwarded in chain: Root -> Child. Did you mean `thing: Thing`?
				\(fixtures["Child.swift"]):5:26-5:36: fixit: Thing
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					import SafeDI

					@Instantiable(isRoot: true)
					public final class Root: Instantiable {
					    @Instantiated let thing: Thing
					    @Instantiated let child: Child
					}
					""",
					"""
					import SafeDI

					@Instantiable
					public final class Thing: Instantiable {}

					@Instantiable
					public final class OtherThing: Instantiable {}
					""",
					"""
					import SafeDI

					@Instantiable
					public final class Child: Instantiable {
					    @Received let thing: OtherThing
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_onCodeWithUnfulfillableReceivedPropertyDueToIncorrectTypeOrLabel_throwsError() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Child.swift"]):5:5: error: @Received property `thing: OtherThing` is not @Instantiated or @Forwarded in chain: Root -> Child. Did you mean one of `otherThing: OtherThing`, `thing: Thing`?
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					import SafeDI

					@Instantiable(isRoot: true)
					public final class Root: Instantiable {
					    @Instantiated let thing: Thing
					    @Instantiated let otherThing: OtherThing
					    @Instantiated let child: Child
					}
					""",
					"""
					import SafeDI

					@Instantiable
					public final class Thing: Instantiable {}

					@Instantiable
					public final class OtherThing: Instantiable {}
					""",
					"""
					import SafeDI

					@Instantiable
					public final class Child: Instantiable {
					    @Received let thing: OtherThing
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_onCodeWithReceivedPropertyHiddenByAliasReusingItsLabel_throwsError() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Child.swift"]):5:5: error: @Received property `analytics: Analytics` is hidden in chain: Root -> Mid -> Child. `Mid` declares `analytics: EventTracker` with the same label, so the types below `Mid` receive `analytics: EventTracker` instead. Give `analytics: EventTracker` on `Mid` a different label to fix.
				\(fixtures["Mid.swift"]):5:5: note: `analytics: EventTracker` is declared here
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					import SafeDI

					@Instantiable(isRoot: true)
					public final class Root: Instantiable {
					    @Instantiated let analytics: Analytics
					    @Instantiated let mid: Mid
					}
					""",
					"""
					import SafeDI

					public protocol EventTracker {}

					@Instantiable
					public final class Analytics: Instantiable, EventTracker {}
					""",
					"""
					import SafeDI

					@Instantiable
					public final class Mid: Instantiable {
					    @Received(fulfilledByDependencyNamed: "analytics", ofType: Analytics.self) let analytics: EventTracker
					    @Instantiated let child: Child
					}
					""",
					"""
					import SafeDI

					@Instantiable
					public final class Child: Instantiable {
					    @Received let analytics: Analytics
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_onCodeWithReceivedPropertiesHiddenByAliasReusingTheirLabel_throwsErrorForEachInSourceOrder() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Child.swift"]):5:5: error: @Received property `analytics: Analytics` is hidden in chain: Root -> Mid -> Child. `Mid` declares `analytics: EventTracker` with the same label, so the types below `Mid` receive `analytics: EventTracker` instead. Give `analytics: EventTracker` on `Mid` a different label to fix.
				\(fixtures["Mid.swift"]):5:5: note: `analytics: EventTracker` is declared here
				\(fixtures["Sibling.swift"]):5:5: error: @Received property `analytics: Analytics` is hidden in chain: Root -> Mid -> Sibling. `Mid` declares `analytics: EventTracker` with the same label, so the types below `Mid` receive `analytics: EventTracker` instead. Give `analytics: EventTracker` on `Mid` a different label to fix.
				\(fixtures["Mid.swift"]):5:5: note: `analytics: EventTracker` is declared here
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					import SafeDI

					@Instantiable(isRoot: true)
					public final class Root: Instantiable {
					    @Instantiated let analytics: Analytics
					    @Instantiated let mid: Mid
					}
					""",
					"""
					import SafeDI

					public protocol EventTracker {}

					@Instantiable
					public final class Analytics: Instantiable, EventTracker {}
					""",
					"""
					import SafeDI

					@Instantiable
					public final class Mid: Instantiable {
					    @Received(fulfilledByDependencyNamed: "analytics", ofType: Analytics.self) let analytics: EventTracker
					    @Instantiated let sibling: Sibling
					    @Instantiated let child: Child
					}
					""",
					"""
					import SafeDI

					@Instantiable
					public final class Sibling: Instantiable {
					    @Received let analytics: Analytics
					}
					""",
					"""
					import SafeDI

					@Instantiable
					public final class Child: Instantiable {
					    @Received let analytics: Analytics
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_onCodeWithOnlyIfAvailableReceivedPropertyHiddenByAliasReusingItsLabel_throwsError() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Child.swift"]):5:5: error: @Received property `analytics: Analytics?` is hidden in chain: Root -> Mid -> Child. `Mid` declares `analytics: EventTracker` with the same label, so the types below `Mid` receive `analytics: EventTracker` instead. Give `analytics: EventTracker` on `Mid` a different label to fix.
				\(fixtures["Mid.swift"]):5:5: note: `analytics: EventTracker` is declared here
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					import SafeDI

					@Instantiable(isRoot: true)
					public final class Root: Instantiable {
					    @Instantiated let analytics: Analytics
					    @Instantiated let mid: Mid
					}
					""",
					"""
					import SafeDI

					public protocol EventTracker {}

					@Instantiable
					public final class Analytics: Instantiable, EventTracker {}
					""",
					"""
					import SafeDI

					@Instantiable
					public final class Mid: Instantiable {
					    @Received(fulfilledByDependencyNamed: "analytics", ofType: Analytics.self) let analytics: EventTracker
					    @Instantiated let child: Child
					}
					""",
					"""
					import SafeDI

					@Instantiable
					public final class Child: Instantiable {
					    @Received(onlyIfAvailable: true) let analytics: Analytics?
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_onCodeWithAliasedReceivedPropertyHiddenByAliasReusingItsLabel_throwsError() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Child.swift"]):5:5: error: @Received property `analytics: Analytics` is hidden in chain: Root -> Instantiator<Mid> -> Child. `Mid` declares `analytics: EventTracker` with the same label, so the types below `Mid` receive `analytics: EventTracker` instead. Give `analytics: EventTracker` on `Mid` a different label to fix.
				\(fixtures["Mid.swift"]):5:5: note: `analytics: EventTracker` is declared here
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					import SafeDI

					@Instantiable(isRoot: true)
					public final class Root: Instantiable {
					    @Instantiated let analytics: Analytics
					    @Instantiated let midBuilder: Instantiator<Mid>
					}
					""",
					"""
					import SafeDI

					public protocol EventTracker {}
					public protocol CrashReporter {}

					@Instantiable
					public final class Analytics: Instantiable, EventTracker, CrashReporter {}
					""",
					"""
					import SafeDI

					@Instantiable
					public final class Mid: Instantiable {
					    @Received(fulfilledByDependencyNamed: "analytics", ofType: Analytics.self) let analytics: EventTracker
					    @Instantiated let child: Child
					}
					""",
					"""
					import SafeDI

					@Instantiable
					public final class Child: Instantiable {
					    @Received(fulfilledByDependencyNamed: "analytics", ofType: Analytics.self) let crashReporter: CrashReporter
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_onCodeWithReceivedPropertyHiddenByInstantiatedPropertyWithSameLabel_throwsError() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Child.swift"]):5:5: error: @Received property `analytics: Analytics` is hidden in chain: Root -> Mid -> Inner -> Child. `Mid` declares `analytics: OtherAnalytics` with the same label, so the types below `Mid` receive `analytics: OtherAnalytics` instead. Give `analytics: OtherAnalytics` on `Mid` a different label to fix.
				\(fixtures["Mid.swift"]):5:5: note: `analytics: OtherAnalytics` is declared here
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					import SafeDI

					@Instantiable(isRoot: true)
					public final class Root: Instantiable {
					    @Instantiated let analytics: Analytics
					    @Instantiated let mid: Mid
					}
					""",
					"""
					import SafeDI

					@Instantiable
					public final class Analytics: Instantiable {}

					@Instantiable
					public final class OtherAnalytics: Instantiable {}
					""",
					"""
					import SafeDI

					@Instantiable
					public final class Mid: Instantiable {
					    @Instantiated let analytics: OtherAnalytics
					    @Instantiated let inner: Inner
					}
					""",
					"""
					import SafeDI

					@Instantiable
					public final class Inner: Instantiable {
					    @Instantiated let child: Child
					}
					""",
					"""
					import SafeDI

					@Instantiable
					public final class Child: Instantiable {
					    @Received let analytics: Analytics
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_throwsError_whenRenameDeclaredAfterInstantiatedPropertyOfItsLabelNamesAnotherType() async {
		// Root's `x: X2` would fulfill the rename, but Child's own `x: X` is the property the rename refers to.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Child.swift"]):5:5: error: @Received(fulfilledByDependencyNamed:ofType:) property `vendor: Vendor` renames `x: X2`, but `Child` declares `x: X`, and a rename refers to the property of that name on its own type. Write `ofType: X.self` to rename `x: X`, or give `x: X` on `Child` a different label to rename `x: X2` from further up the tree.
				\(fixtures["Child.swift"]):4:5: note: `x: X` is declared here
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					public protocol Vendor {}

					@Instantiable
					public final class X: Vendor, Instantiable { public init() {} }
					""",
					"""
					@Instantiable
					public final class X2: Vendor, Instantiable { public init() {} }
					""",
					"""
					@Instantiable
					public final class Child: Instantiable {
					    public init(x: X, vendor: Vendor) { self.x = x; self.vendor = vendor }
					    @Instantiated let x: X
					    @Received(fulfilledByDependencyNamed: "x", ofType: X2.self) let vendor: Vendor
					}
					""",
					"""
					@Instantiable(isRoot: true)
					public final class Root: Instantiable {
					    public init(x: X2, child: Child) { self.x = x; self.child = child }
					    @Instantiated let x: X2
					    @Instantiated let child: Child
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_throwsError_whenRenameDeclaredBeforeInstantiatedPropertyOfItsLabelNamesAnotherType() async {
		// As above, with the rename declared first.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Child.swift"]):4:5: error: @Received(fulfilledByDependencyNamed:ofType:) property `vendor: Vendor` renames `x: X2`, but `Child` declares `x: X`, and a rename refers to the property of that name on its own type. Write `ofType: X.self` to rename `x: X`, or give `x: X` on `Child` a different label to rename `x: X2` from further up the tree.
				\(fixtures["Child.swift"]):5:5: note: `x: X` is declared here
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					public protocol Vendor {}

					@Instantiable
					public final class X: Vendor, Instantiable { public init() {} }
					""",
					"""
					@Instantiable
					public final class X2: Vendor, Instantiable { public init() {} }
					""",
					"""
					@Instantiable
					public final class Child: Instantiable {
					    public init(x: X, vendor: Vendor) { self.x = x; self.vendor = vendor }
					    @Received(fulfilledByDependencyNamed: "x", ofType: X2.self) let vendor: Vendor
					    @Instantiated let x: X
					}
					""",
					"""
					@Instantiable(isRoot: true)
					public final class Root: Instantiable {
					    public init(x: X2, child: Child) { self.x = x; self.child = child }
					    @Instantiated let x: X2
					    @Instantiated let child: Child
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_throwsErrorNamingTheTypesOwnProperty_whenRenameNamesAnotherTypeThanInstantiatedPropertyOfItsLabelThatNoAncestorDeclares() async {
		// The rename is reported as contradicting Child's own `x: X`, not as unfulfillable: declaring `x: X2` on
		// Root, which an unfulfillable error would suggest, would not fulfill it.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Child.swift"]):5:5: error: @Received(fulfilledByDependencyNamed:ofType:) property `vendor: Vendor` renames `x: X2`, but `Child` declares `x: X`, and a rename refers to the property of that name on its own type. Write `ofType: X.self` to rename `x: X`, or give `x: X` on `Child` a different label to rename `x: X2` from further up the tree.
				\(fixtures["Child.swift"]):4:5: note: `x: X` is declared here
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					public protocol Vendor {}

					@Instantiable
					public final class X: Vendor, Instantiable { public init() {} }
					""",
					"""
					@Instantiable
					public final class X2: Vendor, Instantiable { public init() {} }
					""",
					"""
					@Instantiable
					public final class Child: Instantiable {
					    public init(x: X, vendor: Vendor) { self.x = x; self.vendor = vendor }
					    @Instantiated let x: X
					    @Received(fulfilledByDependencyNamed: "x", ofType: X2.self) let vendor: Vendor
					}
					""",
					"""
					@Instantiable(isRoot: true)
					public final class Root: Instantiable {
					    public init(child: Child) { self.child = child }
					    @Instantiated let child: Child
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_throwsError_whenRenameNamesNonOptionalFormOfForwardedPropertyOfItsLabel() async {
		// Root's `user: User` would fulfill the rename, but Child's own `user: User?` is the property the rename
		// refers to, and a `User?` cannot be assigned to a `UserVendor`.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Child.swift"]):5:5: error: @Received(fulfilledByDependencyNamed:ofType:) property `vendor: UserVendor` renames `user: User`, but `Child` declares `user: User?`, and a rename refers to the property of that name on its own type. Write `ofType: User?.self` to rename `user: User?`, or give `user: User?` on `Child` a different label to rename `user: User` from further up the tree.
				\(fixtures["Child.swift"]):4:5: note: `user: User?` is declared here
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					public protocol UserVendor {}

					@Instantiable
					public final class User: UserVendor, Instantiable { public init() {} }
					""",
					"""
					@Instantiable
					public final class Child: Instantiable {
					    public init(user: User?, vendor: UserVendor) { self.user = user; self.vendor = vendor }
					    @Forwarded let user: User?
					    @Received(fulfilledByDependencyNamed: "user", ofType: User.self) let vendor: UserVendor
					}
					""",
					"""
					@Instantiable(isRoot: true)
					public final class Root: Instantiable {
					    public init(user: User, childBuilder: Instantiator<Child>) { self.user = user; self.childBuilder = childBuilder }
					    @Instantiated let user: User
					    @Instantiated let childBuilder: Instantiator<Child>
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_throwsErrorNamingTheTypesOwnProperty_whenRenameNamesOptionalFormOfInstantiatedPropertyOfItsLabelThatNoAncestorDeclares() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Child.swift"]):5:5: error: @Received(fulfilledByDependencyNamed:ofType:) property `maybe: X?` renames `x: X?`, but `Child` declares `x: X`, and a rename refers to the property of that name on its own type. Write `ofType: X.self` to rename `x: X`, or give `x: X` on `Child` a different label to rename `x: X?` from further up the tree.
				\(fixtures["Child.swift"]):4:5: note: `x: X` is declared here
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable
					public final class X: Instantiable { public init() {} }
					""",
					"""
					@Instantiable
					public final class Child: Instantiable {
					    public init(x: X, maybe: X?) { self.x = x; self.maybe = maybe }
					    @Instantiated let x: X
					    @Received(fulfilledByDependencyNamed: "x", ofType: X?.self) let maybe: X?
					}
					""",
					"""
					@Instantiable(isRoot: true)
					public final class Root: Instantiable {
					    public init(child: Child) { self.child = child }
					    @Instantiated let child: Child
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_throwsError_whenRenameNamesOptionalFormOfInstantiatedPropertyOfItsLabelThatAncestorReceives() async {
		// Middle's `x: X?`, which Root's `x: X` fulfills, would fulfill the rename, but Child's own `x: X` is the property
		// the rename refers to.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Child.swift"]):5:5: error: @Received(fulfilledByDependencyNamed:ofType:) property `maybe: X?` renames `x: X?`, but `Child` declares `x: X`, and a rename refers to the property of that name on its own type. Write `ofType: X.self` to rename `x: X`, or give `x: X` on `Child` a different label to rename `x: X?` from further up the tree.
				\(fixtures["Child.swift"]):4:5: note: `x: X` is declared here
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable
					public final class X: Instantiable { public init() {} }
					""",
					"""
					@Instantiable
					public final class Child: Instantiable {
					    public init(x: X, maybe: X?) { self.x = x; self.maybe = maybe }
					    @Instantiated let x: X
					    @Received(fulfilledByDependencyNamed: "x", ofType: X?.self) let maybe: X?
					}
					""",
					"""
					@Instantiable
					public final class Middle: Instantiable {
					    public init(x: X?, child: Child) { self.x = x; self.child = child }
					    @Received(onlyIfAvailable: true) let x: X?
					    @Instantiated let child: Child
					}
					""",
					"""
					@Instantiable(isRoot: true)
					public final class Root: Instantiable {
					    public init(x: X, middle: Middle) { self.x = x; self.middle = middle }
					    @Instantiated let x: X
					    @Instantiated let middle: Middle
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_onCodeWithInstantiatedPropertyWithForwardedArgument_throwsError() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["RootViewController.swift"]):5:5: error: `networkService: NetworkService` on `RootViewController` cannot build `DefaultNetworkService`, which has @Forwarded properties that only an instantiator is passed. Declare it as `Instantiator<DefaultNetworkService>`, or as `SendableInstantiator<DefaultNetworkService>` if `RootViewController` is Sendable.
				\(fixtures["DefaultNetworkService.swift"]):7:5: note: @Forwarded property `urlSession: URLSession` is declared here
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					import Foundation

					public protocol NetworkService {}

					@Instantiable(fulfillingAdditionalTypes: [NetworkService.self])
					public final class DefaultNetworkService: NetworkService, Instantiable {
					    @Forwarded let urlSession: URLSession
					}
					""",
					"""
					import UIKit

					@Instantiable(isRoot: true)
					public final class RootViewController: UIViewController, Instantiable {
					    @Instantiated let networkService: NetworkService
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_throwsErrorSuggestingErasedInstantiator_whenErasedConstantTypeHasForwardedProperty() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Root.swift"]):7:5: error: `child: AnyChild` on `Root` cannot build `Child`, which has @Forwarded properties that only an instantiator is passed. Declare it as `ErasedInstantiator<String, AnyChild>`.
				\(fixtures["Child.swift"]):7:5: note: @Forwarded property `name: String` is declared here
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public final class Root: Instantiable {
					    public init(child: AnyChild) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Instantiated(fulfilledByType: "Child", erasedToConcreteExistential: true) let child: AnyChild
					}
					""",
					"""
					@Instantiable
					public final class Child: Instantiable {
					    public init(name: String) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Forwarded let name: String
					}

					public final class AnyChild {
					    public init(_ child: Child) {}
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_throwsErrorSuggestingErasedInstantiator_whenConstantFulfilledByTypeHasForwardedProperty() async {
		// `fulfilledByType` cannot be used on an `Instantiator`, so the suggestion is an `ErasedInstantiator`.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Root.swift"]):7:5: error: `child: any ChildProtocol` on `Root` cannot build `Child`, which has @Forwarded properties that only an instantiator is passed. Declare it as `ErasedInstantiator<String, any ChildProtocol>`.
				\(fixtures["Child.swift"]):7:5: note: @Forwarded property `name: String` is declared here
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public final class Root: Instantiable {
					    public init(child: any ChildProtocol) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Instantiated(fulfilledByType: "Child") let child: any ChildProtocol
					}
					""",
					"""
					@Instantiable
					public final class Child: Instantiable, ChildProtocol {
					    public init(name: String) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Forwarded let name: String
					}

					public protocol ChildProtocol {}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_throwsErrorSuggestingErasedInstantiatorOfForwardedPropertiesTuple_whenErasedTypeHasMultipleForwardedProperties() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Root.swift"]):7:5: error: `child: AnyChild` on `Root` cannot build `Child`, which has @Forwarded properties that only an instantiator is passed. Declare it as `ErasedInstantiator<(name: String, title: String), AnyChild>`.
				\(fixtures["Child.swift"]):7:5: note: @Forwarded property `title: String` is declared here
				\(fixtures["Child.swift"]):8:5: note: @Forwarded property `name: String` is declared here
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public final class Root: Instantiable {
					    public init(child: AnyChild) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Instantiated(fulfilledByType: "Child", erasedToConcreteExistential: true) let child: AnyChild
					}
					""",
					"""
					@Instantiable
					public final class Child: Instantiable {
					    public init(title: String, name: String) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Forwarded let title: String
					    @Forwarded let name: String
					}

					public final class AnyChild {
					    public init(_ child: Child) {}
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_onCodeWithInstantiatedPropertyWithForwardedArgumentOnSeveralTypes_throwsErrorForEveryTypeInSourceOrder() async {
		// Scopes are validated in the order of a set hashed by object identity, which changes from
		// run to run. With fifty such types, reporting them in source order by chance is unlikely.
		let parentNames = (0..<50).map { "Parent" + ($0 < 10 ? "0" : "") + "\($0)" }
		let parentFiles = parentNames.map { parentName in
			"""
			@Instantiable
			public struct \(parentName): Instantiable {
			    public init(child: Child) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    @Instantiated let child: Child
			}
			"""
		}
		let rootInitializerParameters = parentNames
			.map { "\($0.lowercased()): \($0)" }
			.joined(separator: ", ")
		let rootProperties = parentNames
			.map { "    @Instantiated let \($0.lowercased()): \($0)" }
			.joined(separator: "\n")
		await assertThrowsError(
			diagnostics: { fixtures in
				parentNames.map { parentName in
					"""
					\(fixtures["\(parentName).swift"]):7:5: error: `child: Child` on `\(parentName)` cannot build `Child`, which has @Forwarded properties that only an instantiator is passed. Declare it as `Instantiator<Child>`.
					\(fixtures["Child.swift"]):7:5: note: @Forwarded property `name: String` is declared here
					"""
				}.joined(separator: "\n")
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public struct Root: Instantiable {
					    public init(\(rootInitializerParameters)) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					\(rootProperties)
					}
					""",
					"""
					@Instantiable
					public struct Child: Instantiable {
					    public init(name: String) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Forwarded let name: String
					}
					""",
				] + parentFiles,
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_throwsErrorSuggestingSendableInstantiator_whenTypeDeclaredSendableBuildsTypeWithForwardedPropertyAsConstant() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Parent.swift"]):7:5: error: `child: Child` on `Parent` cannot build `Child`, which has @Forwarded properties that only an instantiator is passed. Declare it as `SendableInstantiator<Child>`.
				\(fixtures["Child.swift"]):7:5: note: @Forwarded property `name: String` is declared here
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public final class Root: Instantiable {
					    public init(parent: Parent) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Instantiated let parent: Parent
					}
					""",
					"""
					@Instantiable
					public final class Parent: Instantiable, Sendable {
					    public init(child: Child) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Instantiated let child: Child
					}
					""",
					"""
					@Instantiable
					public final class Child: Instantiable, Sendable {
					    public init(name: String) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Forwarded let name: String
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_throwsErrorSuggestingSendableInstantiator_whenTypeDeclaredSwiftSendableBuildsTypeWithForwardedPropertyAsConstant() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Parent.swift"]):7:5: error: `child: Child` on `Parent` cannot build `Child`, which has @Forwarded properties that only an instantiator is passed. Declare it as `SendableInstantiator<Child>`.
				\(fixtures["Child.swift"]):7:5: note: @Forwarded property `name: String` is declared here
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public final class Root: Instantiable {
					    public init(parent: Parent) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Instantiated let parent: Parent
					}
					""",
					"""
					@Instantiable
					public final class Parent: Instantiable, Swift.Sendable {
					    public init(child: Child) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Instantiated let child: Child
					}
					""",
					"""
					@Instantiable
					public final class Child: Instantiable, Sendable {
					    public init(name: String) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Forwarded let name: String
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_throwsErrorSuggestingSendableInstantiator_whenTypeDeclaredSendableBuildsTypeWithForwardedPropertyAsLazilyInstantiated() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Parent.swift"]):7:5: error: `child: LazilyInstantiated<Child>` on `Parent` cannot build `Child`, which has @Forwarded properties that only an instantiator is passed. Declare it as `SendableInstantiator<Child>`.
				\(fixtures["Child.swift"]):7:5: note: @Forwarded property `name: String` is declared here
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public final class Root: Instantiable {
					    public init(parent: Parent) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Instantiated let parent: Parent
					}
					""",
					"""
					@Instantiable
					public final class Parent: Instantiable, Sendable {
					    public init(child: LazilyInstantiated<Child>) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Instantiated let child: LazilyInstantiated<Child>
					}
					""",
					"""
					@Instantiable
					public final class Child: Instantiable, Sendable {
					    public init(name: String) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Forwarded let name: String
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_throwsErrorSuggestingSendableErasedInstantiator_whenTypeDeclaredSendableBuildsTypeWithForwardedPropertyAsErasedConstant() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Parent.swift"]):7:5: error: `child: AnyChild` on `Parent` cannot build `Child`, which has @Forwarded properties that only an instantiator is passed. Declare it as `SendableErasedInstantiator<String, AnyChild>`.
				\(fixtures["Child.swift"]):7:5: note: @Forwarded property `name: String` is declared here
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public final class Root: Instantiable {
					    public init(parent: Parent) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Instantiated let parent: Parent
					}
					""",
					"""
					@Instantiable
					public final class Parent: Instantiable, Sendable {
					    public init(child: AnyChild) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Instantiated(fulfilledByType: "Child", erasedToConcreteExistential: true) let child: AnyChild
					}
					""",
					"""
					@Instantiable
					public final class Child: Instantiable, Sendable {
					    public init(name: String) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Forwarded let name: String
					}

					public final class AnyChild: Sendable {
					    public init(_ child: Child) {}
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_throwsErrorSuggestingBothInstantiators_whenTypeConformingToProtocolBuildsTypeWithForwardedPropertyAsConstant() async {
		// `ParentProtocol` makes `Parent` Sendable, which only that protocol’s declaration says: the advice names both forms.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Parent.swift"]):7:5: error: `child: Child` on `Parent` cannot build `Child`, which has @Forwarded properties that only an instantiator is passed. Declare it as `Instantiator<Child>`, or as `SendableInstantiator<Child>` if `Parent` is Sendable.
				\(fixtures["Child.swift"]):7:5: note: @Forwarded property `name: String` is declared here
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public final class Root: Instantiable {
					    public init(parent: Parent) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Instantiated let parent: Parent
					}
					""",
					"""
					@Instantiable
					public final class Parent: Instantiable, ParentProtocol {
					    public init(child: Child) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Instantiated let child: Child
					}

					public protocol ParentProtocol: AnyObject, Sendable {}
					""",
					"""
					@Instantiable
					public final class Child: Instantiable, Sendable {
					    public init(name: String) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Forwarded let name: String
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_throwsErrorSuggestingBothErasedInstantiators_whenTypeConformingToProtocolBuildsTypeWithForwardedPropertyAsErasedConstant() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Parent.swift"]):7:5: error: `child: AnyChild` on `Parent` cannot build `Child`, which has @Forwarded properties that only an instantiator is passed. Declare it as `ErasedInstantiator<String, AnyChild>`, or as `SendableErasedInstantiator<String, AnyChild>` if `Parent` is Sendable.
				\(fixtures["Child.swift"]):7:5: note: @Forwarded property `name: String` is declared here
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public final class Root: Instantiable {
					    public init(parent: Parent) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Instantiated let parent: Parent
					}
					""",
					"""
					@Instantiable
					public final class Parent: Instantiable, ParentProtocol {
					    public init(child: AnyChild) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Instantiated(fulfilledByType: "Child", erasedToConcreteExistential: true) let child: AnyChild
					}

					public protocol ParentProtocol: AnyObject, Sendable {}
					""",
					"""
					@Instantiable
					public final class Child: Instantiable, Sendable {
					    public init(name: String) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Forwarded let name: String
					}

					public final class AnyChild: Sendable {
					    public init(_ child: Child) {}
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_throwsErrorSuggestingBothInstantiators_whenTypeDeclaredUncheckedSendableBuildsTypeWithForwardedPropertyAsConstant() async {
		// `@unchecked Sendable` accepts either form, so it settles neither.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Parent.swift"]):7:5: error: `child: Child` on `Parent` cannot build `Child`, which has @Forwarded properties that only an instantiator is passed. Declare it as `Instantiator<Child>`, or as `SendableInstantiator<Child>` if `Parent` is Sendable.
				\(fixtures["Child.swift"]):7:5: note: @Forwarded property `name: String` is declared here
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public final class Root: Instantiable {
					    public init(parent: Parent) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Instantiated let parent: Parent
					}
					""",
					"""
					@Instantiable
					public final class Parent: Instantiable, @unchecked Sendable {
					    public init(child: Child) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Instantiated let child: Child
					}
					""",
					"""
					@Instantiable
					public final class Child: Instantiable {
					    public init(name: String) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Forwarded let name: String
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_throwsErrorSuggestingSendableInstantiator_whenTypeConformingToProtocolBuildsTypeWithForwardedPropertyAsSendableLazilyInstantiated() async {
		// The property’s own wrapper is Sendable, which settles the form whatever `Parent` conforms to.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Parent.swift"]):7:5: error: `child: SendableLazilyInstantiated<Child>` on `Parent` cannot build `Child`, which has @Forwarded properties that only an instantiator is passed. Declare it as `SendableInstantiator<Child>`.
				\(fixtures["Child.swift"]):7:5: note: @Forwarded property `name: String` is declared here
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public final class Root: Instantiable {
					    public init(parent: Parent) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Instantiated let parent: Parent
					}
					""",
					"""
					@Instantiable
					public final class Parent: Instantiable, ParentProtocol {
					    public init(child: SendableLazilyInstantiated<Child>) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Instantiated let child: SendableLazilyInstantiated<Child>
					}

					public protocol ParentProtocol: AnyObject, Sendable {}
					""",
					"""
					@Instantiable
					public final class Child: Instantiable, Sendable {
					    public init(name: String) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Forwarded let name: String
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_throwsErrorSuggestingInstantiator_whenMainActorTypeBuildsTypeWithForwardedPropertyAsConstant() async {
		// A global actor isolates the stored property, which may then be of a type that is not Sendable.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Parent.swift"]):7:5: error: `child: Child` on `Parent` cannot build `Child`, which has @Forwarded properties that only an instantiator is passed. Declare it as `Instantiator<Child>`.
				\(fixtures["Child.swift"]):7:5: note: @Forwarded property `name: String` is declared here
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					@MainActor public final class Root: Instantiable {
					    public init(parent: Parent) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Instantiated let parent: Parent
					}
					""",
					"""
					@Instantiable
					@MainActor public final class Parent: Instantiable {
					    public init(child: Child) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Instantiated let child: Child
					}
					""",
					"""
					@Instantiable
					public final class Child: Instantiable {
					    public init(name: String) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Forwarded let name: String
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_onCodeWithUnfulfillableReceivedErasedInstantiator_throwsErrorSuggestingInstantiatedPropertyWithFulfilledByType() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Middle.swift"]):7:5: error: @Received property `childBuilder: ErasedInstantiator<String, AnyChild>` is not @Instantiated or @Forwarded in chain: Root -> Middle. Declare `@Instantiated(fulfilledByType:) let childBuilder: ErasedInstantiator<String, AnyChild>`, naming the type it builds, on `Root` or on another type in the chain to fix.
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public final class Root: Instantiable {
					    public init(middle: Middle) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Instantiated let middle: Middle
					}
					""",
					"""
					@Instantiable
					public final class Middle: Instantiable {
					    public init(childBuilder: ErasedInstantiator<String, AnyChild>) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Received let childBuilder: ErasedInstantiator<String, AnyChild>
					}
					""",
					"""
					public final class AnyChild {}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_onCodeWithUnfulfillableRequiredOptionalReceivedErasedInstantiator_throwsErrorSuggestingInstantiatedPropertyAndReceivingItOnlyIfAvailable() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Middle.swift"]):7:5: error: @Received property `childBuilder: ErasedInstantiator<String, AnyChild>?` is not @Instantiated or @Forwarded in chain: Root -> Middle. Declare `@Instantiated(fulfilledByType:) let childBuilder: ErasedInstantiator<String, AnyChild>`, naming the type it builds, on `Root` or on another type in the chain, and add `onlyIfAvailable: true` to this property’s `@Received`, which then accepts the non-optional form, to fix.
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public final class Root: Instantiable {
					    public init(middle: Middle) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Instantiated let middle: Middle
					}
					""",
					"""
					@Instantiable
					public final class Middle: Instantiable {
					    public init(childBuilder: ErasedInstantiator<String, AnyChild>?) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Received let childBuilder: ErasedInstantiator<String, AnyChild>?
					}
					""",
					"""
					public final class AnyChild {}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_onCodeWithDiamondDependencyWhereAReceivedPropertyIsUnfulfillableOnOneBranch_throwsError() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Grandchild.swift"]):3:5: error: @Received property `blankie: Blankie` is not @Instantiated or @Forwarded in chain: Root -> ChildB -> Grandchild. Declare `@Instantiated let blankie: Blankie` on `Root` or on another type in the chain to fix.
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public final class Root: Instantiable {
					    @Instantiated let childA: ChildA
					    @Instantiated let childB: ChildB
					}
					""",
					"""
					@Instantiable
					public final class ChildA: Instantiable {
					    @Instantiated let grandchild: Grandchild
					    @Instantiated let blankie: Blankie
					}
					""",
					"""
					@Instantiable
					public final class ChildB: Instantiable {
					    @Instantiated let grandchild: Grandchild
					}
					""",
					"""
					@Instantiable
					public final class Grandchild: Instantiable {
					    @Received let blankie: Blankie
					}
					""",
					"""
					@Instantiable
					public final class Blankie: Instantiable {}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_onCodeWithDiamondDependencyWhereMultipleReceivedPropertiesAreUnfulfillableOnOneBranch_throwsError() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Grandchild.swift"]):3:5: error: @Received property `blankie: Blankie` is not @Instantiated or @Forwarded in chain: Root -> ChildB -> Grandchild. Declare `@Instantiated let blankie: Blankie` on `Root` or on another type in the chain to fix.
				\(fixtures["Grandchild.swift"]):4:5: error: @Received property `blankie2: Blankie` is not @Instantiated or @Forwarded in chain: Root -> ChildA -> Grandchild. Did you mean `blankie: Blankie`?
				\(fixtures["Grandchild.swift"]):4:19-4:27: fixit: blankie
				\(fixtures["Grandchild.swift"]):4:5: error: @Received property `blankie2: Blankie` is not @Instantiated or @Forwarded in chain: Root -> ChildB -> Grandchild. Declare `@Instantiated let blankie2: Blankie` on `Root` or on another type in the chain to fix.
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public final class Root: Instantiable {
					    @Instantiated let childA: ChildA
					    @Instantiated let childB: ChildB
					}
					""",
					"""
					@Instantiable
					public final class ChildA: Instantiable {
					    @Instantiated let grandchild: Grandchild
					    @Instantiated let blankie: Blankie
					}
					""",
					"""
					@Instantiable
					public final class ChildB: Instantiable {
					    @Instantiated let grandchild: Grandchild
					}
					""",
					"""
					@Instantiable
					public final class Grandchild: Instantiable {
					    @Received let blankie: Blankie
					    @Received let blankie2: Blankie
					}
					""",
					"""
					@Instantiable
					public final class Blankie: Instantiable {}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_onCodeWithInstantiatedPropertyThatRefersToCurrentInstantiable_throwsError() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["DefaultAuthService.swift"]):13:5: error: Dependency cycle: `AuthService` -> `AuthService`. SafeDI accepts a dependency cycle when one of the dependencies that instantiate along it is an @Instantiated instantiator, such as an `Instantiator` or `ErasedInstantiator`, which builds its type each time it is called. Change `authService: AuthService` to an instantiator.
				\(fixtures["DefaultAuthService.swift"]):5:1: note: `AuthService` is part of the cycle
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					public struct User {
					    public init(username: String) {}
					}
					""",
					"""
					public protocol NetworkService {}

					@Instantiable(fulfillingAdditionalTypes: [NetworkService.self])
					public final class DefaultNetworkService: NetworkService, Instantiable {
					    public init() {}
					}
					""",
					"""
					public protocol AuthService {
					    func login(username: String, password: String) async -> User
					}

					@Instantiable(fulfillingAdditionalTypes: [AuthService.self])
					public final class DefaultAuthService: AuthService, Instantiable {
					    public func login(username: String, password: String) async -> User {
					        User(username: username)
					    }

					    @Instantiated let networkService: NetworkService

					    @Instantiated let authService: AuthService
					}
					""",
					"""
					import UIKit

					@Instantiable(isRoot: true)
					public final class RootViewController: UIViewController, Instantiable {
					    public init(authService: AuthService, loggedInViewControllerBuilder: Instantiator<LoggedInViewController>) {
					        self.authService = authService
					        self.loggedInViewControllerBuilder = loggedInViewControllerBuilder
					        super.init(nibName: nil, bundle: nil)
					    }

					    @Instantiated let authService: AuthService
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_onCodeWithReceivedPropertyThatRefersToCurrentInstantiable_throwsError() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["DefaultAuthService.swift"]):13:5: error: Dependency cycle: @Instantiated `authService: AuthService` -> @Received `authService: AuthService`. `authService: AuthService` is received while it is still being instantiated. Remove this @Received property, or receive it with `onlyIfAvailable: true` and an optional type so that it is not required.
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					public struct User {
					    public init(username: String) {}
					}
					""",
					"""
					public protocol NetworkService {}

					@Instantiable(fulfillingAdditionalTypes: [NetworkService.self])
					public final class DefaultNetworkService: NetworkService, Instantiable {
					    public init() {}
					}
					""",
					"""
					public protocol AuthService {
					    func login(username: String, password: String) async -> User
					}

					@Instantiable(fulfillingAdditionalTypes: [AuthService.self])
					public final class DefaultAuthService: AuthService, Instantiable {
					    public func login(username: String, password: String) async -> User {
					        User(username: username)
					    }

					    @Instantiated let networkService: NetworkService

					    @Received let authService: AuthService
					}
					""",
					"""
					import UIKit

					@Instantiable(isRoot: true)
					public final class RootViewController: UIViewController, Instantiable {
					    public init(authService: AuthService, loggedInViewControllerBuilder: Instantiator<LoggedInViewController>) {
					        self.authService = authService
					        self.loggedInViewControllerBuilder = loggedInViewControllerBuilder
					        super.init(nibName: nil, bundle: nil)
					    }

					    @Instantiated let authService: AuthService
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_throwsReceivedCycleErrorFoundOnSecondVisit_whenFirstVisitStoppedAtAnUnrelatedReceivedCycle() async {
		// Walking Parent's received properties reaches Shared twice. The first visit arrives through
		// `alpha`, so Shared stops at its own `alpha` (a received cycle that does not involve `parent`)
		// before checking `parent`. The second visit arrives through `extra` and finds `parent`.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Shared.swift"]):9:5: error: Dependency cycle: @Instantiated `parent: Parent` -> @Received `extra: Extra` -> @Received `shared: Shared` -> @Received `parent: Parent`. `parent: Parent` is received while it is still being instantiated. Remove this @Received property, or receive it with `onlyIfAvailable: true` and an optional type so that it is not required.
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public struct Root: Instantiable {
					    public init(parent: Parent, alpha: Alpha, extra: Extra, shared: Shared) {
					        self.parent = parent
					        self.alpha = alpha
					        self.extra = extra
					        self.shared = shared
					    }

					    @Instantiated let parent: Parent
					    @Instantiated let alpha: Alpha
					    @Instantiated let extra: Extra
					    @Instantiated let shared: Shared
					}
					""",
					"""
					@Instantiable
					public struct Parent: Instantiable {
					    public init(alpha: Alpha, extra: Extra) {
					        self.alpha = alpha
					        self.extra = extra
					    }

					    @Received let alpha: Alpha
					    @Received let extra: Extra
					}
					""",
					"""
					@Instantiable
					public struct Alpha: Instantiable {
					    public init(shared: Shared) {
					        self.shared = shared
					    }

					    @Received let shared: Shared
					}
					""",
					"""
					@Instantiable
					public struct Extra: Instantiable {
					    public init(shared: Shared) {
					        self.shared = shared
					    }

					    @Received let shared: Shared
					}
					""",
					"""
					@Instantiable
					public struct Shared: Instantiable {
					    public init(alpha: Alpha, parent: Parent) {
					        self.alpha = alpha
					        self.parent = parent
					    }

					    @Received let alpha: Alpha
					    @Received let parent: Parent
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_throwsReceivedCycleErrorFoundThroughSecondLabel_whenFirstLabelOfSameTypeStoppedAtAnUnrelatedReceivedCycle() async {
		// Walking Parent's received properties reaches Loop through `loop` and then through
		// `otherLoop`. The first visit stops at Gate's `loop` (a received cycle that does not
		// involve `parent`) before checking `parent`. The second visit enters the same Loop type
		// under another label, so Gate's `loop` is no longer on the stack and Gate goes on to find `parent`.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Gate.swift"]):9:5: error: Dependency cycle: @Instantiated `parent: Parent` -> @Received `otherLoop: Loop` -> @Received `gate: Gate` -> @Received `parent: Parent`. `parent: Parent` is received while it is still being instantiated. Remove this @Received property, or receive it with `onlyIfAvailable: true` and an optional type so that it is not required.
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public struct Root: Instantiable {
					    public init(parent: Parent, loop: Loop, otherLoop: Loop, gate: Gate) {
					        self.parent = parent
					        self.loop = loop
					        self.otherLoop = otherLoop
					        self.gate = gate
					    }

					    @Instantiated let parent: Parent
					    @Instantiated let loop: Loop
					    @Instantiated let otherLoop: Loop
					    @Instantiated let gate: Gate
					}
					""",
					"""
					@Instantiable
					public struct Parent: Instantiable {
					    public init(loop: Loop, otherLoop: Loop) {
					        self.loop = loop
					        self.otherLoop = otherLoop
					    }

					    @Received let loop: Loop
					    @Received let otherLoop: Loop
					}
					""",
					"""
					@Instantiable
					public struct Loop: Instantiable {
					    public init(gate: Gate) {
					        self.gate = gate
					    }

					    @Received let gate: Gate
					}
					""",
					"""
					@Instantiable
					public struct Gate: Instantiable {
					    public init(loop: Loop, parent: Parent) {
					        self.loop = loop
					        self.parent = parent
					    }

					    @Received let loop: Loop
					    @Received let parent: Parent
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_throwsReceivedCycleErrorFoundOnSecondVisit_whenFirstVisitReachedSharedOnlyAfterAnUnrelatedReceivedCycle() async {
		// Walking Parent's received properties reaches Relay twice. The first visit arrives through
		// `alpha`, where Shared has already stopped at its own `alpha` (a received cycle that does not
		// involve `parent`), so Relay's `shared` stops there too. The second visit arrives through
		// `extra`, with `alpha` no longer on the stack, so Shared goes on to find `parent`.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Shared.swift"]):9:5: error: Dependency cycle: @Instantiated `parent: Parent` -> @Received `extra: Extra` -> @Received `relay: Relay` -> @Received `shared: Shared` -> @Received `parent: Parent`. `parent: Parent` is received while it is still being instantiated. Remove this @Received property, or receive it with `onlyIfAvailable: true` and an optional type so that it is not required.
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public struct Root: Instantiable {
					    public init(parent: Parent, alpha: Alpha, extra: Extra, shared: Shared, relay: Relay) {
					        self.parent = parent
					        self.alpha = alpha
					        self.extra = extra
					        self.shared = shared
					        self.relay = relay
					    }

					    @Instantiated let parent: Parent
					    @Instantiated let alpha: Alpha
					    @Instantiated let extra: Extra
					    @Instantiated let shared: Shared
					    @Instantiated let relay: Relay
					}
					""",
					"""
					@Instantiable
					public struct Parent: Instantiable {
					    public init(alpha: Alpha, extra: Extra) {
					        self.alpha = alpha
					        self.extra = extra
					    }

					    @Received let alpha: Alpha
					    @Received let extra: Extra
					}
					""",
					"""
					@Instantiable
					public struct Alpha: Instantiable {
					    public init(shared: Shared, relay: Relay) {
					        self.shared = shared
					        self.relay = relay
					    }

					    @Received let shared: Shared
					    @Received let relay: Relay
					}
					""",
					"""
					@Instantiable
					public struct Extra: Instantiable {
					    public init(relay: Relay) {
					        self.relay = relay
					    }

					    @Received let relay: Relay
					}
					""",
					"""
					@Instantiable
					public struct Relay: Instantiable {
					    public init(shared: Shared) {
					        self.shared = shared
					    }

					    @Received let shared: Shared
					}
					""",
					"""
					@Instantiable
					public struct Shared: Instantiable {
					    public init(alpha: Alpha, parent: Parent) {
					        self.alpha = alpha
					        self.parent = parent
					    }

					    @Received let alpha: Alpha
					    @Received let parent: Parent
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	// No time limit; see `run_generatesCodeWithinTimeLimit_whenReceivedDependenciesFormDeepChainOfDiamonds`.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_throwsReceivedCycleErrorWithinTimeLimit_whenEveryReceivedPathFromEarlierSiblingsEndsInReceivedCycle() async {
		// Each layer holds a Left and a Right service that both receive the two services of the
		// next layer, and the last layer's services receive Ping, which receives Pong, which receives
		// Ping. Validating any layer's service walks down to that cycle along every path, and the
		// number of paths doubles with each layer. Root instantiates Ping after every layer, so the
		// walk must remember what lies past the cycle to reach the error Ping reports.
		let layerCount = 40
		let layerFiles = (0..<layerCount).flatMap { layer in
			let receivedProperties = layer == layerCount - 1
				? ["ping: Ping"]
				: ["left\(layer + 1): Left\(layer + 1)", "right\(layer + 1): Right\(layer + 1)"]
			return ["Left\(layer)", "Right\(layer)"].map { type in
				"""
				@Instantiable
				public struct \(type): Instantiable {
				    public init(\(receivedProperties.joined(separator: ", "))) {
				        fatalError("SafeDI doesn't inspect the initializer body")
				    }

				\(receivedProperties.map { "    @Received let \($0)" }.joined(separator: "\n"))
				}
				"""
			}
		}
		let rootProperties = (0..<layerCount).flatMap { ["left\($0): Left\($0)", "right\($0): Right\($0)"] } + ["ping: Ping", "pong: Pong"]
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Pong.swift"]):7:5: error: Dependency cycle: @Instantiated `ping: Ping` -> @Received `pong: Pong` -> @Received `ping: Ping`. `ping: Ping` is received while it is still being instantiated. Remove this @Received property, or receive it with `onlyIfAvailable: true` and an optional type so that it is not required.
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public struct Root: Instantiable {
					    public init(\(rootProperties.joined(separator: ", "))) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					\(rootProperties.map { "    @Instantiated let \($0)" }.joined(separator: "\n"))
					}
					""",
					"""
					@Instantiable
					public struct Ping: Instantiable {
					    public init(pong: Pong) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Received let pong: Pong
					}
					""",
					"""
					@Instantiable
					public struct Pong: Instantiable {
					    public init(ping: Ping) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Received let ping: Ping
					}
					""",
				] + layerFiles,
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
				skipCompileVerification: true,
			)
		}
	}

	// No time limit; see `run_generatesCodeWithinTimeLimit_whenReceivedDependenciesFormDeepChainOfDiamonds`.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_throwsReceivedCycleErrorWithinTimeLimit_whenEveryReceivedPathFromEarlierSiblingReturnsToItsFirstReceivedProperty() async {
		// Each layer holds a Left and a Right service that both receive the two services of the
		// next layer, and the last layer's services receive Ping, which receives `left0`. Validating
		// Entry, which receives `left0` and which Root instantiates first, walks every path through
		// the layers back to `left0`, and the number of paths doubles with each layer. Every service
		// past `left0` stops at `left0`, so the walk must remember that stop to reach the error
		// `left0` reports.
		let layerCount = 40
		let layerFiles = (0..<layerCount).flatMap { layer in
			let receivedProperties = layer == layerCount - 1
				? ["ping: Ping"]
				: ["left\(layer + 1): Left\(layer + 1)", "right\(layer + 1): Right\(layer + 1)"]
			return ["Left\(layer)", "Right\(layer)"].map { type in
				"""
				@Instantiable
				public struct \(type): Instantiable {
				    public init(\(receivedProperties.joined(separator: ", "))) {
				        fatalError("SafeDI doesn't inspect the initializer body")
				    }

				\(receivedProperties.map { "    @Received let \($0)" }.joined(separator: "\n"))
				}
				"""
			}
		}
		let rootProperties = ["entry: Entry"] + (0..<layerCount).flatMap { ["left\($0): Left\($0)", "right\($0): Right\($0)"] } + ["ping: Ping"]
		let receivedChain = (1..<layerCount).map { " -> @Received `left\($0): Left\($0)`" }.joined()
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Ping.swift"]):7:5: error: Dependency cycle: @Instantiated `left0: Left0`\(receivedChain) -> @Received `ping: Ping` -> @Received `left0: Left0`. `left0: Left0` is received while it is still being instantiated. Remove this @Received property, or receive it with `onlyIfAvailable: true` and an optional type so that it is not required.
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public struct Root: Instantiable {
					    public init(\(rootProperties.joined(separator: ", "))) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					\(rootProperties.map { "    @Instantiated let \($0)" }.joined(separator: "\n"))
					}
					""",
					"""
					@Instantiable
					public struct Entry: Instantiable {
					    public init(left0: Left0) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Received let left0: Left0
					}
					""",
					"""
					@Instantiable
					public struct Ping: Instantiable {
					    public init(left0: Left0) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Received let left0: Left0
					}
					""",
				] + layerFiles,
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
				skipCompileVerification: true,
			)
		}
	}

	// No time limit; see `run_generatesCodeWithinTimeLimit_whenReceivedDependenciesFormDeepChainOfDiamonds`.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_throwsReceivedCycleErrorWithinTimeLimit_whenEveryReceivedInstantiatorPathFromEarlierSiblingsEndsInReceivedCycle() async {
		// Each layer holds a Left and a Right service that both receive Instantiators of the two
		// services of the next layer, and the last layer's services receive an Instantiator of Ping,
		// which receives Pong, which receives the Instantiator of Ping. Root instantiates every Instantiator,
		// and Pong, so the number of received paths from any layer to that cycle doubles with each layer.
		let layerCount = 40
		let layerFiles = (0..<layerCount).flatMap { layer in
			let receivedProperties = layer == layerCount - 1
				? ["pingBuilder: Instantiator<Ping>"]
				: ["left\(layer + 1)Builder: Instantiator<Left\(layer + 1)>", "right\(layer + 1)Builder: Instantiator<Right\(layer + 1)>"]
			return ["Left\(layer)", "Right\(layer)"].map { type in
				"""
				@Instantiable
				public struct \(type): Instantiable {
				    public init(\(receivedProperties.joined(separator: ", "))) {
				        fatalError("SafeDI doesn't inspect the initializer body")
				    }

				\(receivedProperties.map { "    @Received let \($0)" }.joined(separator: "\n"))
				}
				"""
			}
		}
		let rootProperties = (0..<layerCount).flatMap { ["left\($0)Builder: Instantiator<Left\($0)>", "right\($0)Builder: Instantiator<Right\($0)>"] } + ["pingBuilder: Instantiator<Ping>", "pong: Pong"]
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Pong.swift"]):7:5: error: Dependency cycle: @Instantiated `pingBuilder: Instantiator<Ping>` -> @Received `pong: Pong` -> @Received `pingBuilder: Instantiator<Ping>`. `pingBuilder: Instantiator<Ping>` is received while it is still being instantiated. Remove this @Received property, or receive it with `onlyIfAvailable: true` and an optional type so that it is not required.
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public struct Root: Instantiable {
					    public init(\(rootProperties.joined(separator: ", "))) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					\(rootProperties.map { "    @Instantiated let \($0)" }.joined(separator: "\n"))
					}
					""",
					"""
					@Instantiable
					public struct Ping: Instantiable {
					    public init(pong: Pong) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Received let pong: Pong
					}
					""",
					"""
					@Instantiable
					public struct Pong: Instantiable {
					    public init(pingBuilder: Instantiator<Ping>) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Received let pingBuilder: Instantiator<Ping>
					}
					""",
				] + layerFiles,
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
				skipCompileVerification: true,
			)
		}
	}

	// No time limit; see `run_generatesCodeWithinTimeLimit_whenReceivedDependenciesFormDeepChainOfDiamonds`.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_throwsReceivedCycleErrorWithinTimeLimit_whenEveryReceivedAliasPathFromEarlierSiblingsEndsInReceivedCycleOfLazyCycles() async {
		// Each layer holds a Left and a Right service that instantiate Instantiators of each other and
		// receive aliases of the Instantiators of the two services of the next layer. The last layer's
		// services receive an alias of Ping's Instantiator, Pong receives it too, and Ping receives an alias
		// of Pong. Root declares the aliases of the last layer first.
		let layerCount = 40
		let layerFiles = (0..<layerCount).flatMap { layer in
			let receivedProperties = layer == layerCount - 1
				? ["pingAlias: Instantiator<Ping>"]
				: ["left\(layer + 1)Alias: Instantiator<Left\(layer + 1)>", "right\(layer + 1)Alias: Instantiator<Right\(layer + 1)>"]
			return [("Left\(layer)", "Right\(layer)"), ("Right\(layer)", "Left\(layer)")].map { type, otherType in
				let instantiatedProperty = "inner\(otherType)Builder: Instantiator<\(otherType)>"
				return """
				@Instantiable
				public struct \(type): Instantiable {
				    public init(\(([instantiatedProperty] + receivedProperties).joined(separator: ", "))) {
				        fatalError("SafeDI doesn't inspect the initializer body")
				    }

				    @Instantiated let \(instantiatedProperty)
				\(receivedProperties.map { "    @Received let \($0)" }.joined(separator: "\n"))
				}
				"""
			}
		}
		func alias(_ label: String, of fulfillingLabel: String, type: String) -> (property: String, declaration: String) {
			("\(label): \(type)", "@Received(fulfilledByDependencyNamed: \"\(fulfillingLabel)\", ofType: \(type).self) let \(label): \(type)")
		}
		let rootBuilders = (0..<layerCount).flatMap { ["left\($0)Builder: Instantiator<Left\($0)>", "right\($0)Builder: Instantiator<Right\($0)>"] } + ["pingBuilder: Instantiator<Ping>", "pong: Pong"]
		let rootAliases = (0..<layerCount).reversed().flatMap { layer in
			["Left\(layer)", "Right\(layer)"].map { type in
				let label = type.prefix(1).lowercased() + type.dropFirst()
				return alias("\(label)Alias", of: "\(label)Builder", type: "Instantiator<\(type)>")
			}
		}
			+ [
				alias("pingAlias", of: "pingBuilder", type: "Instantiator<Ping>"),
				alias("pongAlias", of: "pong", type: "Pong"),
			]
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Pong.swift"]):7:5: error: Dependency cycle: @Instantiated `pingBuilder: Instantiator<Ping>` -> @Received `pongAlias: Pong` -> @Received `pingAlias: Instantiator<Ping>` -> @Received `pingBuilder: Instantiator<Ping>`. `pingBuilder: Instantiator<Ping>` is received while it is still being instantiated. Remove this @Received property, or receive it with `onlyIfAvailable: true` and an optional type so that it is not required.
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public struct Root: Instantiable {
					    public init(\((rootBuilders + rootAliases.map(\.property)).joined(separator: ", "))) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					\(rootBuilders.map { "    @Instantiated let \($0)" }.joined(separator: "\n"))
					\(rootAliases.map { "    \($0.declaration)" }.joined(separator: "\n"))
					}
					""",
					"""
					@Instantiable
					public struct Ping: Instantiable {
					    public init(pongAlias: Pong) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Received let pongAlias: Pong
					}
					""",
					"""
					@Instantiable
					public struct Pong: Instantiable {
					    public init(pingAlias: Instantiator<Ping>) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Received let pingAlias: Instantiator<Ping>
					}
					""",
				] + layerFiles,
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
				skipCompileVerification: true,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_onCodeWithUnfulfillableAliasedReceivedPropertyName_throwsError() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["DefaultAuthService.swift"]):11:5: error: @Received property `networkService2: NetworkService` is not @Instantiated or @Forwarded in chain: RootViewController -> DefaultAuthService. Did you mean `networkService: NetworkService`?
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					import Foundation

					public protocol NetworkService {}

					@Instantiable(fulfillingAdditionalTypes: [NetworkService.self])
					public final class DefaultNetworkService: NetworkService, Instantiable {
					    public init() {}
					}
					""",
					"""
					import UIKit

					@Instantiable(isRoot: true)
					public final class RootViewController: UIViewController, Instantiable {
					    @Instantiated let networkService: NetworkService

					    @Instantiated let authService: AuthService
					}
					""",
					"""
					public protocol AuthService {
					    func login(username: String, password: String) async -> User
					}

					@Instantiable(fulfillingAdditionalTypes: [AuthService.self])
					public final class DefaultAuthService: AuthService, Instantiable {
					    public func login(username: String, password: String) async -> User {
					        User(username: username)
					    }

					    @Received(fulfilledByDependencyNamed: "networkService2", ofType: NetworkService.self) let networking: NetworkService
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_onCodeWithUnfulfillableAliasedReceivedPropertyType_throwsError() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["DefaultAuthService.swift"]):11:5: error: @Received property `networkService: NetworkService2` is not @Instantiated or @Forwarded in chain: RootViewController -> DefaultAuthService. Did you mean `networkService: NetworkService`?
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					import Foundation

					public protocol NetworkService {}

					@Instantiable(fulfillingAdditionalTypes: [NetworkService.self])
					public final class DefaultNetworkService: NetworkService, Instantiable {
					    public init() {}
					}
					""",
					"""
					import UIKit

					@Instantiable(isRoot: true)
					public final class RootViewController: UIViewController, Instantiable {
					    @Instantiated let networkService: NetworkService

					    @Instantiated let authService: AuthService
					}
					""",
					"""
					public protocol AuthService {
					    func login(username: String, password: String) async -> User
					}

					@Instantiable(fulfillingAdditionalTypes: [AuthService.self])
					public final class DefaultAuthService: AuthService, Instantiable {
					    public func login(username: String, password: String) async -> User {
					        User(username: username)
					    }

					    @Received(fulfilledByDependencyNamed: "networkService", ofType: NetworkService2.self) let networking: NetworkService
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_onCodeWhereAliasedReceivedPropertyRefersToCurrentInstantiable_throwsError() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["DefaultAuthService.swift"]):13:5: error: Dependency cycle: @Instantiated `authService: AuthService` -> @Received `authService: AuthService`. `authService: AuthService` is received while it is still being instantiated. Remove this @Received property, or receive it with `onlyIfAvailable: true` and an optional type so that it is not required.
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					public struct User {
					    public init(username: String) {}
					}
					""",
					"""
					public protocol NetworkService {}

					@Instantiable(fulfillingAdditionalTypes: [NetworkService.self])
					public final class DefaultNetworkService: NetworkService, Instantiable {
					    public init() {}
					}
					""",
					"""
					public protocol AuthService {
					    func login(username: String, password: String) async -> User
					}

					@Instantiable(fulfillingAdditionalTypes: [AuthService.self])
					public final class DefaultAuthService: AuthService, Instantiable {
					    public func login(username: String, password: String) async -> User {
					        User(username: username)
					    }

					    @Instantiated let networkService: NetworkService

					    @Received(fulfilledByDependencyNamed: "authService", ofType: AuthService.self) let renamedAuthService: AuthService
					}
					""",
					"""
					import UIKit

					@Instantiable(isRoot: true)
					public final class RootViewController: UIViewController, Instantiable {
					    public init(authService: AuthService, loggedInViewControllerBuilder: Instantiator<LoggedInViewController>) {
					        self.authService = authService
					        self.loggedInViewControllerBuilder = loggedInViewControllerBuilder
					        super.init(nibName: nil, bundle: nil)
					    }

					    @Instantiated let authService: AuthService
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_onCodeWithUnfulfillableReceivedPropertyOnExtendedInstantiatedType_throwsError() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["File.swift"]):5:29: error: @Received property `urlSession: URLSession` is not @Instantiated or @Forwarded in chain: RootViewController -> URLSessionWrapper. No @Instantiable declaration fulfills `URLSession`, so SafeDI cannot instantiate it. Decorate `URLSession`, or an extension of it, with @Instantiable, or list `URLSession` in the `fulfillingAdditionalTypes` of an @Instantiable type that conforms to it, and declare `@Instantiated let urlSession: URLSession` on `RootViewController` or on another type in the chain to fix. Or declare `@Forwarded let urlSession: URLSession` on a type below `RootViewController` in the chain, and pass the value to the `Instantiator` that builds that type.
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					import URLSessionWrapper

					@Instantiable
					extension URLSessionWrapper: Instantiable {
					    public func instantiate(urlSession: URLSession) -> URLSessionWrapper {
					        URLSessionWrapper(urlSession)
					    }
					}
					""",
					"""
					import UIKit

					@Instantiable(isRoot: true)
					public final class RootViewController: UIViewController, Instantiable {
					    @Instantiated let urlSessionWrapper: URLSessionWrapper
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_onCodeWithDuplicateInstantiableNames_throwsError() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["RootViewController.swift"]):3:1: error: Found multiple @Instantiable types or extensions that fulfill `RootViewController`. Each type can be fulfilled by only one @Instantiable declaration, across all modules. If they are different types, rename one. If they are one type, keep one, and remove the others’ @Instantiable.
				\(fixtures["RootViewController_2.swift"]):3:1: error: Found multiple @Instantiable types or extensions that fulfill `RootViewController`. Each type can be fulfilled by only one @Instantiable declaration, across all modules. If they are different types, rename one. If they are one type, keep one, and remove the others’ @Instantiable.
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					import UIKit

					@Instantiable
					public final class RootViewController: UIViewController, Instantiable {}
					""",
					"""
					import UIKit

					@Instantiable
					public final class RootViewController: UIViewController, Instantiable {}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_onCodeWithDuplicateInstantiableNamesWhereOneIsRoot_throwsError() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["RootViewController.swift"]):3:1: error: Found multiple @Instantiable types or extensions that fulfill `RootViewController`. Each type can be fulfilled by only one @Instantiable declaration, across all modules. If they are different types, rename one. If they are one type, keep one, and remove the others’ @Instantiable.
				\(fixtures["RootViewController_2.swift"]):3:1: error: Found multiple @Instantiable types or extensions that fulfill `RootViewController`. Each type can be fulfilled by only one @Instantiable declaration, across all modules. If they are different types, rename one. If they are one type, keep one, and remove the others’ @Instantiable.
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					import UIKit

					@Instantiable(isRoot: true)
					public final class RootViewController: UIViewController, Instantiable {}
					""",
					"""
					import UIKit

					@Instantiable
					public final class RootViewController: UIViewController, Instantiable {}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_onCodeWithDuplicateInstantiableNamesViaDeclarationAndExtension_throwsError() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["File.swift"]):3:1: error: Found multiple @Instantiable types or extensions that fulfill `RootViewController`. Each type can be fulfilled by only one @Instantiable declaration, across all modules. If `RootViewController` names different types, rename one. If it names one type, keep one, and remove `RootViewController` from the others’ `fulfillingAdditionalTypes` or remove their @Instantiable.
				\(fixtures["RootViewController.swift"]):3:1: error: Found multiple @Instantiable types or extensions that fulfill `RootViewController`. Each type can be fulfilled by only one @Instantiable declaration, across all modules. If `RootViewController` names different types, rename one. If it names one type, keep one, and remove `RootViewController` from the others’ `fulfillingAdditionalTypes` or remove their @Instantiable.
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					import UIKit

					@Instantiable
					public final class RootViewController: UIViewController, Instantiable {}
					""",
					"""
					import UIKit

					@Instantiable
					extension RootViewController: Instantiable {
					    public static func instantiate() -> RootViewController {
					        RootViewController()
					    }
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_onCodeWithDuplicateInstantiableNamesViaDeclarationAndExtensionWhereDeclarationIsRoot_throwsError() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["File.swift"]):3:1: error: Found multiple @Instantiable types or extensions that fulfill `RootViewController`. Each type can be fulfilled by only one @Instantiable declaration, across all modules. If `RootViewController` names different types, rename one. If it names one type, keep one, and remove `RootViewController` from the others’ `fulfillingAdditionalTypes` or remove their @Instantiable.
				\(fixtures["RootViewController.swift"]):3:1: error: Found multiple @Instantiable types or extensions that fulfill `RootViewController`. Each type can be fulfilled by only one @Instantiable declaration, across all modules. If `RootViewController` names different types, rename one. If it names one type, keep one, and remove `RootViewController` from the others’ `fulfillingAdditionalTypes` or remove their @Instantiable.
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					import UIKit

					@Instantiable(isRoot: true)
					public final class RootViewController: UIViewController, Instantiable {}
					""",
					"""
					import UIKit

					@Instantiable
					extension RootViewController: Instantiable {
					    public static func instantiate() -> RootViewController {
					        RootViewController()
					    }
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_onCodeWithDuplicateInstantiableNamesViaDeclarationAndExtensionWhereExtensionIsRoot_throwsError() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["File.swift"]):3:1: error: Found multiple @Instantiable types or extensions that fulfill `RootViewController`. Each type can be fulfilled by only one @Instantiable declaration, across all modules. If `RootViewController` names different types, rename one. If it names one type, keep one, and remove `RootViewController` from the others’ `fulfillingAdditionalTypes` or remove their @Instantiable.
				\(fixtures["RootViewController.swift"]):3:1: error: Found multiple @Instantiable types or extensions that fulfill `RootViewController`. Each type can be fulfilled by only one @Instantiable declaration, across all modules. If `RootViewController` names different types, rename one. If it names one type, keep one, and remove `RootViewController` from the others’ `fulfillingAdditionalTypes` or remove their @Instantiable.
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					import UIKit

					@Instantiable
					public final class RootViewController: UIViewController, Instantiable {}
					""",
					"""
					import UIKit

					@Instantiable(isRoot: true)
					extension RootViewController: Instantiable {
					    public static func instantiate() -> RootViewController {
					        RootViewController()
					    }
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_onCodeWithDuplicateInstantiableNamesViaExtension_throwsError() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["File.swift"]):3:1: error: Found multiple @Instantiable types or extensions that fulfill `UserDefaults`. Each type can be fulfilled by only one @Instantiable declaration, across all modules. If `UserDefaults` names different types, rename one. If it names one type, keep one, and remove `UserDefaults` from the others’ `fulfillingAdditionalTypes` or remove their @Instantiable.
				\(fixtures["File_2.swift"]):3:1: error: Found multiple @Instantiable types or extensions that fulfill `UserDefaults`. Each type can be fulfilled by only one @Instantiable declaration, across all modules. If `UserDefaults` names different types, rename one. If it names one type, keep one, and remove `UserDefaults` from the others’ `fulfillingAdditionalTypes` or remove their @Instantiable.
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					import Foundation

					@Instantiable
					extension UserDefaults: Instantiable {
					    public static func instantiate() -> UserDefaults {
					        .standard
					    }
					}
					""",
					"""
					import Foundation

					@Instantiable
					extension UserDefaults: Instantiable {
					    public static func instantiate(suiteName: String) -> UserDefaults {
					        UserDefaults(suiteName: suiteName)
					    }
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_onCodeWithDuplicateInstantiableFulfillment_throwsError() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["RootViewController.swift"]):3:1: error: Found multiple @Instantiable types or extensions that fulfill `UIViewController`. Each type can be fulfilled by only one @Instantiable declaration, across all modules. If `UIViewController` names different types, rename one. If it names one type, keep one, and remove `UIViewController` from the others’ `fulfillingAdditionalTypes` or remove their @Instantiable.
				\(fixtures["SplashViewController.swift"]):3:1: error: Found multiple @Instantiable types or extensions that fulfill `UIViewController`. Each type can be fulfilled by only one @Instantiable declaration, across all modules. If `UIViewController` names different types, rename one. If it names one type, keep one, and remove `UIViewController` from the others’ `fulfillingAdditionalTypes` or remove their @Instantiable.
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					import UIKit

					@Instantiable(isRoot: true, fulfillingAdditionalTypes: [UIViewController.self])
					public final class RootViewController: UIViewController, Instantiable {}
					""",
					"""
					import UIKit

					@Instantiable(fulfillingAdditionalTypes: [UIViewController.self])
					public final class SplashViewController: UIViewController, Instantiable {}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_onCodeWithCircularPropertyDependenciesImmediatelyInitialized_throwsError() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["C.swift"]):3:5: error: Dependency cycle: `A` -> `B` -> `C` -> `A`. SafeDI accepts a dependency cycle when one of the dependencies that instantiate along it is an @Instantiated instantiator, such as an `Instantiator` or `ErasedInstantiator`, which builds its type each time it is called. Change one of `a: A`, `b: B`, `c: C` to an instantiator.
				\(fixtures["A.swift"]):1:1: note: `A` is part of the cycle
				\(fixtures["B.swift"]):1:1: note: `B` is part of the cycle
				\(fixtures["C.swift"]):1:1: note: `C` is part of the cycle
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public final class Root: Instantiable {
					    @Instantiated let a: A
					}
					""",
					"""
					@Instantiable
					public final class A: Instantiable {
					    @Instantiated let b: B
					}
					""",
					"""
					@Instantiable
					public final class B: Instantiable {
					    @Instantiated let c: C
					}
					""",
					"""
					@Instantiable
					public final class C: Instantiable {
					    @Instantiated let a: A
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_onCodeWithCircularPropertyDependenciesImmediatelyInitializedWithMixOfReceivedAndInstantiated_throwsError() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Root.swift"]):14:2: error: Dependency cycle: `A` -> `C` -> `B` -> `A`. `B` receives `a: A`, which is still being built when `B` is built. Remove this @Received property, or receive it with `onlyIfAvailable: true` and an optional type so that it is not required.
				\(fixtures["Root.swift"]):7:1: note: `A` is part of the cycle
				\(fixtures["Root.swift"]):17:1: note: `C` is part of the cycle
				\(fixtures["Root.swift"]):12:1: note: `B` is part of the cycle
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public final class Root: Instantiable {
						@Instantiated public let a: A // A -> C -> Received B
						@Instantiated public let b: B // B -> Received A
					}

					@Instantiable
					public final class A: Instantiable {
						@Instantiated let c: C
					}

					@Instantiable
					public final class B: Instantiable {
						@Received public let a: A
					}

					@Instantiable
					public final class C: Instantiable {
						@Received public let b: B
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_onCodeWithCircularPropertyDependenciesImmediatelyInitializedAndReceived_throwsError() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["C.swift"]):3:5: error: Dependency cycle: `A` -> `B` -> `C` -> `A`. `C` receives `a: A`, which is still being built when `C` is built. Remove this @Received property, or receive it with `onlyIfAvailable: true` and an optional type so that it is not required.
				\(fixtures["A.swift"]):1:1: note: `A` is part of the cycle
				\(fixtures["B.swift"]):1:1: note: `B` is part of the cycle
				\(fixtures["C.swift"]):1:1: note: `C` is part of the cycle
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public final class Root: Instantiable {
					    @Instantiated let a: A
					}
					""",
					"""
					@Instantiable
					public final class A: Instantiable {
					    @Instantiated let b: B
					}
					""",
					"""
					@Instantiable
					public final class B: Instantiable {
					    @Instantiated let c: C
					}
					""",
					"""
					@Instantiable
					public final class C: Instantiable {
					    @Received let a: A
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_onCodeWithCircularPropertyDependenciesLazyInitializedAndReceived_rebindsInstantiatorInsideItsTree() async throws {
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(isRoot: true)
				public struct Root: Instantiable {
				    public init(aBuilder: Instantiator<A>) { self.aBuilder = aBuilder }
				    @Instantiated let aBuilder: Instantiator<A>
				}
				""",
				"""
				@Instantiable
				public struct A: Instantiable {
				    public init(bBuilder: Instantiator<B>) { self.bBuilder = bBuilder }
				    @Instantiated let bBuilder: Instantiator<B>
				}
				""",
				"""
				@Instantiable
				public struct B: Instantiable {
				    public init(cBuilder: Instantiator<C>) { self.cBuilder = cBuilder }
				    @Instantiated let cBuilder: Instantiator<C>
				}
				""",
				"""
				@Instantiable
				public struct C: Instantiable {
				    public init(aBuilder: Instantiator<A>) { self.aBuilder = aBuilder }
				    @Received let aBuilder: Instantiator<A>
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public init() {
			        func __safeDI_bBuilder(aBuilder: Instantiator<A>) -> B {
			            let cBuilder = Instantiator<C> {
			                __safeDI_cBuilder(aBuilder: aBuilder)
			            }
			            return B(cBuilder: cBuilder)
			        }
			        func __safeDI_cBuilder(aBuilder: Instantiator<A>) -> C {
			            C(aBuilder: aBuilder)
			        }
			        func __safeDI_aBuilder(aBuilder: Instantiator<A>) -> A {
			            let bBuilder = Instantiator<B> {
			                __safeDI_bBuilder(aBuilder: aBuilder)
			            }
			            return A(bBuilder: bBuilder)
			        }
			        func __safeDI_make_aBuilder() -> Instantiator<A> {
			            Instantiator<A> {
			                __safeDI_aBuilder(aBuilder: __safeDI_make_aBuilder())
			            }
			        }
			        let aBuilder = __safeDI_make_aBuilder()
			        self.init(aBuilder: aBuilder)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_onCodeWithCircularPropertyDependenciesLazyInitializedAndReceivedThroughAlias_rebindsInstantiatorForAliasInsideItsTree() async throws {
		// B, built inside `aBuilder`, receives `aBuilder` as `renamedBuilder`: `aBuilder`'s function wraps itself again,
		// and B's rename reads that wrapper.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(isRoot: true)
				public final class Root: Instantiable {
				    public init(aBuilder: Instantiator<A>) { self.aBuilder = aBuilder }
				    @Instantiated let aBuilder: Instantiator<A>
				}
				""",
				"""
				@Instantiable
				public final class A: Instantiable {
				    public init(bBuilder: Instantiator<B>) { self.bBuilder = bBuilder }
				    @Instantiated let bBuilder: Instantiator<B>
				}
				""",
				"""
				@Instantiable
				public final class B: Instantiable {
				    public init(renamedBuilder: Instantiator<A>) { self.renamedBuilder = renamedBuilder }
				    @Received(fulfilledByDependencyNamed: "aBuilder", ofType: Instantiator<A>.self) let renamedBuilder: Instantiator<A>
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_bBuilder(aBuilder: Instantiator<A>) -> B {
			            let renamedBuilder: Instantiator<A> = aBuilder // Declared as B.renamedBuilder
			            return B(renamedBuilder: renamedBuilder)
			        }
			        func __safeDI_aBuilder(aBuilder: Instantiator<A>) -> A {
			            let bBuilder = Instantiator<B> {
			                __safeDI_bBuilder(aBuilder: aBuilder)
			            }
			            return A(bBuilder: bBuilder)
			        }
			        func __safeDI_make_aBuilder() -> Instantiator<A> {
			            Instantiator<A> {
			                __safeDI_aBuilder(aBuilder: __safeDI_make_aBuilder())
			            }
			        }
			        let aBuilder = __safeDI_make_aBuilder()
			        self.init(aBuilder: aBuilder)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_onCodeWithCircularPropertyDependenciesImmediatelyInitializedAndReceivedThroughAlias_throwsError() async {
		// B, built inside `a`, requires `a` under the name `renamedA`. Unlike an alias only if available, which is
		// passed `nil`, it needs `a` before `a` exists, so the constant cycle is still rejected.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["B.swift"]):4:5: error: Dependency cycle: `A` -> `B` -> `A`. `B` receives `renamedA: A`, which is still being built when `B` is built. Remove this @Received property, or receive it with `onlyIfAvailable: true` and an optional type so that it is not required.
				\(fixtures["A.swift"]):1:1: note: `A` is part of the cycle
				\(fixtures["B.swift"]):1:1: note: `B` is part of the cycle
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public final class Root: Instantiable {
					    public init(a: A) { self.a = a }
					    @Instantiated let a: A
					}
					""",
					"""
					@Instantiable
					public final class A: Instantiable {
					    public init(b: B) { self.b = b }
					    @Instantiated let b: B
					}
					""",
					"""
					@Instantiable
					public final class B: Instantiable {
					    public init(renamedA: A) { self.renamedA = renamedA }
					    @Received(fulfilledByDependencyNamed: "a", ofType: A.self) let renamedA: A
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_onCodeWithCircularPropertyDependenciesImmediatelyInitializedWithVaryingNames_throwsError() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["A.swift"]):3:5: error: Dependency cycle: `B` -> `C` -> `A` -> `B`. SafeDI accepts a dependency cycle when one of the dependencies that instantiate along it is an @Instantiated instantiator, such as an `Instantiator` or `ErasedInstantiator`, which builds its type each time it is called. Change one of `b: B`, `c: C`, `a2: A` to an instantiator.
				\(fixtures["B.swift"]):1:1: note: `B` is part of the cycle
				\(fixtures["C.swift"]):1:1: note: `C` is part of the cycle
				\(fixtures["A.swift"]):1:1: note: `A` is part of the cycle
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public struct Root: Instantiable {
					    @Instantiated let a: A
					}
					""",
					"""
					@Instantiable
					public struct A: Instantiable {
					    @Instantiated let b: B
					}
					""",
					"""
					@Instantiable
					public struct B: Instantiable {
					    @Instantiated let c: C
					}
					""",
					"""
					@Instantiable
					public struct C: Instantiable {
					    @Instantiated let a2: A
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_onCodeWithCircularReceivedDependencies_throwsError() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["C.swift"]):3:5: error: Dependency cycle: @Instantiated `a: A` -> @Received `b: B` -> @Received `c: C` -> @Received `a: A`. `a: A` is received while it is still being instantiated. Remove this @Received property, or receive it with `onlyIfAvailable: true` and an optional type so that it is not required.
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public struct Root: Instantiable {
					    @Instantiated private let a: A
					    @Instantiated private let b: B
					    @Instantiated private let c: C
					}
					""",
					"""
					@Instantiable
					public struct A: Instantiable {
					    @Received private let b: B
					}
					""",
					"""
					@Instantiable
					public struct B: Instantiable {
					    @Received private let c: C
					}
					""",
					"""
					@Instantiable
					public struct C: Instantiable {
					    @Received private let a: A
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_onCodeWithCircularReceivedRenamedDependencies_throwsError() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["C.swift"]):3:5: error: Dependency cycle: @Instantiated `a: A` -> @Received `renamedB: B` -> @Received `c: C` -> @Received `a: A`. `a: A` is received while it is still being instantiated. Remove this @Received property, or receive it with `onlyIfAvailable: true` and an optional type so that it is not required.
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public struct Root: Instantiable {
					    @Instantiated private let a: A
					    @Instantiated private let b: B
					    @Received(fulfilledByDependencyNamed: "b", ofType: B.self) private let renamedB: B
					    @Instantiated private let c: C
					}
					""",
					"""
					@Instantiable
					public struct A: Instantiable {
					    @Received private let renamedB: B
					}
					""",
					"""
					@Instantiable
					public struct B: Instantiable {
					    @Received private let c: C
					}
					""",
					"""
					@Instantiable
					public struct C: Instantiable {
					    @Received private let a: A
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_onCodeWithMultipleCircularReceivedRenamedDependencies_throwsError() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["B.swift"]):3:5: error: Dependency cycle: @Instantiated `c: C` -> @Received `renamedB: B` -> @Received `c: C`. `c: C` is received while it is still being instantiated. Remove this @Received property, or receive it with `onlyIfAvailable: true` and an optional type so that it is not required.
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public struct Root: Instantiable {
					    @Instantiated private let a: A
					}
					""",
					"""
					@Instantiable
					public struct A: Instantiable {
					    @Instantiated private let b: B
					    @Received(fulfilledByDependencyNamed: "b", ofType: B.self) private let renamedB: B
					    @Instantiated private let c: C
					}
					""",
					"""
					@Instantiable
					public struct B: Instantiable {
					    @Received private let c: C
					}
					""",
					"""
					@Instantiable
					public struct C: Instantiable {
					    @Received private let renamedB: B
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_rebindsEachSiblingInstantiator_whenSiblingInstantiatorsOfInstantiatedParentReceiveEachOther() async throws {
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(isRoot: true)
				public struct Root: Instantiable {
				    public init(parentBuilder: Instantiator<Parent>) { self.parentBuilder = parentBuilder }
				    @Instantiated private let parentBuilder: Instantiator<Parent>
				}
				""",
				"""
				@Instantiable
				public struct Parent: Instantiable {
				    public init(aBuilder: Instantiator<A>, bBuilder: Instantiator<B>) {
				        self.aBuilder = aBuilder
				        self.bBuilder = bBuilder
				    }

				    @Instantiated private let aBuilder: Instantiator<A>
				    @Instantiated private let bBuilder: Instantiator<B>
				}
				""",
				"""
				@Instantiable
				public struct A: Instantiable {
				    public init(bBuilder: Instantiator<B>) { self.bBuilder = bBuilder }
				    @Received private let bBuilder: Instantiator<B>
				}
				""",
				"""
				@Instantiable
				public struct B: Instantiable {
				    public init(aBuilder: Instantiator<A>) { self.aBuilder = aBuilder }
				    @Received private let aBuilder: Instantiator<A>
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public init() {
			        func __safeDI_aBuilder(bBuilder: Instantiator<B>) -> A {
			            A(bBuilder: bBuilder)
			        }
			        func __safeDI_bBuilder(aBuilder: Instantiator<A>) -> B {
			            B(aBuilder: aBuilder)
			        }
			        func __safeDI_parentBuilder() -> Parent {
			            func __safeDI_make_aBuilder() -> Instantiator<A> {
			                Instantiator<A> {
			                    __safeDI_aBuilder(bBuilder: __safeDI_make_bBuilder())
			                }
			            }
			            func __safeDI_make_bBuilder() -> Instantiator<B> {
			                Instantiator<B> {
			                    __safeDI_bBuilder(aBuilder: __safeDI_make_aBuilder())
			                }
			            }
			            let aBuilder = __safeDI_make_aBuilder()
			            let bBuilder = __safeDI_make_bBuilder()
			            return Parent(aBuilder: aBuilder, bBuilder: bBuilder)
			        }
			        let parentBuilder = Instantiator<Parent>(__safeDI_parentBuilder)
			        self.init(parentBuilder: parentBuilder)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_rebindsSiblingInstantiatorForDeepestReceiver_whenSiblingInstantiatorIsReceivedBelowOtherSiblingsChildren() async throws {
		// Only `D`, below `B`, receives `aBuilder`; `B` and `C` receive nothing.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(isRoot: true)
				public struct Root: Instantiable {
				    public init(aBuilder: Instantiator<A>, bBuilder: Instantiator<B>) {
				        self.aBuilder = aBuilder
				        self.bBuilder = bBuilder
				    }

				    @Instantiated private let aBuilder: Instantiator<A>
				    @Instantiated private let bBuilder: Instantiator<B>
				}
				""",
				"""
				@Instantiable
				public struct A: Instantiable {
				    public init(bBuilder: Instantiator<B>) { self.bBuilder = bBuilder }
				    @Received private let bBuilder: Instantiator<B>
				}
				""",
				"""
				@Instantiable
				public struct B: Instantiable {
				    public init(c: C, d: D) {
				        self.c = c
				        self.d = d
				    }

				    @Instantiated private let c: C
				    @Instantiated private let d: D
				}
				""",
				"""
				@Instantiable
				public struct C: Instantiable {
				    public init() {}
				}
				""",
				"""
				@Instantiable
				public struct D: Instantiable {
				    public init(aBuilder: Instantiator<A>) { self.aBuilder = aBuilder }
				    @Received private let aBuilder: Instantiator<A>
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public init() {
			        func __safeDI_bBuilder(aBuilder: Instantiator<A>) -> B {
			            let c = C()
			            let d = D(aBuilder: aBuilder)
			            return B(c: c, d: d)
			        }
			        func __safeDI_aBuilder(bBuilder: Instantiator<B>) -> A {
			            A(bBuilder: bBuilder)
			        }
			        func __safeDI_make_aBuilder() -> Instantiator<A> {
			            Instantiator<A> {
			                __safeDI_aBuilder(bBuilder: __safeDI_make_bBuilder())
			            }
			        }
			        func __safeDI_make_bBuilder() -> Instantiator<B> {
			            Instantiator<B> {
			                __safeDI_bBuilder(aBuilder: __safeDI_make_aBuilder())
			            }
			        }
			        let aBuilder = __safeDI_make_aBuilder()
			        let bBuilder = __safeDI_make_bBuilder()
			        self.init(aBuilder: aBuilder, bBuilder: bBuilder)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_rebindsSiblingInstantiatorForRename_whenSiblingInstantiatorIsReceivedUnderAnotherName() async throws {
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(isRoot: true)
				public struct Root: Instantiable {
				    public init(aBuilder: Instantiator<A>, bBuilder: Instantiator<B>) {
				        self.aBuilder = aBuilder
				        self.bBuilder = bBuilder
				    }

				    @Instantiated private let aBuilder: Instantiator<A>
				    @Instantiated private let bBuilder: Instantiator<B>
				}
				""",
				"""
				@Instantiable
				public struct A: Instantiable {
				    public init(bBuilder: Instantiator<B>) { self.bBuilder = bBuilder }
				    @Received private let bBuilder: Instantiator<B>
				}
				""",
				"""
				@Instantiable
				public struct B: Instantiable {
				    public init(renamedABuilder: Instantiator<A>) { self.renamedABuilder = renamedABuilder }
				    @Received(fulfilledByDependencyNamed: "aBuilder", ofType: Instantiator<A>.self) private let renamedABuilder: Instantiator<A>
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public init() {
			        func __safeDI_bBuilder(aBuilder: Instantiator<A>) -> B {
			            let renamedABuilder: Instantiator<A> = aBuilder // Declared as B.renamedABuilder
			            return B(renamedABuilder: renamedABuilder)
			        }
			        func __safeDI_aBuilder(bBuilder: Instantiator<B>) -> A {
			            A(bBuilder: bBuilder)
			        }
			        func __safeDI_make_aBuilder() -> Instantiator<A> {
			            Instantiator<A> {
			                __safeDI_aBuilder(bBuilder: __safeDI_make_bBuilder())
			            }
			        }
			        func __safeDI_make_bBuilder() -> Instantiator<B> {
			            Instantiator<B> {
			                __safeDI_bBuilder(aBuilder: __safeDI_make_aBuilder())
			            }
			        }
			        let aBuilder = __safeDI_make_aBuilder()
			        let bBuilder = __safeDI_make_bBuilder()
			        self.init(aBuilder: aBuilder, bBuilder: bBuilder)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_rebindsSiblingInstantiatorForDeepestReceiver_whenLazyCycleWithoutReceiverPrecedesIt() async throws {
		// `C` instantiates an Instantiator of itself, so the search for the receiver of `aBuilder`
		// below `B` must leave that cycle to reach `D`.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(isRoot: true)
				public struct Root: Instantiable {
				    public init(aBuilder: Instantiator<A>, bBuilder: Instantiator<B>) {
				        self.aBuilder = aBuilder
				        self.bBuilder = bBuilder
				    }

				    @Instantiated private let aBuilder: Instantiator<A>
				    @Instantiated private let bBuilder: Instantiator<B>
				}
				""",
				"""
				@Instantiable
				public struct A: Instantiable {
				    public init(bBuilder: Instantiator<B>) { self.bBuilder = bBuilder }
				    @Received private let bBuilder: Instantiator<B>
				}
				""",
				"""
				@Instantiable
				public struct B: Instantiable {
				    public init(cBuilder: Instantiator<C>, d: D) {
				        self.cBuilder = cBuilder
				        self.d = d
				    }

				    @Instantiated private let cBuilder: Instantiator<C>
				    @Instantiated private let d: D
				}
				""",
				"""
				@Instantiable
				public struct C: Instantiable {
				    public init(cBuilder: Instantiator<C>) { self.cBuilder = cBuilder }
				    @Instantiated private let cBuilder: Instantiator<C>
				}
				""",
				"""
				@Instantiable
				public struct D: Instantiable {
				    public init(aBuilder: Instantiator<A>) { self.aBuilder = aBuilder }
				    @Received private let aBuilder: Instantiator<A>
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public init() {
			        func __safeDI_bBuilder(aBuilder: Instantiator<A>) -> B {
			            let cBuilder = Instantiator<C>(__safeDI_cBuilder)
			            let d = D(aBuilder: aBuilder)
			            return B(cBuilder: cBuilder, d: d)
			        }
			        func __safeDI_cBuilder() -> C {
			            let cBuilder = Instantiator<C>(__safeDI_cBuilder)
			            return C(cBuilder: cBuilder)
			        }
			        func __safeDI_aBuilder(bBuilder: Instantiator<B>) -> A {
			            A(bBuilder: bBuilder)
			        }
			        func __safeDI_make_aBuilder() -> Instantiator<A> {
			            Instantiator<A> {
			                __safeDI_aBuilder(bBuilder: __safeDI_make_bBuilder())
			            }
			        }
			        func __safeDI_make_bBuilder() -> Instantiator<B> {
			            Instantiator<B> {
			                __safeDI_bBuilder(aBuilder: __safeDI_make_aBuilder())
			            }
			        }
			        let aBuilder = __safeDI_make_aBuilder()
			        let bBuilder = __safeDI_make_bBuilder()
			        self.init(aBuilder: aBuilder, bBuilder: bBuilder)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_rebindsSiblingInstantiatorForUnshadowedReceiver_whenEarlierReceiverOfSiblingInstantiatorIsFulfilledByForwardedProperty() async throws {
		// `E` receives the `aBuilder` that `C` forwards, so only `D` receives Root's `aBuilder`.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(isRoot: true)
				public struct Root: Instantiable {
				    public init(aBuilder: Instantiator<A>, bBuilder: Instantiator<B>) {
				        self.aBuilder = aBuilder
				        self.bBuilder = bBuilder
				    }

				    @Instantiated private let aBuilder: Instantiator<A>
				    @Instantiated private let bBuilder: Instantiator<B>
				}
				""",
				"""
				@Instantiable
				public struct A: Instantiable {
				    public init(bBuilder: Instantiator<B>) { self.bBuilder = bBuilder }
				    @Received private let bBuilder: Instantiator<B>
				}
				""",
				"""
				@Instantiable
				public struct B: Instantiable {
				    public init(cBuilder: Instantiator<C>, d: D) {
				        self.cBuilder = cBuilder
				        self.d = d
				    }

				    @Instantiated private let cBuilder: Instantiator<C>
				    @Instantiated private let d: D
				}
				""",
				"""
				@Instantiable
				public struct C: Instantiable {
				    public init(aBuilder: Instantiator<A>, e: E) {
				        self.aBuilder = aBuilder
				        self.e = e
				    }

				    @Forwarded private let aBuilder: Instantiator<A>
				    @Instantiated private let e: E
				}
				""",
				"""
				@Instantiable
				public struct D: Instantiable {
				    public init(aBuilder: Instantiator<A>) { self.aBuilder = aBuilder }
				    @Received private let aBuilder: Instantiator<A>
				}
				""",
				"""
				@Instantiable
				public struct E: Instantiable {
				    public init(aBuilder: Instantiator<A>) { self.aBuilder = aBuilder }
				    @Received private let aBuilder: Instantiator<A>
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public init() {
			        func __safeDI_bBuilder(aBuilder: Instantiator<A>) -> B {
			            let cBuilder = Instantiator<C> {
			                __safeDI_cBuilder(aBuilder: $0)
			            }
			            let d = D(aBuilder: aBuilder)
			            return B(cBuilder: cBuilder, d: d)
			        }
			        func __safeDI_cBuilder(aBuilder: Instantiator<A>) -> C {
			            let e = E(aBuilder: aBuilder)
			            return C(aBuilder: aBuilder, e: e)
			        }
			        func __safeDI_aBuilder(bBuilder: Instantiator<B>) -> A {
			            A(bBuilder: bBuilder)
			        }
			        func __safeDI_make_aBuilder() -> Instantiator<A> {
			            Instantiator<A> {
			                __safeDI_aBuilder(bBuilder: __safeDI_make_bBuilder())
			            }
			        }
			        func __safeDI_make_bBuilder() -> Instantiator<B> {
			            Instantiator<B> {
			                __safeDI_bBuilder(aBuilder: __safeDI_make_aBuilder())
			            }
			        }
			        let aBuilder = __safeDI_make_aBuilder()
			        let bBuilder = __safeDI_make_bBuilder()
			        self.init(aBuilder: aBuilder, bBuilder: bBuilder)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_rebindsRenameOfSibling_whenSiblingInstantiatorReceivesRenameOfSiblingThatReceivesIt() async throws {
		// `aBuilder`'s tree receives `renamedBBuilder`, the root's rename of `bBuilder`, whose tree receives `aBuilder`:
		// `aBuilder`'s function binds the rename to a wrapper of `bBuilder`'s function.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(isRoot: true)
				public struct Root: Instantiable {
				    public init(renamedBBuilder: Instantiator<B>, aBuilder: Instantiator<A>, bBuilder: Instantiator<B>) {
				        self.renamedBBuilder = renamedBBuilder
				        self.aBuilder = aBuilder
				        self.bBuilder = bBuilder
				    }

				    @Received(fulfilledByDependencyNamed: "bBuilder", ofType: Instantiator<B>.self) private let renamedBBuilder: Instantiator<B>
				    @Instantiated private let aBuilder: Instantiator<A>
				    @Instantiated private let bBuilder: Instantiator<B>
				}
				""",
				"""
				@Instantiable
				public struct A: Instantiable {
				    public init(renamedBBuilder: Instantiator<B>) { self.renamedBBuilder = renamedBBuilder }
				    @Received private let renamedBBuilder: Instantiator<B>
				}
				""",
				"""
				@Instantiable
				public struct B: Instantiable {
				    public init(aBuilder: Instantiator<A>) { self.aBuilder = aBuilder }
				    @Received private let aBuilder: Instantiator<A>
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public init() {
			        func __safeDI_bBuilder(aBuilder: Instantiator<A>) -> B {
			            B(aBuilder: aBuilder)
			        }
			        func __safeDI_aBuilder(renamedBBuilder: Instantiator<B>) -> A {
			            A(renamedBBuilder: renamedBBuilder)
			        }
			        func __safeDI_make_aBuilder() -> Instantiator<A> {
			            Instantiator<A> {
			                __safeDI_aBuilder(renamedBBuilder: __safeDI_make_renamedBBuilder())
			            }
			        }
			        func __safeDI_make_bBuilder() -> Instantiator<B> {
			            Instantiator<B> {
			                __safeDI_bBuilder(aBuilder: __safeDI_make_aBuilder())
			            }
			        }
			        func __safeDI_make_renamedBBuilder() -> Instantiator<B> {
			            __safeDI_make_bBuilder()
			        }
			        let aBuilder = __safeDI_make_aBuilder()
			        let bBuilder = __safeDI_make_bBuilder()
			        let renamedBBuilder = __safeDI_make_renamedBBuilder()
			        self.init(renamedBBuilder: renamedBBuilder, aBuilder: aBuilder, bBuilder: bBuilder)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_rebindsRootsRenameInsideInstantiatorsFunction_whenInstantiatorReceivesRenameOfItselfDeclaredOnRoot() async throws {
		// `aBuilder`'s tree receives `renamedABuilder`, the root's rename of `aBuilder`, which `aBuilder`'s function binds
		// to a wrapper it makes again of itself.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(isRoot: true)
				public struct Root: Instantiable {
				    public init(aBuilder: Instantiator<A>, renamedABuilder: Instantiator<A>) {
				        fatalError("SafeDI doesn't inspect the initializer body")
				    }

				    @Instantiated private let aBuilder: Instantiator<A>
				    @Received(fulfilledByDependencyNamed: "aBuilder", ofType: Instantiator<A>.self) private let renamedABuilder: Instantiator<A>
				}
				""",
				"""
				@Instantiable
				public final class A: Instantiable {
				    public init(renamedABuilder: Instantiator<A>) { self.renamedABuilder = renamedABuilder }
				    @Received private let renamedABuilder: Instantiator<A>
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public init() {
			        func __safeDI_aBuilder(renamedABuilder: Instantiator<A>) -> A {
			            A(renamedABuilder: renamedABuilder)
			        }
			        func __safeDI_make_aBuilder() -> Instantiator<A> {
			            Instantiator<A> {
			                __safeDI_aBuilder(renamedABuilder: __safeDI_make_renamedABuilder())
			            }
			        }
			        func __safeDI_make_renamedABuilder() -> Instantiator<A> {
			            __safeDI_make_aBuilder()
			        }
			        let aBuilder = __safeDI_make_aBuilder()
			        let renamedABuilder = __safeDI_make_renamedABuilder()
			        self.init(aBuilder: aBuilder, renamedABuilder: renamedABuilder)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_throwsReceivedCycleErrorAtDeepestReceiver_whenConstantIsReceivedBelowItThroughAliasOfItself() async {
		// `a` is built with `c`, which is built with `renamedA`, which is assigned from `a`.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["C.swift"]):4:5: error: Dependency cycle: @Instantiated `a: A` -> @Received `renamedA: A` -> @Received `a: A`. `a: A` is received while it is still being instantiated. Remove this @Received property, or receive it with `onlyIfAvailable: true` and an optional type so that it is not required.
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public struct Root: Instantiable {
					    public init(middle: Middle) { self.middle = middle }
					    @Instantiated private let middle: Middle
					}
					""",
					"""
					@Instantiable
					public struct Middle: Instantiable {
					    public init(a: A, renamedA: A) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Instantiated private let a: A
					    @Received(fulfilledByDependencyNamed: "a", ofType: A.self) private let renamedA: A
					}
					""",
					"""
					@Instantiable
					public final class A: Instantiable {
					    public init(c: C) { self.c = c }
					    @Instantiated private let c: C
					}
					""",
					"""
					@Instantiable
					public final class C: Instantiable {
					    public init(renamedA: A) { self.renamedA = renamedA }
					    @Received private let renamedA: A
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_rebindsSiblingInstantiator_whenSiblingInstantiatorIsReceivedInsideLazyCycleOfEarlierSibling() async throws {
		// `bBuilder`'s tree receives `qBuilder`, which `A` receives below `B`'s `innerABuilder`, and `qBuilder`'s tree
		// receives `bBuilder`: each one's function wraps the other again. `A` and `B` instantiate one another lazily.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(isRoot: true)
				public struct Root: Instantiable {
				    public init(aBuilder: Instantiator<A>, bBuilder: Instantiator<B>, qBuilder: Instantiator<Q>) {
				        fatalError("SafeDI doesn't inspect the initializer body")
				    }

				    @Instantiated private let aBuilder: Instantiator<A>
				    @Instantiated private let bBuilder: Instantiator<B>
				    @Instantiated private let qBuilder: Instantiator<Q>
				}
				""",
				"""
				@Instantiable
				public struct A: Instantiable {
				    public init(innerBBuilder: Instantiator<B>, qBuilder: Instantiator<Q>) {
				        fatalError("SafeDI doesn't inspect the initializer body")
				    }

				    @Instantiated private let innerBBuilder: Instantiator<B>
				    @Received private let qBuilder: Instantiator<Q>
				}
				""",
				"""
				@Instantiable
				public struct B: Instantiable {
				    public init(innerABuilder: Instantiator<A>) { self.innerABuilder = innerABuilder }
				    @Instantiated private let innerABuilder: Instantiator<A>
				}
				""",
				"""
				@Instantiable
				public struct Q: Instantiable {
				    public init(bBuilder: Instantiator<B>) { self.bBuilder = bBuilder }
				    @Received private let bBuilder: Instantiator<B>
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public init() {
			        func __safeDI_bBuilder(qBuilder: Instantiator<Q>) -> B {
			            let innerABuilder = Instantiator<A> {
			                __safeDI_innerABuilder(qBuilder: qBuilder)
			            }
			            return B(innerABuilder: innerABuilder)
			        }
			        func __safeDI_innerABuilder(qBuilder: Instantiator<Q>) -> A {
			            let innerBBuilder = Instantiator<B> {
			                __safeDI_bBuilder(qBuilder: qBuilder)
			            }
			            return A(innerBBuilder: innerBBuilder, qBuilder: qBuilder)
			        }
			        func __safeDI_qBuilder(bBuilder: Instantiator<B>) -> Q {
			            Q(bBuilder: bBuilder)
			        }
			        func __safeDI_make_bBuilder() -> Instantiator<B> {
			            Instantiator<B> {
			                __safeDI_bBuilder(qBuilder: __safeDI_make_qBuilder())
			            }
			        }
			        func __safeDI_make_qBuilder() -> Instantiator<Q> {
			            Instantiator<Q> {
			                __safeDI_qBuilder(bBuilder: __safeDI_make_bBuilder())
			            }
			        }
			        let bBuilder = __safeDI_make_bBuilder()
			        let qBuilder = __safeDI_make_qBuilder()
			        let aBuilder = Instantiator<A> {
			            __safeDI_innerABuilder(qBuilder: qBuilder)
			        }
			        self.init(aBuilder: aBuilder, bBuilder: bBuilder, qBuilder: qBuilder)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_onCodeWithIncorrectErasedInstantiatorFirstGeneric_whenInstantiableHasSingleForwardedProperty_throwsError() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["RootViewController.swift"]):17:5: error: The first generic argument of `loggedInViewControllerBuilder: ErasedInstantiator<String, UIViewController>` on `RootViewController` must be the @Forwarded properties of `LoggedInViewController`, which it builds. Declare it as `ErasedInstantiator<User, UIViewController>`.
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					public struct User {}
					""",
					"""
					public protocol AuthService {
					    func login(username: String, password: String) async -> User
					}

					@Instantiable(fulfillingAdditionalTypes: [AuthService.self])
					public final class DefaultAuthService: AuthService, Instantiable {
					    public func login(username: String, password: String) async -> User {
					        User()
					    }

					    @Received let networkService: NetworkService
					}
					""",
					"""
					public protocol NetworkService {}

					@Instantiable(fulfillingAdditionalTypes: [NetworkService.self])
					public final class DefaultNetworkService: NetworkService, Instantiable {
					    public init() {}
					}
					""",
					"""
					import UIKit

					@Instantiable(isRoot: true)
					public final class RootViewController: UIViewController, Instantiable {
					    public init(authService: AuthService, networkService: NetworkService, loggedInViewControllerBuilder: ErasedInstantiator<String, UIViewController>) {
					        self.authService = authService
					        self.networkService = networkService
					        self.loggedInViewControllerBuilder = loggedInViewControllerBuilder
					        derivedValue = false
					        super.init(nibName: nil, bundle: nil)
					    }

					    @Instantiated let networkService: NetworkService

					    @Instantiated let authService: AuthService

					    @Instantiated(fulfilledByType: "LoggedInViewController")
					    let loggedInViewControllerBuilder: ErasedInstantiator<String, UIViewController>

					    private let derivedValue: Bool

					    func login(username: String, password: String) {
					        Task { @MainActor in
					            let loggedInViewController = loggedInViewControllerBuilder.instantiate(username)
					            pushViewController(loggedInViewController)
					        }
					    }
					}
					""",
					"""
					import UIKit

					@Instantiable
					public final class LoggedInViewController: UIViewController, Instantiable {
					    @Forwarded private let user: User

					    @Received let networkService: NetworkService
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_onCodeWithIncorrectErasedInstantiatorFirstGeneric_whenInstantiableHasMultipleForwardedProperty_throwsError() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["RootViewController.swift"]):17:5: error: The first generic argument of `loggedInViewControllerBuilder: ErasedInstantiator<String, UIViewController>` on `RootViewController` must be the @Forwarded properties of `LoggedInViewController`, which it builds. Declare it as `ErasedInstantiator<(user: User, userManager: UserManager), UIViewController>`.
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					public struct User {}
					""",
					"""
					public protocol AuthService {
					    func login(username: String, password: String) async -> User
					}

					@Instantiable(fulfillingAdditionalTypes: [AuthService.self])
					public final class DefaultAuthService: AuthService, Instantiable {
					    public func login(username: String, password: String) async -> User {
					        User()
					    }

					    @Received let networkService: NetworkService
					}
					""",
					"""
					public protocol NetworkService {}

					@Instantiable(fulfillingAdditionalTypes: [NetworkService.self])
					public final class DefaultNetworkService: NetworkService, Instantiable {
					    public init() {}
					}
					""",
					"""
					import UIKit

					@Instantiable(isRoot: true)
					public final class RootViewController: UIViewController, Instantiable {
					    public init(authService: AuthService, networkService: NetworkService, loggedInViewControllerBuilder: ErasedInstantiator<String, UIViewController>) {
					        self.authService = authService
					        self.networkService = networkService
					        self.loggedInViewControllerBuilder = loggedInViewControllerBuilder
					        derivedValue = false
					        super.init(nibName: nil, bundle: nil)
					    }

					    @Instantiated let networkService: NetworkService

					    @Instantiated let authService: AuthService

					    @Instantiated(fulfilledByType: "LoggedInViewController")
					    let loggedInViewControllerBuilder: ErasedInstantiator<String, UIViewController>

					    private let derivedValue: Bool

					    func login(username: String, password: String) {
					        Task { @MainActor in
					            let loggedInViewController = loggedInViewControllerBuilder.instantiate(username)
					            pushViewController(loggedInViewController)
					        }
					    }
					}
					""",
					"""
					import UIKit

					@Instantiable
					public final class LoggedInViewController: UIViewController, Instantiable {
					    @Forwarded private let user: User

					    @Forwarded private let userManager: UserManager

					    @Received let networkService: NetworkService
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_onCodeWithIncorrectErasedInstantiatorFirstGeneric_throwsErrorSuggestingNestedForwardedType_whenInstantiableForwardsNestedType() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Root.swift"]):7:5: error: The first generic argument of `childBuilder: ErasedInstantiator<Int, AnyChild>` on `Root` must be the @Forwarded properties of `Child`, which it builds. Declare it as `ErasedInstantiator<Feature.Configuration, AnyChild>`.
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public final class Root: Instantiable {
					    public init(childBuilder: ErasedInstantiator<Int, AnyChild>) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Instantiated(fulfilledByType: "Child", erasedToConcreteExistential: true) let childBuilder: ErasedInstantiator<Int, AnyChild>
					}
					""",
					"""
					public enum Feature {
					    public struct Configuration {}
					}

					public final class AnyChild {
					    public init(_ child: Child) {}
					}

					@Instantiable
					public final class Child: Instantiable {
					    public init(configuration: Feature.Configuration) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Forwarded let configuration: Feature.Configuration
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_onCodeWithIncorrectSendableErasedInstantiatorFirstGeneric_throwsErrorSuggestingSendableErasedInstantiator() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Root.swift"]):7:5: error: The first generic argument of `childBuilder: SendableErasedInstantiator<Int, AnyChild>` on `Root` must be the @Forwarded properties of `Child`, which it builds. Declare it as `SendableErasedInstantiator<String, AnyChild>`.
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public final class Root: Instantiable {
					    public init(childBuilder: SendableErasedInstantiator<Int, AnyChild>) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Instantiated(fulfilledByType: "Child", erasedToConcreteExistential: true) let childBuilder: SendableErasedInstantiator<Int, AnyChild>
					}
					""",
					"""
					@Instantiable
					public final class Child: Instantiable, Sendable {
					    public init(name: String) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Forwarded let name: String
					}

					public final class AnyChild: Sendable {
					    public init(_ child: Child) {}
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_onCodeWithIncorrectErasedInstantiatorFirstGeneric_throwsError_whenModuleDeclaresSeam() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Root.swift"]):7:5: error: The first generic argument of `childBuilder: ErasedInstantiator<Int, AnyChild>` on `Root` must be the @Forwarded properties of `Child`, which it builds. Declare it as `ErasedInstantiator<String, AnyChild>`.
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public final class Root: Instantiable {
					    public init(childBuilder: ErasedInstantiator<Int, AnyChild>) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Instantiated(fulfilledByType: "Child", erasedToConcreteExistential: true) let childBuilder: ErasedInstantiator<Int, AnyChild>
					}
					""",
					"""
					@Instantiable
					public final class Child: Instantiable {
					    public init(name: String) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Forwarded let name: String
					}

					public final class AnyChild {
					    public init(_ child: Child) {}
					}
					""",
					"""
					@Instantiable(generateDependencyTree: true)
					public final class Home: Instantiable {
					    public init() {}
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_reportsRootsOwnErasedInstantiatorFirst_whenRootAndTypeItBuildsEachDeclareIncorrectFirstGeneric() async {
		// `Root` and `S0`, which `Root` builds, each declare an erased builder whose first generic argument is wrong. The root's
		// own body is laid out first, so its `yBuilder` is the error reported, whatever the types are named; 2.4.5 reported
		// `S0`'s `xBuilder`. The person fixes both either way.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Root.swift"]):5:5: error: The first generic argument of `yBuilder: ErasedInstantiator<Int, AnyX>` on `Root` must be the @Forwarded properties of `Y`, which it builds. Declare it as `ErasedInstantiator<String, AnyX>`.
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public final class Root: Instantiable {
					    public init(s0Builder: Instantiator<S0>, yBuilder: ErasedInstantiator<Int, AnyX>) { self.s0Builder = s0Builder; self.yBuilder = yBuilder }
					    @Instantiated let s0Builder: Instantiator<S0>
					    @Instantiated(fulfilledByType: "Y", erasedToConcreteExistential: true) let yBuilder: ErasedInstantiator<Int, AnyX>
					}
					""",
					"""
					@Instantiable
					public final class S0: Instantiable {
					    public init(s0Builder: Instantiator<S0>, xBuilder: ErasedInstantiator<Int, AnyX>) { self.s0Builder = s0Builder; self.xBuilder = xBuilder }
					    @Instantiated let s0Builder: Instantiator<S0>
					    @Instantiated(fulfilledByType: "X", erasedToConcreteExistential: true) let xBuilder: ErasedInstantiator<Int, AnyX>
					}
					""",
					"""
					public protocol XProtocol {}
					public final class AnyX: XProtocol { public init(_ x: some XProtocol) {} }

					@Instantiable
					public final class X: XProtocol, Instantiable {
					    public init(name: String) { self.name = name }
					    @Forwarded let name: String
					}
					""",
					"""
					@Instantiable
					public final class Y: XProtocol, Instantiable {
					    public init(name: String) { self.name = name }
					    @Forwarded let name: String
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_onCodeWithManyRootsInCycles_throwsErrorOfEveryRootInSourceOrder() async {
		// Every one of the 200 roots builds its own cycle. A set of roots iterates in an order
		// that depends on the process's hash seed; every cycle is reported, in source order,
		// whichever order validates them.
		let suffixes = (0..<200).map { index in
			String(repeating: "0", count: 3 - String(index).count) + String(index)
		}
		let swiftFileContent = suffixes.map { suffix in
			"""
			@Instantiable(isRoot: true)
			public struct Root\(suffix): Instantiable {
			    public init(partner: Partner\(suffix)) { self.partner = partner }
			    @Instantiated let partner: Partner\(suffix)
			}
			@Instantiable
			public struct Partner\(suffix): Instantiable {
			    public init(other: Other\(suffix)) { self.other = other }
			    @Instantiated let other: Other\(suffix)
			}
			@Instantiable
			public struct Other\(suffix): Instantiable {
			    public init(partner: Partner\(suffix)) { self.partner = partner }
			    @Instantiated let partner: Partner\(suffix)
			}
			"""
		}.joined(separator: "\n")
		await assertThrowsError(
			diagnostics: { fixtures in
				// Each root and its cycle take fifteen lines.
				suffixes.enumerated().map { index, suffix in
					"""
					\(fixtures["Root000.swift"]):\(15 * index + 14):5: error: Dependency cycle: `Partner\(suffix)` -> `Other\(suffix)` -> `Partner\(suffix)`. SafeDI accepts a dependency cycle when one of the dependencies that instantiate along it is an @Instantiated instantiator, such as an `Instantiator` or `ErasedInstantiator`, which builds its type each time it is called. Change one of `partner: Partner\(suffix)`, `other: Other\(suffix)` to an instantiator.
					\(fixtures["Root000.swift"]):\(15 * index + 6):1: note: `Partner\(suffix)` is part of the cycle
					\(fixtures["Root000.swift"]):\(15 * index + 11):1: note: `Other\(suffix)` is part of the cycle
					"""
				}.joined(separator: "\n")
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [swiftFileContent],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	// MARK: Argument handling error tests

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func include_throwsErrorWhenCanNotCreateEnumerator() async throws {
		final class FailingFileFinder: FileFinder {
			func enumerator(
				at _: URL,
				includingPropertiesForKeys _: [URLResourceKey]?,
				options _: FileManager.DirectoryEnumerationOptions,
				errorHandler _: ((URL, any Error) -> Bool)?,
			) -> FileManager.DirectoryEnumerator? {
				nil
			}
		}
		let tool = try Generate.parse(["--include", "Fake"])
		await SafeDITool.$fileFinder.withValue(FailingFileFinder()) {
			await assertThrowsError("Could not list the Swift files in directory 'Fake'. Check that the directory exists and is readable.") {
				let mutableTool = tool
				try await mutableTool.run()
			}
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func include_throwsErrorWhenNoSwiftSourcesFilePathAndNoInclude() async throws {
		let tool = try Generate.parse([])
		await assertThrowsError("Must provide 'swift-sources-file-path' or '--include'.") {
			try await tool.run()
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func generate_throwsError_whenOutputDirectoryProvidedWithoutCSV() async throws {
		let outputDirectory = TestTemporaryDirectory.root.appendingPathComponent(UUID().uuidString)
		let tool = try Generate.parse([
			"--include", "SomeDir",
			"--output-directory", outputDirectory.path,
		])
		await assertThrowsError("--output-directory requires 'swift-sources-file-path'.") {
			try await tool.run()
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_throwsError_whenSendableInstantiatorSubtreeReceivesInstantiatorDeclaredOutsideIt() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Settings.swift"]):7:5: error: @Received property `childBuilder: Instantiator<Child>` cannot be received inside a `@Sendable` function in chain: Root -> Settings. SafeDI builds `settingsBuilder: SendableInstantiator<Settings>` on `Root` in a `@Sendable` function, which cannot capture `childBuilder: Instantiator<Child>` on `Root`, because `Instantiator<Child>` is not `Sendable`. Declare `childBuilder` on `Root`, and this property, as `SendableInstantiator<Child>` to fix. `SendableInstantiator<Child>` builds `Child` in a `@Sendable` function, so what the tree of `Child` receives from outside that function must be `Sendable` too. Or, where it need not be `Sendable`, declare `settingsBuilder` on `Root` as `Instantiator<Settings>`.
				\(fixtures["Root.swift"]):7:5: note: `childBuilder: Instantiator<Child>` is declared here
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public final class Root: Instantiable {
					    public init(childBuilder: Instantiator<Child>, settingsBuilder: SendableInstantiator<Settings>) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Instantiated let childBuilder: Instantiator<Child>
					    @Instantiated let settingsBuilder: SendableInstantiator<Settings>
					}
					""",
					"""
					@Instantiable
					public final class Child: Instantiable {
					    public init() {}
					}
					""",
					"""
					@Instantiable
					public final class Settings: Instantiable {
					    public init(childBuilder: Instantiator<Child>) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Received let childBuilder: Instantiator<Child>
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_throwsError_whenSendableLazilyInstantiatedSubtreeReceivesForwardedInstantiatorDeclaredOutsideIt() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Settings.swift"]):7:5: error: @Received property `childBuilder: Instantiator<Child>` cannot be received inside a `@Sendable` function in chain: Root -> Screen -> Settings. SafeDI builds `settings: SendableLazilyInstantiated<Settings>` on `Screen` in a `@Sendable` function, which cannot capture `childBuilder: Instantiator<Child>` on `Screen`, because `Instantiator<Child>` is not `Sendable`. Declare `childBuilder` on `Screen`, and this property, as `SendableInstantiator<Child>` to fix. `SendableInstantiator<Child>` builds `Child` in a `@Sendable` function, so what the tree of `Child` receives from outside that function must be `Sendable` too. Or, where it need not be `Sendable`, declare `settings` on `Screen` as `LazilyInstantiated<Settings>`.
				\(fixtures["Screen.swift"]):7:5: note: `childBuilder: Instantiator<Child>` is declared here
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public final class Root: Instantiable {
					    public init(screenBuilder: Instantiator<Screen>) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Instantiated let screenBuilder: Instantiator<Screen>
					}
					""",
					"""
					@Instantiable
					public final class Screen: Instantiable {
					    public init(childBuilder: Instantiator<Child>, settings: SendableLazilyInstantiated<Settings>) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Forwarded let childBuilder: Instantiator<Child>
					    @Instantiated let settings: SendableLazilyInstantiated<Settings>
					}
					""",
					"""
					@Instantiable
					public final class Child: Instantiable {
					    public init() {}
					}
					""",
					"""
					@Instantiable
					public final class Settings: Instantiable, @unchecked Sendable {
					    public init(childBuilder: Instantiator<Child>) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Received let childBuilder: Instantiator<Child>
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_throwsError_whenBuilderFunctionMadeSendableByCycleReceivesLazilyInstantiatedPropertyDeclaredOutsideIt() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["A.swift"]):7:5: error: @Received property `analytics: Analytics` cannot be received inside a `@Sendable` function in chain: Root -> A -> B -> A. SafeDI builds `bBuilder: SendableInstantiator<B>` on `A` in a `@Sendable` function, which cannot capture `analytics: LazilyInstantiated<Analytics>` on `Root`, because `LazilyInstantiated<Analytics>` is not `Sendable`. Declare `analytics` on `Root` as `SendableLazilyInstantiated<Analytics>` to fix. A `SendableLazilyInstantiated` requires its instance type, `Analytics`, to be `Sendable`. Or, where it need not be `Sendable`, declare `bBuilder` on `A` as `Instantiator<B>`.
				\(fixtures["Root.swift"]):7:5: note: `analytics: LazilyInstantiated<Analytics>` is declared here
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public final class Root: Instantiable {
					    public init(analytics: LazilyInstantiated<Analytics>, aBuilder: Instantiator<A>) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Instantiated let analytics: LazilyInstantiated<Analytics>
					    @Instantiated let aBuilder: Instantiator<A>
					}
					""",
					"""
					@Instantiable
					public final class Analytics: Instantiable {
					    public init() {}
					}
					""",
					"""
					@Instantiable
					public final class A: Instantiable {
					    public init(analytics: Analytics, bBuilder: SendableInstantiator<B>) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Received let analytics: Analytics
					    @Instantiated let bBuilder: SendableInstantiator<B>
					}
					""",
					"""
					@Instantiable
					public final class B: Instantiable {
					    public init(aBuilder: Instantiator<A>) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Instantiated let aBuilder: Instantiator<A>
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	// MARK: Manifest Validation Tests

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_writesFileWithoutCode_whenManifestListsFileThatDoesNotContainRoot() async throws {
		// The build system expects every output the manifest lists, so a listed file without a root,
		// such as one whose root is in an inactive `#if` clause, still gets a file.
		let swiftFile = TestTemporaryDirectory.root.appendingPathComponent(UUID().uuidString + ".swift")
		try """
		@Instantiable
		public struct NotRoot: Instantiable {
		    public init() {}
		}
		""".write(to: swiftFile, atomically: true, encoding: .utf8)
		let swiftFileCSV = TestTemporaryDirectory.root.appendingPathComponent(UUID().uuidString)
		try swiftFile.relativePath.write(to: swiftFileCSV, atomically: true, encoding: .utf8)
		let manifestFile = TestTemporaryDirectory.root.appendingPathComponent(UUID().uuidString + ".json")
		let outputFile = TestTemporaryDirectory.root.appendingPathComponent(UUID().uuidString + ".swift")
		let manifest = SafeDIToolManifest(dependencyTreeGeneration: [.init(inputFilePath: swiftFile.relativePath, outputFilePath: outputFile.relativePath)])
		try JSONEncoder().encode(manifest).write(to: manifestFile)
		let moduleInfoOutput = TestTemporaryDirectory.root.appendingPathComponent(UUID().uuidString + ".safedi")

		filesToDelete += [swiftFileCSV, swiftFile, manifestFile, outputFile, moduleInfoOutput]

		let tool = try Generate.parse([
			swiftFileCSV.relativePath,
			"--module-info-output", moduleInfoOutput.relativePath,
			"--module-name", "Example",
			"--swift-manifest", manifestFile.relativePath,
		])
		try await tool.run()

		#expect(try String(contentsOf: outputFile, encoding: .utf8) == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		""" + "\n")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_throwsError_whenRootExistsButNotInManifest() async throws {
		let swiftFile = TestTemporaryDirectory.root.appendingPathComponent(UUID().uuidString + ".swift")
		try """
		@Instantiable(isRoot: true)
		public struct Root: Instantiable {
		    public init(dep: Dep) { self.dep = dep }
		    @Instantiated let dep: Dep
		}
		@Instantiable
		public struct Dep: Instantiable {
		    public init() {}
		}
		""".write(to: swiftFile, atomically: true, encoding: .utf8)
		let swiftFileCSV = TestTemporaryDirectory.root.appendingPathComponent(UUID().uuidString)
		try swiftFile.relativePath.write(to: swiftFileCSV, atomically: true, encoding: .utf8)
		let manifestFile = TestTemporaryDirectory.root.appendingPathComponent(UUID().uuidString + ".json")
		let manifest = SafeDIToolManifest(dependencyTreeGeneration: [])
		try JSONEncoder().encode(manifest).write(to: manifestFile)
		let moduleInfoOutput = TestTemporaryDirectory.root.appendingPathComponent(UUID().uuidString + ".safedi")

		// A run that fails writes no module info.
		filesToDelete += [swiftFileCSV, swiftFile, manifestFile]

		await assertThrowsError(
			"Found @Instantiable(isRoot: true) in '\(swiftFile.relativePath)', but this file is not listed in the manifest’s dependencyTreeGeneration. SafeDI decides which files to generate before the build runs, listing every file that declares a root, a type that sets `generateDependencyTree: true` or `generateMock: true`, or a #SafeDIConfiguration in any clause of its `#if` blocks, so the file most likely changed after that decision; building again lists it. A hand-written manifest must list the file, or the type must not be a root.",
		) {
			let tool = try Generate.parse([
				swiftFileCSV.relativePath,
				"--module-info-output", moduleInfoOutput.relativePath,
				"--module-name", "Example",
				"--swift-manifest", manifestFile.relativePath,
			])
			try await tool.run()
		}
		#expect(!FileManager.default.fileExists(atPath: moduleInfoOutput.path))
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_throwsError_whenMockGeneratingTypeExistsButNotInManifest() async throws {
		let swiftFile = try writeTemporarySwiftFile("""
		@Instantiable(generateMock: true)
		public struct Service: Instantiable {
		    public init() {}
		}
		""")

		await assertThrowsError(
			"Found @Instantiable(generateMock: true) on `Service` in '\(swiftFile.relativePath)', but this file is not listed in the manifest’s mockGeneration. \(Self.manifestPlanningExplanation) A hand-written manifest must list the file, or the type must not set `generateMock: true`.",
		) {
			try await generate(swiftFile, manifest: SafeDIToolManifest(
				dependencyTreeGeneration: [],
				mockScopedFilePaths: [swiftFile.relativePath],
			))
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_throwsError_whenDependencyTreeTypeExistsButNotInManifest() async throws {
		let swiftFile = try writeTemporarySwiftFile("""
		@Instantiable(generateDependencyTree: true)
		public struct Screen: Instantiable {
		    public init(session: Session) {
		        self.session = session
		    }

		    @Instantiated let session: Session
		}

		@Instantiable
		public struct Session: Instantiable {
		    public init() {}
		}
		""")

		await assertThrowsError(
			"Found @Instantiable(generateDependencyTree: true) on `Screen` in '\(swiftFile.relativePath)', but this file is not listed in the manifest’s dependencyTreeGeneration. \(Self.manifestPlanningExplanation) A hand-written manifest must list the file, or the type must not set `generateDependencyTree: true`.",
		) {
			try await generate(swiftFile, manifest: SafeDIToolManifest(
				dependencyTreeGeneration: [],
				mockScopedFilePaths: [swiftFile.relativePath],
			))
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_throwsError_whenConfigurationExistsButNotInManifest() async throws {
		let swiftFile = try writeTemporarySwiftFile("""
		#SafeDIConfiguration()
		""")

		await assertThrowsError(
			"Found #SafeDIConfiguration in '\(swiftFile.relativePath)', but this file is not listed in the manifest’s configurationFilePaths. \(Self.manifestPlanningExplanation) A hand-written manifest must list the file.",
		) {
			try await generate(swiftFile, manifest: SafeDIToolManifest(
				dependencyTreeGeneration: [],
				mockScopedFilePaths: [swiftFile.relativePath],
			))
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_throwsError_whenMockScopedFilePathsSpellsOneFileTwoWays() async throws {
		let swiftFile = try writeTemporarySwiftFileInProjectDirectory(named: "SafeDIConfiguration.swift", """
		#SafeDIConfiguration()
		""")

		await assertThrowsError(
			"The manifest’s mockScopedFilePaths lists one file as both './SafeDIConfiguration.swift' and 'SafeDIConfiguration.swift'. A hand-written manifest must list each file once, spelled as its configurationFilePaths and mockGeneration spell it.",
		) {
			try await generate(swiftFile, manifest: SafeDIToolManifest(
				dependencyTreeGeneration: [],
				configurationFilePaths: ["SafeDIConfiguration.swift"],
				mockScopedFilePaths: ["SafeDIConfiguration.swift", "./SafeDIConfiguration.swift"],
				projectRoot: swiftFile.deletingLastPathComponent().path,
			))
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_throwsError_whenDependencyTreeAndMockEntriesShareOutputFilePath() async throws {
		let swiftFile = try writeTemporarySwiftFile("""
		@Instantiable(isRoot: true, generateMock: true)
		public struct Root: Instantiable {
		    public init() {}
		}
		""")
		let outputFilePath = temporaryOutputFilePath(named: "Root+SafeDI.swift")

		await assertThrowsError(
			"The manifest’s dependencyTreeGeneration entry for '\(swiftFile.relativePath)' and its mockGeneration entry for '\(swiftFile.relativePath)' both write '\(outputFilePath)'. A hand-written manifest must name a different file for each.",
		) {
			try await generate(swiftFile, manifest: SafeDIToolManifest(
				dependencyTreeGeneration: [.init(inputFilePath: swiftFile.relativePath, outputFilePath: outputFilePath)],
				mockGeneration: [.init(inputFilePath: swiftFile.relativePath, outputFilePath: outputFilePath)],
			))
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_doesNotThrow_whenMockScopedFilePathsListsOneFileTwiceWithOneSpelling() async throws {
		let swiftFile = try writeTemporarySwiftFileInProjectDirectory(named: "SafeDIConfiguration.swift", """
		#SafeDIConfiguration()
		""")

		try await generate(swiftFile, manifest: SafeDIToolManifest(
			dependencyTreeGeneration: [],
			configurationFilePaths: ["SafeDIConfiguration.swift"],
			mockScopedFilePaths: ["SafeDIConfiguration.swift", "SafeDIConfiguration.swift"],
			projectRoot: swiftFile.deletingLastPathComponent().path,
		))
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_throwsError_whenTwoMockEntriesShareOutputFilePath() async throws {
		let swiftFile = try writeTemporarySwiftFile("""
		#SafeDIConfiguration(additionalMocksToGenerate: ["Service"])

		@Instantiable(generateMock: true)
		public struct LocalService: Instantiable {
		    public init() {}
		}
		""")
		let outputFilePath = temporaryOutputFilePath(named: "Service+SafeDIMock.swift")

		await assertThrowsError(
			"The manifest’s mockGeneration entry for '\(swiftFile.relativePath)' and its mockGeneration entry for 'Service' both write '\(outputFilePath)'. A hand-written manifest must name a different file for each.",
		) {
			try await generate(swiftFile, manifest: SafeDIToolManifest(
				dependencyTreeGeneration: [],
				mockGeneration: [
					.init(inputFilePath: swiftFile.relativePath, outputFilePath: outputFilePath),
					.init(inputFilePath: "Service", outputFilePath: outputFilePath),
				],
				configurationFilePaths: [swiftFile.relativePath],
				additionalMocksToGenerate: ["Service"],
			))
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_throwsError_whenMockEntryAndMockConfigurationShareOutputFilePath() async throws {
		let swiftFile = try writeTemporarySwiftFile("""
		@Instantiable(generateMock: true)
		public struct Service: Instantiable {
		    public init() {}
		}
		""")
		let outputFilePath = temporaryOutputFilePath(named: "SafeDIMockConfiguration.swift")

		await assertThrowsError(
			"The manifest’s mockGeneration entry for '\(swiftFile.relativePath)' and its mockConfigurationOutputFilePath both write '\(outputFilePath)'. A hand-written manifest must name a different file for each.",
		) {
			try await generate(swiftFile, manifest: SafeDIToolManifest(
				dependencyTreeGeneration: [],
				mockGeneration: [.init(inputFilePath: swiftFile.relativePath, outputFilePath: outputFilePath)],
				mockConfigurationOutputFilePath: outputFilePath,
			))
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_throwsError_whenTwoEntriesSpellOneOutputFilePathTwoWays() async throws {
		let swiftFile = try writeTemporarySwiftFile("""
		@Instantiable(isRoot: true)
		public struct Root: Instantiable {
		    public init() {}
		}
		""")
		let outputFilePath = temporaryOutputFilePath(named: "Root+SafeDI.swift")
		let otherSpelling = (outputFilePath as NSString).deletingLastPathComponent + "/./Root+SafeDI.swift"

		await assertThrowsError(
			"The manifest’s dependencyTreeGeneration entry for '\(swiftFile.relativePath)' and its dependencyTreeGeneration entry for 'OtherRoot.swift' both write '\(outputFilePath)'. A hand-written manifest must name a different file for each.",
		) {
			try await generate(swiftFile, manifest: SafeDIToolManifest(
				dependencyTreeGeneration: [
					.init(inputFilePath: swiftFile.relativePath, outputFilePath: outputFilePath),
					.init(inputFilePath: "OtherRoot.swift", outputFilePath: otherSpelling),
				],
			))
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_throwsError_whenTwoEntriesNameOutputFilesThatDifferOnlyInLetterCase() async throws {
		let swiftFile = try writeTemporarySwiftFile("""
		@Instantiable(isRoot: true, generateMock: true)
		public struct Root: Instantiable {
		    public init() {}
		}
		""")
		let outputDirectory = try temporaryOutputDirectory()
		let outputFilePath = outputDirectory.appendingPathComponent("A.swift").path
		let otherOutputFilePath = outputDirectory.appendingPathComponent("a.swift").path

		await assertThrowsError(
			"The manifest’s dependencyTreeGeneration entry for '\(swiftFile.relativePath)' and its mockGeneration entry for '\(swiftFile.relativePath)' write '\(outputFilePath)' and '\(otherOutputFilePath)', which name one file on a volume that ignores letter case or Unicode normalization, as macOS’s does by default. A hand-written manifest must name a different file for each, ignoring letter case.",
		) {
			try await generate(swiftFile, manifest: SafeDIToolManifest(
				dependencyTreeGeneration: [.init(inputFilePath: swiftFile.relativePath, outputFilePath: outputFilePath)],
				mockGeneration: [.init(inputFilePath: swiftFile.relativePath, outputFilePath: otherOutputFilePath)],
			))
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_throwsError_whenTwoEntriesNameOneOutputFileThroughASymbolicLinkedDirectory() async throws {
		let swiftFile = try writeTemporarySwiftFile("""
		@Instantiable(isRoot: true, generateMock: true)
		public struct Root: Instantiable {
		    public init() {}
		}
		""")
		let outputDirectory = try temporaryOutputDirectory()
		let linkedOutputDirectory = TestTemporaryDirectory.root.appendingPathComponent(UUID().uuidString)
		try FileManager.default.createSymbolicLink(at: linkedOutputDirectory, withDestinationURL: outputDirectory)
		filesToDelete.append(linkedOutputDirectory)
		let outputFilePath = outputDirectory.appendingPathComponent("Root+SafeDI.swift").path

		await assertThrowsError(
			"The manifest’s dependencyTreeGeneration entry for '\(swiftFile.relativePath)' and its mockGeneration entry for '\(swiftFile.relativePath)' both write '\(outputFilePath)'. A hand-written manifest must name a different file for each.",
		) {
			try await generate(swiftFile, manifest: SafeDIToolManifest(
				dependencyTreeGeneration: [.init(inputFilePath: swiftFile.relativePath, outputFilePath: outputFilePath)],
				mockGeneration: [.init(inputFilePath: swiftFile.relativePath, outputFilePath: linkedOutputDirectory.appendingPathComponent("Root+SafeDI.swift").path)],
			))
		}
	}

	#if canImport(Darwin)
		@Test
		@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
		mutating func run_throwsError_whenTwoEntriesNameOneOutputFileUnderPrivateTmpAndTmpBeforeItExists() async throws {
			let swiftFile = try writeTemporarySwiftFile("""
			@Instantiable(isRoot: true, generateMock: true)
			public struct Root: Instantiable {
			    public init() {}
			}
			""")
			// `/tmp` is a symbolic link to `/private/tmp`. Foundation drops the `/private` only from a path that
			// names an existing file, and the output does not exist yet.
			let outputDirectoryName = UUID().uuidString
			let outputDirectory = URL(fileURLWithPath: "/private/tmp").appendingPathComponent(outputDirectoryName)
			try FileManager.default.createDirectory(at: outputDirectory, withIntermediateDirectories: true)
			filesToDelete.append(outputDirectory)
			let outputFilePath = "/private/tmp/\(outputDirectoryName)/Root+SafeDI.swift"

			await assertThrowsError(
				"The manifest’s dependencyTreeGeneration entry for '\(swiftFile.relativePath)' and its mockGeneration entry for '\(swiftFile.relativePath)' both write '\(outputFilePath)'. A hand-written manifest must name a different file for each.",
			) {
				try await generate(swiftFile, manifest: SafeDIToolManifest(
					dependencyTreeGeneration: [.init(inputFilePath: swiftFile.relativePath, outputFilePath: outputFilePath)],
					mockGeneration: [.init(inputFilePath: swiftFile.relativePath, outputFilePath: "/tmp/\(outputDirectoryName)/Root+SafeDI.swift")],
				))
			}
		}
	#endif

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_writesMock_whenManifestListsOneMockEntryTwice() async throws {
		let swiftFile = try writeTemporarySwiftFile("""
		@Instantiable(generateMock: true)
		public struct Service: Instantiable {
		    public init() {}
		}
		""")
		let outputDirectory = TestTemporaryDirectory.root.appendingPathComponent(UUID().uuidString)
		try FileManager.default.createDirectory(at: outputDirectory, withIntermediateDirectories: true)
		filesToDelete.append(outputDirectory)
		let outputFile = outputDirectory.appendingPathComponent("Service+SafeDIMock.swift")
		let entry = SafeDIToolManifest.InputOutputMap(inputFilePath: swiftFile.relativePath, outputFilePath: outputFile.path)

		try await generate(swiftFile, manifest: SafeDIToolManifest(
			dependencyTreeGeneration: [],
			mockGeneration: [entry, entry],
		))

		let mockFileContent = try String(contentsOf: outputFile, encoding: .utf8)
		#expect(mockFileContent == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Service {
		    static func mock() -> Service {
		        Service()
		    }
		}
		#endif
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_throwsError_whenConfiguredAdditionalMockIsNotInManifest() async throws {
		let swiftFile = try writeTemporarySwiftFile("""
		#SafeDIConfiguration(additionalMocksToGenerate: ["Service"])
		""")

		await assertThrowsError(
			"The #SafeDIConfiguration lists `Service` in additionalMocksToGenerate, but the manifest’s additionalMocksToGenerate does not. \(Self.manifestPlanningExplanation) A hand-written manifest must list the type in additionalMocksToGenerate and mockGeneration.",
		) {
			try await generate(swiftFile, manifest: SafeDIToolManifest(
				dependencyTreeGeneration: [],
				configurationFilePaths: [swiftFile.relativePath],
				mockScopedFilePaths: [swiftFile.relativePath],
			))
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_onCodeWithMultipleSafeDIConfigurations_throwsError() async {
		do {
			_ = try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					#SafeDIConfiguration()
					""",
					"""
					#SafeDIConfiguration(
					    mockConditionalCompilation: nil
					)
					""",
					"""
					@Instantiable
					public struct SimpleType: Instantiable {
					    public init() {}
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
			Issue.record("Did not throw error!")
		} catch let error as MultipleConfigurationsError {
			// `scan` throws before the harness records the fixture paths, so the diagnostics are compared by file name.
			let diagnostics = error.sourceDiagnostics.map {
				"\($0.location.map { "\(($0.filePath as NSString).lastPathComponent):\($0.position?.line ?? 0):\($0.position?.column ?? 0)" } ?? "nil"): \($0.severity.rawValue): \($0.message)"
			}
			#expect(diagnostics == [
				"File.swift:1:1: error: This module declares #SafeDIConfiguration 2 times, but a module can declare it at most once. Keep one and remove the others.",
				"File_2.swift:1:1: error: This module declares #SafeDIConfiguration 2 times, but a module can declare it at most once. Keep one and remove the others.",
			])
		} catch {
			Issue.record("Threw an unexpected error: \(error)")
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_writesConstantThatCallsEnclosingBuilder_whenPartiallyLazyInstantiationCycleExists() async throws {
		// `C`'s `a` closes the cycle `a -> b -> cBuilder -> a`, which an instantiator defers, by calling the function `Root`
		// builds `a` with.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(isRoot: true)
				public struct Root: Instantiable {
				    public init(a: A) {
				        fatalError("SafeDI doesn't inspect the initializer body")
				    }

				    @Instantiated let a: A
				}
				""",
				"""
				@Instantiable
				public struct A: Instantiable {
				    public init(b: B) {
				        fatalError("SafeDI doesn't inspect the initializer body")
				    }

				    @Instantiated let b: B
				}
				""",
				"""
				@Instantiable
				public struct B: Instantiable {
				    public init(cBuilder: Instantiator<C>) {
				        fatalError("SafeDI doesn't inspect the initializer body")
				    }

				    @Instantiated let cBuilder: Instantiator<C>
				}
				""",
				"""
				@Instantiable
				public struct C: Instantiable {
				    public init(a: A) {
				        fatalError("SafeDI doesn't inspect the initializer body")
				    }

				    @Instantiated let a: A
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public init() {
			        func __safeDI_a() -> A {
			            let b: B = __safeDI_b()
			            return A(b: b)
			        }
			        func __safeDI_b() -> B {
			            let cBuilder = Instantiator<C>(__safeDI_cBuilder)
			            return B(cBuilder: cBuilder)
			        }
			        func __safeDI_cBuilder() -> C {
			            let a: A = __safeDI_a()
			            return C(a: a)
			        }
			        let a: A = __safeDI_a()
			        self.init(a: a)
			    }
			}
			""",
		])
	}

	// MARK: Diagnostic Format Tests

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_throwsFailureExitCode_whenGenerationThrowsSourceLocatedError() async throws {
		// `run()` prints located errors in compiler format and replaces them with an `ExitCode`
		// so ArgumentParser exits non-zero without printing an `Error:`-prefixed copy.
		let fixtureDirectory = TestTemporaryDirectory.root.appendingPathComponent(UUID().uuidString)
		try FileManager.default.createDirectory(at: fixtureDirectory, withIntermediateDirectories: true)
		filesToDelete.append(fixtureDirectory)
		let firstFile = fixtureDirectory.appendingPathComponent("First.swift")
		let secondFile = fixtureDirectory.appendingPathComponent("Second.swift")
		for file in [firstFile, secondFile] {
			try """
			@Instantiable
			public struct Service: Instantiable {
			    public init() {}
			}
			""".write(to: file, atomically: true, encoding: .utf8)
		}
		let swiftFileCSV = fixtureDirectory.appendingPathComponent("InputSwiftFiles.csv")
		try "\(firstFile.path),\(secondFile.path)".write(to: swiftFileCSV, atomically: true, encoding: .utf8)

		let tool = try Generate.parse([swiftFileCSV.path])
		await #expect(throws: ExitCode.failure) {
			try await tool.run()
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_namesRootOfChainInFixHint_whenUnfulfillableReceivedPropertyHasNoSuggestedAlternatives() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Grandchild.swift"]):7:5: error: @Received property `missing: Missing` is not @Instantiated or @Forwarded in chain: Root -> Child -> Grandchild. No @Instantiable declaration fulfills `Missing`, so SafeDI cannot instantiate it. Decorate `Missing`, or an extension of it, with @Instantiable, or list `Missing` in the `fulfillingAdditionalTypes` of an @Instantiable type that conforms to it, and declare `@Instantiated let missing: Missing` on `Root` or on another type in the chain to fix. Or declare `@Forwarded let missing: Missing` on a type below `Root` in the chain, and pass the value to the `Instantiator` that builds that type.
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public struct Root: Instantiable {
					    public init(child: Child) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Instantiated let child: Child
					}
					""",
					"""
					@Instantiable
					public struct Child: Instantiable {
					    public init(grandchild: Grandchild) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Instantiated let grandchild: Grandchild
					}
					""",
					"""
					@Instantiable
					public struct Grandchild: Instantiable {
					    public init(missing: Missing) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Received let missing: Missing
					}

					public struct Missing {}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_omitsForwardingRemedy_whenReceivedTypeIsLessAccessibleThanReceiver() async {
		// A `public` type that forwards a `package` value cannot compile: its `ForwardedProperties` typealias must be
		// `public`, and could not name `Missing`.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Grandchild.swift"]):7:5: error: @Received property `missing: Missing` is not @Instantiated or @Forwarded in chain: Root -> Child -> Grandchild. No @Instantiable declaration fulfills `Missing`, so SafeDI cannot instantiate it. Decorate `Missing`, or an extension of it, with @Instantiable, or list `Missing` in the `fulfillingAdditionalTypes` of an @Instantiable type that conforms to it, and declare `@Instantiated let missing: Missing` on `Root` or on another type in the chain to fix.
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public struct Root: Instantiable {
					    public init(child: Child) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Instantiated let child: Child
					}
					""",
					"""
					@Instantiable
					public struct Child: Instantiable {
					    public init(grandchild: Grandchild) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Instantiated let grandchild: Grandchild
					}
					""",
					"""
					@Instantiable
					public struct Grandchild: Instantiable {
					    package init(missing: Missing) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Received let missing: Missing
					}

					package struct Missing {}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_offersForwardingRemedy_whenReceivedTypeIsAsAccessibleAsInternalReceiver() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Grandchild.swift"]):7:5: error: @Received property `missing: Missing` is not @Instantiated or @Forwarded in chain: Root -> Child -> Grandchild. No @Instantiable declaration fulfills `Missing`, so SafeDI cannot instantiate it. Decorate `Missing`, or an extension of it, with @Instantiable, or list `Missing` in the `fulfillingAdditionalTypes` of an @Instantiable type that conforms to it, and declare `@Instantiated let missing: Missing` on `Root` or on another type in the chain to fix. Or declare `@Forwarded let missing: Missing` on a type below `Root` in the chain, and pass the value to the `Instantiator` that builds that type.
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					struct Root: Instantiable {
					    init(child: Child) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Instantiated let child: Child
					}
					""",
					"""
					@Instantiable
					struct Child: Instantiable {
					    init(grandchild: Grandchild) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Instantiated let grandchild: Grandchild
					}
					""",
					"""
					@Instantiable
					struct Grandchild: Instantiable {
					    init(missing: Missing) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Received let missing: Missing
					}

					struct Missing {}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_reportsErrorAtEveryReferencingDeclaration_whenNoInstantiableFound() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Child.swift"]):7:5: error: No @Instantiable type or extension fulfills `Missing`, which @Instantiated property `missing: Missing` instantiates. Decorate `Missing`, or an extension of it, with @Instantiable, or list `Missing` in the `fulfillingAdditionalTypes` of an @Instantiable type that conforms to it. \(fulfillingDeclarationInTargetNotReadRemedy(for: "Missing"))
				\(fixtures["Root.swift"]):7:5: error: No @Instantiable type or extension fulfills `Missing`, which @Instantiated property `missing: Missing` instantiates. Decorate `Missing`, or an extension of it, with @Instantiable, or list `Missing` in the `fulfillingAdditionalTypes` of an @Instantiable type that conforms to it. \(fulfillingDeclarationInTargetNotReadRemedy(for: "Missing"))
				\(fixtures["Root.swift"]):9:5: error: No @Instantiable type or extension fulfills `Missing`, which @Instantiated property `otherMissing: Missing` instantiates. Decorate `Missing`, or an extension of it, with @Instantiable, or list `Missing` in the `fulfillingAdditionalTypes` of an @Instantiable type that conforms to it. \(fulfillingDeclarationInTargetNotReadRemedy(for: "Missing"))
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public struct Root: Instantiable {
					    public init(missing: Missing, child: Child, otherMissing: Missing) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Instantiated let missing: Missing
					    @Instantiated let child: Child
					    @Instantiated let otherMissing: Missing
					}
					""",
					"""
					@Instantiable
					public struct Child: Instantiable {
					    public init(missing: Missing) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Instantiated let missing: Missing
					}

					public struct Missing {}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_omitsCycleMemberNote_whenCycleMemberPropertyTypeIsNotAnInstantiableType() async {
		// `b: BProtocol` is fulfilled by `B` via `fulfilledByType`, but `B` does not declare that it fulfills
		// `BProtocol`, so no `@Instantiable` is registered for the property's type and no note can point at it.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["B.swift"]):7:5: error: Dependency cycle: `A` -> `BProtocol` -> `A`. SafeDI accepts a dependency cycle when one of the dependencies that instantiate along it is an @Instantiated instantiator, such as an `Instantiator` or `ErasedInstantiator`, which builds its type each time it is called. Change one of `a: A`, `b: BProtocol` to an instantiator.
				\(fixtures["A.swift"]):1:1: note: `A` is part of the cycle
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public struct Root: Instantiable {
					    public init(a: A) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Instantiated let a: A
					}
					""",
					"""
					@Instantiable
					public struct A: Instantiable {
					    public init(b: BProtocol) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Instantiated(fulfilledByType: "B") let b: BProtocol
					}

					public protocol BProtocol {}
					""",
					"""
					@Instantiable
					public struct B: Instantiable, BProtocol {
					    public init(a: A) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Instantiated let a: A
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	// MARK: Fix-It Tests

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_offersFixItRenamingProperty_whenUnfulfillableReceivedPropertyHasOneSuggestionOfSameType() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Child.swift"]):7:5: error: @Received property `shared2: SharedThing` is not @Instantiated or @Forwarded in chain: Root -> Child. Did you mean `shared: SharedThing`?
				\(fixtures["Child.swift"]):7:19-7:26: fixit: shared
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public struct Root: Instantiable {
					    public init(shared: SharedThing, child: Child) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Instantiated let shared: SharedThing
					    @Instantiated let child: Child
					}
					""",
					"""
					@Instantiable
					public struct Child: Instantiable {
					    public init(shared2: SharedThing) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Received let shared2: SharedThing
					}
					""",
					"""
					@Instantiable
					public struct SharedThing: Instantiable {
					    public init() {}
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_offersFixItRenamingParameter_whenUnfulfillableInstantiateParameterHasOneSuggestionOfSameType() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Child.swift"]):3:36: error: @Received property `shared2: SharedThing` is not @Instantiated or @Forwarded in chain: Root -> Child. Did you mean `shared: SharedThing`?
				\(fixtures["Child.swift"]):3:36-3:43: fixit: shared
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public struct Root: Instantiable {
					    public init(shared: SharedThing, child: Child) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Instantiated let shared: SharedThing
					    @Instantiated let child: Child
					}
					""",
					"""
					@Instantiable
					extension Child: Instantiable {
					    public static func instantiate(shared2: SharedThing) -> Child {
					        Child(shared: shared2)
					    }
					}

					public struct Child {
					    public init(shared: SharedThing) {}
					}
					""",
					"""
					@Instantiable
					public struct SharedThing: Instantiable {
					    public init() {}
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_offersFixItRenamingParameterInnerName_whenUnfulfillableInstantiateParameterHasAnOuterLabel() async {
		// The dependency's label is the parameter's inner name, so that is what the fix-it renames.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Child.swift"]):3:36: error: @Received property `shared3: SharedThing` is not @Instantiated or @Forwarded in chain: Root -> Child. Did you mean `shared: SharedThing`?
				\(fixtures["Child.swift"]):3:44-3:51: fixit: shared
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public struct Root: Instantiable {
					    public init(shared: SharedThing, child: Child) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Instantiated let shared: SharedThing
					    @Instantiated let child: Child
					}
					""",
					"""
					@Instantiable
					extension Child: Instantiable {
					    public static func instantiate(shared2 shared3: SharedThing) -> Child {
					        Child(shared: shared3)
					    }
					}

					public struct Child {
					    public init(shared: SharedThing) {}
					}
					""",
					"""
					@Instantiable
					public struct SharedThing: Instantiable {
					    public init() {}
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_offersNoFixIt_whenUnfulfillableReceivedPropertyHasSeveralSuggestionsOfSameType() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Child.swift"]):7:5: error: @Received property `shared2: SharedThing` is not @Instantiated or @Forwarded in chain: Root -> Child. Did you mean one of `sharedA: SharedThing`, `sharedB: SharedThing`?
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public struct Root: Instantiable {
					    public init(sharedA: SharedThing, sharedB: SharedThing, child: Child) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Instantiated let sharedA: SharedThing
					    @Instantiated let sharedB: SharedThing
					    @Instantiated let child: Child
					}
					""",
					"""
					@Instantiable
					public struct Child: Instantiable {
					    public init(shared2: SharedThing) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Received let shared2: SharedThing
					}
					""",
					"""
					@Instantiable
					public struct SharedThing: Instantiable {
					    public init() {}
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_offersFixItRetypingProperty_whenUnfulfillableReceivedPropertyHasOneSuggestionOfSameLabel() async {
		// The suggestion shares the property's label, so renaming the identifier would change nothing; the
		// fix-it rewrites the type annotation instead.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Child.swift"]):7:5: error: @Received property `shared: SharedThing` is not @Instantiated or @Forwarded in chain: Root -> Child. Did you mean `shared: OtherThing`?
				\(fixtures["Child.swift"]):7:27-7:38: fixit: OtherThing
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public struct Root: Instantiable {
					    public init(shared: OtherThing, child: Child) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Instantiated let shared: OtherThing
					    @Instantiated let child: Child
					}
					""",
					"""
					@Instantiable
					public struct Child: Instantiable {
					    public init(shared: SharedThing) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Received let shared: SharedThing
					}

					public struct SharedThing {}
					""",
					"""
					@Instantiable
					public struct OtherThing: Instantiable {
					    public init() {}
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_offersNoFixIt_whenUnfulfillableReceivedPropertyTypeIsModuleQualified() async {
		// The suggester matches on the least-qualified type, so `shared: SharedThing` is suggested, but
		// normalization does not unify `SharedModule.SharedThing` with `SharedThing`: label and type both
		// differ, so neither the rename nor the retype alone would fulfill the property, and no fix-it is offered.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Child.swift"]):7:5: error: @Received property `shared2: SharedModule.SharedThing` is not @Instantiated or @Forwarded in chain: Root -> Child. Did you mean `shared: SharedThing`?
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public struct Root: Instantiable {
					    public init(shared: SharedThing, child: Child) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Instantiated let shared: SharedThing
					    @Instantiated let child: Child
					}
					""",
					"""
					@Instantiable
					public struct Child: Instantiable {
					    public init(shared2: SharedModule.SharedThing) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Received let shared2: SharedModule.SharedThing
					}
					""",
					"""
					@Instantiable
					public struct SharedThing: Instantiable {
					    public init() {}
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_offersFixItRetypingParameter_whenUnfulfillableInstantiateParameterHasOneSuggestionOfSameLabel() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Child.swift"]):3:36: error: @Received property `shared: SharedThing` is not @Instantiated or @Forwarded in chain: Root -> Child. Did you mean `shared: OtherThing`?
				\(fixtures["Child.swift"]):3:44-3:55: fixit: OtherThing
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public struct Root: Instantiable {
					    public init(shared: OtherThing, child: Child) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Instantiated let shared: OtherThing
					    @Instantiated let child: Child
					}
					""",
					"""
					@Instantiable
					extension Child: Instantiable {
					    public static func instantiate(shared: SharedThing) -> Child {
					        Child(shared: shared)
					    }
					}

					public struct Child {
					    public init(shared: SharedThing) {}
					}

					public struct SharedThing {}
					""",
					"""
					@Instantiable
					public struct OtherThing: Instantiable {
					    public init() {}
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_offersNoFixIt_whenUnfulfillableReceivedPropertyHasSuggestionsOfSameLabelAndOfSameType() async {
		// Renaming to `sharedThing` and retyping to `OtherThing` would each fulfill the property, so the choice is
		// left to the user.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Child.swift"]):7:5: error: @Received property `shared: SharedThing` is not @Instantiated or @Forwarded in chain: Root -> Child. Did you mean one of `shared: OtherThing`, `sharedThing: SharedThing`?
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public struct Root: Instantiable {
					    public init(shared: OtherThing, sharedThing: SharedThing, child: Child) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Instantiated let shared: OtherThing
					    @Instantiated let sharedThing: SharedThing
					    @Instantiated let child: Child
					}
					""",
					"""
					@Instantiable
					public struct Child: Instantiable {
					    public init(shared: SharedThing) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Received let shared: SharedThing
					}
					""",
					"""
					@Instantiable
					public struct SharedThing: Instantiable {
					    public init() {}
					}
					""",
					"""
					@Instantiable
					public struct OtherThing: Instantiable {
					    public init() {}
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_offersFixItAddingOnlyIfAvailable_whenUnfulfillableOptionalReceivedPropertyHasNonOptionalSuggestionAmongSeveral() async {
		// The `onlyIfAvailable` hint names a single repair however many near-matches exist, so its fix-it is
		// offered even though several suggestions are found.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Child.swift"]):7:5: error: @Received property `thing: Thing?` is not @Instantiated or @Forwarded in chain: Root -> Child. The non-optional `thing: Thing` is available in chain. Did you mean to decorate this property with `@Received(onlyIfAvailable: true)`?
				\(fixtures["Child.swift"]):7:5-7:14: fixit: @Received(onlyIfAvailable: true)
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public struct Root: Instantiable {
					    public init(thing: Thing, otherThing: Thing, child: Child) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Instantiated let thing: Thing
					    @Instantiated let otherThing: Thing
					    @Instantiated let child: Child
					}
					""",
					"""
					@Instantiable
					public struct Child: Instantiable {
					    public init(thing: Thing?) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Received let thing: Thing?
					}
					""",
					"""
					@Instantiable
					public struct Thing: Instantiable {
					    public init() {}
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_offersNoFixIt_whenOnlyIfAvailableSuggestionArisesOnReceivedAttributeWithArguments() async {
		// Only a bare `@Received` is rewritten, so the fix-it never discards arguments the user wrote.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Child.swift"]):7:5: error: @Received property `thing: Thing?` is not @Instantiated or @Forwarded in chain: Root -> Child. The non-optional `thing: Thing` is available in chain. Did you mean to decorate this property with `@Received(onlyIfAvailable: true)`?
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public struct Root: Instantiable {
					    public init(thing: Thing, child: Child) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Instantiated let thing: Thing
					    @Instantiated let child: Child
					}
					""",
					"""
					@Instantiable
					public struct Child: Instantiable {
					    public init(thing: Thing?) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Received(onlyIfAvailable: false) let thing: Thing?
					}
					""",
					"""
					@Instantiable
					public struct Thing: Instantiable {
					    public init() {}
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_onCodeWithRequiredReceiveOfOnlyIfAvailableAliasWhoseFulfillingPropertyIsUnavailable_passesNil() async throws {
		// Nothing provides `missing`, so Child declares `maybe` as `nil`, which Grand reads.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(isRoot: true)
				public final class Root: Instantiable {
				    public init(child: Child) { self.child = child }
				    @Instantiated let child: Child
				}
				""",
				"""
				public protocol Greeter {}

				@Instantiable
				public final class DefaultGreeter: Instantiable, Greeter {
				    public init() {}
				}
				""",
				"""
				@Instantiable
				public final class Child: Instantiable {
				    public init(maybe: Greeter?, grand: Grand) { self.maybe = maybe; self.grand = grand }
				    @Received(fulfilledByDependencyNamed: "missing", ofType: DefaultGreeter.self, onlyIfAvailable: true) let maybe: Greeter?
				    @Instantiated let grand: Grand
				}
				""",
				"""
				@Instantiable
				public final class Grand: Instantiable {
				    public init(maybe: Greeter?) { self.maybe = maybe }
				    @Received let maybe: Greeter?
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": """
			// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
			// Any modifications made to this file will be overwritten on subsequent builds.
			// Please refrain from editing this file directly.

			extension Root {
			    public convenience init() {
			        func __safeDI_child() -> Child {
			            let maybe: Greeter? = nil // Declared as Child.maybe
			            let grand = Grand(maybe: maybe)
			            return Child(maybe: maybe, grand: grand)
			        }
			        let child: Child = __safeDI_child()
			        self.init(child: child)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_onCodeWithRequiredOptionalReceiveUnderAncestorThatReceivesItOnlyIfAvailable_throwsError_whenNothingProvidesIt() async {
		// Parent receives `user` only if available and nothing provides it, so Parent gets
		// `nil` and there is no `user` to hand to Child, which requires it.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Child.swift"]):4:5: error: @Received property `user: User?` is not @Instantiated or @Forwarded in chain: Root -> Parent -> Child. No @Instantiable declaration fulfills `User`, so SafeDI cannot instantiate it. Decorate `User`, or an extension of it, with @Instantiable, or list `User` in the `fulfillingAdditionalTypes` of an @Instantiable type that conforms to it, and declare `@Instantiated let user: User` on `Root` or on another type in the chain, and add `onlyIfAvailable: true` to this property’s `@Received`, which then accepts the non-optional form, to fix. Or declare `@Forwarded let user: User?` on a type below `Root` in the chain, and pass the value to the `Instantiator` that builds that type.
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public final class Root: Instantiable {
					    public init(parent: Parent) { self.parent = parent }
					    @Instantiated let parent: Parent
					}
					""",
					"""
					@Instantiable
					public final class Parent: Instantiable {
					    public init(user: User?, child: Child) { self.user = user; self.child = child }
					    @Received(onlyIfAvailable: true) let user: User?
					    @Instantiated let child: Child
					}

					public final class User {}
					""",
					"""
					@Instantiable
					public final class Child: Instantiable {
					    public init(user: User?) { self.user = user }
					    @Received let user: User?
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_onCodeWithUnfulfilledReceiveOfExistential_throwsErrorNamingProtocolToListAmongFulfilledTypes() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Feature.swift"]):4:5: error: @Received property `api: any Api` is not @Instantiated or @Forwarded in chain: Root -> Feature. No @Instantiable declaration fulfills `Api`, so SafeDI cannot instantiate it. Decorate `Api`, or an extension of it, with @Instantiable, or list `Api` in the `fulfillingAdditionalTypes` of an @Instantiable type that conforms to it, and declare `@Instantiated let api: any Api` on `Root` or on another type in the chain to fix. Or declare `@Forwarded let api: any Api` on a type below `Root` in the chain, and pass the value to the `Instantiator` that builds that type.
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"public protocol Api {}",
					Self.unfulfilledApiRoot,
					Self.apiReceiver(attribute: "@Received", type: "any Api"),
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_onCodeWithUnfulfilledRequiredReceiveOfOptionalExistential_throwsErrorNamingProtocolToListAmongFulfilledTypes() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Feature.swift"]):4:5: error: @Received property `api: (any Api)?` is not @Instantiated or @Forwarded in chain: Root -> Feature. No @Instantiable declaration fulfills `Api`, so SafeDI cannot instantiate it. Decorate `Api`, or an extension of it, with @Instantiable, or list `Api` in the `fulfillingAdditionalTypes` of an @Instantiable type that conforms to it, and declare `@Instantiated let api: any Api` on `Root` or on another type in the chain, and add `onlyIfAvailable: true` to this property’s `@Received`, which then accepts the non-optional form, to fix. Or declare `@Forwarded let api: (any Api)?` on a type below `Root` in the chain, and pass the value to the `Instantiator` that builds that type.
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"public protocol Api {}",
					Self.unfulfilledApiRoot,
					Self.apiReceiver(attribute: "@Received", type: "(any Api)?"),
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_generatesTree_whenTypeListsReceivedProtocolAmongFulfilledTypesAsUnfulfilledReceiveErrorSays() async throws {
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"public protocol Api {}",
				Self.apiInstantiatingRoot(type: "any Api"),
				Self.apiListingDefaultApi,
				Self.apiReceiver(attribute: "@Received", type: "any Api"),
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.generatedFiles?["Root+SafeDI.swift"] == Self.apiInstantiatingRootExtension(apiDeclaration: "let api: any Api = DefaultApi()"))
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_generatesTree_whenTypeListsProtocolAndOptionalReceiveIsOnlyIfAvailableAsUnfulfilledReceiveErrorSays() async throws {
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"public protocol Api {}",
				Self.apiInstantiatingRoot(type: "any Api"),
				Self.apiListingDefaultApi,
				Self.apiReceiver(attribute: "@Received(onlyIfAvailable: true)", type: "(any Api)?"),
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.generatedFiles?["Root+SafeDI.swift"] == Self.apiInstantiatingRootExtension(apiDeclaration: "let api: any Api = DefaultApi()"))
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_generatesTree_whenReceivedTypeIsDecoratedAsUnfulfilledReceiveErrorSays() async throws {
		// The error for the undecorated `Api` is the one above, with `Api` in place of `any Api`.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				Self.apiInstantiatingRoot(type: "Api"),
				"""
				@Instantiable
				public final class Api: Instantiable {
				    public init() {}
				}
				""",
				Self.apiReceiver(attribute: "@Received", type: "Api"),
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.generatedFiles?["Root+SafeDI.swift"] == Self.apiInstantiatingRootExtension(apiDeclaration: "let api = Api()"))
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_generatesTree_whenReceiverForwardsExistentialAsUnfulfilledReceiveErrorSays() async throws {
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"public protocol Api {}",
				"""
				@Instantiable(isRoot: true)
				public final class Root: Instantiable {
				    public init(featureBuilder: Instantiator<Feature>) {
				        self.featureBuilder = featureBuilder
				    }

				    @Instantiated let featureBuilder: Instantiator<Feature>
				}
				""",
				Self.apiReceiver(attribute: "@Forwarded", type: "any Api"),
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.generatedFiles?["Root+SafeDI.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		extension Root {
		    public convenience init() {
		        func __safeDI_featureBuilder(api: any Api) -> Feature {
		            Feature(api: api)
		        }
		        let featureBuilder = Instantiator<Feature> {
		            __safeDI_featureBuilder(api: $0)
		        }
		        self.init(featureBuilder: featureBuilder)
		    }
		}
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_onCodeWithRequiredOptionalReceiveOfInstantiatorThatBuildsTheReceiver_throwsError() async {
		// C, built by `cBuilder`, requires `cBuilder: Instantiator<C>?`. The `cBuilder` building C is rebound inside its
		// builder function, so C can receive it, but a required optional receive of a non-optional declaration is the
		// error it is anywhere else.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["C.swift"]):4:5: error: @Received property `cBuilder: Instantiator<C>?` is not @Instantiated or @Forwarded in chain: Root -> C. The non-optional `cBuilder: Instantiator<C>` is available in chain. Did you mean to decorate this property with `@Received(onlyIfAvailable: true)`?
				\(fixtures["C.swift"]):4:5-4:14: fixit: @Received(onlyIfAvailable: true)
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public final class Root: Instantiable {
					    public init(cBuilder: Instantiator<C>) { self.cBuilder = cBuilder }
					    @Instantiated let cBuilder: Instantiator<C>
					}
					""",
					"""
					@Instantiable
					public final class C: Instantiable {
					    public init(cBuilder: Instantiator<C>?) { self.cBuilder = cBuilder }
					    @Received let cBuilder: Instantiator<C>?
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_onCodeWithRequiredOptionalReceiveOfInstantiatorStillBuildingAnAncestor_throwsError() async {
		// D, built inside `cBuilder`, requires `cBuilder: Instantiator<C>?`. The `cBuilder` still being built is rebound
		// inside its builder function, so D can receive it, but a required optional receive of a non-optional declaration
		// is the error it is anywhere else.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["D.swift"]):4:5: error: @Received property `cBuilder: Instantiator<C>?` is not @Instantiated or @Forwarded in chain: Root -> Instantiator<C> -> D. The non-optional `cBuilder: Instantiator<C>` is available in chain. Did you mean to decorate this property with `@Received(onlyIfAvailable: true)`?
				\(fixtures["D.swift"]):4:5-4:14: fixit: @Received(onlyIfAvailable: true)
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public final class Root: Instantiable {
					    public init(cBuilder: Instantiator<C>) { self.cBuilder = cBuilder }
					    @Instantiated let cBuilder: Instantiator<C>
					}
					""",
					"""
					@Instantiable
					public final class C: Instantiable {
					    public init(d: D) { self.d = d }
					    @Instantiated let d: D
					}
					""",
					"""
					@Instantiable
					public final class D: Instantiable {
					    public init(cBuilder: Instantiator<C>?) { self.cBuilder = cBuilder }
					    @Received let cBuilder: Instantiator<C>?
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_onCodeWithRequiredReceiveOfOnlyIfAvailableAliasWhoseFulfillingPropertyIsUnavailable_passesNil_whenEnclosingTypeDeclaresAnotherAliasOfThatLabel() async throws {
		// Child's alias of `missing` is `nil`, and is the nearest declaration of `maybe` for Grand, which reads it
		// rather than Parent's alias of `absent`, also `nil`.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(isRoot: true)
				public final class Root: Instantiable {
				    public init(parent: Parent) { self.parent = parent }
				    @Instantiated let parent: Parent
				}
				""",
				"""
				public protocol Greeter {}

				@Instantiable
				public final class DefaultGreeter: Instantiable, Greeter {
				    public init() {}
				}
				""",
				"""
				@Instantiable
				public final class Parent: Instantiable {
				    public init(maybe: Greeter?, child: Child) { self.maybe = maybe; self.child = child }
				    @Received(fulfilledByDependencyNamed: "absent", ofType: DefaultGreeter.self, onlyIfAvailable: true) let maybe: Greeter?
				    @Instantiated let child: Child
				}
				""",
				"""
				@Instantiable
				public final class Child: Instantiable {
				    public init(maybe: Greeter?, grand: Grand) { self.maybe = maybe; self.grand = grand }
				    @Received(fulfilledByDependencyNamed: "missing", ofType: DefaultGreeter.self, onlyIfAvailable: true) let maybe: Greeter?
				    @Instantiated let grand: Grand
				}
				""",
				"""
				@Instantiable
				public final class Grand: Instantiable {
				    public init(maybe: Greeter?) { self.maybe = maybe }
				    @Received let maybe: Greeter?
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": """
			// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
			// Any modifications made to this file will be overwritten on subsequent builds.
			// Please refrain from editing this file directly.

			extension Root {
			    public convenience init() {
			        func __safeDI_child() -> Child {
			            let maybe: Greeter? = nil // Declared as Child.maybe
			            let grand = Grand(maybe: maybe)
			            return Child(maybe: maybe, grand: grand)
			        }
			        func __safeDI_parent() -> Parent {
			            let maybe: Greeter? = nil // Declared as Parent.maybe
			            let child: Child = __safeDI_child()
			            return Parent(maybe: maybe, child: child)
			        }
			        let parent: Parent = __safeDI_parent()
			        self.init(parent: parent)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_onCodeWithRequiredReceiveOfOnlyIfAvailableAliasWhoseFulfillingPropertyIsUnavailable_passesNil_whenAliasIsErasedToConcreteExistential() async throws {
		// Nothing provides the erased alias's fulfilling property, so Child declares it as `nil`, which Grand reads.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(isRoot: true)
				public final class Root: Instantiable {
				    public init(child: Child) { self.child = child }
				    @Instantiated let child: Child
				}
				""",
				"""
				public protocol Greeter {}

				public struct AnyGreeter: Greeter {
				    public init(_ greeter: Greeter) { self.greeter = greeter }
				    private let greeter: Greeter
				}

				@Instantiable
				public final class DefaultGreeter: Instantiable, Greeter {
				    public init() {}
				}
				""",
				"""
				@Instantiable
				public final class Child: Instantiable {
				    public init(maybe: AnyGreeter?, grand: Grand) { self.maybe = maybe; self.grand = grand }
				    @Received(fulfilledByDependencyNamed: "missing", ofType: DefaultGreeter.self, erasedToConcreteExistential: true, onlyIfAvailable: true) let maybe: AnyGreeter?
				    @Instantiated let grand: Grand
				}
				""",
				"""
				@Instantiable
				public final class Grand: Instantiable {
				    public init(maybe: AnyGreeter?) { self.maybe = maybe }
				    @Received let maybe: AnyGreeter?
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": """
			// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
			// Any modifications made to this file will be overwritten on subsequent builds.
			// Please refrain from editing this file directly.

			extension Root {
			    public convenience init() {
			        func __safeDI_child() -> Child {
			            let maybe: AnyGreeter? = nil // Declared as Child.maybe
			            let grand = Grand(maybe: maybe)
			            return Child(maybe: maybe, grand: grand)
			        }
			        let child: Child = __safeDI_child()
			        self.init(child: child)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_onCodeWithRequiredReceiveOfOnlyIfAvailableAliasWhoseFulfillingPropertyIsUnavailable_passesNil_whenRequiringPropertyIsAlias() async throws {
		// Grand renames `maybe` without `onlyIfAvailable`, so it requires `maybe`, which Child declares as `nil`.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(isRoot: true)
				public final class Root: Instantiable {
				    public init(child: Child) { self.child = child }
				    @Instantiated let child: Child
				}
				""",
				"""
				public protocol Greeter {}

				@Instantiable
				public final class DefaultGreeter: Instantiable, Greeter {
				    public init() {}
				}
				""",
				"""
				@Instantiable
				public final class Child: Instantiable {
				    public init(maybe: Greeter?, grand: Grand) { self.maybe = maybe; self.grand = grand }
				    @Received(fulfilledByDependencyNamed: "missing", ofType: DefaultGreeter.self, onlyIfAvailable: true) let maybe: Greeter?
				    @Instantiated let grand: Grand
				}
				""",
				"""
				@Instantiable
				public final class Grand: Instantiable {
				    public init(greeter: Greeter?) { self.greeter = greeter }
				    @Received(fulfilledByDependencyNamed: "maybe", ofType: Greeter?.self) let greeter: Greeter?
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": """
			// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
			// Any modifications made to this file will be overwritten on subsequent builds.
			// Please refrain from editing this file directly.

			extension Root {
			    public convenience init() {
			        func __safeDI_grand(maybe: Greeter?) -> Grand {
			            let greeter: Greeter? = maybe // Declared as Grand.greeter
			            return Grand(greeter: greeter)
			        }
			        func __safeDI_child() -> Child {
			            let maybe: Greeter? = nil // Declared as Child.maybe
			            let grand: Grand = __safeDI_grand(maybe: maybe)
			            return Child(maybe: maybe, grand: grand)
			        }
			        let child: Child = __safeDI_child()
			        self.init(child: child)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_onCodeWithRequiredReceiveOfOnlyIfAvailableAliasWhoseFulfillingPropertyReceivesTheReceiversAncestor_throwsError() async {
		// Grand requires `maybe`, so Child must create it, which needs `x` built before `child`.
		// But X requires `child`.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["X.swift"]):6:5: error: Dependency cycle: @Instantiated `child: Child` -> @Received `maybe: Greeter?` -> @Received `x: X` -> @Received `child: Child`. `child: Child` is received while it is still being instantiated. `maybe: Greeter?` renames `x: X` only if available, so a type that receives `maybe` without `onlyIfAvailable` must be built after `x: X`. Receive `maybe` with `@Received(onlyIfAvailable: true)` to be passed `nil` where `x: X` cannot be built first.
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public final class Root: Instantiable {
					    public init(child: Child, x: X) { self.child = child; self.x = x }
					    @Instantiated let child: Child
					    @Instantiated let x: X
					}
					""",
					"""
					public protocol Greeter {}

					@Instantiable
					public final class X: Instantiable, Greeter {
					    public init(child: Child) { self.child = child }
					    @Received let child: Child
					}
					""",
					"""
					@Instantiable
					public final class Child: Instantiable {
					    public init(maybe: Greeter?, grand: Grand) { self.maybe = maybe; self.grand = grand }
					    @Received(fulfilledByDependencyNamed: "x", ofType: X.self, onlyIfAvailable: true) let maybe: Greeter?
					    @Instantiated let grand: Grand
					}
					""",
					"""
					@Instantiable
					public final class Grand: Instantiable {
					    public init(maybe: Greeter?) { self.maybe = maybe }
					    @Received let maybe: Greeter?
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_onCodeWithRequiredReceiveOfSecondOnlyIfAvailableAliasOfSiblingInstantiatorThatReceivesTheReceiversInstantiator_bindsAliasesToRebinding() async throws {
		// Grand requires `maybe`, Child's second `onlyIfAvailable` alias of `xBuilder` after `other`, which nothing
		// requires, and X requires `childBuilder`: two instantiators that require each other, so each one's function wraps
		// the other again, and both aliases read the wrapper.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(isRoot: true)
				public final class Root: Instantiable {
				    public init(xBuilder: Instantiator<X>, childBuilder: Instantiator<Child>) { self.xBuilder = xBuilder; self.childBuilder = childBuilder }
				    @Instantiated let xBuilder: Instantiator<X>
				    @Instantiated let childBuilder: Instantiator<Child>
				}
				""",
				"""
				@Instantiable
				public final class X: Instantiable {
				    public init(childBuilder: Instantiator<Child>) { self.childBuilder = childBuilder }
				    @Received let childBuilder: Instantiator<Child>
				}
				""",
				"""
				@Instantiable
				public final class Child: Instantiable {
				    public init(other: Instantiator<X>?, maybe: Instantiator<X>?, grand: Grand) { self.other = other; self.maybe = maybe; self.grand = grand }
				    @Received(fulfilledByDependencyNamed: "xBuilder", ofType: Instantiator<X>.self, onlyIfAvailable: true) let other: Instantiator<X>?
				    @Received(fulfilledByDependencyNamed: "xBuilder", ofType: Instantiator<X>.self, onlyIfAvailable: true) let maybe: Instantiator<X>?
				    @Instantiated let grand: Grand
				}
				""",
				"""
				@Instantiable
				public final class Grand: Instantiable {
				    public init(maybe: Instantiator<X>?) { self.maybe = maybe }
				    @Received let maybe: Instantiator<X>?
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_childBuilder(xBuilder: Instantiator<X>?) -> Child {
			            let other: Instantiator<X>? = xBuilder // Declared as Child.other
			            let maybe: Instantiator<X>? = xBuilder // Declared as Child.maybe
			            let grand = Grand(maybe: maybe)
			            return Child(other: other, maybe: maybe, grand: grand)
			        }
			        func __safeDI_xBuilder(childBuilder: Instantiator<Child>) -> X {
			            X(childBuilder: childBuilder)
			        }
			        func __safeDI_make_xBuilder() -> Instantiator<X> {
			            Instantiator<X> {
			                __safeDI_xBuilder(childBuilder: __safeDI_make_childBuilder())
			            }
			        }
			        func __safeDI_make_childBuilder() -> Instantiator<Child> {
			            Instantiator<Child> {
			                __safeDI_childBuilder(xBuilder: __safeDI_make_xBuilder())
			            }
			        }
			        let xBuilder = __safeDI_make_xBuilder()
			        let childBuilder = __safeDI_make_childBuilder()
			        self.init(xBuilder: xBuilder, childBuilder: childBuilder)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_onCodeWithRequiredReceiveOfOnlyIfAvailableAliasInsideItsFulfillingProperty_throwsError() async {
		// DefaultGreeter requires `maybe`, which Child can create only once `missing`,
		// the DefaultGreeter being built, exists.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["DefaultGreeter.swift"]):6:5: error: Dependency cycle: @Instantiated `missing: DefaultGreeter` -> @Received `maybe: Greeter?` -> @Received `missing: DefaultGreeter`. `missing: DefaultGreeter` is received while it is still being instantiated. `maybe: Greeter?` renames `missing: DefaultGreeter` only if available, so a type that receives `maybe` without `onlyIfAvailable` must be built after `missing: DefaultGreeter`. Receive `maybe` with `@Received(onlyIfAvailable: true)` to be passed `nil` where `missing: DefaultGreeter` cannot be built first.
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public final class Root: Instantiable {
					    public init(child: Child) { self.child = child }
					    @Instantiated let child: Child
					}
					""",
					"""
					public protocol Greeter {}

					@Instantiable
					public final class DefaultGreeter: Instantiable, Greeter {
					    public init(maybe: Greeter?) { self.maybe = maybe }
					    @Received let maybe: Greeter?
					}
					""",
					"""
					@Instantiable
					public final class Child: Instantiable {
					    public init(missing: DefaultGreeter, maybe: Greeter?) { self.missing = missing; self.maybe = maybe }
					    @Instantiated let missing: DefaultGreeter
					    @Received(fulfilledByDependencyNamed: "missing", ofType: DefaultGreeter.self, onlyIfAvailable: true) let maybe: Greeter?
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_onCodeWithRequiredReceiveOfOnlyIfAvailableAliasInsideItsInstantiatorFulfillingProperty_bindsAliasToRebinding() async throws {
		// Grand requires `maybeBuilder`, Child's `onlyIfAvailable` rename of `greeterBuilder`, the instantiator Child is built
		// inside: `greeterBuilder`'s function wraps itself again, and the rename reads that wrapper.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(isRoot: true)
				public final class Root: Instantiable {
				    public init(greeterBuilder: Instantiator<DefaultGreeter>) { self.greeterBuilder = greeterBuilder }
				    @Instantiated let greeterBuilder: Instantiator<DefaultGreeter>
				}
				""",
				"""
				@Instantiable
				public final class DefaultGreeter: Instantiable {
				    public init(child: Child) { self.child = child }
				    @Instantiated let child: Child
				}
				""",
				"""
				@Instantiable
				public final class Child: Instantiable {
				    public init(maybeBuilder: Instantiator<DefaultGreeter>?, grand: Grand) { self.maybeBuilder = maybeBuilder; self.grand = grand }
				    @Received(fulfilledByDependencyNamed: "greeterBuilder", ofType: Instantiator<DefaultGreeter>.self, onlyIfAvailable: true) let maybeBuilder: Instantiator<DefaultGreeter>?
				    @Instantiated let grand: Grand
				}
				""",
				"""
				@Instantiable
				public final class Grand: Instantiable {
				    public init(maybeBuilder: Instantiator<DefaultGreeter>?) { self.maybeBuilder = maybeBuilder }
				    @Received let maybeBuilder: Instantiator<DefaultGreeter>?
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_child(greeterBuilder: Instantiator<DefaultGreeter>?) -> Child {
			            let maybeBuilder: Instantiator<DefaultGreeter>? = greeterBuilder // Declared as Child.maybeBuilder
			            let grand = Grand(maybeBuilder: maybeBuilder)
			            return Child(maybeBuilder: maybeBuilder, grand: grand)
			        }
			        func __safeDI_greeterBuilder(greeterBuilder: Instantiator<DefaultGreeter>?) -> DefaultGreeter {
			            let child: Child = __safeDI_child(greeterBuilder: greeterBuilder)
			            return DefaultGreeter(child: child)
			        }
			        func __safeDI_make_greeterBuilder() -> Instantiator<DefaultGreeter> {
			            Instantiator<DefaultGreeter> {
			                __safeDI_greeterBuilder(greeterBuilder: __safeDI_make_greeterBuilder())
			            }
			        }
			        let greeterBuilder = __safeDI_make_greeterBuilder()
			        self.init(greeterBuilder: greeterBuilder)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_onCodeWithRequiredReceiveOfRootsOnlyIfAvailableAliasInsideItsFulfillingProperty_throwsError() async {
		// T requires `tProtocol`, which Root can create only once `t`, the T being built, exists.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["T.swift"]):4:5: error: Dependency cycle: @Instantiated `t: T` -> @Received `tProtocol: TProtocol?` -> @Received `t: T`. `t: T` is received while it is still being instantiated. `tProtocol: TProtocol?` renames `t: T` only if available, so a type that receives `tProtocol` without `onlyIfAvailable` must be built after `t: T`. Receive `tProtocol` with `@Received(onlyIfAvailable: true)` to be passed `nil` where `t: T` cannot be built first.
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					public protocol TProtocol: AnyObject {}

					@Instantiable(isRoot: true)
					public final class Root: Instantiable {
					    public init(tProtocol: TProtocol?, t: T) { self.tProtocol = tProtocol; self.t = t }
					    @Received(fulfilledByDependencyNamed: "t", ofType: T.self, onlyIfAvailable: true) let tProtocol: TProtocol?
					    @Instantiated let t: T
					}
					""",
					"""
					@Instantiable
					public final class T: Instantiable, TProtocol {
					    public init(tProtocol: TProtocol?) { self.tProtocol = tProtocol }
					    @Received let tProtocol: TProtocol?
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_onCodeWithRequiredReceiveOfOnlyIfAvailableAliasOfEnclosingTypesOnlyIfAvailableAliasInsideItsFulfillingProperty_passesNil() async throws {
		// D requires C's `z`, bound from B's `y`, which B declares as `nil` since `x`, the X it renames, is still being
		// built, so `z` is `nil` too.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(isRoot: true)
				public final class Root: Instantiable {
				    public init(x: X) { self.x = x }
				    @Instantiated let x: X
				}
				""",
				"""
				@Instantiable
				public final class X: Instantiable {
				    public init(b: B) { self.b = b }
				    @Instantiated let b: B
				}
				""",
				"""
				@Instantiable
				public final class B: Instantiable {
				    public init(y: X?, c: C) { self.y = y; self.c = c }
				    @Received(fulfilledByDependencyNamed: "x", ofType: X.self, onlyIfAvailable: true) let y: X?
				    @Instantiated let c: C
				}
				""",
				"""
				@Instantiable
				public final class C: Instantiable {
				    public init(z: X?, d: D) { self.z = z; self.d = d }
				    @Received(fulfilledByDependencyNamed: "y", ofType: X?.self, onlyIfAvailable: true) let z: X?
				    @Instantiated let d: D
				}
				""",
				"""
				@Instantiable
				public final class D: Instantiable {
				    public init(z: X?) { self.z = z }
				    @Received let z: X?
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": """
			// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
			// Any modifications made to this file will be overwritten on subsequent builds.
			// Please refrain from editing this file directly.

			extension Root {
			    public convenience init() {
			        func __safeDI_b() -> B {
			            let y: X? = nil // Declared as B.y
			            let c: C = __safeDI_c(y: y)
			            return B(y: y, c: c)
			        }
			        func __safeDI_c(y: X?) -> C {
			            let z: X? = y // Declared as C.z
			            let d = D(z: z)
			            return C(z: z, d: d)
			        }
			        func __safeDI_x() -> X {
			            let b: B = __safeDI_b()
			            return X(b: b)
			        }
			        let x: X = __safeDI_x()
			        self.init(x: x)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_onCodeWithRequiredReceiveOfOnlyIfAvailableAliasOfEnclosingTypesOnlyIfAvailableAliasOfOptionalFormInsideItsFulfillingProperty_passesNil() async throws {
		// As above, with B's alias renaming `x: X?`, which the X being built would fulfill.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(isRoot: true)
				public final class Root: Instantiable {
				    public init(x: X) { self.x = x }
				    @Instantiated let x: X
				}
				""",
				"""
				@Instantiable
				public final class X: Instantiable {
				    public init(b: B) { self.b = b }
				    @Instantiated let b: B
				}
				""",
				"""
				@Instantiable
				public final class B: Instantiable {
				    public init(y: X?, c: C) { self.y = y; self.c = c }
				    @Received(fulfilledByDependencyNamed: "x", ofType: X?.self, onlyIfAvailable: true) let y: X?
				    @Instantiated let c: C
				}
				""",
				"""
				@Instantiable
				public final class C: Instantiable {
				    public init(z: X?, d: D) { self.z = z; self.d = d }
				    @Received(fulfilledByDependencyNamed: "y", ofType: X?.self, onlyIfAvailable: true) let z: X?
				    @Instantiated let d: D
				}
				""",
				"""
				@Instantiable
				public final class D: Instantiable {
				    public init(z: X?) { self.z = z }
				    @Received let z: X?
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": """
			// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
			// Any modifications made to this file will be overwritten on subsequent builds.
			// Please refrain from editing this file directly.

			extension Root {
			    public convenience init() {
			        func __safeDI_b() -> B {
			            let y: X? = nil // Declared as B.y
			            let c: C = __safeDI_c(y: y)
			            return B(y: y, c: c)
			        }
			        func __safeDI_c(y: X?) -> C {
			            let z: X? = y // Declared as C.z
			            let d = D(z: z)
			            return C(z: z, d: d)
			        }
			        func __safeDI_x() -> X {
			            let b: B = __safeDI_b()
			            return X(b: b)
			        }
			        let x: X = __safeDI_x()
			        self.init(x: x)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_onCodeWithRequiredReceiveOfRootsOnlyIfAvailableAliasOfSiblingThatReceivesTheReceiver_throwsError() async {
		// B requires `maybe`, which Root can create only once `a` is built, but A requires `b`.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["B.swift"]):4:5: error: Dependency cycle: @Instantiated `a: A` -> @Received `b: B` -> @Received `maybe: Greeter?` -> @Received `a: A`. `a: A` is received while it is still being instantiated. `maybe: Greeter?` renames `a: A` only if available, so a type that receives `maybe` without `onlyIfAvailable` must be built after `a: A`. Receive `maybe` with `@Received(onlyIfAvailable: true)` to be passed `nil` where `a: A` cannot be built first.
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					public protocol Greeter: AnyObject {}

					@Instantiable(isRoot: true)
					public final class Root: Instantiable {
					    public init(maybe: Greeter?, a: A, b: B) { self.maybe = maybe; self.a = a; self.b = b }
					    @Received(fulfilledByDependencyNamed: "a", ofType: A.self, onlyIfAvailable: true) let maybe: Greeter?
					    @Instantiated let a: A
					    @Instantiated let b: B
					}
					""",
					"""
					@Instantiable
					public final class A: Instantiable, Greeter {
					    public init(b: B) { self.b = b }
					    @Received let b: B
					}
					""",
					"""
					@Instantiable
					public final class B: Instantiable {
					    public init(maybe: Greeter?) { self.maybe = maybe }
					    @Received let maybe: Greeter?
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_onCodeWithRequiredReceiveOfOnlyIfAvailableAliasOfOptionalFormOfSiblingThatReceivesTheReceiversAncestor_throwsError() async {
		// D requires `y`, which C can create only once Root's `x` is built, but X requires `b`, inside whose tree
		// D is built. `y` renames the optional form `x: X?`, which no sibling declares exactly.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["X.swift"]):4:5: error: Dependency cycle: @Instantiated `b: B` -> @Received `x: X?` -> @Received `b: B`. `b: B` is received while it is still being instantiated. Remove this @Received property, or receive it with `onlyIfAvailable: true` and an optional type so that it is not required.
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public final class Root: Instantiable {
					    public init(b: B, x: X) { self.b = b; self.x = x }
					    @Instantiated let b: B
					    @Instantiated let x: X
					}
					""",
					"""
					@Instantiable
					public final class X: Instantiable {
					    public init(b: B) { self.b = b }
					    @Received let b: B
					}
					""",
					"""
					@Instantiable
					public final class B: Instantiable {
					    public init(c: C) { self.c = c }
					    @Instantiated let c: C
					}
					""",
					"""
					@Instantiable
					public final class C: Instantiable {
					    public init(y: X?, d: D) { self.y = y; self.d = d }
					    @Received(fulfilledByDependencyNamed: "x", ofType: X?.self, onlyIfAvailable: true) let y: X?
					    @Instantiated let d: D
					}
					""",
					"""
					@Instantiable
					public final class D: Instantiable {
					    public init(y: X?) { self.y = y }
					    @Received let y: X?
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_onCodeWithRequiredReceiveOfOnlyIfAvailableAliasOfOptionalFormOfEarlierSiblingThatReceivesTheReceiversAncestor_throwsErrorAtReceiverOfAlias() async {
		// As above, with `x` declared before `b`: the cycle is found from `x`, so it closes at the receive of `x: X?`
		// in `b`'s tree, which is D's required receive of the alias `y`.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["D.swift"]):4:5: error: Dependency cycle: @Instantiated `x: X` -> @Received `b: B` -> @Received `x: X?` -> @Received `x: X`. `x: X` is received while it is still being instantiated. `y: X?` renames `x: X?` only if available, so a type that receives `y` without `onlyIfAvailable` must be built after `x: X?`. Receive `y` with `@Received(onlyIfAvailable: true)` to be passed `nil` where `x: X?` cannot be built first.
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public final class Root: Instantiable {
					    public init(x: X, b: B) { self.x = x; self.b = b }
					    @Instantiated let x: X
					    @Instantiated let b: B
					}
					""",
					"""
					@Instantiable
					public final class X: Instantiable {
					    public init(b: B) { self.b = b }
					    @Received let b: B
					}
					""",
					"""
					@Instantiable
					public final class B: Instantiable {
					    public init(c: C) { self.c = c }
					    @Instantiated let c: C
					}
					""",
					"""
					@Instantiable
					public final class C: Instantiable {
					    public init(y: X?, d: D) { self.y = y; self.d = d }
					    @Received(fulfilledByDependencyNamed: "x", ofType: X?.self, onlyIfAvailable: true) let y: X?
					    @Instantiated let d: D
					}
					""",
					"""
					@Instantiable
					public final class D: Instantiable {
					    public init(y: X?) { self.y = y }
					    @Received let y: X?
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_onCodeWithRequiredReceiveOfOnlyIfAvailableAliasOfOnlyIfAvailableAliasOfOptionalFormOfSiblingThatReceivesTheReceiversAncestor_throwsError() async {
		// D requires E's `onlyIfAvailable` alias `z` of C's `onlyIfAvailable` alias `y` of `x: X?`, so both aliases must
		// be created, which needs Root's `x` built before `b`, inside whose tree D is built; but X requires `b`.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["X.swift"]):4:5: error: Dependency cycle: @Instantiated `b: B` -> @Received `x: X?` -> @Received `b: B`. `b: B` is received while it is still being instantiated. Remove this @Received property, or receive it with `onlyIfAvailable: true` and an optional type so that it is not required.
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public final class Root: Instantiable {
					    public init(b: B, x: X) { self.b = b; self.x = x }
					    @Instantiated let b: B
					    @Instantiated let x: X
					}
					""",
					"""
					@Instantiable
					public final class X: Instantiable {
					    public init(b: B) { self.b = b }
					    @Received let b: B
					}
					""",
					"""
					@Instantiable
					public final class B: Instantiable {
					    public init(c: C) { self.c = c }
					    @Instantiated let c: C
					}
					""",
					"""
					@Instantiable
					public final class C: Instantiable {
					    public init(y: X?, e: E) { self.y = y; self.e = e }
					    @Received(fulfilledByDependencyNamed: "x", ofType: X?.self, onlyIfAvailable: true) let y: X?
					    @Instantiated let e: E
					}
					""",
					"""
					@Instantiable
					public final class E: Instantiable {
					    public init(z: X?, d: D) { self.z = z; self.d = d }
					    @Received(fulfilledByDependencyNamed: "y", ofType: X?.self, onlyIfAvailable: true) let z: X?
					    @Instantiated let d: D
					}
					""",
					"""
					@Instantiable
					public final class D: Instantiable {
					    public init(z: X?) { self.z = z }
					    @Received let z: X?
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_onCodeWithRequiredReceiveOfOnlyIfAvailableAliasOfOnlyIfAvailableAliasOfSiblingThatReceivesTheReceiversAncestor_throwsErrorFromReceivedWalk() async {
		// As above, with C's alias renaming the non-optional `x: X`, which the sibling declares exactly: the received
		// walk follows D's required receive of `z` through E's alias and C's, and `y`'s non-optional fulfilling
		// property into X's scope, so it reports the cycle first.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["X.swift"]):4:5: error: Dependency cycle: `B` -> `C` -> `X?` -> `X?` -> `X` -> `B`. `X` receives `b: B`, which is still being built when `X` is built. Remove this @Received property, or receive it with `onlyIfAvailable: true` and an optional type so that it is not required.
				\(fixtures["B.swift"]):1:1: note: `B` is part of the cycle
				\(fixtures["C.swift"]):1:1: note: `C` is part of the cycle
				\(fixtures["X.swift"]):1:1: note: `X` is part of the cycle
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public final class Root: Instantiable {
					    public init(b: B, x: X) { self.b = b; self.x = x }
					    @Instantiated let b: B
					    @Instantiated let x: X
					}
					""",
					"""
					@Instantiable
					public final class X: Instantiable {
					    public init(b: B) { self.b = b }
					    @Received let b: B
					}
					""",
					"""
					@Instantiable
					public final class B: Instantiable {
					    public init(c: C) { self.c = c }
					    @Instantiated let c: C
					}
					""",
					"""
					@Instantiable
					public final class C: Instantiable {
					    public init(y: X?, e: E) { self.y = y; self.e = e }
					    @Received(fulfilledByDependencyNamed: "x", ofType: X.self, onlyIfAvailable: true) let y: X?
					    @Instantiated let e: E
					}
					""",
					"""
					@Instantiable
					public final class E: Instantiable {
					    public init(z: X?, d: D) { self.z = z; self.d = d }
					    @Received(fulfilledByDependencyNamed: "y", ofType: X?.self, onlyIfAvailable: true) let z: X?
					    @Instantiated let d: D
					}
					""",
					"""
					@Instantiable
					public final class D: Instantiable {
					    public init(z: X?) { self.z = z }
					    @Received let z: X?
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_onCodeWithRequiredReceiveOfOnlyIfAvailableAliasOfOnlyIfAvailableAliasOfOptionalFormOfEarlierSiblingThatReceivesTheReceiversAncestor_throwsErrorAtReceiverOfAliasWithHintForEachAlias() async {
		// As the first, with `x` declared before `b`: the cycle is found from `x`, so it closes at the receive of
		// `x: X?` in `b`'s tree, which is D's required receive of `z`, reached through both aliases.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["D.swift"]):4:5: error: Dependency cycle: @Instantiated `x: X` -> @Received `b: B` -> @Received `x: X?` -> @Received `x: X`. `x: X` is received while it is still being instantiated. `y: X?` renames `x: X?` only if available, so a type that receives `y` without `onlyIfAvailable` must be built after `x: X?`. Receive `y` with `@Received(onlyIfAvailable: true)` to be passed `nil` where `x: X?` cannot be built first. `z: X?` renames `y: X?` only if available, so a type that receives `z` without `onlyIfAvailable` must be built after `y: X?`. Receive `z` with `@Received(onlyIfAvailable: true)` to be passed `nil` where `y: X?` cannot be built first.
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public final class Root: Instantiable {
					    public init(x: X, b: B) { self.x = x; self.b = b }
					    @Instantiated let x: X
					    @Instantiated let b: B
					}
					""",
					"""
					@Instantiable
					public final class X: Instantiable {
					    public init(b: B) { self.b = b }
					    @Received let b: B
					}
					""",
					"""
					@Instantiable
					public final class B: Instantiable {
					    public init(c: C) { self.c = c }
					    @Instantiated let c: C
					}
					""",
					"""
					@Instantiable
					public final class C: Instantiable {
					    public init(y: X?, e: E) { self.y = y; self.e = e }
					    @Received(fulfilledByDependencyNamed: "x", ofType: X?.self, onlyIfAvailable: true) let y: X?
					    @Instantiated let e: E
					}
					""",
					"""
					@Instantiable
					public final class E: Instantiable {
					    public init(z: X?, d: D) { self.z = z; self.d = d }
					    @Received(fulfilledByDependencyNamed: "y", ofType: X?.self, onlyIfAvailable: true) let z: X?
					    @Instantiated let d: D
					}
					""",
					"""
					@Instantiable
					public final class D: Instantiable {
					    public init(z: X?) { self.z = z }
					    @Received let z: X?
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_onCodeWithRequiredReceiveOfOnlyIfAvailableAliasOfSiblingThatReceivesTheReceiver_throwsError() async {
		// B requires `maybe`, which Child can create only once `a` is built, but A requires `b`.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["B.swift"]):4:5: error: Dependency cycle: @Instantiated `a: A` -> @Received `b: B` -> @Received `maybe: Greeter?` -> @Received `a: A`. `a: A` is received while it is still being instantiated. `maybe: Greeter?` renames `a: A` only if available, so a type that receives `maybe` without `onlyIfAvailable` must be built after `a: A`. Receive `maybe` with `@Received(onlyIfAvailable: true)` to be passed `nil` where `a: A` cannot be built first.
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public final class Root: Instantiable {
					    public init(child: Child) { self.child = child }
					    @Instantiated let child: Child
					}
					""",
					"""
					public protocol Greeter: AnyObject {}

					@Instantiable
					public final class Child: Instantiable {
					    public init(maybe: Greeter?, a: A, b: B) { self.maybe = maybe; self.a = a; self.b = b }
					    @Received(fulfilledByDependencyNamed: "a", ofType: A.self, onlyIfAvailable: true) let maybe: Greeter?
					    @Instantiated let a: A
					    @Instantiated let b: B
					}
					""",
					"""
					@Instantiable
					public final class A: Instantiable, Greeter {
					    public init(b: B) { self.b = b }
					    @Received let b: B
					}
					""",
					"""
					@Instantiable
					public final class B: Instantiable {
					    public init(maybe: Greeter?) { self.maybe = maybe }
					    @Received let maybe: Greeter?
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_onCodeWithRequiredReceiveOfRootsAliasInsideItsFulfillingProperty_throwsError() async {
		// T requires `tProtocol`, which Root creates from `t`, the T being built.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["T.swift"]):4:5: error: Dependency cycle: @Instantiated `t: T` -> @Received `tProtocol: TProtocol?` -> @Received `t: T`. `t: T` is received while it is still being instantiated. Remove this @Received property, or receive it with `onlyIfAvailable: true` and an optional type so that it is not required.
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					public protocol TProtocol: AnyObject {}

					@Instantiable(isRoot: true)
					public final class Root: Instantiable {
					    public init(tProtocol: TProtocol?, t: T) { self.tProtocol = tProtocol; self.t = t }
					    @Received(fulfilledByDependencyNamed: "t", ofType: T.self) let tProtocol: TProtocol?
					    @Instantiated let t: T
					}
					""",
					"""
					@Instantiable
					public final class T: Instantiable, TProtocol {
					    public init(tProtocol: TProtocol?) { self.tProtocol = tProtocol }
					    @Received let tProtocol: TProtocol?
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_onCodeWithReceiveOfAliasInsideItsFulfillingProperty_throwsError() async {
		// DefaultGreeter requires `maybe`, which Child creates from `missing`, the DefaultGreeter being built.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["DefaultGreeter.swift"]):6:5: error: Dependency cycle: @Instantiated `missing: DefaultGreeter` -> @Received `maybe: Greeter` -> @Received `missing: DefaultGreeter`. `missing: DefaultGreeter` is received while it is still being instantiated. Remove this @Received property, or receive it with `onlyIfAvailable: true` and an optional type so that it is not required.
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public final class Root: Instantiable {
					    public init(child: Child) { self.child = child }
					    @Instantiated let child: Child
					}
					""",
					"""
					public protocol Greeter {}

					@Instantiable
					public final class DefaultGreeter: Instantiable, Greeter {
					    public init(maybe: Greeter) { self.maybe = maybe }
					    @Received let maybe: Greeter
					}
					""",
					"""
					@Instantiable
					public final class Child: Instantiable {
					    public init(missing: DefaultGreeter, maybe: Greeter) { self.missing = missing; self.maybe = maybe }
					    @Instantiated let missing: DefaultGreeter
					    @Received(fulfilledByDependencyNamed: "missing", ofType: DefaultGreeter.self) let maybe: Greeter
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_offersXcodeProjectPluginAndHandRunRemedies_whenRunNeitherReadsModuleInfoNorTargetGraph() async {
		// As the Xcode project plugin runs the tool: `scan` while planning, then `generate` with the manifest, no target
		// graph, and no module info. Only the Xcode project plugin and a run by hand run so, and neither reads another
		// target the way Bazel, Tuist or a SwiftPM target graph does.
		await assertThrowsError(diagnostics: { fixtures in
			"\(NormalizedFilePath(fixtures.compilerPath(of: "Root.swift")).path):6:5: error: No @Instantiable type or extension fulfills `FeedScreen`, which @Instantiated property `feedScreen: FeedScreen` instantiates. Decorate `FeedScreen`, or an extension of it, with @Instantiable, or list `FeedScreen` in the `fulfillingAdditionalTypes` of an @Instantiable type that conforms to it. If a declaration that fulfills `FeedScreen` is in another target, add that target’s folder to `additionalDirectoriesToInclude` in this target’s `#SafeDIConfiguration`, or, in a SafeDITool run by hand, list the `.safedi` file of its module in the file you pass to `--dependent-module-info-file-path`."
		}) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					import Feed

					@Instantiable(isRoot: true)
					public struct Root: Instantiable {
					    public init(feedScreen: FeedScreen) { self.feedScreen = feedScreen }
					    @Instantiated let feedScreen: FeedScreen
					}
					""",
				],
				pluginInvocation: .scanWhilePlanning(reportsFixtureDirectoryThroughSymbolicLink: false),
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_suggestsForwardingReceivedProperty_whenReceivedTypeHasForwardedProperties() async {
		// `Session` takes a forwarded `userID`, so `@Instantiated let session: Session` would be rejected in turn.
		await assertThrowsError(
			diagnostics: { fixtures in
				"\(fixtures["Child.swift"]):4:5: error: @Received property `session: Session` is not @Instantiated or @Forwarded in chain: Root -> Child. `Session` has @Forwarded properties, so SafeDI builds it only through an `Instantiator`, never as an @Instantiated constant. Declare `@Forwarded let session: Session` on a type below `Root` in the chain, and pass the value to the `Instantiator` that builds that type, to fix."
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public final class Root: Instantiable {
					    public init(child: Child) { self.child = child }
					    @Instantiated let child: Child
					}
					""",
					"""
					@Instantiable
					public final class Child: Instantiable {
					    public init(session: Session) { self.session = session }
					    @Received let session: Session
					}
					""",
					"""
					@Instantiable
					public final class Session: Instantiable {
					    public init(userID: String) { self.userID = userID }
					    @Forwarded let userID: String
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_saysWhyReceiverCannotForwardReceivedProperty_whenReceivedTypeWithForwardedPropertiesIsLessAccessibleThanReceiver() async {
		// A `public` type that forwards a `package` value cannot compile: its `ForwardedProperties` typealias must be
		// `public`, and could not name `Session`.
		await assertThrowsError(
			diagnostics: { fixtures in
				"\(fixtures["Child.swift"]):4:5: error: @Received property `session: Session` is not @Instantiated or @Forwarded in chain: Root -> Child. `Session` has @Forwarded properties, so SafeDI builds it only through an `Instantiator`, never as an @Instantiated constant. `Child` can forward it only once `Session` is at least as accessible as `Child`."
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public final class Root: Instantiable {
					    public init(child: Child) { self.child = child }
					    @Instantiated let child: Child
					}
					""",
					"""
					@Instantiable
					public final class Child: Instantiable {
					    package init(session: Session) { self.session = session }
					    @Received let session: Session
					}
					""",
					"""
					@Instantiable
					package final class Session: Instantiable {
					    package init(userID: String) { self.userID = userID }
					    @Forwarded let userID: String
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_saysDeclaringReceivedPropertyClosesCycle_whenTreeOfReceivedTypeRequiresIt() async {
		// Parent builds Child, which requires `parent`, so wherever `@Instantiated let parent: Parent` is declared, the
		// Child it builds receives it while it is still being built. Declaring it is no remedy:
		// `run_writesConvenienceExtensionOnRootOfTree_passesNil_whenReceiveOfTypeWhoseTreeRequiresItIsReceivedOnlyIfAvailable`
		// generates the remedy the error states.
		await assertThrowsError(
			diagnostics: { fixtures in
				"\(fixtures["Child.swift"]):4:5: error: @Received property `parent: Parent` is not @Instantiated or @Forwarded in chain: Root -> Child. Declaring `@Instantiated let parent: Parent` would close a dependency cycle wherever it is declared, because the tree of `Parent` requires `parent`, which is still being built there. Remove this @Received property, or receive it with `onlyIfAvailable: true` and an optional type so that it is not required."
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public final class Root: Instantiable {
					    public init(child: Child) { self.child = child }
					    @Instantiated let child: Child
					}
					""",
					"""
					@Instantiable
					public final class Parent: Instantiable {
					    public init(child: Child) { self.child = child }
					    @Instantiated let child: Child
					}
					""",
					"""
					@Instantiable
					public final class Child: Instantiable {
					    public init(parent: Parent) { self.parent = parent }
					    @Received let parent: Parent
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_saysDeclaringReceivedPropertyClosesCycle_whenTreeOfReceivedTypeRequiresItsOptionalForm() async {
		// Child requires `parent: Parent?`, which a declaration of `parent: Parent` still being built would close a cycle
		// on, so the cycle comes before the optional receive's own remedy.
		await assertThrowsError(
			diagnostics: { fixtures in
				"\(fixtures["Child.swift"]):4:5: error: @Received property `parent: Parent?` is not @Instantiated or @Forwarded in chain: Root -> Child. Declaring `@Instantiated let parent: Parent` would close a dependency cycle wherever it is declared, because the tree of `Parent` requires `parent`, which is still being built there. Remove this @Received property, or receive it with `onlyIfAvailable: true` and an optional type so that it is not required."
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public final class Root: Instantiable {
					    public init(child: Child) { self.child = child }
					    @Instantiated let child: Child
					}
					""",
					"""
					@Instantiable
					public final class Parent: Instantiable {
					    public init(child: Child) { self.child = child }
					    @Instantiated let child: Child
					}
					""",
					"""
					@Instantiable
					public final class Child: Instantiable {
					    public init(parent: Parent?) { self.parent = parent }
					    @Received let parent: Parent?
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_saysDeclaringReceivedPropertyClosesCycle_whenOptionalFormIsRequiredInTreeOfDeclarationStillBeingBuilt() async {
		// Root declares `parent: Parent`, whose tree builds Child, which requires `parent: Parent?`: the declaration that
		// would answer the receive's non-optional form is still being built where Child is.
		await assertThrowsError(
			diagnostics: { fixtures in
				"\(fixtures["Child.swift"]):4:5: error: @Received property `parent: Parent?` is not @Instantiated or @Forwarded in chain: Root -> Parent -> Child. Declaring `@Instantiated let parent: Parent` would close a dependency cycle wherever it is declared, because the tree of `Parent` requires `parent`, which is still being built there. Remove this @Received property, or receive it with `onlyIfAvailable: true` and an optional type so that it is not required."
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public final class Root: Instantiable {
					    public init(parent: Parent) { self.parent = parent }
					    @Instantiated let parent: Parent
					}
					""",
					"""
					@Instantiable
					public final class Parent: Instantiable {
					    public init(child: Child) { self.child = child }
					    @Instantiated let child: Child
					}
					""",
					"""
					@Instantiable
					public final class Child: Instantiable {
					    public init(parent: Parent?) { self.parent = parent }
					    @Received let parent: Parent?
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_saysDeclaringRenamedPropertyClosesCycle_whenTreeOfRenamedTypeRequiresIt() async {
		// Child's rename requires `parent`, and Parent builds Child, so a declaration of `parent` would be still being
		// built where Child renames it.
		await assertThrowsError(
			diagnostics: { fixtures in
				"\(fixtures["Child.swift"]):4:5: error: @Received property `parent: Parent` is not @Instantiated or @Forwarded in chain: Root -> Child. Declaring `@Instantiated let parent: Parent` would close a dependency cycle wherever it is declared, because the tree of `Parent` requires `parent`, which is still being built there. Remove this @Received property, or receive it with `onlyIfAvailable: true` and an optional type so that it is not required."
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public final class Root: Instantiable {
					    public init(child: Child) { self.child = child }
					    @Instantiated let child: Child
					}
					""",
					"""
					@Instantiable
					public final class Parent: Instantiable {
					    public init(child: Child) { self.child = child }
					    @Instantiated let child: Child
					}
					""",
					"""
					@Instantiable
					public final class Child: Instantiable {
					    public init(owner: Parent) { self.owner = owner }
					    @Received(fulfilledByDependencyNamed: "parent", ofType: Parent.self) let owner: Parent
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_suggestsInstantiatingReceivedType_whenTreeOfReceivedTypeIsForwardedItAboveItsReceiver() async {
		// Middle is forwarded `parent`, so Child, beneath it, receives Middle's: a declaration of `parent` that builds
		// Parent is not received in Parent's tree, and Reader gets it.
		await assertThrowsError(
			diagnostics: { fixtures in
				"\(fixtures["Reader.swift"]):4:5: error: @Received property `parent: Parent` is not @Instantiated or @Forwarded in chain: Root -> Reader. Declare `@Instantiated let parent: Parent` on `Root` or on another type in the chain to fix."
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public final class Root: Instantiable {
					    public init(reader: Reader) { self.reader = reader }
					    @Instantiated let reader: Reader
					}
					""",
					"""
					@Instantiable
					public final class Parent: Instantiable {
					    public init(middleBuilder: Instantiator<Middle>) { self.middleBuilder = middleBuilder }
					    @Instantiated let middleBuilder: Instantiator<Middle>
					}
					""",
					"""
					@Instantiable
					public final class Middle: Instantiable {
					    public init(parent: Parent, child: Child) { self.parent = parent; self.child = child }
					    @Forwarded let parent: Parent
					    @Instantiated let child: Child
					}
					""",
					"""
					@Instantiable
					public final class Child: Instantiable {
					    public init(parent: Parent) { self.parent = parent }
					    @Received let parent: Parent
					}
					""",
					"""
					@Instantiable
					public final class Reader: Instantiable {
					    public init(parent: Parent) { self.parent = parent }
					    @Received let parent: Parent
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_suggestsInstantiatingReceivedType_whenTreeOfReceivedTypeReceivesItOnlyIfAvailable() async {
		// Parent's tree receives `parent` only if available, so a declaration of it closes no cycle: Child is passed `nil`
		// inside the Parent being built, and Reader gets the declaration.
		await assertThrowsError(
			diagnostics: { fixtures in
				"\(fixtures["Reader.swift"]):4:5: error: @Received property `parent: Parent` is not @Instantiated or @Forwarded in chain: Root -> Reader. Declare `@Instantiated let parent: Parent` on `Root` or on another type in the chain to fix."
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public final class Root: Instantiable {
					    public init(reader: Reader) { self.reader = reader }
					    @Instantiated let reader: Reader
					}
					""",
					"""
					@Instantiable
					public final class Parent: Instantiable {
					    public init(child: Child) { self.child = child }
					    @Instantiated let child: Child
					}
					""",
					"""
					@Instantiable
					public final class Child: Instantiable {
					    public init(parent: Parent?) { self.parent = parent }
					    @Received(onlyIfAvailable: true) let parent: Parent?
					}
					""",
					"""
					@Instantiable
					public final class Reader: Instantiable {
					    public init(parent: Parent) { self.parent = parent }
					    @Received let parent: Parent
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_suggestsInstantiatingReceivedInstantiator_whenTreeOfTypeItBuildsReceivesIt() async {
		// Parent builds Child, which receives `parentBuilder`, but a receive of an instantiator still being built closes a
		// loop SafeDI accepts, so declaring it is a remedy:
		// `run_writesConvenienceExtensionOnRootOfTree_rebindsReceivedInstantiator_whenTreeOfTypeItBuildsReceivesIt`
		// generates it.
		await assertThrowsError(
			diagnostics: { fixtures in
				"\(fixtures["Child.swift"]):4:5: error: @Received property `parentBuilder: Instantiator<Parent>` is not @Instantiated or @Forwarded in chain: Root -> Child. Declare `@Instantiated let parentBuilder: Instantiator<Parent>` on `Root` or on another type in the chain to fix."
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public final class Root: Instantiable {
					    public init(child: Child) { self.child = child }
					    @Instantiated let child: Child
					}
					""",
					"""
					@Instantiable
					public final class Parent: Instantiable {
					    public init(child: Child) { self.child = child }
					    @Instantiated let child: Child
					}
					""",
					"""
					@Instantiable
					public final class Child: Instantiable {
					    public init(parentBuilder: Instantiator<Parent>) { self.parentBuilder = parentBuilder }
					    @Received let parentBuilder: Instantiator<Parent>
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_saysDeclaringReceivedPropertyClosesCycle_whenTypeInTreeOfReceivedTypeDeclaresItsLabelWithAnotherType() async {
		// Mid declares `parent: Other`, which Child's receive of `parent: Parent` passes by, so a declaration of
		// `parent: Parent` is still being built where Child, in Parent's tree, receives it.
		await assertThrowsError(
			diagnostics: { fixtures in
				"\(fixtures["Child.swift"]):4:5: error: @Received property `parent: Parent` is not @Instantiated or @Forwarded in chain: Root -> Child. Declaring `@Instantiated let parent: Parent` would close a dependency cycle wherever it is declared, because the tree of `Parent` requires `parent`, which is still being built there. Remove this @Received property, or receive it with `onlyIfAvailable: true` and an optional type so that it is not required."
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public final class Root: Instantiable {
					    public init(child: Child) { self.child = child }
					    @Instantiated let child: Child
					}
					""",
					"""
					@Instantiable
					public final class Parent: Instantiable {
					    public init(mid: Mid) { self.mid = mid }
					    @Instantiated let mid: Mid
					}
					""",
					"""
					@Instantiable
					public final class Mid: Instantiable {
					    public init(parent: Other, child: Child) { self.parent = parent; self.child = child }
					    @Instantiated let parent: Other
					    @Instantiated let child: Child
					}
					""",
					"""
					@Instantiable
					public final class Other: Instantiable {
					    public init() {}
					}
					""",
					"""
					@Instantiable
					public final class Child: Instantiable {
					    public init(parent: Parent) { self.parent = parent }
					    @Received let parent: Parent
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_suggestsInstantiatingUnwrappedTypeAndAddingOnlyIfAvailableToRename_whenRequiredOptionalRenameIsUnfulfilled() async {
		// The remedy keeps the rename and adds `onlyIfAvailable: true` to it:
		// `run_writesConvenienceExtensionOnRootOfTree_passesUnwrappedSibling_whenOptionalRenameIsReceivedOnlyIfAvailable`
		// generates it.
		await assertThrowsError(
			diagnostics: { fixtures in
				"\(fixtures["Child.swift"]):4:5: error: @Received property `user: User?` is not @Instantiated or @Forwarded in chain: Root -> Child. Declare `@Instantiated let user: User` on `Root` or on another type in the chain, and add `onlyIfAvailable: true` to this property’s `@Received`, which then accepts the non-optional form, to fix."
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public final class Root: Instantiable {
					    public init(child: Child) { self.child = child }
					    @Instantiated let child: Child
					}
					""",
					"""
					@Instantiable
					public final class Child: Instantiable {
					    public init(u: User?) { self.u = u }
					    @Received(fulfilledByDependencyNamed: "user", ofType: User?.self) let u: User?
					}
					""",
					"""
					@Instantiable
					public final class User: Instantiable {
					    public init() {}
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_suggestsInstantiatingUnwrappedTypeAndReceivingItOnlyIfAvailable_whenRequiredOptionalReceiveIsUnfulfilled() async {
		// The macro rejects `@Instantiated let user: User?`, and a required receive of `user: User?` does not accept a
		// declaration of `user: User`, which only a receive only if available reads:
		// `run_writesConvenienceExtensionOnRootOfTree_passesUnwrappedSibling_whenOptionalReceiveIsReceivedOnlyIfAvailable`
		// generates the remedy the error states.
		await assertThrowsError(
			diagnostics: { fixtures in
				"\(fixtures["Child.swift"]):4:5: error: @Received property `user: User?` is not @Instantiated or @Forwarded in chain: Root -> Child. Declare `@Instantiated let user: User` on `Root` or on another type in the chain, and add `onlyIfAvailable: true` to this property’s `@Received`, which then accepts the non-optional form, to fix."
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public final class Root: Instantiable {
					    public init(child: Child) { self.child = child }
					    @Instantiated let child: Child
					}
					""",
					"""
					@Instantiable
					public final class Child: Instantiable {
					    public init(user: User?) { self.user = user }
					    @Received let user: User?
					}
					""",
					"""
					@Instantiable
					public final class User: Instantiable {
					    public init() {}
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_suggestsForwardingReceivedOptionalType_whenRequiredOptionalReceiveIsOfTypeWithForwardedProperties() async {
		// A forwarded `session: Session?` fulfills the required optional receive, which a forwarded `session: Session`
		// does not.
		await assertThrowsError(
			diagnostics: { fixtures in
				"\(fixtures["Child.swift"]):4:5: error: @Received property `session: Session?` is not @Instantiated or @Forwarded in chain: Root -> Child. `Session` has @Forwarded properties, so SafeDI builds it only through an `Instantiator`, never as an @Instantiated constant. Declare `@Forwarded let session: Session?` on a type below `Root` in the chain, and pass the value to the `Instantiator` that builds that type, to fix."
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public final class Root: Instantiable {
					    public init(child: Child) { self.child = child }
					    @Instantiated let child: Child
					}
					""",
					"""
					@Instantiable
					public final class Child: Instantiable {
					    public init(session: Session?) { self.session = session }
					    @Received let session: Session?
					}
					""",
					"""
					@Instantiable
					public final class Session: Instantiable {
					    public init(userID: String) { self.userID = userID }
					    @Forwarded let userID: String
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_suggestsForwardingOrDecoratingReceivedType_whenNoInstantiableFulfillsReceivedType() async {
		// No `@Instantiable` declaration fulfills `Clock`, so `@Instantiated let clock: Clock` would be rejected in turn.
		await assertThrowsError(
			diagnostics: { fixtures in
				"\(fixtures["Child.swift"]):6:5: error: @Received property `clock: Clock` is not @Instantiated or @Forwarded in chain: Root -> Child. No @Instantiable declaration fulfills `Clock`, so SafeDI cannot instantiate it. Decorate `Clock`, or an extension of it, with @Instantiable, or list `Clock` in the `fulfillingAdditionalTypes` of an @Instantiable type that conforms to it, and declare `@Instantiated let clock: Clock` on `Root` or on another type in the chain to fix. Or declare `@Forwarded let clock: Clock` on a type below `Root` in the chain, and pass the value to the `Instantiator` that builds that type."
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public final class Root: Instantiable {
					    public init(child: Child) { self.child = child }
					    @Instantiated let child: Child
					}
					""",
					"""
					public struct Clock {}

					@Instantiable
					public final class Child: Instantiable {
					    public init(clock: Clock) { self.clock = clock }
					    @Received let clock: Clock
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	// MARK: Private

	/// `Root`, which instantiates `Feature` and nothing that fulfills what `Feature` receives.
	private static let unfulfilledApiRoot = """
	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
	    public init(feature: Feature) { self.feature = feature }
	    @Instantiated let feature: Feature
	}
	"""

	/// `DefaultApi`, which lists `Api` among the types it fulfills.
	private static let apiListingDefaultApi = """
	@Instantiable(fulfillingAdditionalTypes: [Api.self])
	public final class DefaultApi: Api, Instantiable {
	    public init() {}
	}
	"""

	/// `Feature`, which declares `api` of `type` with `attribute`.
	private static func apiReceiver(attribute: String, type: String) -> String {
		"""
		@Instantiable
		public final class Feature: Instantiable {
		    public init(api: \(type)) { self.api = api }
		    \(attribute) let api: \(type)
		}
		"""
	}

	/// `Root`, which instantiates `api` of `type` and `Feature`.
	private static func apiInstantiatingRoot(type: String) -> String {
		"""
		@Instantiable(isRoot: true)
		public final class Root: Instantiable {
		    public init(api: \(type), feature: Feature) {
		        self.api = api
		        self.feature = feature
		    }

		    @Instantiated let api: \(type)
		    @Instantiated let feature: Feature
		}
		"""
	}

	/// The file generated for `apiInstantiatingRoot`, which binds `api` with `apiDeclaration`.
	private static func apiInstantiatingRootExtension(apiDeclaration: String) -> String {
		"""
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		extension Root {
		    public convenience init() {
		        \(apiDeclaration)
		        let feature = Feature(api: api)
		        self.init(api: api, feature: feature)
		    }
		}
		"""
	}

	private var filesToDelete = [URL]()

	private static let manifestPlanningExplanation = "SafeDI decides which files to generate before the build runs, listing every file that declares a root, a type that sets `generateDependencyTree: true` or `generateMock: true`, or a #SafeDIConfiguration in any clause of its `#if` blocks, so the file most likely changed after that decision; building again lists it."

	/// A new Swift file holding `content`, which the test deletes.
	private mutating func writeTemporarySwiftFile(_ content: String) throws -> URL {
		let swiftFile = TestTemporaryDirectory.root.appendingPathComponent(UUID().uuidString + ".swift")
		try content.write(to: swiftFile, atomically: true, encoding: .utf8)
		filesToDelete.append(swiftFile)
		return swiftFile
	}

	/// A new Swift file named `fileName` holding `content`, alone in a new directory a manifest can name as its
	/// project root, which the test deletes.
	private mutating func writeTemporarySwiftFileInProjectDirectory(named fileName: String, _ content: String) throws -> URL {
		let projectDirectory = TestTemporaryDirectory.root.appendingPathComponent(UUID().uuidString)
		try FileManager.default.createDirectory(at: projectDirectory, withIntermediateDirectories: true)
		filesToDelete.append(projectDirectory)
		let swiftFile = projectDirectory.appendingPathComponent(fileName)
		try content.write(to: swiftFile, atomically: true, encoding: .utf8)
		return swiftFile
	}

	/// A path named `fileName` in a new directory, for a manifest whose outputs `generate` rejects before writing any.
	private func temporaryOutputFilePath(named fileName: String) -> String {
		TestTemporaryDirectory.root
			.appendingPathComponent(UUID().uuidString)
			.appendingPathComponent(fileName)
			.path
	}

	/// A new, empty directory for output files, which the test deletes.
	private mutating func temporaryOutputDirectory() throws -> URL {
		let outputDirectory = TestTemporaryDirectory.root.appendingPathComponent(UUID().uuidString)
		try FileManager.default.createDirectory(at: outputDirectory, withIntermediateDirectories: true)
		filesToDelete.append(outputDirectory)
		return outputDirectory
	}

	/// Runs `generate` on `swiftFile` with the hand-written `manifest`.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func generate(_ swiftFile: URL, manifest: SafeDIToolManifest) async throws {
		let swiftFileCSV = TestTemporaryDirectory.root.appendingPathComponent(UUID().uuidString)
		try swiftFile.relativePath.write(to: swiftFileCSV, atomically: true, encoding: .utf8)
		let manifestFile = TestTemporaryDirectory.root.appendingPathComponent(UUID().uuidString + ".json")
		try JSONEncoder().encode(manifest).write(to: manifestFile)
		filesToDelete += [swiftFileCSV, manifestFile]

		try await Generate.parse([
			swiftFileCSV.relativePath,
			"--swift-manifest", manifestFile.relativePath,
		]).run()
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_onCodeWithRequiredReceiveOfOnlyIfAvailableAliasOfOptionalFormOfSiblingThatReceivesTheReceiversAncestor_throwsErrorWhenRootProvidesTheAliasProperty() async {
		// D requires C's `onlyIfAvailable` alias `y` of `x: X?`, and Root declares `y: X` too, so where `x` cannot be built
		// before `b` (X requires `b`), D is handed Root's `y`, which must then be built before `b`; but it requires `b`.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["X.swift"]):4:5: error: Dependency cycle: @Instantiated `b: B` -> @Received `x: X?` -> @Received `b: B`. `b: B` is received while it is still being instantiated. Remove this @Received property, or receive it with `onlyIfAvailable: true` and an optional type so that it is not required.
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public final class Root: Instantiable {
					    public init(b: B, x: X, y: X) { self.b = b; self.x = x; self.y = y }
					    @Instantiated let b: B
					    @Instantiated let x: X
					    @Instantiated let y: X
					}
					""",
					"""
					@Instantiable
					public final class X: Instantiable {
					    public init(b: B) { self.b = b }
					    @Received let b: B
					}
					""",
					"""
					@Instantiable
					public final class B: Instantiable {
					    public init(c: C) { self.c = c }
					    @Instantiated let c: C
					}
					""",
					"""
					@Instantiable
					public final class C: Instantiable {
					    public init(y: X?, d: D) { self.y = y; self.d = d }
					    @Received(fulfilledByDependencyNamed: "x", ofType: X?.self, onlyIfAvailable: true) let y: X?
					    @Instantiated let d: D
					}
					""",
					"""
					@Instantiable
					public final class D: Instantiable {
					    public init(y: X?) { self.y = y }
					    @Received let y: X?
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_onCodeWithRequiredReceiveOfOnlyIfAvailableAliasOfOptionalFormOfSiblingThatReceivesTheReceiversAncestor_throwsErrorAtReceiverWithHintWhenRootDeclaresTheAliasPropertyFirst() async {
		// As above, with Root declaring `y` first: the cycle is found from `y` and closes at D's receive of `y`, with a
		// hint naming the enclosing `y: X` that D is handed where `x: X?` cannot be built first.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["X.swift"]):4:5: error: Dependency cycle: @Instantiated `b: B` -> @Received `x: X?` -> @Received `b: B`. `b: B` is received while it is still being instantiated. Remove this @Received property, or receive it with `onlyIfAvailable: true` and an optional type so that it is not required.
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public final class Root: Instantiable {
					    public init(y: X, b: B, x: X) { self.y = y; self.b = b; self.x = x }
					    @Instantiated let y: X
					    @Instantiated let b: B
					    @Instantiated let x: X
					}
					""",
					"""
					@Instantiable
					public final class X: Instantiable {
					    public init(b: B) { self.b = b }
					    @Received let b: B
					}
					""",
					"""
					@Instantiable
					public final class B: Instantiable {
					    public init(c: C) { self.c = c }
					    @Instantiated let c: C
					}
					""",
					"""
					@Instantiable
					public final class C: Instantiable {
					    public init(y: X?, d: D) { self.y = y; self.d = d }
					    @Received(fulfilledByDependencyNamed: "x", ofType: X?.self, onlyIfAvailable: true) let y: X?
					    @Instantiated let d: D
					}
					""",
					"""
					@Instantiable
					public final class D: Instantiable {
					    public init(y: X?) { self.y = y }
					    @Received let y: X?
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_onCodeWithRequiredReceiveOfOnlyIfAvailableAliasOfOnlyIfAvailableAliasOfOptionalFormOfSiblingThatReceivesTheReceiversAncestor_throwsErrorWhenRootProvidesTheFirstAliasProperty() async {
		// D requires E's `onlyIfAvailable` alias `z` of C's `onlyIfAvailable` alias `y` of `x: X?`, and Root declares `y: X`
		// too, so where `x` cannot be built before `b`, `z` is created from Root's `y`, which must be built before `b`;
		// but it requires `b`.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["X.swift"]):4:5: error: Dependency cycle: @Instantiated `b: B` -> @Received `x: X?` -> @Received `b: B`. `b: B` is received while it is still being instantiated. Remove this @Received property, or receive it with `onlyIfAvailable: true` and an optional type so that it is not required.
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public final class Root: Instantiable {
					    public init(b: B, x: X, y: X) { self.b = b; self.x = x; self.y = y }
					    @Instantiated let b: B
					    @Instantiated let x: X
					    @Instantiated let y: X
					}
					""",
					"""
					@Instantiable
					public final class X: Instantiable {
					    public init(b: B) { self.b = b }
					    @Received let b: B
					}
					""",
					"""
					@Instantiable
					public final class B: Instantiable {
					    public init(c: C) { self.c = c }
					    @Instantiated let c: C
					}
					""",
					"""
					@Instantiable
					public final class C: Instantiable {
					    public init(y: X?, e: E) { self.y = y; self.e = e }
					    @Received(fulfilledByDependencyNamed: "x", ofType: X?.self, onlyIfAvailable: true) let y: X?
					    @Instantiated let e: E
					}
					""",
					"""
					@Instantiable
					public final class E: Instantiable {
					    public init(z: X?, d: D) { self.z = z; self.d = d }
					    @Received(fulfilledByDependencyNamed: "y", ofType: X?.self, onlyIfAvailable: true) let z: X?
					    @Instantiated let d: D
					}
					""",
					"""
					@Instantiable
					public final class D: Instantiable {
					    public init(z: X?) { self.z = z }
					    @Received let z: X?
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_onCodeWithRequiredReceiveOfOnlyIfAvailableAliasOfOptionalFormOfSiblingThatReceivesTheReceiversAncestor_throwsErrorWhenEnclosingScopeProvidesTheAliasPropertyAsRequiredAliasOfTheSibling() async {
		// D requires C's `onlyIfAvailable` alias `y` of `x: X?`, and P declares `y: X`, a required alias of `x`, so where
		// `x` cannot be built before `b` (X requires `b`), D is handed P's `y`, which must then be built before `b`; but
		// it is assigned from `x`.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["X.swift"]):4:5: error: Dependency cycle: @Instantiated `b: B` -> @Received `x: X?` -> @Received `b: B`. `b: B` is received while it is still being instantiated. Remove this @Received property, or receive it with `onlyIfAvailable: true` and an optional type so that it is not required.
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public final class Root: Instantiable {
					    public init(p: P) { self.p = p }
					    @Instantiated let p: P
					}
					""",
					"""
					@Instantiable
					public final class P: Instantiable {
					    public init(b: B, x: X, y: X) { self.b = b; self.x = x; self.y = y }
					    @Instantiated let b: B
					    @Instantiated let x: X
					    @Received(fulfilledByDependencyNamed: "x", ofType: X.self) let y: X
					}
					""",
					"""
					@Instantiable
					public final class X: Instantiable {
					    public init(b: B) { self.b = b }
					    @Received let b: B
					}
					""",
					"""
					@Instantiable
					public final class B: Instantiable {
					    public init(c: C) { self.c = c }
					    @Instantiated let c: C
					}
					""",
					"""
					@Instantiable
					public final class C: Instantiable {
					    public init(y: X?, d: D) { self.y = y; self.d = d }
					    @Received(fulfilledByDependencyNamed: "x", ofType: X?.self, onlyIfAvailable: true) let y: X?
					    @Instantiated let d: D
					}
					""",
					"""
					@Instantiable
					public final class D: Instantiable {
					    public init(y: X?) { self.y = y }
					    @Received let y: X?
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_onCodeWithRequiredReceiveOfOnlyIfAvailableAliasOfOnlyIfAvailableAliasOfOptionalFormOfSiblingThatReceivesTheReceiversAncestor_throwsErrorWhenEnclosingScopeProvidesTheSecondAliasProperty() async {
		// D requires E's `onlyIfAvailable` alias `z` of C's `onlyIfAvailable` alias `y` of `x: X?`, so `x` must be built
		// before `b`; but X requires `b`. P's `z: X` is farther from D than E's alias, and changes nothing.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["X.swift"]):4:5: error: Dependency cycle: @Instantiated `b: B` -> @Received `x: X?` -> @Received `b: B`. `b: B` is received while it is still being instantiated. Remove this @Received property, or receive it with `onlyIfAvailable: true` and an optional type so that it is not required.
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public final class Root: Instantiable {
					    public init(p: P) { self.p = p }
					    @Instantiated let p: P
					}
					""",
					"""
					@Instantiable
					public final class P: Instantiable {
					    public init(b: B, x: X, z: X) { self.b = b; self.x = x; self.z = z }
					    @Instantiated let b: B
					    @Instantiated let x: X
					    @Received(fulfilledByDependencyNamed: "x", ofType: X.self) let z: X
					}
					""",
					"""
					@Instantiable
					public final class X: Instantiable {
					    public init(b: B) { self.b = b }
					    @Received let b: B
					}
					""",
					"""
					@Instantiable
					public final class B: Instantiable {
					    public init(c: C) { self.c = c }
					    @Instantiated let c: C
					}
					""",
					"""
					@Instantiable
					public final class C: Instantiable {
					    public init(y: X?, e: E) { self.y = y; self.e = e }
					    @Received(fulfilledByDependencyNamed: "x", ofType: X?.self, onlyIfAvailable: true) let y: X?
					    @Instantiated let e: E
					}
					""",
					"""
					@Instantiable
					public final class E: Instantiable {
					    public init(z: X?, d: D) { self.z = z; self.d = d }
					    @Received(fulfilledByDependencyNamed: "y", ofType: X?.self, onlyIfAvailable: true) let z: X?
					    @Instantiated let d: D
					}
					""",
					"""
					@Instantiable
					public final class D: Instantiable {
					    public init(z: X?) { self.z = z }
					    @Received let z: X?
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_onCodeWithRequiredReceiveOfUnavailableOnlyIfAvailableAlias_passesNilWhenEnclosingScopeProvidesTheAliasPropertyAsRequiredAliasOfSiblingThatReceivesTheReceiversAncestor() async throws {
		// D requires C's `onlyIfAvailable` alias `a` of `q: X?`, which nothing provides, so C declares `a` as `nil` and D
		// reads it. P's required alias `a` of `x` is farther, and requires nothing of P's children's order.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(isRoot: true)
				public final class Root: Instantiable {
				    public init(p: P) { self.p = p }
				    @Instantiated let p: P
				}
				""",
				"""
				@Instantiable
				public final class P: Instantiable {
				    public init(b: B, x: X, a: X) { self.b = b; self.x = x; self.a = a }
				    @Instantiated let b: B
				    @Instantiated let x: X
				    @Received(fulfilledByDependencyNamed: "x", ofType: X.self) let a: X
				}
				""",
				"""
				@Instantiable
				public final class X: Instantiable {
				    public init(b: B) { self.b = b }
				    @Received let b: B
				}
				""",
				"""
				@Instantiable
				public final class B: Instantiable {
				    public init(c: C) { self.c = c }
				    @Instantiated let c: C
				}
				""",
				"""
				@Instantiable
				public final class C: Instantiable {
				    public init(a: X?, d: D) { self.a = a; self.d = d }
				    @Received(fulfilledByDependencyNamed: "q", ofType: X?.self, onlyIfAvailable: true) let a: X?
				    @Instantiated let d: D
				}
				""",
				"""
				@Instantiable
				public final class D: Instantiable {
				    public init(a: X?) { self.a = a }
				    @Received let a: X?
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": """
			// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
			// Any modifications made to this file will be overwritten on subsequent builds.
			// Please refrain from editing this file directly.

			extension Root {
			    public convenience init() {
			        func __safeDI_b() -> B {
			            let c: C = __safeDI_c()
			            return B(c: c)
			        }
			        func __safeDI_c() -> C {
			            let a: X? = nil // Declared as C.a
			            let d = D(a: a)
			            return C(a: a, d: d)
			        }
			        func __safeDI_p() -> P {
			            let b: B = __safeDI_b()
			            let x = X(b: b)
			            let a: X = x // Declared as P.a
			            return P(b: b, x: x, a: a)
			        }
			        let p: P = __safeDI_p()
			        self.init(p: p)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_onCodeWithRequiredReceiveOfUnavailableOnlyIfAvailableAlias_passesNilWhenEnclosingScopeProvidesTheAliasPropertyAsOnlyIfAvailableAliasOfSiblingThatReceivesTheReceiversAncestor() async throws {
		// D requires C's `onlyIfAvailable` alias `y` of `q: X?`, which nothing provides, so C declares `y` as `nil` and D
		// reads it. P's `onlyIfAvailable` alias `y` of `x` is farther, and requires nothing of P's children's order.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(isRoot: true)
				public final class Root: Instantiable {
				    public init(p: P) { self.p = p }
				    @Instantiated let p: P
				}
				""",
				"""
				@Instantiable
				public final class P: Instantiable {
				    public init(b: B, x: X, y: X?) { self.b = b; self.x = x; self.y = y }
				    @Instantiated let b: B
				    @Instantiated let x: X
				    @Received(fulfilledByDependencyNamed: "x", ofType: X.self, onlyIfAvailable: true) let y: X?
				}
				""",
				"""
				@Instantiable
				public final class X: Instantiable {
				    public init(b: B) { self.b = b }
				    @Received let b: B
				}
				""",
				"""
				@Instantiable
				public final class B: Instantiable {
				    public init(c: C) { self.c = c }
				    @Instantiated let c: C
				}
				""",
				"""
				@Instantiable
				public final class C: Instantiable {
				    public init(y: X?, d: D) { self.y = y; self.d = d }
				    @Received(fulfilledByDependencyNamed: "q", ofType: X?.self, onlyIfAvailable: true) let y: X?
				    @Instantiated let d: D
				}
				""",
				"""
				@Instantiable
				public final class D: Instantiable {
				    public init(y: X?) { self.y = y }
				    @Received let y: X?
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": """
			// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
			// Any modifications made to this file will be overwritten on subsequent builds.
			// Please refrain from editing this file directly.

			extension Root {
			    public convenience init() {
			        func __safeDI_b() -> B {
			            let c: C = __safeDI_c()
			            return B(c: c)
			        }
			        func __safeDI_c() -> C {
			            let y: X? = nil // Declared as C.y
			            let d = D(y: y)
			            return C(y: y, d: d)
			        }
			        func __safeDI_p() -> P {
			            let b: B = __safeDI_b()
			            let x = X(b: b)
			            let y: X? = x // Declared as P.y
			            return P(b: b, x: x, y: y)
			        }
			        let p: P = __safeDI_p()
			        self.init(p: p)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_onCodeWithRequiredReceiveOfUnavailableOnlyIfAvailableAlias_passesNilWhenEnclosingScopeDeclaresTheSiblingFirstAndProvidesTheAliasPropertyAsOnlyIfAvailableAliasOfIt() async throws {
		// As above, with P declaring `x` first.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(isRoot: true)
				public final class Root: Instantiable {
				    public init(p: P) { self.p = p }
				    @Instantiated let p: P
				}
				""",
				"""
				@Instantiable
				public final class P: Instantiable {
				    public init(x: X, b: B, y: X?) { self.x = x; self.b = b; self.y = y }
				    @Instantiated let x: X
				    @Instantiated let b: B
				    @Received(fulfilledByDependencyNamed: "x", ofType: X.self, onlyIfAvailable: true) let y: X?
				}
				""",
				"""
				@Instantiable
				public final class X: Instantiable {
				    public init(b: B) { self.b = b }
				    @Received let b: B
				}
				""",
				"""
				@Instantiable
				public final class B: Instantiable {
				    public init(c: C) { self.c = c }
				    @Instantiated let c: C
				}
				""",
				"""
				@Instantiable
				public final class C: Instantiable {
				    public init(y: X?, d: D) { self.y = y; self.d = d }
				    @Received(fulfilledByDependencyNamed: "q", ofType: X?.self, onlyIfAvailable: true) let y: X?
				    @Instantiated let d: D
				}
				""",
				"""
				@Instantiable
				public final class D: Instantiable {
				    public init(y: X?) { self.y = y }
				    @Received let y: X?
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": """
			// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
			// Any modifications made to this file will be overwritten on subsequent builds.
			// Please refrain from editing this file directly.

			extension Root {
			    public convenience init() {
			        func __safeDI_b() -> B {
			            let c: C = __safeDI_c()
			            return B(c: c)
			        }
			        func __safeDI_c() -> C {
			            let y: X? = nil // Declared as C.y
			            let d = D(y: y)
			            return C(y: y, d: d)
			        }
			        func __safeDI_p() -> P {
			            let b: B = __safeDI_b()
			            let x = X(b: b)
			            let y: X? = x // Declared as P.y
			            return P(x: x, b: b, y: y)
			        }
			        let p: P = __safeDI_p()
			        self.init(p: p)
			    }
			}
			""",
		])
	}
}
