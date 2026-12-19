import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../bloc/auth/auth_cubit.dart';
import '../bloc/auth/auth_state.dart';
import '../models/product.dart';
import '../providers/catalog_provider.dart';
import '../providers/theme_settings.dart';
import '../widgets/product_image.dart';
import 'product_detail_screen.dart';
import 'catalog_management_screen.dart';
import 'login_screen.dart';
import 'store_operations_screen.dart';
import 'media_location_screen.dart';
import 'notes_screen.dart';
import 'help_and_support_screen.dart';
import 'cart_screen.dart';
import 'orders_screen.dart';

class CatalogHomeScreen extends StatelessWidget {
  const CatalogHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Consumer<CatalogProvider>(
          builder: (context, catalog, _) => Text(
            ['Shop', 'Favorites', 'Notes', 'Profile'][catalog.selectedTab],
          ),
        ),
        centerTitle: false,
        actions: [
          Consumer<CatalogProvider>(
            builder: (context, catalog, _) {
              if (catalog.selectedTab >= 2) return const SizedBox.shrink();
              return IconButton(
                tooltip: catalog.isGridView ? 'Show list' : 'Show grid',
                onPressed: catalog.toggleViewMode,
                icon: Icon(
                  catalog.isGridView ? Icons.view_list : Icons.grid_view,
                ),
              );
            },
          ),
          Consumer<CatalogProvider>(
            builder: (context, catalog, _) {
              if (catalog.selectedTab >= 2) return const SizedBox.shrink();
              return PopupMenuButton<String>(
                tooltip: 'Filter and sort',
                onSelected: (value) {
                  if (value == 'price') {
                    catalog.toggleSortByPrice();
                  } else {
                    catalog.setCategory(value);
                  }
                },
                itemBuilder: (_) => [
                  const PopupMenuItem(
                    value: 'price',
                    child: Text('Sort by price'),
                  ),
                  ...catalog.categories.map(
                    (category) =>
                        PopupMenuItem(value: category, child: Text(category)),
                  ),
                ],
              );
            },
          ),
          Consumer<CatalogProvider>(
            builder: (context, catalog, _) {
              if (catalog.selectedTab >= 2) return const SizedBox.shrink();
              return IconButton(
                tooltip: 'Search catalog',
                onPressed: () async {
                  final controller = TextEditingController(text: catalog.query);
                  final query = await showDialog<String>(
                    context: context,
                    builder: (dialogContext) => AlertDialog(
                      title: const Text('Search products'),
                      content: TextField(
                        controller: controller,
                        autofocus: true,
                        decoration: const InputDecoration(
                          hintText: 'Name, brand or category',
                        ),
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(dialogContext),
                          child: const Text('Cancel'),
                        ),
                        FilledButton(
                          onPressed: () =>
                              Navigator.pop(dialogContext, controller.text),
                          child: const Text('Search'),
                        ),
                      ],
                    ),
                  );
                  if (query != null) catalog.setQuery(query);
                },
                icon: const Icon(Icons.search),
              );
            },
          ),
          if (context.select<CatalogProvider, bool>((c) => c.selectedTab < 2))
            const CartButton(),
        ],
      ),
      body: Selector<CatalogProvider, int>(
        selector: (_, catalog) => catalog.selectedTab,
        builder: (_, selectedTab, _) => IndexedStack(
          index: selectedTab,
          children: const [
            _CatalogBrowser(),
            _CatalogBrowser(isFavoritesTab: true),
            NotesScreen(),
            _ProfileTab(),
          ],
        ),
      ),
      bottomNavigationBar: Selector<CatalogProvider, int>(
        selector: (_, catalog) => catalog.selectedTab,
        builder: (context, selectedTab, _) => NavigationBar(
          selectedIndex: selectedTab,
          onDestinationSelected: context.read<CatalogProvider>().selectTab,
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.storefront_outlined),
              selectedIcon: Icon(Icons.storefront),
              label: 'Shop',
            ),
            NavigationDestination(
              icon: Icon(Icons.favorite_border),
              selectedIcon: Icon(Icons.favorite),
              label: 'Favorites',
            ),
            NavigationDestination(
              icon: Icon(Icons.note_outlined),
              selectedIcon: Icon(Icons.note),
              label: 'Notes',
            ),
            NavigationDestination(
              icon: Icon(Icons.person_outline),
              selectedIcon: Icon(Icons.person),
              label: 'Profile',
            ),
          ],
        ),
      ),
    );
  }
}

class _CatalogBrowser extends StatelessWidget {
  const _CatalogBrowser({this.isFavoritesTab = false});

  final bool isFavoritesTab;

