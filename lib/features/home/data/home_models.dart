class SliderItem {
  final int id;
  final String? type;
  final int? typeId;
  final String image;
  final String? bgImage;
  final String? bgColor;
  final String? title;
  final String? headingHighlight;
  final String? subheading;
  final String? description;
  final String? discountText;
  final String? buyNowText;
  final String? buyNowLink;
  final String? link;

  const SliderItem({
    required this.id,
    this.type,
    this.typeId,
    required this.image,
    this.bgImage,
    this.bgColor,
    this.title,
    this.headingHighlight,
    this.subheading,
    this.description,
    this.discountText,
    this.buyNowText,
    this.buyNowLink,
    this.link,
  });

  factory SliderItem.fromJson(Map<String, dynamic> json) {
    return SliderItem(
      id: (json['id'] as num?)?.toInt() ?? 0,
      type: json['type']?.toString(),
      typeId: (json['type_id'] as num?)?.toInt(),
      image: json['image']?.toString() ?? '',
      bgImage: json['bg_image']?.toString(),
      bgColor: json['bg_color']?.toString(),
      title: json['title']?.toString(),
      headingHighlight: json['heading_highlight']?.toString(),
      subheading: json['subheading']?.toString(),
      description: json['description']?.toString(),
      discountText: json['discount_text']?.toString(),
      buyNowText: json['buy_now_text']?.toString(),
      buyNowLink: json['buy_now_link']?.toString(),
      link: json['link']?.toString(),
    );
  }
}

class CategoryItem {
  final int id;
  final String name;
  final String slug;
  final String? image;
  final int? parentId;

  const CategoryItem({
    required this.id,
    required this.name,
    required this.slug,
    this.image,
    this.parentId,
  });

  factory CategoryItem.fromJson(Map<String, dynamic> json) {
    return CategoryItem(
      id: (json['id'] as num?)?.toInt() ?? 0,
      name: json['name']?.toString() ?? '',
      slug: json['slug']?.toString() ?? '',
      image: json['image']?.toString(),
      parentId: (json['parent_id'] as num?)?.toInt(),
    );
  }
}

class IndianStateItem {
  final int id;
  final String name;
  final String slug;
  final String image;

  const IndianStateItem({
    required this.id,
    required this.name,
    required this.slug,
    required this.image,
  });

  factory IndianStateItem.fromJson(Map<String, dynamic> json) {
    return IndianStateItem(
      id: (json['id'] as num?)?.toInt() ?? 0,
      name: json['name']?.toString() ?? '',
      slug: json['slug']?.toString() ?? '',
      image: json['image']?.toString() ?? '',
    );
  }
}

class OfferItem {
  final int id;
  final String? type;
  final int? typeId;
  final String image;
  final String? link;
  final String? title;
  final String? subtitle;
  final String? ctaText;
  final String? bgColor;
  final String? productSlug;
  final String? categorySlug;
  final String? categoryName;

  const OfferItem({
    required this.id,
    this.type,
    this.typeId,
    required this.image,
    this.link,
    this.title,
    this.subtitle,
    this.ctaText,
    this.bgColor,
    this.productSlug,
    this.categorySlug,
    this.categoryName,
  });

  factory OfferItem.fromJson(Map<String, dynamic> json) {
    return OfferItem(
      id: (json['id'] as num?)?.toInt() ?? 0,
      type: json['type']?.toString(),
      typeId: (json['type_id'] as num?)?.toInt(),
      image: json['image']?.toString() ?? '',
      link: json['link']?.toString(),
      title: json['title']?.toString(),
      subtitle: json['subtitle']?.toString(),
      ctaText: json['cta_text']?.toString(),
      bgColor: json['bg_color']?.toString(),
      productSlug: json['product_slug']?.toString(),
      categorySlug: json['category_slug']?.toString(),
      categoryName: json['category_name']?.toString(),
    );
  }
}

class ProductItem {
  final int id;
  final String name;
  final String slug;
  final String image;
  final double price;
  final double specialPrice;
  final String? brandName;
  final String? sellerStoreName;
  final String? shortDescription;
  final double rating;
  final int noOfRatings;
  final int minQty;
  final int step;
  final int? maxQty;

  const ProductItem({
    required this.id,
    required this.name,
    required this.slug,
    required this.image,
    required this.price,
    required this.specialPrice,
    this.brandName,
    this.sellerStoreName,
    this.shortDescription,
    this.rating = 0,
    this.noOfRatings = 0,
    this.minQty = 1,
    this.step = 1,
    this.maxQty,
  });

  double get effectivePrice =>
      specialPrice > 0 && specialPrice < price ? specialPrice : price;

  int get discountPercent {
    if (price <= 0 || specialPrice <= 0 || specialPrice >= price) return 0;
    return (((price - specialPrice) / price) * 100).round();
  }

  factory ProductItem.fromJson(Map<String, dynamic> json) {
    double toDouble(dynamic v) {
      if (v is num) return v.toDouble();
      return double.tryParse(v?.toString() ?? '') ?? 0;
    }

    return ProductItem(
      id: (json['id'] as num?)?.toInt() ?? 0,
      name: json['name']?.toString() ?? '',
      slug: json['slug']?.toString() ?? '',
      image: json['image']?.toString() ?? '',
      price: toDouble(json['price']),
      specialPrice: toDouble(json['special_price']),
      brandName: json['brand_name']?.toString(),
      sellerStoreName: json['seller_store_name']?.toString(),
      shortDescription: json['short_description']?.toString(),
      rating: toDouble(json['rating']),
      noOfRatings: (json['no_of_ratings'] as num?)?.toInt() ?? 0,
      minQty: ((json['minimum_order_quantity'] as num?)?.toInt() ??
              (json['minQty'] as num?)?.toInt() ??
              1)
          .clamp(1, 9999),
      step: ((json['quantity_step_size'] as num?)?.toInt() ??
              (json['step'] as num?)?.toInt() ??
              1)
          .clamp(1, 9999),
      maxQty: (json['total_allowed_quantity'] as num?)?.toInt() ??
          (json['maxQty'] as num?)?.toInt(),
    );
  }
}

class PaginatedProducts {
  final List<ProductItem> rows;
  final int total;
  final int page;
  final int perPage;
  final int totalPages;

  const PaginatedProducts({
    required this.rows,
    required this.total,
    required this.page,
    required this.perPage,
    required this.totalPages,
  });

  bool get hasMore => page < totalPages;
}

class HomeFeedData {
  final List<SliderItem> sliders;
  final List<CategoryItem> categories;
  final List<IndianStateItem> states;
  final List<OfferItem> offers;
  final List<ProductItem> popularProducts;
  final String? locationLabel;
  final bool hasUnreadNotifications;

  const HomeFeedData({
    required this.sliders,
    required this.categories,
    required this.states,
    required this.offers,
    required this.popularProducts,
    this.locationLabel,
    this.hasUnreadNotifications = false,
  });
}
