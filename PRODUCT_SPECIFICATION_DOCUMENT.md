# Product Specification Document (PSD)

## 1. Document Control
- Product Name: Eliezer Maize Millers ERP Mobile Application
- Version: 1.0
- Date: 2026-04-06
- Prepared For: Business stakeholders, supervisors, operations team, implementation team

## 2. Product Overview
Eliezer Maize Millers ERP is a role-based, offline-first mobile system for managing production, inventory, sales, supplies, outlet operations, staff management, and reporting across factory and outlet operations.

The application is designed to improve transaction traceability, reduce manual record errors, and provide near real-time visibility through automatic synchronization to Firebase when connectivity is available.

## 3. Business Objectives
- Digitize core operations from factory to outlet.
- Maintain a reliable inventory ledger across locations.
- Support both cash and credit sales workflows.
- Enable secure role-based access to sensitive operations.
- Allow uninterrupted operation during internet downtime.
- Provide management visibility through dashboards and reports.

## 4. Scope
### In Scope
- User authentication and role-based access.
- Factory operations: raw materials, production, factory sales, supply dispatch.
- Outlet operations: supply confirmation, outlet sales, credit sales and payments, grants, stock checks.
- Management operations: employee, outlet, pricing, audit logs.
- Reports and analytics dashboards.
- Push notifications and in-app notification center.
- Offline local database with cloud synchronization.

### Out of Scope (Current Version)
- Web admin portal.
- External accounting integration.
- Multi-language localization.
- Automated regulatory/tax filing.

## 5. User Roles
- Admin: Full access to all modules.
- Manager: Broad operational and management access.
- Factory: Access limited to factory-related modules.
- Outlet: Access limited to outlet-related modules.
- Other/Restricted role: Authenticated but constrained route access based on policy.

## 6. Functional Requirements
### 6.1 Authentication and Access Control
- FR-001: Users can sign in using approved credentials.
- FR-002: Users can initiate forgot-password flow.
- FR-003: The system enforces role-based route authorization.
- FR-004: Authenticated users are redirected away from auth-only pages.

### 6.2 Dashboard
- FR-005: Dashboard shows operational summaries relevant to the current role.
- FR-006: Dashboard provides quick links to allowed modules.
- FR-007: Returning from module screens refreshes dashboard indicators.

### 6.3 Factory Operations
- FR-008: Record raw material intake.
- FR-009: Record production batches and output quantities.
- FR-010: Record factory sales.
- FR-011: Create supply dispatches to outlets.
- FR-012: View supply dispatch history.
- FR-013: View factory stock snapshots.

### 6.4 Outlet Operations
- FR-014: Confirm dispatched supplies.
- FR-015: Record outlet cash sales.
- FR-016: Record outlet credit sales.
- FR-017: Record credit installment payments.
- FR-018: Record grants.
- FR-019: View outlet stock snapshots.

### 6.5 Management Operations
- FR-020: Manage employee records.
- FR-021: Manage outlet records.
- FR-022: Manage product pricing.
- FR-023: View audit logs.

### 6.6 Reports and Notifications
- FR-024: Reports provide sales and stock insights with time filtering.
- FR-025: Notifications are delivered through FCM topics and in-app storage.
- FR-026: Notification history is accessible from the app UI.

### 6.7 Data Integrity and Transactions
- FR-027: Multi-table operations run in atomic SQLite transactions.
- FR-028: Inventory is computed from movement ledger entries, not static stock fields.
- FR-029: Each unsynced local write is marked and queued for cloud synchronization.

## 7. Navigation Specification
### 7.1 Core Routes
- /splash
- /login
- /forgot-password
- /signup
- /dashboard
- /profile
- /notifications

### 7.2 Factory Routes
- /factory/raw-material
- /factory/production
- /factory/sales
- /factory/sale
- /factory/credit-payment
- /factory/stock
- /factory/supply/create
- /factory/supply/history

### 7.3 Outlet Routes
- /outlet/confirm-supply
- /outlet/sale
- /outlet/credit-sale
- /outlet/credit-payment
- /outlet/stock
- /outlet/grant

### 7.4 Management and Reports
- /management/employees
- /management/outlets
- /management/prices
- /management/audit
- /reports

## 8. Key Process Flows
### 8.1 Sale Flow
Validate stock -> create sale and sale items -> create inventory movement (negative quantity) -> update credit account when applicable -> mark unsynced -> sync when online.

### 8.2 Supply Dispatch and Confirmation
Factory dispatch reduces factory stock immediately -> outlet receives notification -> outlet confirms receipt -> outlet stock increases via inventory movement.

### 8.3 Production Flow
Production batch and output lines are recorded -> corresponding factory inventory movements increase stock.

### 8.4 Credit Payment Flow
Payment entry reduces customer outstanding balance and updates paid totals within an atomic transaction.

## 9. Non-Functional Requirements
- NFR-001: Offline-first operation with local persistence.
- NFR-002: Automatic background synchronization when connectivity is restored.
- NFR-003: Role-based security and route guarding.
- NFR-004: Data consistency through transaction boundaries.
- NFR-005: Mobile-first UI optimized for Android deployment.
- NFR-006: Operational notifications for dispatch and workflow events.

## 10. Data and Technology Stack
- Frontend: Flutter (Dart)
- Local Data: SQLite (sqflite)
- Cloud Data: Firebase Firestore
- Auth: Firebase Authentication
- Messaging: Firebase Cloud Messaging
- State Management: flutter_bloc
- Navigation: go_router

## 11. Assumptions and Dependencies
- Stable Firebase project configuration exists (Auth, Firestore, FCM, Storage as required).
- Android permissions are granted where applicable (network, notifications, biometrics if used).
- Users are pre-provisioned with valid roles and linked operational entities.

## 12. Risks and Mitigations
- Risk: Network instability may delay cloud updates.
  Mitigation: Offline-first writes plus deferred sync.
- Risk: Incorrect role assignment can expose/restrict features.
  Mitigation: Centralized route guards and role checks.
- Risk: Incomplete transactional handling can affect stock accuracy.
  Mitigation: Atomic transaction pattern for multi-table writes.

## 13. Acceptance Criteria
- Users can authenticate and are routed only to role-allowed modules.
- Factory and outlet workflows can be completed end-to-end.
- Inventory reflects movement-ledger calculations after operations.
- Offline transactions persist locally and synchronize when online.
- Notifications appear in-app for relevant events.
- Management users can access employee/outlet/price/audit modules.

## 14. Future Enhancements
- Advanced analytics and exportable reporting.
- Multi-branch and multi-company tenancy options.
- Enhanced approval workflows for sensitive transactions.
- Web back office for supervisory administration.
