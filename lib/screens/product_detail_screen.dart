import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:http/http.dart' as http;
import '../main.dart';
import '../models/product.dart';
import '../state/app_state.dart';

class ProductDetailScreen extends StatefulWidget {
  final Product product;
  const ProductDetailScreen({super.key, required this.product});
  @override
  State<ProductDetailScreen> createState() => _ProductDetailScreenState();
}

class _ProductDetailScreenState extends State<ProductDetailScreen> {
  Map<String, dynamic>? detail;
  int variationId = 0;
  String variationLabel = '';
  double? variationPrice;
  String? variationStockStatus;
  bool loading = true;
  bool sharing = false;
  int currentImageIndex = 0;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final d = await context.read<AppState>().api.product(widget.product.id);
      if (mounted) {
        setState(() {
          detail = d;
          loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => loading = false);
    }
  }

  void _collectImageUrls(dynamic value, List<String> urls, Set<String> seen) {
    if (value is List) {
      for (final item in value) {
        _collectImageUrls(item, urls, seen);
      }
      return;
    }
    if (value is Map) {
      // WooCommerce Store API image objects normally expose src. Mobile API
      // and variation payloads may use any of these aliases or nested maps.
      for (final key in [
        // Prefer original/full-size media. Thumbnail aliases often point to
        // resized copies of the same gallery item and should not be shared.
        'src', 'url', 'image_url', 'image_src', 'full', 'large',
        'image', 'images', 'gallery', 'gallery_images',
        'variation_images', 'variations', 'data', 'product',
      ]) {
        if (value.containsKey(key)) {
          _collectImageUrls(value[key], urls, seen);
        }
      }
      return;
    }
    if (value is! String || !value.trim().startsWith('http')) return;
    final url = value.trim();
    final parsed = Uri.tryParse(url);
    final key = parsed == null
        ? url
        : parsed.replace(query: '', fragment: '').toString();
    if (seen.add(key)) urls.add(url);
  }

  List<String> _imageUrls() {
    final urls = <String>[];
    final seen = <String>{};

    // Always keep the product cover first, followed by every gallery and
    // colour/variation image returned by the product detail API.
    _collectImageUrls(widget.product.image, urls, seen);
    _collectImageUrls(detail, urls, seen);
    return urls;
  }

  String _imageUrlKey(String value) {
    final parsed = Uri.tryParse(value);
    return parsed == null
        ? value.trim()
        : parsed.replace(query: '', fragment: '').toString();
  }

  Future<List<String>> _shareGalleryUrls() async {
    // Build one ordered list: WooCommerce's main gallery first, followed by
    // variation/colour images from the reseller product-detail response.
    // Do not return early after the main gallery: that would omit colour photos.
    final urls = <String>[];
    final seen = <String>{};

    void addUrl(String value) {
      final url = value.trim();
      if (!url.startsWith('https://') && !url.startsWith('http://')) return;
      if (seen.add(_imageUrlKey(url))) urls.add(url);
    }

    try {
      final uri = Uri.parse(
        'https://saholatbazar.com/wp-json/wc/store/v1/products/${widget.product.id}',
      );
      final response = await http.get(
        uri,
        headers: const {'Accept': 'application/json'},
      ).timeout(const Duration(seconds: 25));
      if (response.statusCode >= 200 && response.statusCode < 300) {
        final decoded = jsonDecode(response.body);
        final images = decoded is Map ? decoded['images'] : null;
        if (images is List) {
          for (final image in images) {
            if (image is Map) {
              addUrl((image['src'] ?? image['url'] ?? image['full'] ?? '')
                  .toString());
            } else if (image is String) {
              addUrl(image);
            }
          }
        }
      }
    } catch (_) {
      // The reseller API response below remains the fallback/source for
      // variation images if the public Store API is unavailable.
    }

    // Read the mobile API's documented payload fields explicitly:
    // detail.gallery is a list of image URLs and each variation has an
    // image URL in variations[].image. Keep these alongside Store API images.
    if (detail is Map) {
      _collectImageUrls(detail!['image'], urls, seen);
      _collectImageUrls(detail!['gallery'], urls, seen);
      final variations = detail!['variations'];
      if (variations is List) {
        for (final variation in variations) {
          if (variation is Map) {
            _collectImageUrls(variation['image'], urls, seen);
          }
        }
      }
    }
    _collectImageUrls(detail, urls, seen);
    _collectImageUrls(widget.product.image, urls, seen);
    return urls;
  }