  @override
  Widget build(BuildContext context) {
    return Consumer<CatalogProvider>(
      builder: (context, catalog, _) {
        if (catalog.isLoading) {
          return const Center(child: CircularProgressIndicator());
        }
        if (catalog.loadError case final error?) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.cloud_off_outlined, size: 48),
                  const SizedBox(height: 12),
                  Text('Could not load catalog: $error'),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: catalog.refreshProducts,
                    child: const Text('Retry'),
                  ),
                ],
              ),
            ),
          );
        }
        final items = isFavoritesTab
            ? catalog.favoriteProducts
                  .where(
                    (product) => catalog.filteredProducts.any(
                      (filtered) => filtered.id == product.id,
                    ),
                  )
                  .toList()
            : catalog.filteredProducts;
        if (catalog.products.isEmpty) {
          return RefreshIndicator(
            onRefresh: catalog.refreshProducts,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                SizedBox(
                  height: MediaQuery.sizeOf(context).height * 0.65,
                  child: _EmptyCatalog(onReset: catalog.resetCatalog),
                ),
              ],
            ),
          );
        }
        if (items.isEmpty) {
          return RefreshIndicator(
            onRefresh: catalog.refreshProducts,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                SizedBox(
                  height: MediaQuery.sizeOf(context).height * 0.65,
                  child: const Center(
                    child: Padding(
                      padding: EdgeInsets.all(32),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.favorite_border,
                            size: 56,
                            color: Colors.grey,
                          ),
                          SizedBox(height: 12),
                          Text('No favorites yet'),
                          Text('Tap the heart on a product to save it here.'),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        }

        return RefreshIndicator(
          onRefresh: catalog.refreshProducts,
          child: catalog.isGridView
              ? GridView.builder(
                  padding: const EdgeInsets.all(12),
                  physics: const AlwaysScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    childAspectRatio: 0.72,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                  ),
                  itemCount: items.length,
                  itemBuilder: (context, index) => _dismissibleProduct(
                    context,
                    catalog,
                    items[index],
                    child: _CatalogGridCard(
                      item: items[index],
                      isFavorite: catalog.favoriteIds.contains(items[index].id),
                      onTap: () => _openItem(context, catalog, items[index]),
                      onFavoriteTap: () => catalog.toggleFavorite(items[index]),
                    ),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
                  physics: const AlwaysScrollableScrollPhysics(),
                  itemCount: items.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (context, index) => _dismissibleProduct(
                    context,
                    catalog,
                    items[index],
                    child: _CatalogListTile(
                      item: items[index],
                      isFavorite: catalog.favoriteIds.contains(items[index].id),
                      onTap: () => _openItem(context, catalog, items[index]),
                      onFavoriteTap: () => catalog.toggleFavorite(items[index]),
                    ),
                  ),
                ),
        );
      },
    );
  }
}

Widget _dismissibleProduct(
  BuildContext context,
  CatalogProvider catalog,
  Product item, {
  required Widget child,
}) {
  final authState = Provider.of<AuthCubit?>(context)?.state;
  if (authState is! AuthSuccess || !authState.isAdmin) return child;

  final originalIndex = catalog.indexOfProduct(item.id);
  return Dismissible(
    key: ValueKey(item.id),
    direction: DismissDirection.endToStart,
    background: Container(
      color: Colors.red,
      alignment: Alignment.centerRight,
      padding: const EdgeInsets.only(right: 20),
      child: const Icon(Icons.delete, color: Colors.white),
    ),
    onDismissed: (_) async {
      try {
        await catalog.removeProduct(originalIndex);
      } on PostgrestException catch (error) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Could not delete product: ${error.message}'),
            ),
          );
          await catalog.refreshProducts();
        }
        return;
      }
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${item.title} removed'),
          action: SnackBarAction(
            label: 'UNDO',
            onPressed: () async {
              try {
                await catalog.restoreProduct(item, originalIndex);
              } on PostgrestException catch (error) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        'Could not restore product: ${error.message}',
                      ),
                    ),
                  );
                }
              }
            },
          ),
        ),
      );
    },
    child: child,
  );
}

void _openItem(BuildContext context, CatalogProvider catalog, Product item) {
  Navigator.push<void>(
    context,
    MaterialPageRoute(
      builder: (_) =>
          ProductDetailScreen(product: item, products: catalog.products),
    ),
  );
}

class _CatalogListTile extends StatelessWidget {
  const _CatalogListTile({
    required this.item,
    required this.isFavorite,
    required this.onTap,
    required this.onFavoriteTap,
  });

  final Product item;
  final bool isFavorite;
  final VoidCallback onTap;
  final VoidCallback onFavoriteTap;

  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
    leading: CircleAvatar(
      backgroundColor: Theme.of(context).colorScheme.primaryContainer,
      child: Icon(
        item.category == 'Electronics'
            ? Icons.devices_other
            : Icons.shopping_bag_outlined,
      ),
    ),
    title: Text(item.title, maxLines: 1, overflow: TextOverflow.ellipsis),
    subtitle: Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Wrap(
        spacing: 8,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          _CategoryTag(category: item.category),
          Icon(Icons.star, size: 15, color: Colors.amber.shade700),
          Text(item.rating.toStringAsFixed(1)),
        ],
      ),
    ),
    trailing: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '\$${item.price.toStringAsFixed(2)}',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        IconButton(
          tooltip: isFavorite ? 'Remove from favorites' : 'Add to favorites',
          onPressed: onFavoriteTap,
          icon: Icon(
            isFavorite ? Icons.favorite : Icons.favorite_border,
            color: isFavorite ? Colors.red : null,
          ),
        ),
      ],
    ),
    onTap: onTap,
  );
}

