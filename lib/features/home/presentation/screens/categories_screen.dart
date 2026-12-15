import 'package:flutter/material.dart';

import '../../../../core/config/api_config.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/cached_img.dart';
import '../../../auth/presentation/widgets/auth_widgets.dart';
import '../../data/home_models.dart';
import '../../data/home_repository.dart';
import 'catalog_screen.dart';

class CategoriesScreen extends StatefulWidget {
  final List<CategoryItem> initialCategories;
  final bool embeddedInShell;
  final ValueChanged<int>? onTabSelected;

  const CategoriesScreen({
    super.key,
    this.initialCategories = const [],
    this.embeddedInShell = false,
    this.onTabSelected,
  });

  @override
  State<CategoriesScreen> createState() => _CategoriesScreenState();
}

class _CategoriesScreenState extends State<CategoriesScreen> {
  late List<CategoryItem> _categories;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _categories = widget.initialCategories;
    if (_categories.isEmpty) {
      _loadCategories();
    }
  }

  Future<void> _loadCategories() async {
    setState(() => _isLoading = true);
    final feed = await HomeRepository.instance.fetchHomeFeed();
    if (!mounted) return;
    setState(() {
      _categories = feed.categories;
      _isLoading = false;
    });
  }

  void _openCatalog({String title = 'All Products', int? categoryId, String? sort}) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => CatalogScreen(
          title: title,
          initialCategoryId: categoryId,
          initialSort: sort,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final topLevel =
        _categories.where((c) => c.parentId == null || c.parentId == 0).toList();
    final subCats =
        _categories.where((c) => c.parentId != null && c.parentId != 0).toList();
    final popularList = topLevel.isNotEmpty ? topLevel : _categories;
    final secondList = subCats.isNotEmpty ? subCats : _categories;

    final width = MediaQuery.of(context).size.width;
    final columns = width >= 600 ? 5 : 4;

    return Scaffold(
      backgroundColor: AppColors.white,
      body: SafeArea(
        child: Stack(
          children: [
            Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
                  child: Row(
                    children: [
                      if (!widget.embeddedInShell) ...[
                        const AuthBackButton(),
                        const SizedBox(width: 14),
                      ],
                      const Text(
                        'Choose by Category',
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: _isLoading
                      ? const Center(
                          child: CircularProgressIndicator(
                            color: AppColors.splashOrange,
                          ),
                        )
                      : _categories.isEmpty
                          ? Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Text('No categories available.'),
                                  const SizedBox(height: 10),
                                  OutlinedButton(
                                    onPressed: _loadCategories,
                                    child: const Text('Retry'),
                                  ),
                                ],
                              ),
                            )
                          : RefreshIndicator(
                              color: AppColors.splashOrange,
                              onRefresh: _loadCategories,
                              child: ListView(
                                padding:
                                    const EdgeInsets.fromLTRB(16, 8, 16, 110),
                                children: [
                                  _CategorySection(
                                    title: 'Popular',
                                    columns: columns,
                                    items: popularList,
                                    onViewAll: () => _openCatalog(
                                      title: 'Popular Products',
                                      sort: 'popular',
                                    ),
                                    onSelect: (c) => _openCatalog(
                                      title: c.name,
                                      categoryId: c.id,
                                    ),
                                  ),
                                  if (secondList.isNotEmpty) ...[
                                    const SizedBox(height: 20),
                                    _CategorySection(
                                      title: 'Best Sellings',
                                      columns: columns,
                                      items: secondList,
                                      onViewAll: () => _openCatalog(
                                        title: 'Best Selling Products',
                                        sort: 'popular',
                                      ),
                                      onSelect: (c) => _openCatalog(
                                        title: c.name,
                                        categoryId: c.id,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                ),
              ],
            ),
            if (!widget.embeddedInShell)
              Positioned(
                left: 20,
                right: 20,
                bottom: 18,
                child: Center(
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFE5CC),
                    borderRadius: BorderRadius.circular(999),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.12),
                        blurRadius: 16,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _navCircle(
                        icon: Icons.home_outlined,
                        active: false,
                        onTap: () => Navigator.of(context).pop('home'),
                      ),
                      _navCircle(
                        icon: Icons.grid_view_rounded,
                        active: true,
                        onTap: () {},
                      ),
                      _navCircle(
                        icon: Icons.shopping_bag_outlined,
                        active: false,
                        onTap: () => Navigator.of(context).pop('cart'),
                      ),
                      _navCircle(
                        icon: Icons.person_outline_rounded,
                        active: false,
                        onTap: () => Navigator.of(context).pop('profile'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _navCircle({
    required IconData icon,
    required bool active,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 48,
        height: 48,
        margin: const EdgeInsets.symmetric(horizontal: 4),
        decoration: BoxDecoration(
          color: active ? AppColors.splashOrange : AppColors.white,
          shape: BoxShape.circle,
        ),
        child: Icon(
          icon,
          size: 22,
          color: active ? AppColors.white : AppColors.textPrimary,
        ),
      ),
    );
  }
}

class _CategorySection extends StatelessWidget {
  final String title;
  final int columns;
  final List<CategoryItem> items;
  final VoidCallback onViewAll;
  final ValueChanged<CategoryItem> onSelect;

  const _CategorySection({
    required this.title,
    required this.columns,
    required this.items,
    required this.onViewAll,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          children: [
            Text(
              title,
              style: const TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(width: 10),
            const Expanded(
              child: Divider(color: Color(0xFFEEEEEE), thickness: 1),
            ),
            const SizedBox(width: 10),
            GestureDetector(
              onTap: onViewAll,
              child: const Text(
                'view all',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                  decoration: TextDecoration.underline,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            mainAxisSpacing: 14,
            crossAxisSpacing: 10,
            mainAxisExtent: 108,
          ),
          itemCount: items.length,
          itemBuilder: (context, index) {
            final cat = items[index];
            final imgUrl = ApiConfig.resolveImageUrl(cat.image);
            return GestureDetector(
              onTap: () => onSelect(cat),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 60,
                    height: 60,
                    decoration: const BoxDecoration(
                      color: AppColors.inputFill,
                      shape: BoxShape.circle,
                    ),
                    child: ClipOval(
                      child: CachedImg(
                        url: imgUrl,
                        memCacheWidth: 160,
                        fallback: const Icon(
                          Icons.category_outlined,
                          color: AppColors.splashOrange,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Expanded(
                    child: Text(
                      cat.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AppColors.textSecondary,
                        fontWeight: FontWeight.w500,
                        height: 1.2,
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ],
    );
  }
}
