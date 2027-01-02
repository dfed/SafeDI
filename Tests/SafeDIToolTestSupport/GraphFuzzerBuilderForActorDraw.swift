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

/// A draw from the template (`GraphFuzzerTemplateDraw`) of a loop of builders in which an actor takes one of the loop's
/// builders, the shape of a fault where a generated function got the builder as a plain parameter, which Swift 6 does not let
/// it send into the actor's initializer.
///
/// `Root` holds a builder of `Service` and one of `Screen`; `Service` receives the builder of `Screen`, which holds, itself or
/// deeper, a `Cache`, an actor that receives the builder of `Service`. `Service` also receives a `Configuration` of `Root`'s.
/// Every type's name starts with `S<seed>_`, so that the comparator compiles many seeds' graphs into one batch.
///
/// What each probe reads: that the actor's builder builds a new `Service` at each call, each with `Root`'s `Configuration`,
/// in the `Screen` that the loop's owner opens and in the one a `Service` opens.
///
/// The axes of the shape matrix the draw draws:
/// - Where the actor is (held by `Screen`, `Screen` itself, a type deeper, held by a `Screen` that is an actor too and takes no
///   builder): drawn.
/// - The builder's form (plain or `Sendable`): drawn.
/// - Whether the actor itself takes the builder, a child it builds does, or both do: drawn, both for a plain builder only
///   in a loop that holds nothing else from outside.
/// - Whether what takes the builder receives it under another label (`fulfilledByDependencyNamed:`): drawn.
/// - Whether a library declares every type but `Root`: drawn.
/// - How the actor that `Screen` holds is made (directly, by a builder, by a lazy value): drawn where a plain
///   builder is taken.
/// - How the child that takes a plain builder is `Sendable` (not at all, by its declaration, by an extension, on the main
///   actor): drawn.
/// - Whether the child that takes the builder also builds an actor of its own, `Ticker`, which takes nothing: drawn.
/// - What `Service` holds from outside the loop beside `Configuration` (nothing, an instance of a plain class, a builder that is
///   forwarded): drawn where a `Sendable` child takes a plain builder.
/// - Whether the actor takes that child inside a type that erases it, and how many such children it takes (1, 2, or 14, more than
///   Swift 6.2 weighs in one expression): drawn. Of the child and the type that erases it, either is `Sendable` or both are, where
///   the child is: Swift accepts each.
/// - Whether `Screen` also makes an actor of its own, `Clock`, that takes the plain builder itself: drawn beside erased children
///   of an actor in loops of two types.
/// - Whether `Screen` hands `Clock` a child too, `Pair`, that is `Sendable` and takes both builders of the loop: drawn in loops
///   of two types where `Screen` holds the actor `Cache`, itself or deeper.
/// - What the actor and that child share (nothing, an instance that is `Sendable` by its declaration, by an extension, on the
///   main actor or as a protocol says): drawn.
/// - How many types declare the loop (`Root` alone, or a `Home` that `Root` holds too, so that one function is handed builders of
///   two loops): drawn for a plain builder.
/// - Whether the loop stands beneath a type that forwards a value: drawn, with the builder that is forwarded.
/// - Whether the actor receives the builder only if available, and whether a type outside the loop builds the actor too, where
///   nothing provides the builder: drawn from seed `firstSeedOfBuilderOnlyIfAvailable` on, for a plain builder the actor itself
///   takes in the loop of one type. The seeds before it draw what they drew without this axis.
/// - Which half of an erased child is `Sendable`, and an actor beside the erased children that takes the builder: drawn more often
///   from seed `firstSeedOfErasedChildren` on, where every seed has an erased child.
/// - Declaration order: drawn, each type's properties as listed or reversed.
/// - A type reached beneath two parents: drawn, as a loop whose `Screen` two types make a builder of (`LoopOwners.two`). Both
///   parents declare the loop's builders.
///
/// Cells not drawn, each with its reason:
/// - A lazy value of `Service` in the builder's place: the tool rejects the loop it closes as a dependency cycle.
/// - A plain builder that one function reads for two types it builds, of which one is an actor: Swift 6 refuses 2.4.6's code too.
/// - A plain builder for an actor and its child both, where it holds an instance of a plain class or a forwarded builder: Swift 6
///   refuses 2.4.6's code too.
/// - A type reached beneath two parents of which one alone provides the builder, where the actor requires it: SafeDI refuses it.
/// - Loops of two types whose `screenBuilder` is a `SendableInstantiator` beside a plain `serviceBuilder`: SafeDI refuses them, as
///   the function that builds `Screen` would capture a builder that isn't `Sendable`.
/// - A plain builder that holds an instance of a plain class or a forwarded builder, for a child that isn't `Sendable`: Swift 6
///   refuses 2.4.6's code too.
/// - A builder read only if available in loops of two types, or by a type beside the actor: `SafeDIToolBuilderMadeForActorTests`
///   compares the whole text and compiles it.
/// - A builder that its owner declares `@Instantiated(onlyIfAvailable: true)`: the macro refuses it on an `Instantiator`.
/// - An erased builder: it differs in its type's spelling alone.
/// - The second module integration: both generate the same functions of a root. The draw's graphs run as `.moduleInfo` alone, with
///   a library that generates no code of its own. The library tests of `SafeDIToolBuilderMadeForActorTests`, whose library type
///   generates its own tree, run for each integration.
/// - A type that fills an open place of a library: `SafeDIToolBuilderMadeForActorTests` compares the whole text, for a place of the
///   actor itself and for one beneath it.
/// - A mock: its functions keep plain parameters, since a test's override may keep a builder.
/// - A type on the main actor or on another global actor: a generated function of that isolation calls its initializer.
///   For loops of two types on the main actor, `SafeDIToolBuilderMadeForActorTests` compares the whole text.
/// - Other spellings of the builder’s type: `GraphFuzzerSpellingDraw` writes a property in every spelling at every place.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template's
/// (`GraphFuzzerTemplateOracle`).
enum GraphFuzzerBuilderForActorDraw {
	/// "BldActor" in ASCII.
	static let randomSeedMask: UInt64 = 0x426C644163746F72
	/// The first seed whose actor receives the builder only if available.
	static let firstSeedOfBuilderOnlyIfAvailable: UInt64 = 208
	/// The first seed after those, from which on every graph has erased children in a loop of two types.
	static let firstSeedOfErasedChildren: UInt64 = 240

