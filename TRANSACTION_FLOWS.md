# Transaction Flows — Eliezer ERP

## 1. Sale Transaction
```
User taps "Record Sale"
        ↓
Validate stock available
        ↓
Show confirmation dialog
        ↓
Begin SQLite transaction
    ├── INSERT INTO sales (...)
    ├── INSERT INTO sale_items (...)
    ├── INSERT INTO inventory_movements (quantity = -qty) for each item
    └── IF credit: UPDATE credit_accounts (balance += unpaid)
        ↓
Commit transaction
        ↓
Flag is_synced = 0
        ↓
[When online] SyncService pushes to Firestore
```

## 2. Supply Dispatch Flow
```
Factory user creates supply
        ↓
Select outlet + enter quantities
        ↓
Validate quantities ≤ factory stock
        ↓
Begin SQLite transaction
    ├── INSERT INTO supplies (status = 'dispatched')
    ├── INSERT INTO supply_items (...)
    └── INSERT INTO inventory_movements (factory, supply_out, -qty)
        ↓
Commit — factory stock is immediately reduced
        ↓
FCM notification sent to outlet topic
```

## 3. Supply Confirmation Flow
```
Outlet receives FCM notification
        ↓
Outlet opens "Confirm Supply" screen
        ↓
Reviews items in supply
        ↓
Taps "Confirm Received"
        ↓
Begin SQLite transaction
    ├── UPDATE supplies SET status = 'confirmed', confirmed_by = ...
    └── INSERT INTO inventory_movements (outlet, supply_in, +qty) for each item
        ↓
Commit — outlet stock is immediately increased
```

## 4. Production Recording
```
Factory staff records production batch
        ↓
Enter raw material used + output quantities per variant
        ↓
Begin SQLite transaction
    ├── INSERT INTO production_batches (...)
    ├── INSERT INTO production_batch_items (...)
    └── INSERT INTO inventory_movements (factory, production, +qty) for each output
        ↓
Commit — factory stock for each variant increased
```

## 5. Credit Payment
```
Outlet records credit payment
        ↓
Select customer with outstanding balance
        ↓
Enter amount paid
        ↓
Validate amount ≤ outstanding balance
        ↓
Begin SQLite transaction
    ├── INSERT INTO credit_payments (...)
    └── UPDATE credit_accounts SET balance = balance - amount, total_paid = total_paid + amount
        ↓
Commit
```