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

/// `item` in every spelling, at every place (`GraphFuzzerSpellingDraw.Family.spellingAtPlace`).
///
/// `Subject` holds `item` in the spelling and builds `Leaf`, which receives it again; `Page` builds `Subject` and declares
/// what a received or renamed `item` reads. What each app checks: `Subject` holds something and holds what the spelling
/// says, by identity, and `Leaf` holds the same.
extension GraphFuzzerSpellingDraw {
	/// Where `Subject` stands.
	enum Place: String, CaseIterable, Sendable {
		/// Beneath the root of the app’s one module.
		case root
		/// In a loop: `Subject` builds a `Step` that builds a `Subject` again, and the second round is checked too.
		case loop
		/// Beneath a loop of another type, `Hub`, entered twice.
		case beneathLoop
		/// Beneath a library’s `generateDependencyTree` type, in the library.
		case library
		/// In the app, filling a place of a library’s `generateDependencyTree` type.
		case fill
		/// Beneath the root of a mock.
		case mock
		/// In a loop beneath the root of a mock.
		case mockLoop

		var isInLoop: Bool {
			self == .loop || self == .mockLoop
		}

		var isInMock: Bool {
			self == .mock || self == .mockLoop
		}
	}

	/// The form a property holds a value in, and how a test makes and reads one.
	struct Form: Equatable, Sendable {
		enum Kind: Equatable, Sendable {
			case document
			case provided
			case readable
			case composition
			case erasedReadable
			case closure
			case sendableClosure
			case lazy
			case sendableLazy
			case instantiator
			case sendableInstantiator
			case erasedInstantiator
			case sendableErasedInstantiator
		}

		init(_ kind: Kind, argumentCount: Int = 0, isOptional: Bool = false, holdsOptional: Bool = false, value: String = "Document", buildsErasedReadable: Bool = false) {
			self.kind = kind
			self.argumentCount = argumentCount
			self.isOptional = isOptional
			self.holdsOptional = holdsOptional
			self.value = value
			self.buildsErasedReadable = buildsErasedReadable
		}

		let kind: Kind
		/// How many values an instantiator is called with.
		let argumentCount: Int
		let isOptional: Bool
		/// Whether a lazy wrapper is of an optional.
		let holdsOptional: Bool
		/// The type a lazy wrapper is of.
		let value: String
		/// Whether an erased instantiator builds `AnyReadable` rather than `any Readable`.
		let buildsErasedReadable: Bool

		func with(isOptional: Bool) -> Form {
			Form(kind, argumentCount: argumentCount, isOptional: isOptional, holdsOptional: holdsOptional, value: value, buildsErasedReadable: buildsErasedReadable)
		}

		/// The type without its optional.
		var wrappedType: String {
			let built = buildsErasedReadable ? "AnyReadable" : "any Readable"
			let lazyValue = value + (holdsOptional ? "?" : "")
			return switch kind {
			case .document: "Document"
			case .provided: "Provided"
			case .readable: "any Readable"
			case .composition: "any Readable & Writable"
			case .erasedReadable: "AnyReadable"
			case .closure: "() -> Provided"
			case .sendableClosure: "@Sendable () -> Provided"
			case .lazy: "LazilyInstantiated<\(lazyValue)>"
			case .sendableLazy: "SendableLazilyInstantiated<\(lazyValue)>"
			case .instantiator: "Instantiator<\(product.name)>"
			case .sendableInstantiator: "SendableInstantiator<\(product.name)>"
			case .erasedInstantiator: "ErasedInstantiator<\(product.argumentType), \(built)>"
			case .sendableErasedInstantiator: "SendableErasedInstantiator<\(product.argumentType), \(built)>"
			}
		}

		var type: String {
			guard isOptional else { return wrappedType }
			return switch kind {
			case .document, .provided, .erasedReadable, .lazy, .sendableLazy, .instantiator, .sendableInstantiator, .erasedInstantiator, .sendableErasedInstantiator:
				wrappedType + "?"
			case .readable, .composition, .closure, .sendableClosure:
				"(\(wrappedType))?"
			}
		}

		/// What an instantiator builds.
		var product: Product {
			Product.allCases[argumentCount]
		}

