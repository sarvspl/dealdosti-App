import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../data/home_models.dart';

class ProductFilterResult {
  final int? categoryId;
  final String? sort;
  final double? priceMin;
  final double? priceMax;
  final bool inStockOnly;

  const ProductFilterResult({
    this.categoryId,
    this.sort,
    this.priceMin,
    this.priceMax,
    this.inStockOnly = false,
  });
}

class ProductFilterSheet extends StatefulWidget {
  final List<CategoryItem> categories;
  final ProductFilterResult initial;

  const ProductFilterSheet({
    super.key,
    required this.categories,
    required this.initial,
  });

  static Future<ProductFilterResult?> show(
    BuildContext context, {
    required List<CategoryItem> categories,
    required ProductFilterResult initial,
  }) {
    return showModalBottomSheet<ProductFilterResult>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => ProductFilterSheet(
        categories: categories,
        initial: initial,
      ),
    );
  }

  @override
  State<ProductFilterSheet> createState() => _ProductFilterSheetState();
}

class _ProductFilterSheetState extends State<ProductFilterSheet> {
  int? _categoryId;
  String? _sort;
  late final TextEditingController _minCtrl;
  late final TextEditingController _maxCtrl;
  bool _inStockOnly = false;

  @override
  void initState() {
    super.initState();
    _categoryId = widget.initial.categoryId;
    _sort = widget.initial.sort;
    _inStockOnly = widget.initial.inStockOnly;
    _minCtrl = TextEditingController(
      text: widget.initial.priceMin?.toStringAsFixed(0) ?? '',
    );
    _maxCtrl = TextEditingController(
      text: widget.initial.priceMax?.toStringAsFixed(0) ?? '',
    );
  }

  @override
  void dispose() {
    _minCtrl.dispose();
    _maxCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + bottomInset),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Filter Products',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                TextButton(
                  onPressed: () {
                    Navigator.of(context).pop(const ProductFilterResult());
                  },
                  child: const Text(
                    'Reset',
                    style: TextStyle(color: AppColors.splashOrange),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            const Text(
              'Sort By',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _choiceChip('Default', null, _sort == null, (v) {
                  setState(() => _sort = v);
                }),
                _choiceChip('Price: Low to High', 'price_asc',
                    _sort == 'price_asc', (v) {
                  setState(() => _sort = v);
                }),
                _choiceChip('Price: High to Low', 'price_desc',
                    _sort == 'price_desc', (v) {
                  setState(() => _sort = v);
                }),
                _choiceChip('Popular', 'popular', _sort == 'popular', (v) {
                  setState(() => _sort = v);
                }),
              ],
            ),
            if (widget.categories.isNotEmpty) ...[
              const SizedBox(height: 16),
              const Text(
                'Category',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: widget.categories.take(10).map((cat) {
                  final selected = _categoryId == cat.id;
                  return ChoiceChip(
                    label: Text(cat.name),
                    selected: selected,
                    selectedColor: AppColors.splashCream,
                    checkmarkColor: AppColors.splashOrange,
                    onSelected: (_) {
                      setState(() {
                        _categoryId = selected ? null : cat.id;
                      });
                    },
                  );
                }).toList(),
              ),
            ],
            const SizedBox(height: 16),
            const Text(
              'Price Range (₹)',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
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
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text(
                'In stock only',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
              ),
              activeThumbColor: AppColors.splashOrange,
              value: _inStockOnly,
              onChanged: (v) => setState(() => _inStockOnly = v),
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: () {
                  Navigator.of(context).pop(
                    ProductFilterResult(
                      categoryId: _categoryId,
                      sort: _sort,
                      priceMin: double.tryParse(_minCtrl.text.trim()),
                      priceMax: double.tryParse(_maxCtrl.text.trim()),
                      inStockOnly: _inStockOnly,
                    ),
                  );
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.darkButton,
                  foregroundColor: AppColors.white,
                  shape: const StadiumBorder(),
                ),
                child: const Text(
                  'Apply Filters',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _choiceChip(
    String label,
    String? value,
    bool selected,
    ValueChanged<String?> onSelect,
  ) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      selectedColor: AppColors.splashCream,
      checkmarkColor: AppColors.splashOrange,
      onSelected: (_) => onSelect(value),
    );
  }
}