  String _shareImageFileName(String url, String fallback, Set<String> used) {
    final uri = Uri.tryParse(url);
    var name = uri == null || uri.pathSegments.isEmpty
        ? ''
        : Uri.decodeComponent(uri.pathSegments.last);
    if (name.isEmpty || !name.contains('.')) name = fallback;

    // Keep the original media-library filename, but remove characters that
    // are unsafe in a temporary attachment filename.
    name = name.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    final dot = name.lastIndexOf('.');
    final stem = dot > 0 ? name.substring(0, dot) : name;
    final extension = dot > 0 ? name.substring(dot) : '';
    var candidate = name;
    var suffix = 2;
    while (!used.add(candidate.toLowerCase())) {
      candidate = '$stem-$suffix$extension';
      suffix++;
    }
    return candidate;
  }

  String _plainDescription() {
    final data = detail ?? {};
    final fullDescription = data['description']?.toString().trim() ?? '';
    final shortDescription =
        data['short_description']?.toString().trim() ?? '';
    final raw = fullDescription.isNotEmpty
        ? fullDescription
        : shortDescription.isNotEmpty
            ? shortDescription
            : widget.product.name;
    return raw
        .replaceAll(RegExp(r'<(br|/p|/div|/li)\s*/?>', caseSensitive: false), '\n')
        .replaceAll(RegExp(r'<[^>]*>'), ' ')
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&#160;', ' ')
        .replaceAll('&amp;', '&')
        .replaceAll('&quot;', '"')
        .replaceAll('&#039;', "'")
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll(RegExp(r'[ \t]+'), ' ')
        .replaceAll(RegExp(r'\n\s*\n+'), '\n')
        .trim();
  }

  Future<void> _shareProductPictures() async {
    if (sharing) return;
    setState(() => sharing = true);
    try {
      final imageUrls = await _shareGalleryUrls();
      if (imageUrls.isEmpty) {
        throw Exception('Product gallery is empty.');
      }

      final files = <XFile>[];
      final usedFileNames = <String>{};
      // Give every attachment its own real temporary file. This avoids
      // Android share-sheet/cache collisions that can make XFile.fromData
      // attach the same in-memory image repeatedly.
      final shareDirectory = await Directory.systemTemp.createTemp(
        'saholat-product-${widget.product.id}-',
      );
      for (var i = 0; i < imageUrls.length; i++) {
        try {
          final response = await http
              .get(Uri.parse(imageUrls[i]))
              .timeout(const Duration(seconds: 30));
          if (response.statusCode < 200 || response.statusCode >= 300) {
            continue;
          }
          final contentType =
              response.headers['content-type'] ?? 'image/jpeg';
          if (!contentType.toLowerCase().startsWith('image/')) continue;
          final bytes = response.bodyBytes;
          if (bytes.isEmpty) continue;

          final extension = contentType.toLowerCase().contains('png')
              ? 'png'
              : contentType.toLowerCase().contains('webp')
                  ? 'webp'
                  : contentType.toLowerCase().contains('gif')
                      ? 'gif'
                      : 'jpg';
          final fileName = _shareImageFileName(
            imageUrls[i],
            'saholat-product-${widget.product.id}-${i + 1}.$extension',
            usedFileNames,
          );
          final imageFile = File(
            '${shareDirectory.path}/${i + 1}-$fileName',
          );
          await imageFile.writeAsBytes(bytes, flush: true);
          files.add(XFile(
            imageFile.path,
            mimeType: contentType,
            name: fileName,
          ));
        } catch (_) {
          // Skip one failed image but continue loading the rest of the gallery.
        }
      }

      if (!mounted) return;
      if (files.isEmpty) {
        throw Exception('Product pictures could not be downloaded.');
      }

      // One image-only share action: no description, price or caption.
      await Share.shareXFiles(
        files,
        subject: widget.product.name,
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Picture sharing failed: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => sharing = false);
    }
  }