		/// An expression of `AnyObject?` that is the object `expression`, a property of this form, holds or makes: for an
		/// instantiator the first value it was called with, which the built object holds, or `provided` where it takes none.
		func object(of expression: String) -> String {
			switch kind {
			case .document, .provided, .readable, .composition, .erasedReadable:
				return "(\(expression) as AnyObject?)"
			case .closure, .sendableClosure:
				return "((\(expression) as (() -> Provided)?).map { $0() } as AnyObject?)"
			case .lazy, .sendableLazy:
				return "((\(expression) as \(wrappedType)?).flatMap { $0.instance as AnyObject? })"
			case .instantiator, .sendableInstantiator, .erasedInstantiator, .sendableErasedInstantiator:
				let isErased = kind == .erasedInstantiator || kind == .sendableErasedInstantiator
				let built = isErased ? buildsErasedReadable ? "($0.wrapped as! \(product.name))" : "($0 as! \(product.name))" : "$0"
				let read = argumentCount == 0 ? "_ in provided as AnyObject" : "\(built).first as AnyObject"
				return "((\(expression) as \(wrappedType)?).map { $0.instantiate(\(product.arguments)) }.map { \(read) })"
			}
		}

		/// An expression that makes one, to forward.
		var sample: String {
			switch kind {
			case .document:
				return "Document()"
			case .provided, .readable:
				return "provided"
			case .composition:
				return "readableAndWritable"
			case .erasedReadable:
				return "AnyReadable(provided)"
			case .closure, .sendableClosure:
				return "{ provided }"
			case .lazy, .sendableLazy:
				return "\(wrappedType) { \(value == "Document" || value == "AnyReadable" ? "Document()" : "provided") }"
			case .instantiator, .sendableInstantiator, .erasedInstantiator, .sendableErasedInstantiator:
				let isErased = kind == .erasedInstantiator || kind == .sendableErasedInstantiator
				let built = isErased && buildsErasedReadable ? "AnyReadable(\(product.construction))" : product.construction
				return "\(wrappedType) {\(product.closureParameters) \(built) }"
			}
		}

		/// The attribute of a property that builds an instantiator of this form.
		var instantiatedAttribute: String {
			guard kind == .erasedInstantiator || kind == .sendableErasedInstantiator else { return "@Instantiated" }
			return "@Instantiated(fulfilledByType: \"\(product.name)\"\(buildsErasedReadable ? ", erasedToConcreteExistential: true" : ""))"
		}
	}

	/// The type an instantiator builds, by how many values it forwards.
	enum Product: CaseIterable, Sendable {
		case ofNone
		case ofOne
		case ofTwo

		var name: String {
			switch self {
			case .ofNone: "ProductOfNone"
			case .ofOne: "ProductOfOne"
			case .ofTwo: "ProductOfTwo"
			}
		}

		var forwardedLabels: [String] {
			switch self {
			case .ofNone: []
			case .ofOne: ["first"]
			case .ofTwo: ["first", "second"]
			}
		}

		var argumentType: String {
			switch self {
			case .ofNone: "()"
			case .ofOne: "Provided"
			case .ofTwo: "(first: Provided, second: Provided)"
			}
		}

		var arguments: String {
			switch self {
			case .ofNone: ""
			case .ofOne: "provided"
			case .ofTwo: "(first: provided, second: provided)"
			}
		}

		var closureParameters: String {
			switch self {
			case .ofNone: ""
			case .ofOne: " first in"
			case .ofTwo: " values in"
			}
		}

		var construction: String {
			switch self {
			case .ofNone: "ProductOfNone()"
			case .ofOne: "ProductOfOne(first: first)"
			case .ofTwo: "ProductOfTwo(first: values.first, second: values.second)"
			}
		}

		var declaration: Declaration {
			Declaration(name, forwardedLabels.map { Member(attribute: "@Forwarded", label: $0, type: "Provided") }, conformances: "Instantiable, Readable, Sendable", keepsOrder: true)
		}
	}

	/// One spelling with one way to provide what it reads.
	struct Spelling: Equatable, Sendable {
		/// What `Subject.item` must hold.
		enum Expectation: Equatable, Sendable {
			/// Something.
			case built
			/// Nothing: no type fulfills it.
			case nothing
			/// What `Subject`’s own `source` holds, in a form.
			case ownSource(Form)
			/// What the property of `Page` holds, in a form.
			case pageSource(Form)
		}