class _CatalogGridCard extends StatelessWidget {
  const _CatalogGridCard({
    required this.item,
    required this.isFavorite,
    required this.onTap,
    required this.onFavoriteTap,
  });

  final Product item;
  final bool isFavorite;
  final VoidCallback onTap;
  final VoidCallback onFavoriteTap;

  @override
  Widget build(BuildContext context) => Card(
    clipBehavior: Clip.antiAlias,
    margin: EdgeInsets.zero,
    child: InkWell(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 104,
            width: double.infinity,
            child: Stack(
              fit: StackFit.expand,
              children: [
                ProductImage(
                  imageUrl: item.imageUrl,
                  category: item.category,
                  width: double.infinity,
                  height: 104,
                  fit: BoxFit.cover,
                ),
                Positioned(
                  top: 2,
                  right: 2,
                  child: IconButton.filledTonal(
                    tooltip: isFavorite
                        ? 'Remove from favorites'
                        : 'Add to favorites',
                    onPressed: onFavoriteTap,
                    icon: Icon(
                      isFavorite ? Icons.favorite : Icons.favorite_border,
                      color: isFavorite ? Colors.red : null,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _CategoryTag(category: item.category),
                  const SizedBox(height: 6),
                  Text(
                    item.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const Spacer(),
                  Row(
                    children: [
                      Icon(Icons.star, size: 16, color: Colors.amber.shade700),
                      const SizedBox(width: 3),
                      Text(item.rating.toStringAsFixed(1)),
                      const Spacer(),
                      Flexible(
                        child: Text(
                          '\$${item.price.toStringAsFixed(2)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class _CategoryTag extends StatelessWidget {
  const _CategoryTag({required this.category});

  final String category;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.secondaryContainer,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      category,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: Theme.of(context).textTheme.labelSmall,
    ),
  );
}

class _EmptyCatalog extends StatelessWidget {
  const _EmptyCatalog({required this.onReset});

  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.inventory_2_outlined, size: 64, color: Colors.grey),
          const SizedBox(height: 12),
          Text(
            'Catalog is Empty',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 12),
          FilledButton(onPressed: onReset, child: const Text('Reset Catalog')),
        ],
      ),
    ),
  );
}

class _ProfileTab extends StatelessWidget {
  const _ProfileTab();

  @override
  Widget build(BuildContext context) {
    final authCubit = Provider.of<AuthCubit?>(context);
    final authState = authCubit?.state;
    final isAdmin = authState is AuthSuccess && authState.isAdmin;
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const SizedBox(height: 20),
        const CircleAvatar(radius: 42, child: Icon(Icons.person, size: 42)),
        const SizedBox(height: 12),
        Text(
          'Fuel Health',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.headlineSmall
              ?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 4),
        Text(
          'Manage your IronFuel account and preferences',
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.grey.shade700),
        ),
        const SizedBox(height: 28),
        Card(
          child: Column(
            children: [
              ListTile(
                leading: Icon(Icons.person_outline),
                title: Text('Account type'),
                subtitle: Text(isAdmin ? 'Administrator' : 'IronFuel member'),
              ),
              SwitchListTile(
                title: const Text('Dark mode'),
                value: context.watch<ThemeSettings>().isDarkMode,
                onChanged: (value) async {
                  await context.read<ThemeSettings>().setDarkMode(value);
                },
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.receipt_long_outlined),
                title: const Text('My orders'),
                subtitle: const Text('Payments and receipts'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(builder: (_) => const OrdersScreen()),
                ),
              ),
              if (isAdmin) ...[
                ListTile(
                  leading: const Icon(Icons.inventory_2_outlined),
                  title: const Text('Catalog management'),
                  subtitle: const Text('Add, edit and delete products'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const CatalogManagementScreen(),
                    ),
                  ),
                ),
                const Divider(height: 1),
              ],
              ListTile(
                leading: const Icon(Icons.account_balance_wallet_outlined),
                title: const Text('Store Operations'),
                subtitle: const Text('Sales, purchases, revenue and profit'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const StoreOperationsScreen(),
                  ),
                ),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.camera_alt_outlined),
                title: const Text('Photos and Store Points'),
                subtitle: const Text(
                  'Capture a photo and find nearby locations',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const MediaLocationScreen(),
                  ),
                ),
              ),
              const Divider(height: 1),
              const ListTile(
                leading: Icon(Icons.notifications_outlined),
                title: Text('Notifications'),
                trailing: Icon(Icons.toggle_on_outlined),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.help_outline),
                title: const Text('Help and support'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const HelpAndSupportScreen(),
                  ),
                ),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.logout),
                title: const Text('Sign out'),
                onTap: () async {
                  if (authCubit == null) return;
                  await authCubit.signOut();
                  if (!context.mounted) return;
                  Navigator.of(context).pushAndRemoveUntil<void>(
                    MaterialPageRoute<void>(
                      builder: (_) => const LoginScreen(),
                    ),
                    (_) => false,
                  );
                },
              ),
            ],
          ),
        ),
      ],
    );
  }
}
