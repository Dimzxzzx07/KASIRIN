import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/models/models.dart';
import '../core/theme/app_theme.dart';
import '../core/utils/formatters.dart';
import '../providers/customer_provider.dart';
import '../providers/product_provider.dart';
import '../providers/supplier_provider.dart';
import '../providers/transaction_provider.dart';
import '../widgets/common_widgets.dart';
import 'products/products_screen.dart';
import 'suppliers/suppliers_screen.dart';
import 'transactions/transactions_screen.dart';
import 'customers/customers_screen.dart';

/// Global search: one unified search across products, customers,
/// invoices/transactions and suppliers.
class GlobalSearchScreen extends StatefulWidget {
  const GlobalSearchScreen({super.key});

  @override
  State<GlobalSearchScreen> createState() => _GlobalSearchScreenState();
}

class _GlobalSearchScreenState extends State<GlobalSearchScreen> {
  final TextEditingController _ctrl = TextEditingController();
  String _q = '';

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final KP c = KP.of(context);
    final ProductProvider products = context.watch<ProductProvider>();
    final CustomerProvider customers = context.watch<CustomerProvider>();
    final TransactionProvider tx = context.watch<TransactionProvider>();
    final SupplierProvider suppliers = context.watch<SupplierProvider>();

    final String q = _q.toLowerCase().trim();
    final List<Product> prods = q.isEmpty
        ? <Product>[]
        : products.products
            .where((Product p) =>
                p.name.toLowerCase().contains(q) ||
                p.barcode.contains(q) ||
                p.category.toLowerCase().contains(q))
            .take(6)
            .toList();
    final List<Customer> cuss = q.isEmpty
        ? <Customer>[]
        : customers.customers
            .where((Customer cu) =>
                cu.name.toLowerCase().contains(q) ||
                cu.phone.contains(q))
            .take(5)
            .toList();
    final List<Sale> sales = q.isEmpty
        ? <Sale>[]
        : tx.sales
            .where((Sale s) =>
                s.invoiceNo.toLowerCase().contains(q) ||
                s.customerName.toLowerCase().contains(q) ||
                s.cashierName.toLowerCase().contains(q))
            .take(5)
            .toList();
    final List<Supplier> sups = q.isEmpty
        ? <Supplier>[]
        : suppliers.suppliers
            .where((Supplier s) =>
                s.name.toLowerCase().contains(q) ||
                s.contact.toLowerCase().contains(q) ||
                s.phone.contains(q))
            .take(5)
            .toList();

    return Scaffold(
      appBar: AppBar(
        title: TextField(
          controller: _ctrl,
          autofocus: true,
          onChanged: (String v) => setState(() => _q = v),
          decoration: const InputDecoration(
            hintText: 'Cari produk / barcode / pelanggan / invoice / supplier',
            border: InputBorder.none,
            filled: false,
          ),
        ),
        actions: [
          IconButton(
              onPressed: () => setState(() {
                    _ctrl.clear();
                    _q = '';
                  }),
              icon: const Icon(Icons.close)),
        ],
      ),
      body: q.isEmpty
          ? EmptyState(
              icon: Icons.search,
              title: 'Global Search',
              subtitle:
                  'Ketik nama produk, kode barcode (mis. 899...), kategori, nama pelanggan, nomor invoice, atau supplier.')
          : ListView(
              padding: const EdgeInsets.only(bottom: 30),
              children: [
                if (prods.isNotEmpty) ...[
                  const SectionHeader(title: 'Produk'),
                  ...prods.map((Product p) => ListTile(
                        leading: ProductImage(imageUrl: p.imageUrl),
                        title: Text(p.name),
                        subtitle: Text(
                            '${p.category} - barcode ${p.barcode.isEmpty ? '-' : p.barcode}'),
                        trailing: Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(Fmt.rp(p.sellPrice),
                                style: TextStyle(fontWeight: FontWeight.w800,
                                    color: c.text, fontSize: 13)),
                            Text('Stok ${Fmt.num2(p.stock)}',
                                style: TextStyle(fontSize: 11,
                                    color: p.isLow || p.isOut ? c.danger : c.subtext)),
                          ],
                        ),
                        onTap: () {
                          products.setSearch(p.name);
                          Navigator.of(context).push(MaterialPageRoute<void>(
                              builder: (BuildContext cc) =>
                                  const ProductsScreen()));
                        },
                      )),
                ],
                if (cuss.isNotEmpty) ...[
                  const SectionHeader(title: 'Pelanggan'),
                  ...cuss.map((Customer cu) => ListTile(
                        leading: CircleAvatar(
                            backgroundColor: c.cardYellow,
                            child: Icon(Icons.person, color: c.primary, size: 20)),
                        title: Text(cu.name),
                        subtitle: Text('${cu.phone} - ${cu.points} poin'),
                        onTap: () {
                          Navigator.of(context).push(MaterialPageRoute<void>(
                              builder: (BuildContext cc) =>
                                  const CustomersScreen()));
                        },
                      )),
                ],
                if (sales.isNotEmpty) ...[
                  const SectionHeader(title: 'Transaksi / Invoice'),
                  ...sales.map((Sale s) => ListTile(
                        leading: Icon(Icons.receipt_long, color: c.primary),
                        title: Text(s.invoiceNo),
                        subtitle: Text(
                            '${Fmt.dateTime(s.dt)} - ${s.cashierName} - ${s.paymentMethod}'),
                        trailing: Text(Fmt.rp(s.total),
                            style: const TextStyle(fontWeight: FontWeight.w700)),
                        onTap: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(builder:
                                (BuildContext cc) => const TransactionsScreen())),
                      )),
                ],
                if (sups.isNotEmpty) ...[
                  const SectionHeader(title: 'Supplier'),
                  ...sups.map((Supplier s) => ListTile(
                        leading: Icon(Icons.local_shipping_outlined,
                            color: c.primary),
                        title: Text(s.name),
                        subtitle: Text('${s.contact} - ${s.phone}'),
                        onTap: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(builder:
                                (BuildContext cc) => const SuppliersScreen())),
                      )),
                ],
                if (prods.isEmpty && cuss.isEmpty && sales.isEmpty && sups.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(32),
                    child: Center(
                      child: Text('Tidak ada hasil untuk "$_q"',
                          style: TextStyle(color: c.subtext)),
                    ),
                  ),
              ],
            ),
    );
  }
}