		/// The spelling, such as `Received Instantiator only if available`.
		let name: String
		/// How what it reads is provided, such as `forwarded`.
		let provision: String
		/// The properties of `Subject`, `item` last.
		let subjectMembers: [Member]
		/// The properties of `Page`.
		var pageMembers = [Member]()
		/// The forms `Subject` and `Page` are built with.
		var subjectForwards = [Form]()
		var pageForwards = [Form]()
		let expectation: Expectation
		/// The form `Subject` holds `item` in, and the form `Leaf` receives it in.
		let subjectForm: Form
		let leafForm: Form
		/// How `Leaf` receives `item`: only if available where `Subject` receives so a value `Page` declares without an optional,
		/// since a required receive of an optional that only such a value fulfills is no supported shape. A rename is a
		/// declaration of its own, so what it makes optional a required receive may read.
		var leafAttribute = "@Received"
		/// Whether `item` wraps the property above of its own label, so that in a loop it wraps the round before’s.
		var wrapsItsOwnLabel = false
		var keepsItsLabel = false
		var isErasingRename = false
	}

	/// The attribute `name` with `arguments`.
	private static func attribute(_ name: String, _ arguments: [String?]) -> String {
		let arguments = arguments.compactMap(\.self)
		return "@\(name)" + (arguments.isEmpty ? "" : "(\(arguments.joined(separator: ", ")))")
	}

	private static let argumentCounts = [(count: 0, name: ""), (count: 1, name: " of one argument"), (count: 2, name: " of several arguments")]
	private static let lazyKinds: [(kind: Form.Kind, name: String)] = [(.lazy, "LazilyInstantiated"), (.sendableLazy, "SendableLazilyInstantiated")]
	private static let instantiatorKinds: [(kind: Form.Kind, name: String, isErased: Bool)] = [(.instantiator, "Instantiator", false), (.sendableInstantiator, "SendableInstantiator", false), (.erasedInstantiator, "ErasedInstantiator", true), (.sendableErasedInstantiator, "SendableErasedInstantiator", true)]
	private static let valueKinds: [(kind: Form.Kind, name: String)] = [(.provided, "value"), (.readable, "protocol"), (.composition, "composition"), (.closure, "closure"), (.sendableClosure, "@Sendable closure")]

	/// Every spelling. Left out are those the macros reject, and `Instantiator<any P>`, which Swift does.
	static func spellings() -> [Spelling] {
		instantiatedSpellings() + forwardedSpellings() + receivedSpellings() + renamedValueSpellings() + renamedWrapperSpellings()
	}

	/// How an `@Instantiated` property names the type that fulfills it.
	private enum Fulfillment: String, CaseIterable {
		case ownType = "own type"
		case conformance = "protocol"
		case fulfilledByType
		case erased

		var form: Form.Kind {
			switch self {
			case .ownType: .document
			case .conformance, .fulfilledByType: .readable
			case .erased: .erasedReadable
			}
		}

		func arguments(building type: String) -> [String?] {
			switch self {
			case .ownType, .conformance: []
			case .fulfilledByType: ["fulfilledByType: \"\(type)\""]
			case .erased: ["fulfilledByType: \"\(type)\"", "erasedToConcreteExistential: true"]
			}
		}
	}

