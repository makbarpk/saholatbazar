import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/product.dart';
import '../state/app_state.dart';
import '../widgets/product_card.dart';
import 'product_detail_screen.dart';

class CategoryProductsScreen extends StatefulWidget {
  final Category category;

  const CategoryProductsScreen({super.key, required this.category});

  @override
  State<CategoryProductsScreen> createState() =>
      _CategoryProductsScreenState();
}

class _CategoryProductsScreenState extends State<CategoryProductsScreen> {
  late Category _selectedCategory;
  late Future<List<dynamic>> _productsFuture;

  @override
  void initState() {
    super.initState();
    _selectedCategory = widget.category;
    _loadCategory();
  }

  void _loadCategory() {
    _productsFuture = context
        .read<AppState>()
        .api
        .products(category: _selectedCategory.id);
  }

  void _selectCategory(Category? category) {
    if (category == null || category.id == _selectedCategory.id) return;
    setState(() {
      _selectedCategory = category;
      _loadCategory();
    });
  }

  @override
  Widget build(BuildContext context) {
    final allCategories = context.watch<AppState>().categories;
    final categories = [...allCategories];
    if (!categories.any((item) => item.id == _selectedCategory.id)) {
      categories.insert(0, _selectedCategory);
    }
    categories.sort((a, b) {
      final aName = a.parent == 0 ? a.name : '  ${a.name}';
      final bName = b.parent == 0 ? b.name : '  ${b.name}';
      return aName.toLowerCase().compareTo(bName.toLowerCase());
    });

    return Scaffold(
      appBar: AppBar(title: Text(_selectedCategory.name)),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
            child: DropdownButtonFormField<Category>(
              value: _selectedCategory,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Select a category',
                prefixIcon: Icon(Icons.category_outlined),
                border: OutlineInputBorder(),
              ),
              items: categories.map((category) {
                final isChild = category.parent != 0;
                return DropdownMenuItem<Category>(
                  value: category,
                  child: Text(
                    isChild ? '   ↳ ${category.name}' : category.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                );
              }).toList(),
              onChanged: _selectCategory,
            ),
          ),
          Expanded(
            child: FutureBuilder<List<dynamic>>(
              future: _productsFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.cloud_off_outlined, size: 44),
                          const SizedBox(height: 12),
                          const Text(
                            'Products could not be loaded.',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 8),
                          Text(snapshot.error.toString(),
                              textAlign: TextAlign.center),
                          const SizedBox(height: 16),
                          FilledButton(
                            onPressed: () => setState(_loadCategory),
                            child: const Text('TRY AGAIN'),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                final products = (snapshot.data ?? [])
                    .map((item) => Product.fromJson(
                        Map<String, dynamic>.from(item)))
                    .where((product) => product.id > 0)
                    .toList();

                if (products.isEmpty) {
                  return Center(
                    child: Text(
                      'No products found in ${_selectedCategory.name}.',
                      textAlign: TextAlign.center,
                    ),
                  );
                }

                return GridView.builder(
                  padding: const EdgeInsets.all(14),
                  itemCount: products.length,
                  gridDelegate:
                      const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    childAspectRatio: .67,
                  ),
                  itemBuilder: (context, index) {
                    final product = products[index];
                    return ProductCard(
                      product: product,
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) =>
                              ProductDetailScreen(product: product),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
