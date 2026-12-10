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

/// The tables of values the worlds of a module number alike (`TypeFactsWorldIDs`), so that a world's ID of a label, read, type or property is
/// the module's: one per store of record facts (`TypeFactsRecordFacts.ByRecord`), which the module's type facts hand every
/// world they build in the driver's serial phase (`TypeFactsModuleSet.Builder`), and which a world built on its own owns
/// alone. Each world borrows the tables while it is built and gives them back with what it added
/// (`TypeFactsWorldIDs.init(interner:tables:)`, `returningTables()`), and reads the texts through `labelTexts`, which
/// holds what every world built before it gave without copying it however many worlds come after.
struct TypeFactsModuleTables: Sendable {
	/// Tables that hold nothing, made once: a store starts with them, and a store or a world's IDs holds them while its own
	/// tables are lent out. A copy allocates nothing until it is changed, where a new value allocates every column it starts with.
	static let empty = TypeFactsModuleTables()

	/// Each label by its ID: by the generator's class of a label a record holds an ID of, and by its text otherwise.
	var labels = TypeFactsClassInterner<String>()
	/// Each read by its ID: its channel and its label's ID in `labels`.
	var reads = TypeFactsInterner<Read>()
	/// Each type by its ID: by the generator's class of a type a record holds an ID of, and by its value otherwise.
	var types = TypeFactsClassInterner<TypeDescription>()
	/// Each property by its ID: by the generator's class of a property a record holds an ID of, and by its value otherwise.
	var properties = TypeFactsClassInterner<Property>()
	/// The module's columns of the worlds built over the tables, production's and then mocks' (`TypeFactsModuleColumns`),
	/// by the IDs above: here rather than beside the tables, so that a world being built holds every row a world before
	/// it gave, as it holds their labels and reads. A world is only ever in one mode.
	var columns = [TypeFactsModuleColumns(), TypeFactsModuleColumns()]

	/// The module ID of each of `nodes`, a world's declarations in its node order, which every world of the tables gives
	/// alike: the ID the freeze gave (`FrozenModuleDeclarations`), and for each declaration no base record's slot makes (a
	/// world's root, its own slots, and a record a table holds beyond its map's) the ID the tables' serial builder gives
	/// (`TypeFactsModuleIDs.DeclarationBuilder`).
	mutating func moduleDeclarationIDs(of nodes: [TypeFactsDeclaration]) -> [Int32] {
		let added = declarationIDs.count
		let ids = nodes.map { $0.moduleID >= 0 ? $0.moduleID : declarationIDs.id(of: $0) }
		GenerationWork.record(declarationIDs.count - added, by: .numberingDeclarationsBeyondFreeze)
		return ids
	}

	/// The text of each label the tables hold, published as each world is built.
	mutating func publishedLabelTexts() -> TypeFactsSharedValues<String> {
		labelTexts.append(contentsOf: labels.values[labelTexts.count...])
		return labelTexts
	}

	/// Each read the tables hold, published as each world is built. The reads a world adds are recorded here, once for
	/// the tables, as the read columns the module holds (`holdingReadColumns`), never by each world that reads the table.
	mutating func publishedReads() -> TypeFactsSharedValues<Read> {
		let added = reads.values[publishedReadTable.count...]
		GenerationWork.record(added.count, by: .holdingReadColumns)
		publishedReadTable.append(contentsOf: added)
		return publishedReadTable
	}

	/// Each type the tables hold, published as each world is built.
	mutating func publishedTypes() -> TypeFactsSharedValues<TypeDescription> {
		publishedTypeTable.append(contentsOf: types.values[publishedTypeTable.count...])
		return publishedTypeTable
	}

	/// Each property the tables hold, published as each world is built.
	mutating func publishedProperties() -> TypeFactsSharedValues<Property> {
		publishedPropertyTable.append(contentsOf: properties.values[publishedPropertyTable.count...])
		return publishedPropertyTable
	}