	private static func instantiatedSpellings() -> [Spelling] {
		var spellings = [Spelling]()
		func append(_ name: String, _ provision: String, _ attribute: String, _ form: Form, leaf: Form? = nil, expectation: Spelling.Expectation = .built) {
			spellings.append(Spelling(name: "Instantiated " + name, provision: provision, subjectMembers: [Member(attribute: attribute, label: "item", type: form.type)], expectation: expectation, subjectForm: form, leafForm: leaf ?? form))
		}
		for fulfillment in Fulfillment.allCases {
			for isOnlyIfAvailable in [false, true] {
				let form = Form(fulfillment.form, isOptional: isOnlyIfAvailable)
				let name = "value, \(fulfillment.rawValue)" + (isOnlyIfAvailable ? " only if available" : "")
				let condition = isOnlyIfAvailable ? "onlyIfAvailable: true" : nil
				append(name, "built", attribute("Instantiated", fulfillment.arguments(building: "Implementation") + [condition]), form)
				if isOnlyIfAvailable, fulfillment == .fulfilledByType || fulfillment == .erased {
					append(name, "nothing fulfills it", attribute("Instantiated", fulfillment.arguments(building: "Undeclared") + [condition]), form, expectation: .nothing)
				}
			}
		}
		append("composition", "built", "@Instantiated", Form(.composition))
		for lazy in lazyKinds {
			for fulfillment in Fulfillment.allCases {
				let value = Form(fulfillment.form)
				let form = Form(lazy.kind, value: value.type)
				let attribute = attribute("Instantiated", fulfillment.arguments(building: "Implementation"))
				append("\(lazy.name), \(fulfillment.rawValue)", "read as its instance", attribute, form, leaf: value)
				append("\(lazy.name), \(fulfillment.rawValue)", "read as the wrapper", attribute, form)
			}
		}
		for instantiator in instantiatorKinds {
			for buildsErasedReadable in instantiator.isErased ? [false, true] : [false] {
				for arguments in argumentCounts {
					let form = Form(instantiator.kind, argumentCount: arguments.count, buildsErasedReadable: buildsErasedReadable)
					append(instantiator.name + (buildsErasedReadable ? ", erased" : "") + arguments.name, "built", form.instantiatedAttribute, form)
				}
			}
		}
		return spellings
	}

	private static func forwardedSpellings() -> [Spelling] {
		var forms = [(name: String, form: Form)]()
		forms += valueKinds.map { ($0.name, Form($0.kind)) }
		forms += lazyKinds.map { ($0.name, Form($0.kind, value: "Provided")) }
		for instantiator in instantiatorKinds {
			for buildsErasedReadable in instantiator.isErased ? [false, true] : [false] {
				forms.append((instantiator.name, Form(instantiator.kind, buildsErasedReadable: buildsErasedReadable)))
			}
		}
		return forms.flatMap { name, form in
			[false, true].map { isOptional in
				let form = form.with(isOptional: isOptional)
				return Spelling(name: "Forwarded " + name + (isOptional ? " optional" : ""), provision: "forwarded\(form.buildsErasedReadable ? ", erased" : "")", subjectMembers: [Member(attribute: "@Forwarded", label: "item", type: form.type)], subjectForwards: [form], expectation: .built, subjectForm: form, leafForm: form)
			}
		}
	}

	private static func receivedSpellings() -> [Spelling] {
		var spellings = [Spelling]()
		for condition in ["", " optional", " only if available"] {
			let isOnlyIfAvailable = condition == " only if available"
			let isOptional = condition == " optional"
			let attribute = isOnlyIfAvailable ? "@Received(onlyIfAvailable: true)" : "@Received"
			func append(_ name: String, _ provision: String, _ form: Form, pageAttribute: String, pageForm: Form) {
				spellings.append(Spelling(
					name: "Received " + name + condition,
					provision: provision,
					subjectMembers: [Member(attribute: attribute, label: "item", type: form.type)],
					pageMembers: [Member(attribute: pageAttribute, label: "item", type: pageForm.type)],
					pageForwards: pageAttribute == "@Forwarded" ? [pageForm] : [],
					expectation: .pageSource(pageForm),
					subjectForm: form,
					leafForm: form,
					leafAttribute: pageForm.isOptional ? "@Received" : attribute,
				))
			}
			for (kind, name) in valueKinds {
				let isClosure = kind == .closure || kind == .sendableClosure
				if isOptional || isClosure {
					let form = Form(kind)
					append(name, "forwarded", form.with(isOptional: isOptional || isOnlyIfAvailable), pageAttribute: "@Forwarded", pageForm: form.with(isOptional: isOptional))
					if isOptional, kind == .provided || kind == .readable {
						let form = Form(kind == .provided ? .document : .readable, isOptional: true)
						append(name, "built only if available", form, pageAttribute: "@Instantiated(onlyIfAvailable: true)", pageForm: form)
					}
				} else {
					let form = Form(kind == .provided ? .document : kind)
					append(name, "built", form.with(isOptional: isOnlyIfAvailable), pageAttribute: "@Instantiated", pageForm: form)
					for lazy in lazyKinds {
						append(name, "built as \(lazy.name)", form.with(isOptional: isOnlyIfAvailable), pageAttribute: "@Instantiated", pageForm: Form(lazy.kind, value: form.type))
					}
				}
			}
			for lazy in lazyKinds {
				for holdsOptional in [false, true] {
					let name = lazy.name + (holdsOptional ? " of an optional" : "")
					if isOptional || holdsOptional {
						let form = Form(lazy.kind, holdsOptional: holdsOptional, value: "Provided")
						append(name, "forwarded", form.with(isOptional: isOptional || isOnlyIfAvailable), pageAttribute: "@Forwarded", pageForm: form.with(isOptional: isOptional))
					} else {
						let form = Form(lazy.kind)
						append(name, "built", form.with(isOptional: isOnlyIfAvailable), pageAttribute: "@Instantiated", pageForm: form)
					}
				}
			}
			for instantiator in instantiatorKinds {
				for buildsErasedReadable in instantiator.isErased ? [false, true] : [false] {
					for arguments in argumentCounts {
						let form = Form(instantiator.kind, argumentCount: arguments.count, buildsErasedReadable: buildsErasedReadable)
						let name = instantiator.name + arguments.name
						let erased = buildsErasedReadable ? ", erased" : ""
						if isOptional {
							append(name, "forwarded\(erased)", form.with(isOptional: true), pageAttribute: "@Forwarded", pageForm: form.with(isOptional: true))
						} else {
							append(name, "built\(erased)", form.with(isOptional: isOnlyIfAvailable), pageAttribute: form.instantiatedAttribute, pageForm: form)
						}
					}
				}
			}
		}
		return spellings
	}