  Future<void> _shareProductDescription() async {
    final priceController = TextEditingController();
    final enteredPrice = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Your updated selling price'),
        content: TextField(
          controller: priceController,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(
            labelText: 'Enter your updated price (Rs.)',
            hintText: 'e.g. 2500',
            prefixText: 'Rs. ',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final value = double.tryParse(priceController.text.trim());
              if (value == null || value <= 0) return;
              Navigator.pop(dialogContext, priceController.text.trim());
            },
            child: const Text('Share Description'),
          ),
        ],
      ),
    );
    priceController.dispose();
    if (!mounted || enteredPrice == null) return;

    final description = _plainDescription();
    final message = '${widget.product.name}\n\n'
        '${description.isEmpty ? '' : '$description\n\n'}'
        'My Selling Price: Rs. $enteredPrice';

    try {
      await Share.share(message, subject: widget.product.name);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Description sharing failed: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.product;
    final variations = (detail?['variations'] as List?) ?? [];
    final productDescription = _plainDescription();
    final hasProductDescription =
        productDescription.isNotEmpty && productDescription != p.name;
    return Scaffold(
      appBar: AppBar(title: const Text('Product details')),
      bottomNavigationBar: loading
          ? null
          : SafeArea(
              top: false,
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                color: Theme.of(context).scaffoldBackgroundColor,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: brandMaroon,
                    minimumSize: const Size.fromHeight(52),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  onPressed: (p.type == 'variable' && variationId == 0)
                      ? null
                      : () {
                          final added = context.read<AppState>().addToCart(
                                p,
                                variationId: variationId,
                                variationLabel: variationLabel,
                                variationPrice: variationPrice,
                                variationStockStatus: variationStockStatus,
                              );
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                added ? 'Added to cart' : 'This product is currently out of stock',
                              ),
                            ),
                          );
                        },
                  icon: const Icon(Icons.add_shopping_cart),
                  label: const Text('ADD TO CART'),
                ),
              ),
            ),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Builder(builder: (context) {
                  final gallery = _imageUrls();
                  final images = gallery.isNotEmpty ? gallery : <String>[];
                  return Column(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(18),
                        child: AspectRatio(
                          aspectRatio: 1,
                          child: Container(
                            color: Colors.white,
                            child: images.isEmpty
                                ? const Icon(Icons.image, size: 80)
                                : PageView.builder(
                                    itemCount: images.length,
                                    onPageChanged: (index) => setState(
                                      () => currentImageIndex = index,
                                    ),
                                    itemBuilder: (context, index) =>
                                        Image.network(
                                      images[index],
                                      fit: BoxFit.contain,
                                      errorBuilder: (_, __, ___) =>
                                          const Icon(
                                        Icons.image_not_supported_outlined,
                                        size: 64,
                                        color: Colors.black26,
                                      ),
                                    ),
                                  ),
                          ),
                        ),
                      ),
                      if (images.length > 1) ...[
                        const SizedBox(height: 10),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: List.generate(images.length, (index) {
                            final selected = index == currentImageIndex;
                            return AnimatedContainer(
                              duration: const Duration(milliseconds: 180),
                              margin: const EdgeInsets.symmetric(horizontal: 3),
                              width: selected ? 18 : 7,
                              height: 7,
                              decoration: BoxDecoration(
                                color: selected
                                    ? brandMaroon
                                    : brandMaroon.withValues(alpha: 0.22),
                                borderRadius: BorderRadius.circular(8),
                              ),
                            );
                          }),
                        ),
                        Text(
                          '${currentImageIndex + 1} / ${images.length}',
                          style: const TextStyle(
                            fontSize: 11,
                            color: Colors.black54,
                          ),
                        ),
                      ],
                    ],
                  );
                }),
                const SizedBox(height: 16),
                Text(
                  p.name,
                  style: const TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 7),
                if ((detail?['is_marketplace_vendor'] == true ||
                        p.isMarketplaceVendor) &&
                    ((detail?['store_name']?.toString() ?? p.storeName).isNotEmpty)) ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8F3F5),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFEDE5E8)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.storefront_outlined,
                            color: brandMaroon, size: 22),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Sold by',
                                  style: TextStyle(
                                      fontSize: 11, color: Colors.black54)),
                              Text(
                                detail?['store_name']?.toString() ?? p.storeName,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w800),
                              ),
                            ],
                          ),
                        ),
                        Builder(builder: (context) {
                          final rating = double.tryParse(
                            (detail?['store_rating'] ?? p.storeRating)?.toString() ?? '',
                          );
                          final count = int.tryParse(
                                detail?['rating_count']?.toString() ?? '',
                              ) ??
                              p.ratingCount;
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              if (rating != null) ...[
                                Row(mainAxisSize: MainAxisSize.min, children: [
                                  const Icon(Icons.star,
                                      color: Color(0xFFFFB300), size: 17),
                                  const SizedBox(width: 3),
                                  Text(rating.toStringAsFixed(1),
                                      style: const TextStyle(
                                          fontWeight: FontWeight.w800)),
                                ]),
                                if (count != null && count > 0)
                                  Text('$count ratings',
                                      style: const TextStyle(
                                          fontSize: 10, color: Colors.black54)),
                              ] else
                                const Text('No rating yet',
                                    style: TextStyle(
                                        fontSize: 11, color: Colors.black54)),
                            ],
                          );
                        }),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                Text(
                  'Rs. ${p.price}',
                  style: const TextStyle(
                    fontSize: 22,
                    color: brandMaroon,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 12),
                if (hasProductDescription) ...[
                  const SizedBox(height: 4),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8F3F5),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Product Details',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          productDescription,
                          style: const TextStyle(height: 1.55),
                        ),
                      ],
                    ),
                  ),
                ],
                if (variations.isNotEmpty) ...[
                  const SizedBox(height: 18),
                  const Text(
                    'Choose size / colour / variation',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  ...variations.map((v) {
                    final attrs = (v['attributes'] as Map?)
                            ?.entries
                            .map((e) => '${e.key}: ${e.value}')
                            .join(' · ') ??
                        'Variation';
                    final id = int.tryParse(v['id']?.toString() ?? '') ?? 0;
                    return RadioListTile<int>(
                      value: id,
                      groupValue: variationId,
                      onChanged: (v['stock_status']?.toString().toLowerCase() == 'outofstock')
                          ? null
                          : (value) => setState(() {
                              variationId = value ?? 0;
                              variationLabel = attrs;
                              variationPrice = double.tryParse(v['price']?.toString() ?? '');
                              variationStockStatus = v['stock_status']?.toString();
                            }),
                      title: Text(attrs),
                      subtitle: Text(
                        'Rs. ${v['price'] ?? p.price} · ${v['stock_status'] ?? ''}',
                      ),
                    );
                  }),
                ],
                const SizedBox(height: 18),
                OutlinedButton.icon(
                  onPressed: sharing ? null : _shareProductPictures,
                  icon: sharing
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.photo_library_outlined),
                  label: Text(
                    sharing ? 'PREPARING PICTURES...' : 'SHARE PRODUCT PICTURES',
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: brandMaroon,
                    padding: const EdgeInsets.all(16),
                  ),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: sharing ? null : _shareProductDescription,
                  icon: const Icon(Icons.description_outlined),
                  label: const Text('SHARE DESCRIPTION & UPDATED PRICE'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: brandMaroon,
                    padding: const EdgeInsets.all(16),
                  ),
                ),
                const SizedBox(height: 16),
              ],
            ),
    );
  }
}