	/// The facts of every property the tables hold (`TypeFactsPropertyFacts`), each made once for every world of the
	/// tables: those of the properties since the last call, and of the forms and properties they name, which the tables
	/// then hold too. A property's forms are made once a world that compares them asks (`withForms`), so a world that
	/// compares none, as a production world, makes and interns none of them; one that does makes first those of the
	/// properties published without them, in order, so the facts of a property are the same for every world that reads its
	/// forms.
	mutating func publishedPropertyFacts(hashed: inout Int, withForms: Bool) -> TypeFactsPropertyFacts {
		let firstProperty = propertyFacts.count
		// The forms a property adds are interned as it is read, so each column holds room for the properties given before
		// this call, with two forms read and up to four provided by each, and grows past it only for those forms.
		let given = properties.values.count - firstProperty
		var labelIDs = [Int32]()
		labelIDs.reserveCapacity(given)
		var unwrapped = [Int32]()
		unwrapped.reserveCapacity(given)
		var isOptional = [Bool]()
		isOptional.reserveCapacity(given)
		var instances = [Int32]()
		instances.reserveCapacity(given)
		var isBuilder = [Bool]()
		isBuilder.reserveCapacity(given)
		var forms = FormColumns(reserving: withForms ? properties.values.count - propertyFacts.formsCount : 0)
		if withForms {
			// The forms of the properties published to worlds that compared none.
			var index = propertyFacts.formsCount
			while index < firstProperty {
				makeForms(of: index, unwrappedID: propertyFacts.unwrapped[index], instanceID: propertyFacts.instances[index], into: &forms, hashed: &hashed)
				index += 1
			}
		}
		var index = firstProperty
		while index < properties.values.count {
			let property = properties.values[index]
			let propertyIsOptional = property.typeDescription.isOptional
			isOptional.append(propertyIsOptional)
			isBuilder.append(ScopeGenerator.isBuilder(property))
			labelIDs.append(labels.id(ofValue: property.label, hashed: &hashed))
			// Each form is looked up once, in the order a lookup of each in turn would first give it an ID: its unwrapped form,
			// the instance a lazy wrapper creates, the forms an only-if-available receive reads, then the forms a declaration
			// provides (`CycleParameter.forms(providedBy:)`), which name no form the others did not but the instance's
			// optional form.
			let propertyID = properties.id(ofValue: property, hashed: &hashed)
			let unwrappedID = propertyIsOptional ? properties.id(ofValue: property.asUnwrappedProperty, hashed: &hashed) : propertyID
			unwrapped.append(unwrappedID)
			let instanceID = property.asLazilyInstantiatedInstanceProperty.map { properties.id(ofValue: $0, hashed: &hashed) } ?? -1
			instances.append(instanceID)
			if withForms {
				makeForms(of: index, unwrappedID: unwrappedID, instanceID: instanceID, into: &forms, hashed: &hashed)
			}
			index += 1
		}
		GenerationWork.record(labelIDs.count, by: .makingModulePropertyFacts)
		propertyFacts.append(labels: labelIDs, unwrapped: unwrapped, isOptional: isOptional, instances: instances, isBuilder: isBuilder)
		if withForms {
			propertyFacts.appendForms(read: forms.read, readCounts: forms.readCounts, provided: forms.provided, providedCounts: forms.providedCounts)
		}
		return propertyFacts
	}

	/// The forms of each property, in the order of the properties, as `TypeFactsPropertyFacts.appendForms` takes them.
	private struct FormColumns {
		init(reserving count: Int) {
			read.reserveCapacity(2 * count)
			readCounts.reserveCapacity(count)
			provided.reserveCapacity(4 * count)
			providedCounts.reserveCapacity(count)
		}

		var read = [Int32]()
		var readCounts = [Int32]()
		var provided = [Int32]()
		var providedCounts = [Int32]()
	}

	/// Appends to `forms` the forms of the property of ID `index`, whose unwrapped form and instance have the IDs given,
	/// interning those it names that the tables do not hold.
	private mutating func makeForms(of index: Int, unwrappedID: Int32, instanceID: Int32, into forms: inout FormColumns, hashed: inout Int) {
		let property = properties.values[index]
		let propertyID = Int32(index)
		if property.typeDescription.isOptional {
			// `formsReadByOnlyIfAvailableReceive`: the property and its unwrapped form. A declaration of an optional
			// property provides that property alone.
			forms.read.append(propertyID)
			forms.read.append(unwrappedID)
			forms.provided.append(propertyID)
			forms.providedCounts.append(1)
		} else {
			// `formsReadByOnlyIfAvailableReceive`: the property and its optional form, both of which it provides, with the
			// instance and its optional form where it is lazily instantiated, in the order of their values.
			let optional = property.asOptionalProperty
			let optionalID = properties.id(ofValue: optional, hashed: &hashed)
			forms.read.append(propertyID)
			forms.read.append(optionalID)
			var provided = [(form: Property, id: Int32)]()
			provided.reserveCapacity(4)
			provided.append((property, propertyID))
			provided.append((optional, optionalID))
			if instanceID >= 0 {
				let instance = properties.values[Int(instanceID)]
				let optionalInstance = instance.asOptionalProperty
				provided.append((instance, instanceID))
				provided.append((optionalInstance, properties.id(ofValue: optionalInstance, hashed: &hashed)))
			}
			// The forms share the property's label, so they are ordered by their types' source text, each spelled once.
			let ordered = provided.map { (source: $0.form.typeDescription.asSource, id: $0.id) }.sorted {
				$0.source != $1.source ? $0.source < $1.source : $0.id < $1.id
			}
			for form in ordered {
				forms.provided.append(form.id)
			}
			forms.providedCounts.append(Int32(ordered.count))
		}
		forms.readCounts.append(2)
	}

