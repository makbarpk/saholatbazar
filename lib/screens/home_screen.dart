
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../main.dart';
import '../models/product.dart';
import '../state/app_state.dart';
import '../widgets/product_card.dart';
import '../widgets/brand_logo.dart';
import 'product_detail_screen.dart';
import 'category_products_screen.dart';

class HomeScreen extends StatefulWidget {
  final ValueChanged<int>? onNavigate;
  final VoidCallback? onOpenMenu;
  const HomeScreen({super.key, this.onNavigate, this.onOpenMenu});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final search = TextEditingController();

  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    if (_scrollController.position.extentAfter < 500) {
      context.read<AppState>().loadMoreProducts(search: search.text);
    }
  }
  @override
  void dispose() {
    search.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Widget _quickAction({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 6),
          decoration: BoxDecoration(
            border: Border.all(color: const Color(0xFFEDE3E7)),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            children: [
              Icon(icon, color: brandMaroon, size: 22),
              const SizedBox(height: 6),
              Text(label, maxLines: 1, overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(tooltip: 'Menu', onPressed: widget.onOpenMenu, icon: const Icon(Icons.menu_rounded)),
        title: const BrandLogo(size: 38, showName: true),
        actions: [
          IconButton(
            onPressed: () => context.read<AppState>().loadStorefront(),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Consumer<AppState>(
        builder: (context, state, _) {
          final topCategories = state.categories
              .where((category) => category.parent == 0)
              .toList();

          return RefreshIndicator(
            onRefresh: () => state.loadStorefront(search: search.text),
            child: CustomScrollView(
              controller: _scrollController,
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                    child: Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [brandMaroon, Color(0xFF9C4264)],
                        ),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            state.isReseller ? 'RESELL & EARN' : 'SHOP SAHOLAT BAZAR',
                            style: TextStyle(
                              color: Colors.white70,
                              letterSpacing: 1.2,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          SizedBox(height: 7),
                          Text(
                            state.isReseller ? 'Find products.\nGrow your business.' : 'Discover products.\nShop with confidence.',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w900,
                              fontSize: 23,
                            ),
                          ),
                          SizedBox(height: 5),
                          Text(
                            state.isReseller ? 'Choose products and add your order profit at checkout.' : 'Browse products with the prices assigned to your account.',
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 2, 16, 8),
                    child: Row(children: state.isReseller ? [
                      Expanded(child: _quickAction(icon: Icons.receipt_long_outlined, label: 'My Orders', onTap: () => widget.onNavigate?.call(1))),
                      const SizedBox(width: 9),
                      Expanded(child: _quickAction(icon: Icons.account_balance_wallet_outlined, label: 'My Wallet', onTap: () => widget.onNavigate?.call(3))),
                      const SizedBox(width: 9),
                      Expanded(child: _quickAction(icon: Icons.person_outline, label: 'My Account', onTap: () => widget.onNavigate?.call(4))),
                    ] : [
                      Expanded(child: _quickAction(icon: Icons.shopping_cart_outlined, label: 'My Cart', onTap: () => widget.onNavigate?.call(2))),
                      const SizedBox(width: 9),
                      Expanded(child: _quickAction(icon: Icons.person_outline, label: 'My Account', onTap: () => widget.onNavigate?.call(4))),
                    ]),
                  ),
                ),

                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: TextField(
                      controller: search,
                      onSubmitted: (_) => state.loadStorefront(search: search.text),
                      decoration: InputDecoration(
                        hintText: 'Search products',
                        prefixIcon: const Icon(Icons.search),
                        suffixIcon: IconButton(
                          icon: const Icon(Icons.arrow_forward),
                          onPressed: () => state.loadStorefront(search: search.text),
                        ),
                      ),
                    ),
                  ),
                ),

                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 20, 16, 10),
                    child: Row(
                      children: [
                        const Text('Shop by category', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                        const Spacer(),
                        TextButton(
                          onPressed: () => state.loadStorefront(search: search.text),
                          child: const Text('All products'),
                        ),
                      ],
                    ),
                  ),
                ),
                if (topCategories.isNotEmpty)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: DropdownButtonFormField<Category>(
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Select a category',
                          prefixIcon: Icon(Icons.category_outlined),
                          border: OutlineInputBorder(),
                        ),
                        hint: const Text('Browse product categories'),
                        items: topCategories.map((category) {
                          return DropdownMenuItem<Category>(
                            value: category,
                            child: Text(
                              category.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          );
                        }).toList(),
                        onChanged: (category) {
                          if (category == null) return;
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => CategoryProductsScreen(category: category),
                            ),
                          );
                        },
                      ),
                    ),
                  )
                else if (!state.busy)
                  const SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      child: Text('Categories could not be loaded. Pull down to refresh.', style: TextStyle(color: Colors.black54)),
                    ),
                  ),

                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                    child: Row(
                      children: [
                        const Text(
                          'Popular products',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const Spacer(),
                        Text(
                          '${state.products.length} items',
                          style: const TextStyle(
                            color: Colors.black54,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                if (state.busy)
                  const SliverFillRemaining(
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (state.error != null && state.products.isEmpty)
                  SliverFillRemaining(
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          state.error!,
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                  )
                else if (state.products.isEmpty)
                  const SliverFillRemaining(
                    child: Center(child: Text('No products found.')),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(14, 0, 14, 20),
                    sliver: SliverGrid(
                      delegate: SliverChildBuilderDelegate(
                        (context, i) {
                          final Product p = state.products[i];
                          return ProductCard(
                            product: p,
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) =>
                                      ProductDetailScreen(product: p),
                                ),
                              );
                            },
                          );
                        },
                        childCount: state.products.length,
                      ),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        mainAxisSpacing: 12,
                        crossAxisSpacing: 12,
                        childAspectRatio: .67,
                      ),
                    ),
                  ),
                if (state.loadingMoreProducts)
                  const SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.symmetric(vertical: 22),
                      child: Center(child: CircularProgressIndicator()),
                    ),
                  )
                else if (!state.hasMoreProducts && state.products.isNotEmpty)
                  const SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(16, 8, 16, 28),
                      child: Center(
                        child: Text(
                          'You have seen all available products.',
                          style: TextStyle(color: Colors.black54, fontSize: 12),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}