	/// How a renamed value’s type differs from the type it renames.
	private enum Change: String, CaseIterable {
		case sameType = "same type"
		case otherType = "other type"
		case erased
	}

	/// How what a rename reads is declared.
	private enum Provision: String {
		case built
		case builtOnlyIfAvailable = "built only if available"
		case forwarded
		case lazy = "built as LazilyInstantiated"
		case sendableLazy = "built as SendableLazilyInstantiated"
	}

	/// The attribute of a rename of `label`, a property of `type`.
	private static func renameAttribute(of label: String, _ type: String, erases: Bool = false, isOnlyIfAvailable: Bool) -> String {
		attribute("Received", ["fulfilledByDependencyNamed: \"\(label)\"", "ofType: \(type).self", erases ? "erasedToConcreteExistential: true" : nil, isOnlyIfAvailable ? "onlyIfAvailable: true" : nil])
	}

	private static func renamedValueSpellings() -> [Spelling] {
		var spellings = [Spelling]()
		for keepsLabel in [true, false] {
			for change in Change.allCases where !(keepsLabel && change == .sameType) {
				for isOfOptional in [false, true] {
					for isOnlyIfAvailable in [false, true] {
						for isOwn in keepsLabel ? [false] : [true, false] {
							let bases: [Form.Kind] = switch change {
							case .sameType, .otherType: [.document]
							case .erased: [.document, .readable, .erasedReadable]
							}
							for base in bases {
								// A rename onto itself, which the macro rejects where it changes no type.
								if base == .erasedReadable, keepsLabel, !isOnlyIfAvailable || isOfOptional {
									continue
								}
								let provisions: [Provision] = isOfOptional ? [.builtOnlyIfAvailable, .forwarded] : [.built, .forwarded, .lazy, .sendableLazy]
								for provision in provisions {
									let label = keepsLabel ? "item" : "source"
									let source = Form(provision == .forwarded && base == .document ? .provided : base, isOptional: isOfOptional)
									let kind: Form.Kind = switch change {
									case .sameType: source.kind
									case .otherType: .readable
									case .erased: .erasedReadable
									}
									let form = Form(kind, isOptional: isOfOptional || isOnlyIfAvailable)
									let declared: Form = switch provision {
									case .built, .builtOnlyIfAvailable, .forwarded: source
									case .lazy: Form(.lazy, value: source.type)
									case .sendableLazy: Form(.sendableLazy, value: source.type)
									}
									let sourceAttribute = if provision == .forwarded {
										"@Forwarded"
									} else {
										attribute("Instantiated", (base == .erasedReadable ? Fulfillment.erased : .ownType).arguments(building: "Implementation") + [provision == .builtOnlyIfAvailable ? "onlyIfAvailable: true" : nil])
									}
									// The renamed type: a protocol stands without its `any`, unless its optional is named.
									let renamed = source.kind == .readable && !isOfOptional ? "Readable" : source.type
									let member = Member(attribute: renameAttribute(of: label, renamed, erases: change == .erased, isOnlyIfAvailable: isOnlyIfAvailable), label: "item", type: form.type)
									let sourceMember = Member(attribute: sourceAttribute, label: label, type: declared.type)
									var name = "Renamed value, \(keepsLabel ? "same" : "new") label, \(change.rawValue)"
									name += isOfOptional ? " of an optional" : ""
									name += isOnlyIfAvailable ? " only if available" : ""
									name += keepsLabel ? "" : isOwn ? ", own property" : ", from above"
									let baseName = switch base {
									case .readable: "protocol "
									case .erasedReadable: "erased "
									case .document, .provided, .composition, .closure, .sendableClosure, .lazy, .sendableLazy, .instantiator, .sendableInstantiator, .erasedInstantiator, .sendableErasedInstantiator: ""
									}
									spellings.append(Spelling(
										name: name,
										provision: baseName + provision.rawValue,
										subjectMembers: (isOwn ? [sourceMember] : []) + [member],
										pageMembers: isOwn ? [] : [sourceMember],
										subjectForwards: isOwn && provision == .forwarded ? [source] : [],
										pageForwards: !isOwn && provision == .forwarded ? [source] : [],
										expectation: isOwn ? .ownSource(declared) : .pageSource(declared),
										subjectForm: form,
										leafForm: form,
										wrapsItsOwnLabel: keepsLabel && base == .erasedReadable,
										keepsItsLabel: keepsLabel,
										isErasingRename: change == .erased,
									))
								}
							}
						}
					}
				}
			}
		}
		return spellings
	}

