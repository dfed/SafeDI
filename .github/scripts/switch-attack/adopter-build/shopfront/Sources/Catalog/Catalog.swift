import SafeDI

public protocol PriceFormatter: Sendable {
	func format(_ cents: Int) -> String
}

@Instantiable(fulfillingAdditionalTypes: [PriceFormatter.self], generateMock: .public)
public final class CurrencyFormatter: PriceFormatter, Instantiable {
	public init(currencyCode: String = "USD") {
		self.currencyCode = currencyCode
	}

	public let currencyCode: String

	public func format(_ cents: Int) -> String {
		"\(currencyCode) \(cents)"
	}
}

@Instantiable(generateMock: .public)
public final class ProductCache: Instantiable {
	public init(capacity: Int = 50) {
		self.capacity = capacity
	}

	public let capacity: Int
}

@Instantiable(generateMock: .public)
public final class ProductRow: Instantiable {
	public init(productID: String, formatter: PriceFormatter) {
		self.productID = productID
		self.formatter = formatter
	}

	@Forwarded public let productID: String
	@Received public let formatter: PriceFormatter
}

@Instantiable
public final class ReviewLoader: Instantiable {
	public init(cache: ProductCache?) {
		self.cache = cache
	}

	@Received(onlyIfAvailable: true) public let cache: ProductCache?
}

@Instantiable(generateMock: .public)
public final class ProductDetail: Instantiable {
	public init(formatter: PriceFormatter, reviews: ReviewLoader) {
		self.formatter = formatter
		self.reviews = reviews
	}

	@Received public let formatter: PriceFormatter
	@Instantiated public let reviews: ReviewLoader
}

@Instantiable(generateMock: .public)
public final class CatalogList: Instantiable {
	public init(rowBuilder: Instantiator<ProductRow>, cache: ProductCache, formatter: PriceFormatter, detail: LazilyInstantiated<ProductDetail>) {
		self.rowBuilder = rowBuilder
		self.cache = cache
		self.formatter = formatter
		self.detail = detail
	}

	@Instantiated public let rowBuilder: Instantiator<ProductRow>
	@Instantiated public let cache: ProductCache
	@Received public let formatter: PriceFormatter
	@Instantiated public let detail: LazilyInstantiated<ProductDetail>
}