	/// Where the actor is beneath the builder of `Screen`.
	enum Place: CaseIterable, Equatable {
		case screenItself
		case heldByScreen
		case heldDeeper
		/// The `Screen` that holds it is an actor too, and only hands the builder on.
		case heldByActor
	}

	/// The form in which the actor takes what builds `Service`.
	enum Form: CaseIterable, Equatable {
		case instantiator
		case sendableInstantiator
	}

	/// How `Screen` makes the actor it holds.
	enum Maker: CaseIterable, Equatable {
		case initializer
		case instantiator
		case lazilyInstantiated
	}

	/// What makes an instance `Sendable`.
	enum Sendability: CaseIterable, Equatable {
		case nothing
		case declaration
		case `extension`
		case mainActor
	}

	/// What `Service` holds from outside the loop, beside `Configuration`.
	enum Outside: CaseIterable, Equatable {
		case nothing
		case plainInstance
		case forwardedBuilder
	}

	/// How many types declare the loop's builders.
	enum LoopOwners: CaseIterable, Equatable {
		case one
		case two
	}

	/// How the actor receives the builder.
	enum Reading: CaseIterable, Equatable {
		case required
		case onlyIfAvailable
		/// `Lobby`, which `Root` holds beside the loop, builds the actor too, and nothing provides the builder there.
		case onlyIfAvailableAndMissingOutsideLoop
	}