	private static func renamedWrapperSpellings() -> [Spelling] {
		var spellings = [Spelling]()
		var forms: [(name: String, form: Form)] = [("closure", Form(.closure, value: "Provided"))]
		forms += lazyKinds.map { ($0.name, Form($0.kind)) }
		for instantiator in instantiatorKinds {
			for buildsErasedReadable in instantiator.isErased ? [false, true] : [false] {
				forms.append((instantiator.name, Form(instantiator.kind, buildsErasedReadable: buildsErasedReadable)))
			}
		}
		for (name, form) in forms {
			let isClosure = form.kind == .closure
			for isOfOptional in [false, true] {
				for isOnlyIfAvailable in [false, true] {
					for isOwn in isClosure ? [true, false] : [false] {
						let isForwarded = isClosure || isOfOptional
						let source = Form(form.kind, isOptional: isOfOptional, value: isForwarded ? "Provided" : "Document", buildsErasedReadable: form.buildsErasedReadable)
						let item = source.with(isOptional: isOfOptional || isOnlyIfAvailable)
						let member = Member(attribute: renameAttribute(of: "source", isClosure ? "(\(source.type))" : source.type, isOnlyIfAvailable: isOnlyIfAvailable), label: "item", type: item.type)
						let sourceMember = Member(attribute: isForwarded ? "@Forwarded" : source.instantiatedAttribute, label: "source", type: source.type)
						var spelling = "Renamed \(name), new label, same type"
						spelling += isOfOptional ? " of an optional" : ""
						spelling += isOnlyIfAvailable ? " only if available" : ""
						spelling += isClosure ? isOwn ? ", own property" : ", from above" : ""
						spellings.append(Spelling(
							name: spelling,
							provision: (isForwarded ? "forwarded" : "built") + (source.buildsErasedReadable ? ", erased" : ""),
							subjectMembers: (isOwn ? [sourceMember] : []) + [member],
							pageMembers: isOwn ? [] : [sourceMember],
							subjectForwards: isOwn && isForwarded ? [source] : [],
							pageForwards: !isOwn && isForwarded ? [source] : [],
							expectation: isOwn ? .ownSource(source) : .pageSource(source),
							subjectForm: item,
							leafForm: item,
						))
					}
				}
			}
		}
		return spellings
	}