	private var declarationIDs = TypeFactsModuleIDs.DeclarationBuilder()
	private var labelTexts = TypeFactsSharedValues<String>()
	private var publishedPropertyTable = TypeFactsSharedValues<Property>()
	private var propertyFacts = TypeFactsPropertyFacts()
	private var publishedReadTable = TypeFactsSharedValues<Read>()
	private var publishedTypeTable = TypeFactsSharedValues<TypeDescription>()
}

/// Values appended in runs and read by position, each run held once in a buffer no later run copies: a world holds every
/// label given before it was built, by one reference per run, however many runs are appended after it. The first run, which
/// the tables of a small world often hold alone, is read without a search and costs no list of runs; a later one is found
/// by binary search over the later runs' starts.
struct TypeFactsSharedValues<Value: Sendable>: RandomAccessCollection, Sendable {
	init() {}

	init(_ values: [Value]) {
		firstRun = values
		endIndex = values.count
	}

	var startIndex: Int {
		0
	}

	private(set) var endIndex = 0

	subscript(position: Int) -> Value {
		guard position >= firstRun.count else { return firstRun[position] }
		// The last later run that starts at or before `position`.
		var low = 0
		var high = laterRunStarts.count - 1
		while low < high {
			let middle = (low + high + 1) / 2
			if laterRunStarts[middle] <= position {
				low = middle
			} else {
				high = middle - 1
			}
		}
		return laterRuns[low][position - laterRunStarts[low]]
	}

	/// Appends `values` as one run, unless there are none.
	mutating func append(contentsOf values: ArraySlice<Value>) {
		guard !values.isEmpty else { return }
		if endIndex == 0 {
			firstRun = Array(values)
		} else {
			laterRuns.append(Array(values))
			laterRunStarts.append(endIndex)
		}
		endIndex += values.count
	}

	/// The same values as one run of exactly their count: for a world whose tables are its own, built on a task of its own
	/// with tables no other world shares (`MockWorldsSharedGraph.builtTopGraph(ofWorld:from:)`), whose runs, one per
	/// publication while it was built, and the interner's buffers a run took whole, would otherwise each be a block of their
	/// own, with their slack, for as long as the world is kept. A caller whose runs other worlds share keeps them.
	func compacted() -> Self {
		var values = [Value]()
		values.reserveCapacity(endIndex)
		values.append(contentsOf: firstRun)
		for run in laterRuns {
			values.append(contentsOf: run)
		}
		var compacted = Self()
		compacted.append(contentsOf: values[...])
		return compacted
	}

	private var firstRun = [Value]()
	private var laterRuns = [[Value]]()
	private var laterRunStarts = [Int]()
}

/// The ID of each label a world gave one, by its text: the lookup the cycle parameters' order asks, which finds no label
/// another world of the tables gave.
struct TypeFactsLabelIDsByText: Sendable {
	init(labels: [Int32], texts: (Int32) -> String) {
		var idByText = [String: Int32]()
		idByText.reserveCapacity(labels.count)
		for label in labels {
			idByText[texts(label)] = label
		}
		self.idByText = idByText
	}

	func existingID(of text: String) -> Int32? {
		idByText[text]
	}

	private let idByText: [String: Int32]
}

extension TypeFactsModuleIDs {
	/// The serial builder of the module declaration IDs no freeze gives (`FrozenModuleDeclarations`): a world's root, its
	/// own slots, and the declarations of a record a table holds beyond its map's (a root's appended records, a signature
	/// pass's overlaid ones). It is one of the two sites that give a module declaration ID, and only the tables make one
	/// (`TypeFactsModuleTables`), which every world of a module is built over in turn: so it numbers in the order the
	/// worlds are built, each world's declarations in its node order, never in an order of identities.
	///
	/// Its IDs are -2 and down, so that they never meet a freeze's, which are 0 and up, and -1 stays none. It grows only
	/// by what each world adds beyond the freeze (`GenerationWork.Step.numberingDeclarationsBeyondFreeze`).
	struct DeclarationBuilder: Sendable {
		fileprivate init() {}

		/// The ID of `declaration`, given now when the builder has none.
		fileprivate mutating func id(of declaration: TypeFactsDeclaration) -> Int32 {
			if let id = idByDeclaration[declaration] {
				return id
			} else {
				let id = -2 - Int32(idByDeclaration.count)
				idByDeclaration[declaration] = id
				return id
			}
		}

		/// How many declarations the builder numbered.
		fileprivate var count: Int {
			idByDeclaration.count
		}

		/// For lookup only, never iterated. Each key holds its declaration's record, so its identity names one record.
		private var idByDeclaration = [TypeFactsDeclaration: Int32]()
	}
}
