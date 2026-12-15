import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../auth/presentation/widgets/auth_widgets.dart';
import '../../data/home_models.dart';
import '../../data/home_repository.dart';

class ProductFilterResult {
  final int? categoryId;
  final String? stateSlug;
  final String? sort;
  final double? priceMin;
  final double? priceMax;
  final bool inStockOnly;

  const ProductFilterResult({
    this.categoryId,
    this.stateSlug,
    this.sort,
    this.priceMin,
    this.priceMax,
    this.inStockOnly = false,
  });

  bool get hasAny =>
      categoryId != null ||
      (stateSlug != null && stateSlug!.isNotEmpty) ||
      sort != null ||
      priceMin != null ||
      priceMax != null ||
      inStockOnly;
}

class ProductFilterScreen extends StatefulWidget {
  final List<CategoryItem> categories;
  final List<IndianStateItem> states;
  final ProductFilterResult initial;

  const ProductFilterScreen({
    super.key,
    required this.categories,
    required this.states,
    required this.initial,
  });

  static Future<ProductFilterResult?> open(
    BuildContext context, {
    required List<CategoryItem> categories,
    required List<IndianStateItem> states,
    required ProductFilterResult initial,
  }) {
    return Navigator.of(context).push<ProductFilterResult>(
      MaterialPageRoute(
        builder: (_) => ProductFilterScreen(
          categories: categories,
          states: states,
          initial: initial,
        ),
      ),
    );
  }

  @override
  State<ProductFilterScreen> createState() => _ProductFilterScreenState();
}

class _ProductFilterScreenState extends State<ProductFilterScreen> {
  late List<CategoryItem> _categories;
  late List<IndianStateItem> _states;
  int? _categoryId;
  String? _stateSlug;
  String? _sort;
  late final TextEditingController _minCtrl;
  late final TextEditingController _maxCtrl;
  bool _inStockOnly = false;
  bool _loadingMeta = false;

  @override
  void initState() {
    super.initState();
    _categories = widget.categories;
    _states = widget.states;
    _categoryId = widget.initial.categoryId;
    _stateSlug = widget.initial.stateSlug;
    _sort = widget.initial.sort;
    _inStockOnly = widget.initial.inStockOnly;
    _minCtrl = TextEditingController(
      text: widget.initial.priceMin?.toStringAsFixed(0) ?? '',
    );
    _maxCtrl = TextEditingController(
      text: widget.initial.priceMax?.toStringAsFixed(0) ?? '',
    );
    if (_categories.isEmpty || _states.isEmpty) {
      _refreshMeta();
    }
  }

  Future<void> _refreshMeta() async {
    setState(() => _loadingMeta = true);
    final feed = await HomeRepository.instance.fetchHomeFeed();
    if (!mounted) return;
    setState(() {
      if (_categories.isEmpty) _categories = feed.categories;
      if (_states.isEmpty) _states = feed.states;
      _loadingMeta = false;
    });
  }

  @override
  void dispose() {
    _minCtrl.dispose();
    _maxCtrl.dispose();
    super.dispose();
  }

  void _reset() {
    setState(() {
      _categoryId = null;
      _stateSlug = null;
      _sort = null;
      _inStockOnly = false;
      _minCtrl.clear();
      _maxCtrl.clear();
    });
  }

  void _apply() {
    Navigator.of(context).pop(
      ProductFilterResult(
        categoryId: _categoryId,
        stateSlug: _stateSlug,
        sort: _sort,
        priceMin: double.tryParse(_minCtrl.text.trim()),
        priceMax: double.tryParse(_maxCtrl.text.trim()),
        inStockOnly: _inStockOnly,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.white,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Row(
                children: [
                  const AuthBackButton(),
                  const Expanded(
                    child: Text(
                      'Filter Products',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: _reset,
                    child: const Text(
                      'Reset',
                      style: TextStyle(
                        color: AppColors.splashOrange,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1, color: Color(0xFFEEEEEE)),
            Expanded(
              child: _loadingMeta
                  ? const Center(
                      child: CircularProgressIndicator(
                        color: AppColors.splashOrange,
                      ),
                    )
                  : SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const _SectionTitle('Sort By'),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              _chip('Default', _sort == null, () {
                                setState(() => _sort = null);
                              }),
                              _chip('Popular', _sort == 'popular', () {
                                setState(() => _sort = 'popular');
                              }),
                              _chip('Price: Low to High', _sort == 'price_asc',
                                  () {
                                setState(() => _sort = 'price_asc');
                              }),
                              _chip('Price: High to Low', _sort == 'price_desc',
                                  () {
                                setState(() => _sort = 'price_desc');
                              }),
                              _chip('Newest', _sort == 'newest', () {
                                setState(() => _sort = 'newest');
                              }),
                            ],
                          ),
                          if (_categories.isNotEmpty) ...[
                            const SizedBox(height: 22),
                            const _SectionTitle('Category'),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: _categories.map((cat) {
                                final selected = _categoryId == cat.id;
                                return _chip(cat.name, selected, () {
                                  setState(() {
                                    _categoryId = selected ? null : cat.id;
                                  });
                                });
                              }).toList(),
                            ),
                          ],
                          if (_states.isNotEmpty) ...[
                            const SizedBox(height: 22),
                            const _SectionTitle('State'),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: _states.map((st) {
                                final selected = _stateSlug == st.slug;
                                return _chip(st.name, selected, () {
                                  setState(() {
                                    _stateSlug = selected ? null : st.slug;
                                  });
                                });
                              }).toList(),
                            ),
                          ],
                          const SizedBox(height: 22),
                          const _SectionTitle('Price Range (₹)'),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _minCtrl,
                                  keyboardType: TextInputType.number,
                                  decoration: InputDecoration(
                                    hintText: 'Min ₹',
                                    filled: true,
                                    fillColor: AppColors.inputFill,
                                    contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                      vertical: 14,
                                    ),
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(12),
                                      borderSide: BorderSide.none,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: TextField(
                                  controller: _maxCtrl,
                                  keyboardType: TextInputType.number,
                                  decoration: InputDecoration(
                                    hintText: 'Max ₹',
                                    filled: true,
                                    fillColor: AppColors.inputFill,
                                    contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                      vertical: 14,
                                    ),
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(12),
                                      borderSide: BorderSide.none,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: const Text(
                              'In stock only',
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            activeThumbColor: AppColors.splashOrange,
                            value: _inStockOnly,
                            onChanged: (v) => setState(() => _inStockOnly = v),
                          ),
                        ],
                      ),
                    ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
              decoration: const BoxDecoration(
                color: AppColors.white,
                border: Border(top: BorderSide(color: Color(0xFFEEEEEE))),
              ),
              child: SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  onPressed: _apply,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.darkButton,
                    foregroundColor: AppColors.white,
                    elevation: 0,
                    shape: const StadiumBorder(),
                  ),
                  child: const Text(
                    'Apply Filters',
                    style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _chip(String label, bool selected, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          color: selected ? AppColors.splashCream : AppColors.inputFill,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected ? AppColors.splashOrange : const Color(0xFFE5E7EB),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            color: selected ? AppColors.splashOrange : AppColors.textPrimary,
          ),
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String text;
  const _SectionTitle(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 14.5,
        fontWeight: FontWeight.w700,
        color: AppColors.textPrimary,
      ),
    );
  }
}