	static func spellingAtPlaceApps() -> [App] {
		var apps = [App]()
		for spelling in spellings() {
			for place in Place.allCases {
				for buildsSendably in [false, true] {
					// A closure that is not `Sendable`, which a `@Sendable` function builds `Leaf` with: the app does not compile,
					// whoever writes its code.
					if buildsSendably, (spelling.subjectForwards + spelling.pageForwards).contains(where: { $0.kind == .closure }) {
						continue
					}
					apps.append(app(spelling, at: place, buildsSendably: buildsSendably, stepDeclaresAgain: false))
					if place.isInLoop, spelling.keepsItsLabel, spelling.pageMembers.contains(where: { !$0.attribute.contains("onlyIfAvailable") }) {
						apps.append(app(spelling, at: place, buildsSendably: buildsSendably, stepDeclaresAgain: true))
					}
				}
			}
		}
		return apps
	}

	/// - Parameters:
	///   - buildsSendably: Whether `Subject` and `Leaf` are built through `Sendable` instantiators.
	///   - stepDeclaresAgain: Whether the type between two rounds of the loop declares what `Page` declares again.
	private static func app(_ spelling: Spelling, at place: Place, buildsSendably: Bool, stepDeclaresAgain: Bool) -> App {
		let sendable = buildsSendably ? "Sendable" : ""
		func builder(_ label: String, _ type: String, sendable: String = "") -> Member {
			Member(attribute: "@Instantiated", label: label, type: "\(sendable)Instantiator<\(type)>")
		}

		var subjectMembers = spelling.subjectMembers
		subjectMembers.append(builder("leafBuilder", "Leaf", sendable: sendable))
		if place.isInLoop {
			subjectMembers.append(builder("stepBuilder", "Step"))
		}
		let subject = place == .fill
			? Declaration("Subject", subjectMembers, macroArguments: "fulfillingAdditionalTypes: [Shelf.self]", conformances: "Instantiable, Shelf")
			: Declaration("Subject", subjectMembers)
		var body = [Declaration("Leaf", [Member(attribute: spelling.leafAttribute, label: "item", type: spelling.leafForm.type)]), subject]
		if place.isInLoop {
			body.append(Declaration("Step", (stepDeclaresAgain ? spelling.pageMembers : []) + [builder("againBuilder", "Subject", sendable: sendable)]))
		}
		let forwardedType = spelling.subjectForwards.first?.type ?? "()"
		let argumentType = forwardedType.contains("->") && !forwardedType.hasSuffix("?") ? "(\(forwardedType))" : forwardedType
		let subjectBuilder = place == .fill
			? Member(attribute: "@Instantiated(fulfilledByType: \"Subject\")", label: "subjectBuilder", type: "\(sendable)ErasedInstantiator<\(argumentType), any Shelf>")
			: builder("subjectBuilder", "Subject", sendable: sendable)
		if place == .beneathLoop {
			body.append(Declaration("Hub", [builder("hubBuilder", "Hub"), subjectBuilder]))
		}
		let page = Declaration("Page", spelling.pageMembers + [place == .beneathLoop ? builder("hubBuilder", "Hub") : subjectBuilder], macroArguments: place == .library || place == .fill ? "generateDependencyTree: true" : "")
		let root = Declaration("Root", [builder("pageBuilder", "Page")], macroArguments: place.isInMock ? "generateMock: true" : "isRoot: true")

		let forms = spelling.subjectForwards + spelling.pageForwards + [spelling.leafForm]
		let instantiatorKinds = instantiatorKinds.map(\.kind)
		let products = Product.allCases.filter { product in forms.contains { instantiatorKinds.contains($0.kind) && $0.product == product } }
		var sources = sharedSources
		if place == .fill {
			sources.append("public protocol Shelf {}\n")
		}
		if place.isInMock {
			sources.append("public func mockedRoot() -> Root { Root.mock() }\n")
		}
		let shared = sharedDeclarations + products.map(\.declaration)
		let library: Module?
		let app: Module
		switch place {
		case .root, .loop, .beneathLoop, .mock, .mockLoop:
			library = nil
			app = Module(sources: sources, declarations: shared + body + [page, root])
		case .library:
			library = Module(sources: sources, declarations: shared + body + [page])
			app = Module(declarations: [root])
		case .fill:
			library = Module(sources: sources, declarations: shared + [page])
			app = Module(declarations: body + [root])
		}

		let subjectArguments = spelling.subjectForwards.map(\.sample).joined(separator: ", ")
		let pageArguments = spelling.pageForwards.map(\.sample).joined(separator: ", ")
		var statements = [
			"let provided = Provided()",
			"let readableAndWritable = ReadableAndWritable()",
			"let page = \(place.isInMock ? "mockedRoot" : "Root")().pageBuilder.instantiate(\(pageArguments))",
			"let subject = page\(place == .beneathLoop ? ".hubBuilder.instantiate().hubBuilder.instantiate()" : "").subjectBuilder.instantiate(\(subjectArguments))\(place == .fill ? " as! Subject" : "")",
		]
		var checks = [Check]()
		func check(_ holder: String, readsFrom above: String) {
			func object(_ form: Form, _ expression: String) -> String {
				spelling.isErasingRename ? "((\(expression) as AnyReadable?)?.wrapped as AnyObject?)" : form.object(of: expression)
			}
			let held = "\(holder)Item"
			let leaf = "\(holder)LeafItem"
			statements.append("let \(held) = \(object(spelling.subjectForm, "\(holder).item"))")
			statements.append("let \(leaf) = \(object(spelling.leafForm, "\(holder).leafBuilder.instantiate().item"))")
			let label = spelling.subjectMembers.contains { $0.attribute.contains("\"source\"") } ? "source" : "item"
			switch spelling.expectation {
			case .nothing:
				checks.append(Check(name: "\(holder) holds nothing", condition: "\(held) == nil"))
				checks.append(Check(name: "the leaf of \(holder) holds nothing", condition: "\(leaf) == nil"))
				return
			case .built:
				break
			case let .ownSource(form):
				checks.append(Check(name: "\(holder) reads its source", condition: "\(held) === \(form.object(of: "\(holder).\(label)"))"))
			case let .pageSource(form):
				// Around a wrapper of its own label, the nearest value is the wrapper of the round before.
				let form = above == "subject" ? Form(.erasedReadable, isOptional: true) : form
				checks.append(Check(name: "\(holder) reads what \(above) holds", condition: "\(held) === \(form.object(of: "\(above).\(label)"))"))
			}
			checks.append(Check(name: "\(holder) holds something", condition: "\(held) != nil"))
			checks.append(Check(name: "the leaf of \(holder) holds the same", condition: "\(held) === \(leaf)"))
		}
		check("subject", readsFrom: "page")
		if place.isInLoop {
			statements.append("let step = subject.stepBuilder.instantiate(\(stepDeclaresAgain ? pageArguments : ""))")
			statements.append("let again = step.againBuilder.instantiate(\(subjectArguments))")
			check("again", readsFrom: stepDeclaresAgain ? "step" : spelling.wrapsItsOwnLabel ? "subject" : "page")
		}
		return App(
			family: .spellingAtPlace,
			axisValues: ["\(spelling.name), \(spelling.provision)", place.rawValue, buildsSendably ? "Sendable builders" : "plain builders", stepDeclaresAgain ? "declared again" : "declared once"],
			buildsSendably: buildsSendably,
			library: library,
			app: app,
			statements: statements,
			checks: checks,
		)
	}

	/// What every app of the family declares beside its own types.
	private static let sharedSources = [
		"public protocol Readable: AnyObject, Sendable {}\n",
		"public protocol Writable: AnyObject, Sendable {}\n",
		"public final class Provided: Sendable, Readable { public init() {} }\n",
		"public final class AnyReadable: Readable {\n    public init(_ wrapped: any Readable) { self.wrapped = wrapped }\n    public let wrapped: any Readable\n}\n",
	]
	private static let sharedDeclarations = [
		Declaration("Document", [], conformances: "Instantiable, Readable, Sendable"),
		Declaration("Implementation", [], macroArguments: "fulfillingAdditionalTypes: [Readable.self]", conformances: "Instantiable, Readable, Sendable"),
		Declaration("ReadableAndWritable", [], macroArguments: "fulfillingAdditionalTypes: [(Readable & Writable).self]", conformances: "Instantiable, Readable, Writable, Sendable"),
	]
}
