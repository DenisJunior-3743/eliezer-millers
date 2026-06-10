# Developer Guide — Eliezer Maize Millers ERP

## Architecture Overview
```
┌─────────────────────────────────────────────┐
│              PRESENTATION LAYER             │
│         Flutter Screens + Widgets           │
│              flutter_bloc                   │
└──────────────────┬──────────────────────────┘
                   │
┌──────────────────▼──────────────────────────┐
│            BUSINESS LOGIC LAYER             │
│         BLoCs / Cubits / Services           │
│         Repository Pattern                  │
└──────────────────┬──────────────────────────┘
                   │
┌──────────────────▼──────────────────────────┐
│               DATA LAYER                    │
│    SQLite (offline) ←──sync──→ Firestore    │
└─────────────────────────────────────────────┘
```

## Key Design Decisions

### 1. Inventory Ledger Pattern
Stock is NEVER stored as a column.
Stock = SUM of all inventory_movements for a variant at a location.
- Positive quantity = stock IN (production, supply_in)
- Negative quantity = stock OUT (sale, supply_out, grant)
```dart
// Get current stock:
SELECT COALESCE(SUM(quantity), 0) FROM inventory_movements
WHERE product_variant_id = ? AND location_type = ? AND location_id = ?
```

### 2. Atomic Transactions
Every operation that touches multiple tables uses SQLite transactions:
- Sale → sale + sale_items + inventory_movements (+ credit_account update)
- Supply create → supply + supply_items + inventory_movements (factory OUT)
- Supply confirm → update supply + inventory_movements (outlet IN)
- Production → production_batch + batch_items + inventory_movements (factory IN)

### 3. Offline-First Sync
- Every write goes to SQLite first
- `is_synced = 0` flags un-synced rows
- SyncService watches connectivity and pushes to Firestore
- `last_updated_at` tracks when local data changed

### 4. Role-Based Navigation
- go_router redirect checks AuthBloc state
- Dashboard shows modules based on user.role
- Screens check role before performing sensitive actions

## Adding a New Screen

1. Create file in appropriate module folder
2. Add route to `lib/core/router/app_router.dart`
3. Add navigation tile to `dashboard_screen.dart` if needed
4. Follow existing screen pattern:
   - Use `AppAppBar` widget
   - Use `AppButton`, `AppTextField` widgets
   - Load data in `initState` with `setState(() => _loading = true)`
   - Show `CircularProgressIndicator` while loading
   - Use `ScaffoldMessenger.showSnackBar` for feedback

## Adding a New Table

1. Add `CREATE TABLE` SQL in `database_helper.dart` → `_createTables()`
2. Create model class in `lib/core/models/`
3. Create repository in `lib/core/repositories/`
4. Add table to `sync_service.dart` → `_tableCollectionMap`
5. Add Firestore index if querying on multiple fields

## Adding a New Product

Since products are stored dynamically (not hardcoded):
1. Insert into `products` table
2. Insert variants into `product_variants` table
3. OR do it through a future "Add Product" screen in Management

## Testing
```bash
# Run all tests
flutter test

# Run with coverage
flutter test --coverage

# Run specific test file
flutter test test/repositories/sale_repository_test.dart
```

## Code Style

- Use `const` constructors where possible
- Comment every method and complex logic block
- Follow existing naming patterns
- Use `AppColors` constants — never hardcode colors
- Use `AppConstants` — never hardcode strings