	/// What the actor and the child it builds both hold.
	enum Shared: CaseIterable, Equatable {
		case nothing
		case declaredSendable
		case sendableByExtension
		case onMainActor
		case behindProtocol
	}

	/// Which of a child and the type that erases it is `Sendable`, in the way the draw says the child is.
	enum SendableHalf: CaseIterable, Equatable {
		case child
		case eraser
		case both
	}

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let place: Place
		let form: Form
		let childTakesBuilder: Bool
		/// Whether the actor takes the builder beside the child that does.
		let actorTakesBuilderToo: Bool
		/// Whether what takes the builder receives it under another label than the loop declares.
		let builderIsRenamed: Bool
		let maker: Maker
		let childSendability: Sendability
		/// Whether the child that takes the builder builds an actor that doesn’t.
		let childBuildsActor: Bool
		let outside: Outside
		let shared: Shared
		let loopOwners: LoopOwners
		let reading: Reading
		let typesAreInLibrary: Bool
		let propertiesAreReversed: Bool
		/// How many children that take the builder the actor takes inside a type that erases each, or 0 where it takes the one child
		/// as it is.
		let erasedChildCount: Int
		/// Which of the two types is `Sendable` where the children are erased.
		let sendableHalf: SendableHalf
		/// Whether `Screen` also makes an actor that takes the builder itself.
		let screenMakesActorThatTakesBuilder: Bool
		/// Whether that actor also takes a child of `Screen` that holds both builders of the loop.
		let childTakesBothBuilders: Bool

		/// What starts the name of each of the graph's types.
		var typePrefix: String {
			"S\(seed)_"
		}

		/// The label under which the actor or its child holds what builds `Service`.
		var takenBuilderLabel: String {
			builderIsRenamed ? "makeService" : "serviceBuilder"
		}

