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
import SwiftParser
import SwiftSyntax

/// Reads `safeDIOverrides` values into locals declared before the outermost
/// `@Sendable` builder function of a sendable subtree.
///
/// `SafeDIOverrides` is not `Sendable` whenever any of its stored closures
/// is not, so code lexically inside a `@Sendable` function — at any depth,
/// including inside builder functions of nested instantiators — must not
/// reference it. Every value in a sendable subtree's configuration is
/// `Sendable`: its closures are generated `@Sendable`, and each of its
/// defaults is stored as a `@Sendable` closure that the function calls
/// (`generateConfigurationStruct`). So each value is read into a local
/// outside the function and the function captures the local instead.
///
/// The mock body walk asks the extractor for a local each time it would
/// otherwise read `safeDIOverrides`, so every extracted local has exactly
/// one reader. A node's own arguments are read through an enclosing
/// extractor exactly once, where the node's parent computes them. The
/// builder that created the extractor then emits the recorded
/// `let <localName> = <expression>` lines before its function.
///
/// A local is named after the function and the override's path, its labels
/// joined with underscores, which labels may hold too: `header.leaf` and
/// `header_leaf` join to one name, and a sibling labeled
/// `screenBuilder__safeDIBuilder` declares the function a local of
/// `screenBuilder` would be named. So each local is claimed from `names`, the
/// allocator of the scope the locals are declared in, which holds that scope's
/// names and those of each scope inside the function the walk has entered,
/// where the local is read (`reserve(_:)`). A builder function of a scope
/// enclosing that one needs no reservation: it builds a property on the
/// override's path, whose label every local of the function spells after
/// the function's own.
///
/// Where the function builds a node whose configuration is `Sendable` (`configurationPath`), the function reads the
/// whole configuration from one local instead, `<function>__overrides`, and every read beneath it is that local's
/// member: a configuration of the `Sendable` form whose every field is proven `Sendable` is itself `Sendable`
/// (`ConfigurationRecord.configurationStruct`), and it holds its fields behind one immutable reference, so the read
/// gives each field the value the read of the field would.
final class SendableOverrideExtractor {
	/// - Parameter configurationPath: The path of the configuration of the node whose builder function starts the
	///   extraction, where that configuration is `Sendable`, which the function then reads through one local.
	init(functionName: String, names: GeneratedNameAllocator, configurationPath: String? = nil) {
		self.functionName = functionName
		self.names = names
		self.configurationPath = configurationPath
	}

	/// Records that `expression` is read into a local named after the
	/// outermost `@Sendable` function, and returns that local's name, or the member of the configuration's local
	/// that `expression` reads. An expression read before, as the override path of a type a cycle builds again is
	/// the path of the nearest same-type place above it, returns the local that read it, so one override is read
	/// into one local.
	func extract(_ expression: String, localNameSuffix: String) -> String {
		if let configurationPath, expression.hasPrefix("\(configurationPath).") {
			let localName: String
			if let configurationLocalName {
				localName = configurationLocalName
			} else {
				localName = names.claim("\(functionName)__\(Self.configurationLocalNameSuffix)".spelledAsJoinedIdentifier)
				configurationLocalName = localName
				extractions.append((localName: localName, expression: configurationPath))
			}
			return localName + expression.dropFirst(configurationPath.count)
		} else if let localName = localNameByExpression[expression] {
			return localName
		} else {
			let localName = names.claim("\(functionName)__\(localNameSuffix)".spelledAsJoinedIdentifier)
			extractions.append((localName: localName, expression: expression))
			localNameByExpression[expression] = localName
			return localName
		}
	}

	/// The local each expression extracted so far was read into.
	private var localNameByExpression = [String: String]()

	/// Keeps every later local apart from `names`, which a scope inside the function declares: a local named as one
	/// would be hidden by it where it is read.
	func reserve(_ names: some Sequence<String>) {
		self.names.reserve(names)
	}

	/// The `(localName, expression)` pairs recorded so far, in the order
	/// they were extracted.
	private(set) var extractions = [(localName: String, expression: String)]()

	/// The names of the scope the locals are declared in, the locals among them.
	private(set) var names: GeneratedNameAllocator

	private let functionName: String
	private let configurationPath: String?
	/// The local the configuration at `configurationPath` is read into, once something reads it.
	private var configurationLocalName: String?

	/// The suffix of the name of the local a whole configuration is read into.
	private static let configurationLocalNameSuffix = "overrides"
}
