import 'package:uuid/uuid.dart';
import '../database/database_helper.dart';
import '../models/customer_model.dart';

class CustomerRepository {
  final DatabaseHelper _db = DatabaseHelper();
  final _uuid = const Uuid();

  Future<CustomerModel> createCustomer({
    required String name,
    String? phone,
    String? address,
    String? outletId,
  }) async {
    final customer = CustomerModel(
      id: _uuid.v4(),
      name: name,
      phone: phone,
      address: address,
      outletId: outletId,
      createdAt: DateTime.now(),
    );
    await _db.insert('customers', customer.toMap());
    return customer;
  }

  Future<List<CustomerModel>> getCustomers({
    String? outletId,
    bool factoryOnly = false,
  }) async {
    final whereClause = factoryOnly
        ? 'WHERE c.outlet_id IS NULL'
        : (outletId != null ? 'WHERE c.outlet_id = ?' : '');
    final whereArgs = factoryOnly
        ? <Object?>[]
        : (outletId != null ? <Object?>[outletId] : <Object?>[]);

    final rows = await _db.rawQuery('''
      SELECT c.*, ca.balance
      FROM customers c
      LEFT JOIN credit_accounts ca ON ca.customer_id = c.id
      $whereClause
      ORDER BY c.name ASC
    ''', whereArgs);
    return rows.map(CustomerModel.fromMap).toList();
  }

  Future<void> recordCreditPayment({
    required String customerId,
    required double amount,
    String? saleId,
    String? notes,
    required String recordedBy,
  }) async {
    final now = DateTime.now().toIso8601String();
    await _db.transaction((txn) async {
      final accountRows = await txn.query(
        'credit_accounts',
        where: 'customer_id = ?',
        whereArgs: [customerId],
        limit: 1,
      );
      if (accountRows.isEmpty) {
        throw Exception('Credit account not found for customer.');
      }
      final creditAccountId = accountRows.first['id'] as String;

      // Insert payment record
      await txn.insert('credit_payments', {
        'id': _uuid.v4(),
        'credit_account_id': creditAccountId,
        'sale_id': saleId,
        'amount': amount,
        'notes': notes,
        'recorded_by': recordedBy,
        'created_at': now,
        'last_updated_at': now,
        'is_synced': 0,
      });

      // Update credit account balance
      await txn.rawUpdate('''
        UPDATE credit_accounts
        SET total_paid = total_paid + ?,
            balance = balance - ?,
            last_payment_at = ?,
            updated_at = ?,
            last_updated_at = ?,
            is_synced = 0
        WHERE customer_id = ?
      ''', [amount, amount, now, now, now, customerId]);
    });
  }

  Future<List<Map<String, dynamic>>> getCreditPayments(String customerId) async {
    return await _db.rawQuery('''
      SELECT cp.*, COALESCE(u.first_name || ' ' || u.last_name, 'Unknown User') as recorded_by_name
      FROM credit_payments cp
      JOIN credit_accounts ca ON cp.credit_account_id = ca.id
      LEFT JOIN users u ON cp.recorded_by = u.id
      WHERE ca.customer_id = ?
      ORDER BY cp.created_at DESC
    ''', [customerId]);
  }
}