		/// What `Lobby` holds: the actor, or the actor that holds it.
		var lobbysLabelAndType: (label: String, type: String) {
			switch place {
			case .screenItself, .heldByActor: ("screen", "Screen")
			case .heldByScreen, .heldDeeper: ("cache", "Cache")
			}
		}
	}

	static func draw(seed: UInt64) -> Draw {
		guard seed < firstSeedOfBuilderOnlyIfAvailable else {
			return seed < firstSeedOfErasedChildren ? drawOfBuilderOnlyIfAvailable(seed: seed) : drawOfErasedChildren(seed: seed)
		}
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let form = random.element(of: Form.allCases)
		let childSendability = form == .instantiator && random.percentChance(60) ? random.element(of: Sendability.allCases) : .nothing
		let isPlainForSendableChild = childSendability != .nothing
		let drawnPlace = random.element(of: Place.allCases)
		let outside = isPlainForSendableChild ? random.element(of: Outside.allCases) : .nothing
		// What is forwarded reaches the loop of the type it is forwarded to alone.
		let loopOwners: LoopOwners = form == .instantiator && outside != .forwardedBuilder && random.percentChance(40) ? .two : .one
		let childTakesBuilder = isPlainForSendableChild || random.percentChance(35)
		let actorTakesSendableBuilderToo = childTakesBuilder && form == .sendableInstantiator && random.percentChance(60)
		let makerForSendableChild: Maker = isPlainForSendableChild && drawnPlace == .heldByScreen ? random.element(of: Maker.allCases) : .initializer
		let shared: Shared = isPlainForSendableChild || drawnPlace == .heldByActor ? random.element(of: Shared.allCases) : .nothing
		let typesAreInLibrary = random.percentChance(50)
		let propertiesAreReversed = random.percentChance(50)
		let actorTakesPlainBuilderToo = form == .instantiator && childTakesBuilder && outside == .nothing && random.percentChance(60)
		// More of these graphs hold the actor in `Screen`, where a builder or a lazy value may make it.
		let place = actorTakesPlainBuilderToo && random.percentChance(60) ? .heldByScreen : drawnPlace
		let maker = form == .instantiator && (actorTakesPlainBuilderToo || !isPlainForSendableChild) && place == .heldByScreen ? random.element(of: Maker.allCases) : makerForSendableChild
		let builderIsRenamed = random.percentChance(30)
		let childBuildsActor = childTakesBuilder && random.percentChance(50)
		// Drawn last, so that a seed whose child isn't erased keeps the graph it had before children were. Where they are, more of
		// the graphs have the shape in which Swift is asked about each child: loops of two types, and an actor that takes nothing else.
		let erasedChildCount = childTakesBuilder && random.percentChance(50) ? random.element(of: [1, 2, 14]) : 0
		// Swift weighs both generated functions only for a child where child and eraser are `Sendable`, so 14 of them are. Of a
		// single one, one of the two is, so that the answer rests on that one.
		let drawnHalf = random.element(of: SendableHalf.allCases)
		let sendableHalf: SendableHalf = if erasedChildCount == 14 {
			.both
		} else if erasedChildCount == 1, drawnHalf == .both {
			.child
		} else {
			drawnHalf
		}
		let asksAboutErasedChildren = erasedChildCount > 0 && form == .instantiator && outside != .forwardedBuilder && random.percentChance(70)
		let screenMakesActorThatTakesBuilder = asksAboutErasedChildren && outside == .nothing && place == .heldByScreen && maker == .initializer && random.percentChance(50)
		let finalLoopOwners: LoopOwners = asksAboutErasedChildren ? .two : loopOwners
		let screenHoldsActor = place == .heldByScreen && maker == .initializer || place == .heldDeeper
		let childTakesBothBuilders = screenHoldsActor && form == .instantiator && outside == .nothing && finalLoopOwners == .two && random.percentChance(50)
		return Draw(
			seed: seed,
			place: place,
			form: form,
			childTakesBuilder: childTakesBuilder,
			actorTakesBuilderToo: !asksAboutErasedChildren && (actorTakesSendableBuilderToo || actorTakesPlainBuilderToo),
			builderIsRenamed: builderIsRenamed,
			maker: maker,
			childSendability: childSendability,
			childBuildsActor: childBuildsActor,
			outside: outside,
			shared: shared,
			loopOwners: finalLoopOwners,
			reading: .required,
			typesAreInLibrary: typesAreInLibrary,
			propertiesAreReversed: propertiesAreReversed,
			erasedChildCount: erasedChildCount,
			sendableHalf: sendableHalf,
			screenMakesActorThatTakesBuilder: screenMakesActorThatTakesBuilder || childTakesBothBuilders,
			childTakesBothBuilders: childTakesBothBuilders,
		)
	}

	private static func drawOfBuilderOnlyIfAvailable(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let place = random.element(of: Place.allCases)
		return Draw(
			seed: seed,
			place: place,
			form: .instantiator,
			childTakesBuilder: false,
			actorTakesBuilderToo: false,
			builderIsRenamed: random.percentChance(30),
			maker: place == .heldByScreen ? random.element(of: Maker.allCases) : .initializer,
			childSendability: .nothing,
			childBuildsActor: false,
			outside: .nothing,
			shared: .nothing,
			loopOwners: .one,
			reading: random.percentChance(70) ? .onlyIfAvailableAndMissingOutsideLoop : .onlyIfAvailable,
			typesAreInLibrary: random.percentChance(50),
			propertiesAreReversed: random.percentChance(50),
			erasedChildCount: 0,
			sendableHalf: .child,
			screenMakesActorThatTakesBuilder: false,
			childTakesBothBuilders: false,
		)
	}

	private static func drawOfErasedChildren(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let sendableHalf = random.element(of: SendableHalf.allCases)
		// As in `draw(seed:)`, 14 children are `Sendable` with what erases them, and one alone has one such half.
		let erasedChildCount = sendableHalf == .both ? random.element(of: [2, 14]) : random.element(of: [1, 2])
		let childTakesBothBuilders = random.percentChance(50)
		return Draw(
			seed: seed,
			place: .heldByScreen,
			form: .instantiator,
			childTakesBuilder: true,
			actorTakesBuilderToo: false,
			builderIsRenamed: random.percentChance(30),
			maker: .initializer,
			childSendability: random.element(of: Sendability.allCases),
			childBuildsActor: random.percentChance(50),
			outside: .nothing,
			shared: random.element(of: Shared.allCases),
			loopOwners: .two,
			reading: .required,
			typesAreInLibrary: random.percentChance(50),
			propertiesAreReversed: random.percentChance(50),
			erasedChildCount: erasedChildCount,
			sendableHalf: sendableHalf,
			screenMakesActorThatTakesBuilder: childTakesBothBuilders || random.percentChance(50),
			childTakesBothBuilders: childTakesBothBuilders,
		)
	}

	/// The graph of `draw` for the template's oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(name: "builder for actor seed \(draw.seed)", modules: modules(of: draw), probePaths: probePaths(of: draw))
	}

	/// The modules of `draw`: `App`, and beneath it `Library` where that declares the types (`typesAreInLibrary`).
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		let service = switch draw.form {
		case .instantiator:
			(label: "serviceBuilder", type: "Instantiator<\(prefix)Service>")
		case .sendableInstantiator:
			(label: "serviceBuilder", type: "SendableInstantiator<\(prefix)Service>")
		}
		let screenBuilderType = "\(draw.form == .sendableInstantiator ? "Sendable" : "")Instantiator<\(prefix)Screen>"
		let actorNames = switch draw.place {
		case .screenItself: ["Screen", "Ticker"]
		case .heldByScreen, .heldDeeper: ["Cache", "Clock", "Ticker"]
		case .heldByActor: ["Screen", "Cache", "Ticker"]
		}
		let isRequired = draw.reading == .required
		let receivedArguments = (draw.builderIsRenamed ? ["fulfilledByDependencyNamed: \"\(service.label)\"", "ofType: \(service.type).self"] : [])
			+ (isRequired ? [] : ["onlyIfAvailable: true"])
		let receivedService = Member(
			attribute: "@Received" + (receivedArguments.isEmpty ? "" : "(\(receivedArguments.joined(separator: ", ")))"),
			label: draw.takenBuilderLabel,
			type: "\(service.type)\(isRequired ? "" : "?")",
		)
		let settingsType = draw.shared == .behindProtocol ? "any \(prefix)SettingsProtocol" : "\(prefix)Settings"
		let children = children(of: draw)
		let actorsMembers = (draw.shared == .nothing ? [] : [Member(attribute: "@Instantiated", label: "settings", type: settingsType)])
			+ children.map { child in
				draw.erasedChildCount == 0
					? Member(attribute: "@Instantiated", label: child.label, type: "\(prefix)\(child.type)")
					: Member(attribute: "@Instantiated(fulfilledByType: \"\(prefix)\(child.type)\", erasedToConcreteExistential: true)", label: child.label, type: "\(prefix)Any\(child.type)")
			}
			+ (!draw.childTakesBuilder || draw.actorTakesBuilderToo ? [receivedService] : [])
		func declaration(of type: String, isRoot: Bool = false, sendability: Sendability = .declaration, macroArguments: String = "", protocols: String = "", _ members: [Member]) -> String {
			let isActor = actorNames.contains(type)
			let isNonisolated = !isActor && sendability == .mainActor
			let members = draw.propertiesAreReversed ? members.reversed() : members
			return """
			\(isNonisolated ? "@MainActor\n" : "")@Instantiable\(isRoot ? "(isRoot: true)" : macroArguments)
			public \(isActor ? "actor" : "final class") \(prefix)\(type): Instantiable\(protocols)\(!isActor && sendability == .declaration ? ", @unchecked Sendable" : "") {
			    \(isNonisolated ? "nonisolated " : "")public init(\(members.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\(members.map { "        self.\($0.label) = \($0.label)\n" }.joined())    }

			\(members.map { "    \($0.attribute) public \(isActor || isNonisolated ? "nonisolated(unsafe) " : "")let \($0.label): \($0.type)\n" }.joined())}
			\(sendability == .extension ? "extension \(prefix)\(type): @unchecked Sendable {}\n" : "")
			"""
		}
		let configuration = Member(attribute: "@Instantiated", label: "configuration", type: "\(prefix)Configuration")
		let builders = [
			Member(attribute: "@Instantiated", label: service.label, type: service.type),
			Member(attribute: "@Instantiated", label: "screenBuilder", type: screenBuilderType),
		]
		let homes = draw.loopOwners == .two ? [Member(attribute: "@Instantiated", label: "home", type: "\(prefix)Home")] : []
		let themeBuilderType = "Instantiator<\(prefix)Theme>"
		let heldFromOutside: [Member]
		let root: String
		var types = [
			"""
			@Instantiable
			public final class \(prefix)Configuration: Instantiable, Sendable {
			    public init() {}
			}

			""",
		]
		switch draw.outside {
		case .nothing:
			heldFromOutside = []
			switch draw.reading {
			case .required, .onlyIfAvailable:
				root = declaration(of: "Root", isRoot: true, [configuration] + homes + builders)
			case .onlyIfAvailableAndMissingOutsideLoop:
				root = declaration(of: "Root", isRoot: true, [
					configuration,
					Member(attribute: "@Instantiated", label: "lobby", type: "\(prefix)Lobby"),
					Member(attribute: "@Instantiated", label: "worker", type: "\(prefix)Worker"),
				])
				let held = draw.lobbysLabelAndType
				types.append(declaration(of: "Lobby", sendability: .nothing, [Member(attribute: "@Instantiated", label: held.label, type: "\(prefix)\(held.type)")]))
				types.append(declaration(of: "Worker", sendability: .nothing, builders))
			}
		case .plainInstance:
			heldFromOutside = [Member(attribute: "@Received", label: "store", type: "\(prefix)Store")]
			root = declaration(of: "Root", isRoot: true, [configuration, Member(attribute: "@Instantiated", label: "store", type: "\(prefix)Store")] + homes + builders)
			types.append(declaration(of: "Store", sendability: .nothing, []))
		case .forwardedBuilder:
			heldFromOutside = [Member(attribute: "@Received", label: "forwardedThemeBuilder", type: themeBuilderType)]
			root = declaration(of: "Root", isRoot: true, [
				configuration,
				Member(attribute: "@Instantiated", label: "themeBuilder", type: themeBuilderType),
				Member(attribute: "@Instantiated", label: "workerBuilder", type: "Instantiator<\(prefix)Worker>"),
			])
			types.append(declaration(of: "Theme", sendability: .nothing, []))
			types.append(declaration(of: "Worker", sendability: .nothing, [Member(attribute: "@Forwarded", label: "forwardedThemeBuilder", type: themeBuilderType)] + builders))
		}
		if draw.loopOwners == .two {
			types.append(declaration(of: "Home", sendability: .nothing, builders))
		}
		types.append(declaration(of: "Service", [
			Member(attribute: "@Received", label: "screenBuilder", type: screenBuilderType),
			Member(attribute: "@Received", label: "configuration", type: "\(prefix)Configuration"),
		] + heldFromOutside))
		switch draw.shared {
		case .nothing:
			break
		case .declaredSendable:
			types.append(declaration(of: "Settings", []))
		case .sendableByExtension:
			types.append(declaration(of: "Settings", sendability: .extension, []))
		case .onMainActor:
			types.append(declaration(of: "Settings", sendability: .mainActor, []))
		case .behindProtocol:
			types.append("public protocol \(prefix)SettingsProtocol: AnyObject, Sendable {}\n")
			types.append(declaration(of: "Settings", macroArguments: "(fulfillingAdditionalTypes: [\(prefix)SettingsProtocol.self])", protocols: ", \(prefix)SettingsProtocol", []))
		}
		if draw.childTakesBuilder {
			for child in children {
				types.append(declaration(of: child.type, sendability: draw.erasedChildCount > 0 && draw.sendableHalf == .eraser ? .nothing : draw.childSendability, (draw.shared == .nothing ? [] : [Member(attribute: "@Received", label: "settings", type: settingsType)]) + [receivedService] + (draw.childBuildsActor ? [Member(attribute: "@Instantiated", label: "ticker", type: "\(prefix)Ticker")] : [])))
				if draw.erasedChildCount > 0 {
					types.append(eraser(of: "\(prefix)\(child.type)", named: "\(prefix)Any\(child.type)", sendability: draw.sendableHalf == .child ? .nothing : draw.childSendability))
				}
			}
		}
		if draw.childBuildsActor {
			types.append(declaration(of: "Ticker", []))
		}
		let actorBeside = (draw.screenMakesActorThatTakesBuilder ? [Member(attribute: "@Instantiated", label: "clock", type: "\(prefix)Clock")] : [])
			+ (draw.childTakesBothBuilders ? [Member(attribute: "@Instantiated", label: "pair", type: "\(prefix)Pair")] : [])
		if draw.screenMakesActorThatTakesBuilder {
			types.append(declaration(of: "Clock", (draw.childTakesBothBuilders ? [Member(attribute: "@Received", label: "pair", type: "\(prefix)Pair")] : []) + [receivedService]))
		}
		if draw.childTakesBothBuilders {
			types.append(declaration(of: "Pair", [receivedService, Member(attribute: "@Received", label: "screenBuilder", type: screenBuilderType)]))
		}
		switch draw.place {
		case .screenItself:
			types.append(declaration(of: "Screen", actorsMembers))
		case .heldByScreen:
			let cache = switch draw.maker {
			case .initializer:
				Member(attribute: "@Instantiated", label: "cache", type: "\(prefix)Cache")
			case .instantiator:
				Member(attribute: "@Instantiated", label: "cacheBuilder", type: "Instantiator<\(prefix)Cache>")
			case .lazilyInstantiated:
				Member(attribute: "@Instantiated", label: "cache", type: "LazilyInstantiated<\(prefix)Cache>")
			}
			types.append(declaration(of: "Screen", [cache] + actorBeside))
		case .heldByActor:
			types.append(declaration(of: "Screen", [Member(attribute: "@Instantiated", label: "cache", type: "\(prefix)Cache")]))
		case .heldDeeper:
			types.append(declaration(of: "Screen", [Member(attribute: "@Instantiated", label: "holder", type: "\(prefix)Holder")] + actorBeside))
			types.append(declaration(of: "Holder", [Member(attribute: "@Instantiated", label: "cache", type: "\(prefix)Cache")]))
		}
		if draw.place != .screenItself {
			types.append(declaration(of: "Cache", actorsMembers))
		}
		guard draw.typesAreInLibrary else {
			return [ModuleFixture(name: "App", packageName: "apppackage", swiftFileContentByFilePath: ["App.swift": (["import SafeDI\n", root] + types).joined(separator: "\n")])]
		}
		return [
			ModuleFixture(name: "Library", packageName: "librarypackage", swiftFileContentByFilePath: ["Library.swift": (["import SafeDI\n"] + types).joined(separator: "\n")]),
			ModuleFixture(name: "App", packageName: "apppackage", swiftFileContentByFilePath: ["App.swift": ["import Library\nimport SafeDI\n", root].joined(separator: "\n")], dependencies: ["Library"]),
		]
	}

	/// The probes of `draw`'s graph: what the actor's builder builds, in each round of `Screen`.
	static func probePaths(of draw: Draw) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let cache = switch draw.place {
		case .screenItself:
			""
		case .heldByScreen:
			switch draw.maker {
			case .initializer:
				".cache"
			case .instantiator:
				".cacheBuilder.instantiate()"
			case .lazilyInstantiated:
				".cache.instance"
			}
		case .heldByActor:
			".cache"
		case .heldDeeper:
			".holder.cache"
		}
		let takers = children(of: draw).map { child in (name: child.label, path: "screen\(cache).\(child.label)\(draw.erasedChildCount == 0 ? "" : ".erased")") }
			+ (draw.screenMakesActorThatTakesBuilder ? [(name: "clock", path: "screen.clock")] : [])
			+ (draw.childTakesBothBuilders ? [(name: "pair", path: "screen.pair")] : [])
			+ (!draw.childTakesBuilder || draw.actorTakesBuilderToo ? [(name: "actor", path: "screen\(cache)")] : [])
		let build = "holder.\(draw.takenBuilderLabel)\(draw.reading == .required ? "" : "!").instantiate()"
		// What holds the loop's builders.
		let owners = switch draw.outside {
		case .nothing, .plainInstance:
			switch draw.reading {
			case .required, .onlyIfAvailable:
				[(name: "root", path: "root")] + (draw.loopOwners == .two ? [(name: "home", path: "root.home")] : [])
			case .onlyIfAvailableAndMissingOutsideLoop:
				[(name: "worker", path: "root.worker")]
			}
		case .forwardedBuilder:
			[(name: "worker", path: "root.workerBuilder.instantiate(root.themeBuilder)")]
		}
		let rounds = [(name: "first", screen: "owner.screenBuilder.instantiate()"), (name: "second", screen: "owner.serviceBuilder.instantiate().screenBuilder.instantiate()")]
		let outsideLoop = switch draw.reading {
		case .required, .onlyIfAvailable:
			[GraphFuzzerTemplateDraw.ProbePath]()
		case .onlyIfAvailableAndMissingOutsideLoop:
			[GraphFuzzerTemplateDraw.ProbePath(
				name: "lobby, actor",
				expression: "{ () -> String in let root = \(draw.typePrefix)Root(); return withExtendedLifetime(root) { \"\\(root.lobby.\(draw.lobbysLabelAndType.label)\(draw.place == .heldByActor ? ".cache" : "").\(draw.takenBuilderLabel) == nil)\" } }()",
				expected: "true",
			)]
		}
		return outsideLoop + owners.flatMap { owner in
			rounds.flatMap { round in
				takers.map { taker in
					GraphFuzzerTemplateDraw.ProbePath(
						name: "\(owner.name), \(round.name) round, \(taker.name)",
						expression: "{ () -> String in let root = \(draw.typePrefix)Root(); let owner = \(owner.path); let screen = \(round.screen); let holder = \(taker.path); let first = \(build); let second = \(build); return withExtendedLifetime(root) { \"\\(first === second ? \"one\" : \"two\") \\(first.configuration === root.configuration && second.configuration === root.configuration)\" } }()",
						expected: "two true",
					)
				}
			}
		}
	}

	/// The children of the actor that take the builder: `Loader`, and where they are erased as many more as the draw says.
	private static func children(of draw: Draw) -> [(label: String, type: String)] {
		guard draw.childTakesBuilder else { return [] }
		return [(label: "loader", type: "Loader")] + (0..<max(draw.erasedChildCount - 1, 0)).map { (label: "loader\($0)", type: "Loader\($0)") }
	}

	/// A type that holds a `type` and says nothing of it.
	private static func eraser(of type: String, named name: String, sendability: Sendability) -> String {
		"""
		\(sendability == .mainActor ? "@MainActor\n" : "")public final class \(name)\(sendability == .declaration ? ": @unchecked Sendable" : "") {
		    \(sendability == .mainActor ? "nonisolated " : "")public init(_ erased: \(type)) {
		        self.erased = erased
		    }

		    public \(sendability == .mainActor ? "nonisolated(unsafe) " : "")let erased: \(type)
		}
		\(sendability == .extension ? "extension \(name): @unchecked Sendable {}\n" : "")
		"""
	}

	private struct Member {
		let attribute: String
		let label: String
		let type: String
	}
}
