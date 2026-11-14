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
  final ScrollController _scrollController = ScrollController();
  late Category _selectedCategory;
  final List<Product> _products = [];
  bool _loading = true;
  bool _loadingMore = false;
  bool _hasMore = true;
  String? _error;
  String? _loadMoreError;
  int _page = 1;
  int _requestVersion = 0;

  @override
  void initState() {
    super.initState();
    _selectedCategory = widget.category;
    _scrollController.addListener(_onScroll);
    _loadCategory();
  }

  @override
  void dispose() {
    _scrollController
      ..removeListener(_onScroll)
      ..dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    if (_scrollController.position.extentAfter < 500) {
      _loadMore();
    }
  }

  Future<void> _loadCategory() async {
    final requestVersion = ++_requestVersion;
    setState(() {
      _loading = true;
      _loadingMore = false;
      _hasMore = true;
      _error = null;
      _loadMoreError = null;
      _page = 1;
      _products.clear();
    });

    try {
      final result = await context.read<AppState>().api.products(
            page: 1,
            category: _selectedCategory.id,
          );
      if (!mounted || requestVersion != _requestVersion) return;
      final loaded = result
          .map((item) => Product.fromJson(Map<String, dynamic>.from(item)))
          .where((product) => product.id > 0)
          .toList();
      setState(() {
        _products.addAll(loaded);
        _hasMore = result.length >= 24;
        _page = 1;
      });
    } catch (e) {
      if (mounted && requestVersion == _requestVersion) {
        setState(() => _error = e.toString());
      }
    } finally {
      if (mounted && requestVersion == _requestVersion) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _loadMore() async {
    if (_loading || _loadingMore || !_hasMore || _error != null) return;
    final requestVersion = _requestVersion;
    final nextPage = _page + 1;
    setState(() {
      _loadingMore = true;
      _loadMoreError = null;
    });

    try {
      final result = await context.read<AppState>().api.products(
            page: nextPage,
            category: _selectedCategory.id,
          );
      if (!mounted || requestVersion != _requestVersion) return;

      final existingIds = _products.map((product) => product.id).toSet();
      final loaded = result
          .map((item) => Product.fromJson(Map<String, dynamic>.from(item)))
          .where((product) => product.id > 0 && !existingIds.contains(product.id))
          .toList();

      setState(() {
        _products.addAll(loaded);
        _page = nextPage;
        _hasMore = result.length >= 24 && loaded.isNotEmpty;
      });
    } catch (e) {
      if (mounted && requestVersion == _requestVersion) {
        setState(() => _loadMoreError = e.toString());
      }
    } finally {
      if (mounted && requestVersion == _requestVersion) {
        setState(() => _loadingMore = false);
      }
    }
  }

  void _selectCategory(Category? category) {
    if (category == null || category.id == _selectedCategory.id) return;
    setState(() => _selectedCategory = category);
    _loadCategory();
  }

  @override
  Widget build(BuildContext context) {
    final allCategories = context.watch<AppState>().categories;
    // Keep the dropdown focused on this main category and its direct
    // subcategories instead of showing unrelated categories from the store.
    final rootCategoryId =
        _selectedCategory.parent == 0 ? _selectedCategory.id : _selectedCategory.parent;
    final rootCategory = allCategories.where((item) => item.id == rootCategoryId);
    final subcategories = allCategories
        .where((item) => item.parent == rootCategoryId)
        .toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    final categories = <Category>[
      if (rootCategory.isNotEmpty) rootCategory.first else widget.category,
      ...subcategories,
    ];
    if (!categories.any((item) => item.id == _selectedCategory.id)) {
      categories.add(_selectedCategory);
    }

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
                labelText: 'Select a subcategory',
                prefixIcon: Icon(Icons.category_outlined),
                border: OutlineInputBorder(),
              ),
              items: categories.map((category) {
                final isChild = category.parent != 0;
                return DropdownMenuItem<Category>(
                  value: category,
                  child: Text(
                    category.id == rootCategoryId ? category.name : '   ↳ ${category.name}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                );
              }).toList(),
              onChanged: _selectCategory,
            ),
          ),
          Expanded(
            child: _loading && _products.isEmpty
                ? const Center(child: CircularProgressIndicator())
                : _error != null && _products.isEmpty
                    ? Center(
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
                              Text(_error!, textAlign: TextAlign.center),
                              const SizedBox(height: 16),
                              FilledButton(
                                onPressed: _loadCategory,
                                child: const Text('TRY AGAIN'),
                              ),
                            ],
                          ),
                        ),
                      )
                    : _products.isEmpty
                        ? Center(
                            child: Text(
                              'No products found in ${_selectedCategory.name}.',
                              textAlign: TextAlign.center,
                            ),
                          )
                        : RefreshIndicator(
                            onRefresh: _loadCategory,
                            child: GridView.builder(
                              controller: _scrollController,
                              physics: const AlwaysScrollableScrollPhysics(),
                              padding: const EdgeInsets.all(14),
                              itemCount: _products.length +
                                  (_hasMore || _loadingMore || _loadMoreError != null
                                      ? 1
                                      : 0),
                              gridDelegate:
                                  const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 2,
                                mainAxisSpacing: 12,
                                crossAxisSpacing: 12,
                                childAspectRatio: .67,
                              ),
                              itemBuilder: (context, index) {
                                if (index >= _products.length) {
                                  if (_loadingMore) {
                                    return const Center(
                                      child: CircularProgressIndicator(),
                                    );
                                  }
                                  if (_loadMoreError != null) {
                                    return Center(
                                      child: TextButton(
                                        onPressed: _loadMore,
                                        child: const Text('Retry loading more'),
                                      ),
                                    );
                                  }
                                  return Center(
                                    child: TextButton(
                                      onPressed: _loadMore,
                                      child: const Text('Load more products'),
                                    ),
                                  );
                                }

                                final product = _products[index];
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
                            ),
                          ),
          ),
        ],
      ),
    );
  }
}
