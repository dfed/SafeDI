import Catalog
import SafeDI

public protocol Analytics: Sendable {
	func record(_ event: String)
}

@Instantiable(fulfillingAdditionalTypes: [Analytics.self])
public final class AnalyticsLogger: Analytics, Instantiable {
	public init() {}

	public func record(_ event: String) {}
}

@Instantiable(generateMock: true)
public final class Cart: Instantiable {
	public init(cache: ProductCache, analytics: Analytics) {
		self.cache = cache
		self.analytics = analytics
	}

	@Received public let cache: ProductCache
	@Received public let analytics: Analytics
}

@Instantiable(generateMock: true)
public final class CheckoutScreen: Instantiable {
	public init(total: Int, formatter: PriceFormatter, cart: Cart, analytics: Analytics) {
		self.total = total
		self.formatter = formatter
		self.cart = cart
		self.analytics = analytics
	}

	@Forwarded public let total: Int
	@Received public let formatter: PriceFormatter
	@Received public let cart: Cart
	@Received public let analytics: Analytics
}

@Instantiable(isRoot: true, generateMock: true)
public final class StoreApp: Instantiable {
	public init(formatter: PriceFormatter, cache: ProductCache, analytics: Analytics, catalog: CatalogList, cart: Cart, checkoutBuilder: Instantiator<CheckoutScreen>) {
		self.formatter = formatter
		self.cache = cache
		self.analytics = analytics
		self.catalog = catalog
		self.cart = cart
		self.checkoutBuilder = checkoutBuilder
	}

	@Instantiated(fulfilledByType: "CurrencyFormatter") public let formatter: PriceFormatter
	@Instantiated public let cache: ProductCache
	@Instantiated(fulfilledByType: "AnalyticsLogger") public let analytics: Analytics
	@Instantiated public let catalog: CatalogList
	@Instantiated public let cart: Cart
	@Instantiated public let checkoutBuilder: Instantiator<CheckoutScreen>
}
