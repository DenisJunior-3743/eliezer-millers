# 🌾 Eliezer Maize Millers — ERP Mobile Application

> A professional, modular, offline-first ERP system for Eliezer Maize Millers, Maya, Wakiso, Uganda.
> Built with Flutter + Firebase + SQLite.

---

## 📋 Table of Contents

1. [Project Overview](#project-overview)
2. [Features](#features)
3. [Tech Stack](#tech-stack)
4. [Project Structure](#project-structure)
5. [Setup & Installation](#setup--installation)
6. [Firebase Setup](#firebase-setup)
7. [Firestore Rules](#firestore-rules)
8. [Database Schema](#database-schema)
9. [Role-Based Access](#role-based-access)
10. [Running the App](#running-the-app)
11. [Build & Release](#build--release)
12. [Troubleshooting](#troubleshooting)

---

## Project Overview

Eliezer Maize Millers is an agro-processing business producing:
- **Maize Flour** — packaged in 5kg, 10kg, 25kg, 50kg bags
- **Maize Bran** — sold loose per kg

This ERP digitizes:
- Factory raw material recording
- Production batch tracking
- Factory & outlet sales
- Supply dispatch & confirmation workflow
- Credit sales & installment payments
- Free grants
- Employee & outlet management
- Offline-first with automatic cloud sync

---

## Features

| Module | Features |
|---|---|
| Auth | Login, Forgot Password, Role-based routing |
| Dashboard | Stats cards, quick actions, role-aware modules |
| Factory | Raw material entry, production batches, factory sales, supply dispatch |
| Outlet | Supply confirmation, retail sales, credit sales, credit payments, grants, stock view |
| Management | Employee CRUD, outlet management, price management, audit logs |
| Reports | Sales charts, stock snapshots, raw material summary, date filtering |
| Sync | Auto-sync to Firestore when online |
| Notifications | FCM push alerts, in-app notification center |

---

## Tech Stack

| Layer | Technology |
|---|---|
| UI | Flutter 3.x |
| Language | Dart 3.x |
| State Management | flutter_bloc 8.x |
| Local Database | SQLite (sqflite) |
| Cloud Database | Firebase Firestore |
| Authentication | Firebase Auth |
| Push Notifications | Firebase Cloud Messaging (FCM) |
| Navigation | go_router |
| Charts | fl_chart |
| Fonts | Google Fonts (Poppins) |

---

## Project Structure
```
eliezer_maize_millers/
├── android/
├── ios/
├── lib/
│   ├── core/
│   │   ├── blocs/
│   │   │   ├── auth/
│   │   │   │   └── auth_bloc.dart
│   │   │   └── theme/
│   │   │       └── theme_cubit.dart
│   │   ├── constants/
│   │   │   └── app_constants.dart
│   │   ├── database/
│   │   │   └── database_helper.dart
│   │   ├── models/
│   │   │   ├── user_model.dart
│   │   │   ├── outlet_model.dart
│   │   │   ├── product_model.dart
│   │   │   ├── inventory_movement_model.dart
│   │   │   ├── sale_model.dart
│   │   │   ├── supply_model.dart
│   │   │   ├── raw_material_model.dart
│   │   │   ├── production_model.dart
│   │   │   └── customer_model.dart
│   │   ├── repositories/
│   │   │   ├── inventory_repository.dart
│   │   │   ├── product_repository.dart
│   │   │   ├── sale_repository.dart
│   │   │   ├── supply_repository.dart
│   │   │   ├── production_repository.dart
│   │   │   ├── raw_material_repository.dart
│   │   │   ├── user_repository.dart
│   │   │   ├── outlet_repository.dart
│   │   │   └── customer_repository.dart
│   │   ├── router/
│   │   │   └── app_router.dart
│   │   ├── services/
│   │   │   ├── auth_service.dart
│   │   │   ├── sync_service.dart
│   │   │   ├── notification_service.dart
│   │   │   └── audit_service.dart
│   │   └── theme/
│   │       ├── app_colors.dart
│   │       └── app_theme.dart
│   ├── modules/
│   │   ├── auth/
│   │   │   ├── splash_screen.dart
│   │   │   ├── login_screen.dart
│   │   │   └── forgot_password_screen.dart
│   │   ├── dashboard/
│   │   │   └── dashboard_screen.dart
│   │   ├── factory/
│   │   │   ├── raw_material_screen.dart
│   │   │   ├── production_screen.dart
│   │   │   ├── factory_sales_screen.dart
│   │   │   ├── supply_create_screen.dart
│   │   │   └── supply_history_screen.dart
│   │   ├── outlet/
│   │   │   ├── confirm_supply_screen.dart
│   │   │   ├── outlet_sale_screen.dart
│   │   │   ├── credit_sale_screen.dart
│   │   │   ├── credit_payment_screen.dart
│   │   │   ├── outlet_stock_screen.dart
│   │   │   └── grant_screen.dart
│   │   ├── management/
│   │   │   ├── employee_management_screen.dart
│   │   │   ├── outlet_management_screen.dart
│   │   │   ├── price_management_screen.dart
│   │   │   └── audit_log_screen.dart
│   │   ├── reports/
│   │   │   └── reports_screen.dart
│   │   └── shared/
│   │       ├── notifications_screen.dart
│   │       ├── profile_screen.dart
│   │       └── widgets/
│   │           ├── app_app_bar.dart
│   │           ├── app_button.dart
│   │           ├── app_text_field.dart
│   │           ├── loading_overlay.dart
│   │           └── stat_card.dart
│   └── main.dart
├── assets/
│   ├── animations/
│   ├── fonts/
│   ├── icons/
│   └── images/
├── pubspec.yaml
├── .env.example
├── firestore.rules
├── firestore.indexes.json
└── README.md
```

---

## Setup & Installation

### Prerequisites

Make sure you have the following installed:
```bash
# Flutter SDK (3.x or higher)
flutter --version

# Dart SDK (comes with Flutter)
dart --version

# Android Studio or VS Code with Flutter extension
# Java JDK 17+
java -version

# Firebase CLI
npm install -g firebase-tools
firebase --version
```

### 1. Clone / Create the Project
```bash
# Create new Flutter project
flutter create eliezer_maize_millers
cd eliezer_maize_millers

# OR if cloning from repo
git clone <your-repo-url>
cd eliezer_maize_millers
flutter pub get
```

### 2. Install Dependencies

Replace `pubspec.yaml` with the one provided, then:
```bash
flutter pub get
```

### 3. Create Assets Folders
```bash
mkdir -p assets/images assets/icons assets/animations assets/fonts
```

Download and place the **Poppins** font files in `assets/fonts/`:
- `Poppins-Regular.ttf`
- `Poppins-Medium.ttf`
- `Poppins-SemiBold.ttf`
- `Poppins-Bold.ttf`

Download from: https://fonts.google.com/specimen/Poppins

---

## Firebase Setup

### Step 1: Create Firebase Project

1. Go to https://console.firebase.google.com
2. Click **"Add project"**
3. Name it: `eliezer-maize-millers`
4. Enable Google Analytics (optional)
5. Click **"Create project"**

### Step 2: Enable Firebase Services

In your Firebase Console:

**Authentication:**
1. Go to **Build → Authentication**
2. Click **"Get started"**
3. Enable **Email/Password** provider
4. Click **Save**

**Firestore:**
1. Go to **Build → Firestore Database**
2. Click **"Create database"**
3. Select **"Start in production mode"**
4. Choose region: `europe-west1` (closest to Uganda)
5. Click **Done**

**Cloud Messaging (FCM):**
1. Go to **Build → Cloud Messaging**
2. It is enabled by default — no action needed

**Storage (for profile photos):**
1. Go to **Build → Storage**
2. Click **"Get started"**
3. Start in production mode
4. Choose same region as Firestore

### Step 3: Add Android App

1. In Firebase Console, click **"Add app"** → Android icon
2. Android package name: `com.eliezer.maize_millers`
3. App nickname: `Eliezer ERP Android`
4. Click **"Register app"**
5. Download `google-services.json`
6. Place it in `android/app/google-services.json`

### Step 4: Add iOS App (if needed)

1. Click **"Add app"** → iOS icon
2. iOS bundle ID: `com.eliezer.maizeMillers`
3. Download `GoogleService-Info.plist`
4. Place it in `ios/Runner/GoogleService-Info.plist`

### Step 5: Configure FlutterFire CLI
```bash
# Install FlutterFire CLI
dart pub global activate flutterfire_cli

# Configure (run from project root)
flutterfire configure --project=eliezer-maize-millers
```

This auto-generates `lib/firebase_options.dart`.

### Step 6: Update main.dart Firebase init
```dart
// In main.dart — update Firebase.initializeApp:
await Firebase.initializeApp(
  options: DefaultFirebaseOptions.currentPlatform,
);
```

And add the import:
```dart
import 'firebase_options.dart';
```

### Step 7: Android Configuration

Edit `android/build.gradle`:
```gradle
buildscript {
    dependencies {
        classpath 'com.google.gms:google-services:4.4.0'
    }
}
```

Edit `android/app/build.gradle`:
```gradle
plugins {
    id 'com.android.application'
    id 'com.google.gms.google-services'  // Add this line
    id 'kotlin-android'
}

android {
    compileSdkVersion 34
    defaultConfig {
        applicationId "com.eliezer.maize_millers"
        minSdkVersion 21
        targetSdkVersion 34
        versionCode 1
        versionName "1.0.0"
    }
}
```

Edit `android/app/src/main/AndroidManifest.xml` — add permissions:
```xml
<manifest>
    <!-- Internet access -->
    <uses-permission android:name="android.permission.INTERNET"/>
    <!-- For notifications -->
    <uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>
    <!-- For camera/gallery (profile photos) -->
    <uses-permission android:name="android.permission.CAMERA"/>
    <uses-permission android:name="android.permission.READ_EXTERNAL_STORAGE"/>

    <application
        android:label="Eliezer ERP"
        android:name="${applicationName}"
        android:icon="@mipmap/ic_launcher">

        <!-- FCM Service -->
        <service
            android:name="com.google.firebase.messaging.FirebaseMessagingService"
            android:exported="false">
            <intent-filter>
                <action android:name="com.google.firebase.MESSAGING_EVENT"/>
            </intent-filter>
        </service>

        <activity ...>
            <!-- existing activity config -->
        </activity>
    </application>
</manifest>
```

---

## Firestore Rules

Create `firestore.rules` in project root:
```javascript
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {

    // ── Helper Functions ────────────────────────────────────────────────────

    function isAuthenticated() {
      return request.auth != null;
    }

    function getUserRole() {
      return get(/databases/$(database)/documents/users/$(request.auth.uid)).data.role;
    }

    function isManager() {
      return isAuthenticated() && getUserRole() == 'manager';
    }

    function isAdmin() {
      return isAuthenticated() && getUserRole() == 'admin';
    }

    function isManagerOrAdmin() {
      return isManager() || isAdmin();
    }

    function isFactory() {
      return isAuthenticated() && getUserRole() == 'factory';
    }

    function isOutlet() {
      return isAuthenticated() && getUserRole() == 'outlet';
    }

    function isOwner(userId) {
      return request.auth.uid == userId;
    }

    // ── Users ───────────────────────────────────────────────────────────────
    match /users/{userId} {
      allow read: if isAuthenticated();
      allow create: if isManagerOrAdmin();
      allow update: if isManagerOrAdmin() || isOwner(userId);
      allow delete: if isManager();
    }

    // ── Outlets ─────────────────────────────────────────────────────────────
    match /outlets/{outletId} {
      allow read: if isAuthenticated();
      allow write: if isManagerOrAdmin();
    }

    // ── Product Variants ────────────────────────────────────────────────────
    match /product_variants/{variantId} {
      allow read: if isAuthenticated();
      allow write: if isManagerOrAdmin();
    }

    // ── Inventory Movements ─────────────────────────────────────────────────
    match /inventory_movements/{movementId} {
      allow read: if isAuthenticated();
      // Only system writes (via authenticated users)
      allow create: if isAuthenticated();
      // No updates or deletes — ledger is immutable
      allow update: if false;
      allow delete: if false;
    }

    // ── Raw Material Stock ──────────────────────────────────────────────────
    match /raw_material_stock/{stockId} {
      allow read: if isAuthenticated();
      allow create: if isAuthenticated() && (isFactory() || isManagerOrAdmin());
      allow update: if isManagerOrAdmin();
      allow delete: if isManager();
    }

    // ── Production Batches ──────────────────────────────────────────────────
    match /production_batches/{batchId} {
      allow read: if isAuthenticated();
      allow create: if isAuthenticated() && (isFactory() || isManagerOrAdmin());
      allow update: if isManagerOrAdmin();
      allow delete: if isManager();
    }

    // ── Supplies ────────────────────────────────────────────────────────────
    match /supplies/{supplyId} {
      allow read: if isAuthenticated();
      allow create: if isAuthenticated() && (isFactory() || isManagerOrAdmin());
      // Outlet can update status to confirmed
      allow update: if isAuthenticated();
      allow delete: if isManager();
    }

    // ── Sales ───────────────────────────────────────────────────────────────
    match /sales/{saleId} {
      allow read: if isAuthenticated();
      allow create: if isAuthenticated();
      allow update: if isManagerOrAdmin();
      allow delete: if isManager();
    }

    // ── Customers ───────────────────────────────────────────────────────────
    match /customers/{customerId} {
      allow read: if isAuthenticated();
      allow create: if isAuthenticated();
      allow update: if isAuthenticated();
      allow delete: if isManagerOrAdmin();
    }

    // ── Credit Accounts ─────────────────────────────────────────────────────
    match /credit_accounts/{accountId} {
      allow read: if isAuthenticated();
      allow write: if isAuthenticated();
    }

    // ── Credit Payments ─────────────────────────────────────────────────────
    match /credit_payments/{paymentId} {
      allow read: if isAuthenticated();
      allow create: if isAuthenticated();
      allow update: if isManagerOrAdmin();
      allow delete: if isManager();
    }

    // ── Grants ──────────────────────────────────────────────────────────────
    match /grants/{grantId} {
      allow read: if isAuthenticated();
      allow create: if isAuthenticated();
      allow update: if isManagerOrAdmin();
      allow delete: if isManager();
    }

    // ── Audit Logs ──────────────────────────────────────────────────────────
    match /audit_logs/{logId} {
      allow read: if isManagerOrAdmin();
      allow create: if isAuthenticated();
      // Audit logs are immutable
      allow update: if false;
      allow delete: if false;
    }
  }
}
```

### Deploy Firestore Rules
```bash
firebase login
firebase init firestore
firebase deploy --only firestore:rules
```

---

## Firestore Indexes

Create `firestore.indexes.json`:
```json
{
  "indexes": [
    {
      "collectionGroup": "inventory_movements",
      "queryScope": "COLLECTION",
      "fields": [
        { "fieldPath": "product_variant_id", "order": "ASCENDING" },
        { "fieldPath": "location_type", "order": "ASCENDING" },
        { "fieldPath": "location_id", "order": "ASCENDING" }
      ]
    },
    {
      "collectionGroup": "inventory_movements",
      "queryScope": "COLLECTION",
      "fields": [
        { "fieldPath": "location_type", "order": "ASCENDING" },
        { "fieldPath": "location_id", "order": "ASCENDING" },
        { "fieldPath": "created_at", "order": "DESCENDING" }
      ]
    },
    {
      "collectionGroup": "sales",
      "queryScope": "COLLECTION",
      "fields": [
        { "fieldPath": "location_type", "order": "ASCENDING" },
        { "fieldPath": "location_id", "order": "ASCENDING" },
        { "fieldPath": "created_at", "order": "DESCENDING" }
      ]
    },
    {
      "collectionGroup": "sales",
      "queryScope": "COLLECTION",
      "fields": [
        { "fieldPath": "created_at", "order": "ASCENDING" },
        { "fieldPath": "total_amount", "order": "DESCENDING" }
      ]
    },
    {
      "collectionGroup": "supplies",
      "queryScope": "COLLECTION",
      "fields": [
        { "fieldPath": "outlet_id", "order": "ASCENDING" },
        { "fieldPath": "status", "order": "ASCENDING" },
        { "fieldPath": "created_at", "order": "DESCENDING" }
      ]
    },
    {
      "collectionGroup": "supplies",
      "queryScope": "COLLECTION",
      "fields": [
        { "fieldPath": "status", "order": "ASCENDING" },
        { "fieldPath": "created_at", "order": "DESCENDING" }
      ]
    },
    {
      "collectionGroup": "raw_material_stock",
      "queryScope": "COLLECTION",
      "fields": [
        { "fieldPath": "created_at", "order": "DESCENDING" }
      ]
    },
    {
      "collectionGroup": "production_batches",
      "queryScope": "COLLECTION",
      "fields": [
        { "fieldPath": "created_at", "order": "DESCENDING" }
      ]
    },
    {
      "collectionGroup": "credit_accounts",
      "queryScope": "COLLECTION",
      "fields": [
        { "fieldPath": "customer_id", "order": "ASCENDING" },
        { "fieldPath": "balance", "order": "DESCENDING" }
      ]
    },
    {
      "collectionGroup": "audit_logs",
      "queryScope": "COLLECTION",
      "fields": [
        { "fieldPath": "user_id", "order": "ASCENDING" },
        { "fieldPath": "created_at", "order": "DESCENDING" }
      ]
    }
  ],
  "fieldOverrides": []
}
```

Deploy indexes:
```bash
firebase deploy --only firestore:indexes
```

---

## Database Schema

### Complete SQLite Schema (Visual)
```
users
├── id (PK)
├── first_name, last_name, other_name
├── gender, address, phone (UNIQUE)
├── salary, role, outlet_id (FK → outlets)
├── photo_url, firebase_uid (UNIQUE)
├── is_active, created_at, updated_at
└── last_updated_at, is_synced

outlets
├── id (PK)
├── name, location, manager_id
├── is_active, created_at, updated_at
└── last_updated_at, is_synced

products
├── id (PK)
├── name, unit_type, is_packaged
└── created_at

product_variants
├── id (PK)
├── product_id (FK → products)
├── size_kg, label, current_price
├── created_at, updated_at
└── last_updated_at, is_synced

inventory_movements  ← THE LEDGER (never edited)
├── id (PK)
├── product_variant_id (FK → product_variants)
├── location_type (factory | outlet)
├── location_id (outlet id or NULL for factory)
├── movement_type (production|sale|supply_out|supply_in|grant|adjustment|credit_sale)
├── quantity (+ = IN, - = OUT)
├── reference_id, reference_type (links to sale/supply/batch)
├── notes, created_by (FK → users)
├── created_at
└── last_updated_at, is_synced

raw_material_stock
├── id (PK)
├── supplier_name (optional), vehicle_plate (optional)
├── quantity_kg, notes
├── recorded_by (FK → users), created_at
└── last_updated_at, is_synced

production_batches
├── id (PK)
├── batch_number (UNIQUE)
├── raw_material_used_kg
├── total_flour_kg, total_bran_kg
├── notes, recorded_by (FK → users)
├── created_at
└── last_updated_at, is_synced

production_batch_items
├── id (PK)
├── batch_id (FK → production_batches)
├── product_variant_id (FK → product_variants)
└── quantity

supplies
├── id (PK)
├── outlet_id (FK → outlets)
├── dispatched_by (FK → users)
├── confirmed_by (FK → users, nullable)
├── status (pending|dispatched|confirmed)
├── dispatch_notes, confirm_notes
├── dispatched_at, confirmed_at, created_at
└── last_updated_at, is_synced

supply_items
├── id (PK)
├── supply_id (FK → supplies)
├── product_variant_id (FK → product_variants)
└── quantity

customers
├── id (PK)
├── name, phone, address
├── outlet_id (FK → outlets)
├── created_at
└── last_updated_at, is_synced

sales
├── id (PK)
├── location_type, location_id
├── sale_type (retail|wholesale|credit)
├── customer_id (FK → customers, nullable)
├── total_amount, amount_paid, balance
├── is_credit, served_by (FK → users)
├── created_at
└── last_updated_at, is_synced

sale_items
├── id (PK)
├── sale_id (FK → sales)
├── product_variant_id (FK → product_variants)
├── quantity, unit_price, subtotal

credit_accounts
├── id (PK)
├── customer_id (FK → customers, UNIQUE)
├── total_credit, total_paid, balance
├── last_payment_at, created_at, updated_at
└── last_updated_at, is_synced

credit_payments
├── id (PK)
├── credit_account_id (FK → credit_accounts)
├── sale_id (FK → sales, nullable)
├── amount, notes
├── recorded_by (FK → users), created_at
└── last_updated_at, is_synced

grants
├── id (PK)
├── product_variant_id (FK → product_variants)
├── quantity, recipient, reason
├── location_type, location_id
├── granted_by (FK → users), created_at
└── last_updated_at, is_synced

audit_logs
├── id (PK)
├── user_id (FK → users)
├── action, module, description, metadata
├── created_at
└── last_updated_at, is_synced

notifications_store
├── id (PK)
├── title, body, type
├── reference_id, is_read
└── created_at
```

---

## Role-Based Access

| Feature | Manager | Admin | Factory | Outlet |
|---|:---:|:---:|:---:|:---:|
| View Dashboard | ✅ | ✅ | ✅ | ✅ |
| Record Raw Material | ✅ | ✅ | ✅ | ❌ |
| Record Production | ✅ | ✅ | ✅ | ❌ |
| Factory Sales | ✅ | ✅ | ✅ | ❌ |
| Create Supply | ✅ | ✅ | ✅ | ❌ |
| Confirm Supply | ✅ | ✅ | ❌ | ✅ |
| Outlet Sales | ✅ | ✅ | ❌ | ✅ |
| Credit Sales | ✅ | ✅ | ❌ | ✅ |
| Credit Payments | ✅ | ✅ | ❌ | ✅ |
| Free Grants | ✅ | ✅ | ✅ | ✅ |
| View Stock | ✅ | ✅ | ✅ | ✅ |
| Manage Employees | ✅ | ✅ | ❌ | ❌ |
| Manage Outlets | ✅ | ✅ | ❌ | ❌ |
| Update Prices | ✅ | ✅ | ❌ | ❌ |
| View Reports | ✅ | ✅ | ❌ | ❌ |
| View Audit Logs | ✅ | ✅ | ❌ | ❌ |
| Delete Records | ✅ | ❌ | ❌ | ❌ |

---

## Running the App
```bash
# Check connected devices
flutter devices

# Run in debug mode (Android)
flutter run

# Run on specific device
flutter run -d <device-id>

# Run with verbose logging
flutter run -v

# Hot reload (while app is running)
# Press 'r' in terminal

# Hot restart
# Press 'R' in terminal
```

---

## Build & Release

### Android APK (for testing)
```bash
flutter build apk --release
# Output: build/app/outputs/flutter-apk/app-release.apk
```

### Android App Bundle (for Play Store)
```bash
flutter build appbundle --release
# Output: build/app/outputs/bundle/release/app-release.aab
```

### iOS (Mac only)
```bash
flutter build ios --release
```

### Signing the Android APK

1. Generate keystore:
```bash
keytool -genkey -v -keystore eliezer-release.jks \
  -alias eliezer -keyalg RSA -keysize 2048 -validity 10000
```

2. Create `android/key.properties`:
```properties
storePassword=<your-store-password>
keyPassword=<your-key-password>
keyAlias=eliezer
storeFile=../../eliezer-release.jks
```

3. Update `android/app/build.gradle`:
```gradle
def keystoreProperties = new Properties()
def keystorePropertiesFile = rootProject.file('key.properties')
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(new FileInputStream(keystorePropertiesFile))
}

android {
    signingConfigs {
        release {
            keyAlias keystoreProperties['keyAlias']
            keyPassword keystoreProperties['keyPassword']
            storeFile keystoreProperties['storeFile'] ? file(keystoreProperties['storeFile']) : null
            storePassword keystoreProperties['storePassword']
        }
    }
    buildTypes {
        release {
            signingConfig signingConfigs.release
        }
    }
}
```

---

## First Time Setup (In-App)

After installing the app for the first time:

1. **Firebase must have at least one Manager account** — create it manually in Firebase Authentication console, then add the user document to Firestore `users` collection with `role: "manager"`.

2. Or run this one-time seeder in Firebase Console (Firestore → Rules Playground is NOT for this — use Firebase Admin SDK or manually add):
```json
// Firestore → users → Add document
{
  "id": "FIREBASE_UID_HERE",
  "first_name": "Eliezer",
  "last_name": "Admin",
  "phone": "0700000000",
  "role": "manager",
  "gender": "male",
  "is_active": true,
  "salary": 0,
  "created_at": "2025-01-01T00:00:00.000Z",
  "updated_at": "2025-01-01T00:00:00.000Z",
  "last_updated_at": "2025-01-01T00:00:00.000Z",
  "is_synced": true
}
```

3. Login with that phone number and the password you set in Firebase Auth.

4. Start adding outlets and employees from the Management module.

---

## Troubleshooting

### `google-services.json` not found
```
Place google-services.json in android/app/ directory.
```

### Firestore permission denied
```
Check firestore.rules — ensure the user document exists with correct role field.
```

### SQLite database locked
```dart
// Already handled — DatabaseHelper is a singleton.
// If persists, clear app data on device.
```

### FCM notifications not received on Android
```
1. Ensure POST_NOTIFICATIONS permission granted (Android 13+)
2. Check device is not in battery saver mode
3. Verify google-services.json matches your Firebase project
```

### Sync not working
```
1. Check internet connection
2. Verify Firestore rules allow writes
3. Check Firebase project quota limits
```

### Flutter version conflicts
```bash
flutter upgrade
flutter pub upgrade
flutter clean
flutter pub get
```

### Build errors
```bash
flutter clean
flutter pub get
cd android && ./gradlew clean
cd ..
flutter run
```

---

## Environment Notes

- **Minimum Android SDK:** 21 (Android 5.0)
- **Target Android SDK:** 34 (Android 14)
- **Minimum iOS:** 12.0
- **Flutter:** 3.x stable channel
- **Dart:** 3.x

---

## Security Notes

- Never commit `google-services.json` or `GoogleService-Info.plist` to public repos
- Never commit `key.properties` or `.jks` keystore files
- The SQLite encryption password in `app_constants.dart` should be moved to a secure environment variable in production
- Firestore rules prevent unauthorized writes — always deploy rules before production release

---

## License

Private — Eliezer Maize Millers, Maya, Wakiso, Uganda © 2025
```

---

## 📁 `.gitignore`
```
# Flutter
.dart_tool/
.flutter-plugins
.flutter-plugins-dependencies
.packages
.pub-cache/
.pub/
build/
*.iml

# Android
android/.gradle
android/captures/
android/gradlew
android/gradlew.bat
android/local.properties
android/key.properties
*.jks
*.keystore

# iOS
ios/.symlinks/
ios/Flutter/Flutter.framework
ios/Flutter/Flutter.podspec
ios/Pods/
ios/.generated/
ios/Runner/GeneratedPluginRegistrant.h
ios/Runner/GeneratedPluginRegistrant.m

# Firebase — NEVER commit these
google-services.json
GoogleService-Info.plist
lib/firebase_options.dart

# IDE
.idea/
.vscode/
*.swp

# OS
.DS_Store
Thumbs.db

# Environment
.env
.env.local# 🌾 Eliezer Maize Millers — ERP Mobile Application

> A professional, modular, offline-first ERP system for Eliezer Maize Millers, Maya, Wakiso, Uganda.
> Built with Flutter + Firebase + SQLite.

---

## 📋 Table of Contents

1. [Project Overview](#project-overview)
2. [Features](#features)
3. [Tech Stack](#tech-stack)
4. [Project Structure](#project-structure)
5. [Setup & Installation](#setup--installation)
6. [Firebase Setup](#firebase-setup)
7. [Firestore Rules](#firestore-rules)
8. [Database Schema](#database-schema)
9. [Role-Based Access](#role-based-access)
10. [Running the App](#running-the-app)
11. [Build & Release](#build--release)
12. [Troubleshooting](#troubleshooting)

---

## Project Overview

Eliezer Maize Millers is an agro-processing business producing:
- **Maize Flour** — packaged in 5kg, 10kg, 25kg, 50kg bags
- **Maize Bran** — sold loose per kg

This ERP digitizes:
- Factory raw material recording
- Production batch tracking
- Factory & outlet sales
- Supply dispatch & confirmation workflow
- Credit sales & installment payments
- Free grants
- Employee & outlet management
- Offline-first with automatic cloud sync

---

## Features

| Module | Features |
|---|---|
| Auth | Login, Forgot Password, Role-based routing |
| Dashboard | Stats cards, quick actions, role-aware modules |
| Factory | Raw material entry, production batches, factory sales, supply dispatch |
| Outlet | Supply confirmation, retail sales, credit sales, credit payments, grants, stock view |
| Management | Employee CRUD, outlet management, price management, audit logs |
| Reports | Sales charts, stock snapshots, raw material summary, date filtering |
| Sync | Auto-sync to Firestore when online |
| Notifications | FCM push alerts, in-app notification center |

---

## Tech Stack

| Layer | Technology |
|---|---|
| UI | Flutter 3.x |
| Language | Dart 3.x |
| State Management | flutter_bloc 8.x |
| Local Database | SQLite (sqflite) |
| Cloud Database | Firebase Firestore |
| Authentication | Firebase Auth |
| Push Notifications | Firebase Cloud Messaging (FCM) |
| Navigation | go_router |
| Charts | fl_chart |
| Fonts | Google Fonts (Poppins) |

---

## Project Structure
```
eliezer_maize_millers/
├── android/
├── ios/
├── lib/
│   ├── core/
│   │   ├── blocs/
│   │   │   ├── auth/
│   │   │   │   └── auth_bloc.dart
│   │   │   └── theme/
│   │   │       └── theme_cubit.dart
│   │   ├── constants/
│   │   │   └── app_constants.dart
│   │   ├── database/
│   │   │   └── database_helper.dart
│   │   ├── models/
│   │   │   ├── user_model.dart
│   │   │   ├── outlet_model.dart
│   │   │   ├── product_model.dart
│   │   │   ├── inventory_movement_model.dart
│   │   │   ├── sale_model.dart
│   │   │   ├── supply_model.dart
│   │   │   ├── raw_material_model.dart
│   │   │   ├── production_model.dart
│   │   │   └── customer_model.dart
│   │   ├── repositories/
│   │   │   ├── inventory_repository.dart
│   │   │   ├── product_repository.dart
│   │   │   ├── sale_repository.dart
│   │   │   ├── supply_repository.dart
│   │   │   ├── production_repository.dart
│   │   │   ├── raw_material_repository.dart
│   │   │   ├── user_repository.dart
│   │   │   ├── outlet_repository.dart
│   │   │   └── customer_repository.dart
│   │   ├── router/
│   │   │   └── app_router.dart
│   │   ├── services/
│   │   │   ├── auth_service.dart
│   │   │   ├── sync_service.dart
│   │   │   ├── notification_service.dart
│   │   │   └── audit_service.dart
│   │   └── theme/
│   │       ├── app_colors.dart
│   │       └── app_theme.dart
│   ├── modules/
│   │   ├── auth/
│   │   │   ├── splash_screen.dart
│   │   │   ├── login_screen.dart
│   │   │   └── forgot_password_screen.dart
│   │   ├── dashboard/
│   │   │   └── dashboard_screen.dart
│   │   ├── factory/
│   │   │   ├── raw_material_screen.dart
│   │   │   ├── production_screen.dart
│   │   │   ├── factory_sales_screen.dart
│   │   │   ├── supply_create_screen.dart
│   │   │   └── supply_history_screen.dart
│   │   ├── outlet/
│   │   │   ├── confirm_supply_screen.dart
│   │   │   ├── outlet_sale_screen.dart
│   │   │   ├── credit_sale_screen.dart
│   │   │   ├── credit_payment_screen.dart
│   │   │   ├── outlet_stock_screen.dart
│   │   │   └── grant_screen.dart
│   │   ├── management/
│   │   │   ├── employee_management_screen.dart
│   │   │   ├── outlet_management_screen.dart
│   │   │   ├── price_management_screen.dart
│   │   │   └── audit_log_screen.dart
│   │   ├── reports/
│   │   │   └── reports_screen.dart
│   │   └── shared/
│   │       ├── notifications_screen.dart
│   │       ├── profile_screen.dart
│   │       └── widgets/
│   │           ├── app_app_bar.dart
│   │           ├── app_button.dart
│   │           ├── app_text_field.dart
│   │           ├── loading_overlay.dart
│   │           └── stat_card.dart
│   └── main.dart
├── assets/
│   ├── animations/
│   ├── fonts/
│   ├── icons/
│   └── images/
├── pubspec.yaml
├── .env.example
├── firestore.rules
├── firestore.indexes.json
└── README.md
```

---

## Setup & Installation

### Prerequisites

Make sure you have the following installed:
```bash
# Flutter SDK (3.x or higher)
flutter --version

# Dart SDK (comes with Flutter)
dart --version

# Android Studio or VS Code with Flutter extension
# Java JDK 17+
java -version

# Firebase CLI
npm install -g firebase-tools
firebase --version
```

### 1. Clone / Create the Project
```bash
# Create new Flutter project
flutter create eliezer_maize_millers
cd eliezer_maize_millers

# OR if cloning from repo
git clone <your-repo-url>
cd eliezer_maize_millers
flutter pub get
```

### 2. Install Dependencies

Replace `pubspec.yaml` with the one provided, then:
```bash
flutter pub get
```

### 3. Create Assets Folders
```bash
mkdir -p assets/images assets/icons assets/animations assets/fonts
```

Download and place the **Poppins** font files in `assets/fonts/`:
- `Poppins-Regular.ttf`
- `Poppins-Medium.ttf`
- `Poppins-SemiBold.ttf`
- `Poppins-Bold.ttf`

Download from: https://fonts.google.com/specimen/Poppins

---

## Firebase Setup

### Step 1: Create Firebase Project

1. Go to https://console.firebase.google.com
2. Click **"Add project"**
3. Name it: `eliezer-maize-millers`
4. Enable Google Analytics (optional)
5. Click **"Create project"**

### Step 2: Enable Firebase Services

In your Firebase Console:

**Authentication:**
1. Go to **Build → Authentication**
2. Click **"Get started"**
3. Enable **Email/Password** provider
4. Click **Save**

**Firestore:**
1. Go to **Build → Firestore Database**
2. Click **"Create database"**
3. Select **"Start in production mode"**
4. Choose region: `europe-west1` (closest to Uganda)
5. Click **Done**

**Cloud Messaging (FCM):**
1. Go to **Build → Cloud Messaging**
2. It is enabled by default — no action needed

**Storage (for profile photos):**
1. Go to **Build → Storage**
2. Click **"Get started"**
3. Start in production mode
4. Choose same region as Firestore

### Step 3: Add Android App

1. In Firebase Console, click **"Add app"** → Android icon
2. Android package name: `com.eliezer.maize_millers`
3. App nickname: `Eliezer ERP Android`
4. Click **"Register app"**
5. Download `google-services.json`
6. Place it in `android/app/google-services.json`

### Step 4: Add iOS App (if needed)

1. Click **"Add app"** → iOS icon
2. iOS bundle ID: `com.eliezer.maizeMillers`
3. Download `GoogleService-Info.plist`
4. Place it in `ios/Runner/GoogleService-Info.plist`

### Step 5: Configure FlutterFire CLI
```bash
# Install FlutterFire CLI
dart pub global activate flutterfire_cli

# Configure (run from project root)
flutterfire configure --project=eliezer-maize-millers
```

This auto-generates `lib/firebase_options.dart`.

### Step 6: Update main.dart Firebase init
```dart
// In main.dart — update Firebase.initializeApp:
await Firebase.initializeApp(
  options: DefaultFirebaseOptions.currentPlatform,
);
```

And add the import:
```dart
import 'firebase_options.dart';
```

### Step 7: Android Configuration

Edit `android/build.gradle`:
```gradle
buildscript {
    dependencies {
        classpath 'com.google.gms:google-services:4.4.0'
    }
}
```

Edit `android/app/build.gradle`:
```gradle
plugins {
    id 'com.android.application'
    id 'com.google.gms.google-services'  // Add this line
    id 'kotlin-android'
}

android {
    compileSdkVersion 34
    defaultConfig {
        applicationId "com.eliezer.maize_millers"
        minSdkVersion 21
        targetSdkVersion 34
        versionCode 1
        versionName "1.0.0"
    }
}
```

Edit `android/app/src/main/AndroidManifest.xml` — add permissions:
```xml
<manifest>
    <!-- Internet access -->
    <uses-permission android:name="android.permission.INTERNET"/>
    <!-- For notifications -->
    <uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>
    <!-- For camera/gallery (profile photos) -->
    <uses-permission android:name="android.permission.CAMERA"/>
    <uses-permission android:name="android.permission.READ_EXTERNAL_STORAGE"/>

    <application
        android:label="Eliezer ERP"
        android:name="${applicationName}"
        android:icon="@mipmap/ic_launcher">

        <!-- FCM Service -->
        <service
            android:name="com.google.firebase.messaging.FirebaseMessagingService"
            android:exported="false">
            <intent-filter>
                <action android:name="com.google.firebase.MESSAGING_EVENT"/>
            </intent-filter>
        </service>

        <activity ...>
            <!-- existing activity config -->
        </activity>
    </application>
</manifest>
```

---

## Firestore Rules

Create `firestore.rules` in project root:
```javascript
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {

    // ── Helper Functions ────────────────────────────────────────────────────

    function isAuthenticated() {
      return request.auth != null;
    }

    function getUserRole() {
      return get(/databases/$(database)/documents/users/$(request.auth.uid)).data.role;
    }

    function isManager() {
      return isAuthenticated() && getUserRole() == 'manager';
    }

    function isAdmin() {
      return isAuthenticated() && getUserRole() == 'admin';
    }

    function isManagerOrAdmin() {
      return isManager() || isAdmin();
    }

    function isFactory() {
      return isAuthenticated() && getUserRole() == 'factory';
    }

    function isOutlet() {
      return isAuthenticated() && getUserRole() == 'outlet';
    }

    function isOwner(userId) {
      return request.auth.uid == userId;
    }

    // ── Users ───────────────────────────────────────────────────────────────
    match /users/{userId} {
      allow read: if isAuthenticated();
      allow create: if isManagerOrAdmin();
      allow update: if isManagerOrAdmin() || isOwner(userId);
      allow delete: if isManager();
    }

    // ── Outlets ─────────────────────────────────────────────────────────────
    match /outlets/{outletId} {
      allow read: if isAuthenticated();
      allow write: if isManagerOrAdmin();
    }

    // ── Product Variants ────────────────────────────────────────────────────
    match /product_variants/{variantId} {
      allow read: if isAuthenticated();
      allow write: if isManagerOrAdmin();
    }

    // ── Inventory Movements ─────────────────────────────────────────────────
    match /inventory_movements/{movementId} {
      allow read: if isAuthenticated();
      // Only system writes (via authenticated users)
      allow create: if isAuthenticated();
      // No updates or deletes — ledger is immutable
      allow update: if false;
      allow delete: if false;
    }

    // ── Raw Material Stock ──────────────────────────────────────────────────
    match /raw_material_stock/{stockId} {
      allow read: if isAuthenticated();
      allow create: if isAuthenticated() && (isFactory() || isManagerOrAdmin());
      allow update: if isManagerOrAdmin();
      allow delete: if isManager();
    }

    // ── Production Batches ──────────────────────────────────────────────────
    match /production_batches/{batchId} {
      allow read: if isAuthenticated();
      allow create: if isAuthenticated() && (isFactory() || isManagerOrAdmin());
      allow update: if isManagerOrAdmin();
      allow delete: if isManager();
    }

    // ── Supplies ────────────────────────────────────────────────────────────
    match /supplies/{supplyId} {
      allow read: if isAuthenticated();
      allow create: if isAuthenticated() && (isFactory() || isManagerOrAdmin());
      // Outlet can update status to confirmed
      allow update: if isAuthenticated();
      allow delete: if isManager();
    }

    // ── Sales ───────────────────────────────────────────────────────────────
    match /sales/{saleId} {
      allow read: if isAuthenticated();
      allow create: if isAuthenticated();
      allow update: if isManagerOrAdmin();
      allow delete: if isManager();
    }

    // ── Customers ───────────────────────────────────────────────────────────
    match /customers/{customerId} {
      allow read: if isAuthenticated();
      allow create: if isAuthenticated();
      allow update: if isAuthenticated();
      allow delete: if isManagerOrAdmin();
    }

    // ── Credit Accounts ─────────────────────────────────────────────────────
    match /credit_accounts/{accountId} {
      allow read: if isAuthenticated();
      allow write: if isAuthenticated();
    }

    // ── Credit Payments ─────────────────────────────────────────────────────
    match /credit_payments/{paymentId} {
      allow read: if isAuthenticated();
      allow create: if isAuthenticated();
      allow update: if isManagerOrAdmin();
      allow delete: if isManager();
    }

    // ── Grants ──────────────────────────────────────────────────────────────
    match /grants/{grantId} {
      allow read: if isAuthenticated();
      allow create: if isAuthenticated();
      allow update: if isManagerOrAdmin();
      allow delete: if isManager();
    }

    // ── Audit Logs ──────────────────────────────────────────────────────────
    match /audit_logs/{logId} {
      allow read: if isManagerOrAdmin();
      allow create: if isAuthenticated();
      // Audit logs are immutable
      allow update: if false;
      allow delete: if false;
    }
  }
}
```

### Deploy Firestore Rules
```bash
firebase login
firebase init firestore
firebase deploy --only firestore:rules
```

---

## Firestore Indexes

Create `firestore.indexes.json`:
```json
{
  "indexes": [
    {
      "collectionGroup": "inventory_movements",
      "queryScope": "COLLECTION",
      "fields": [
        { "fieldPath": "product_variant_id", "order": "ASCENDING" },
        { "fieldPath": "location_type", "order": "ASCENDING" },
        { "fieldPath": "location_id", "order": "ASCENDING" }
      ]
    },
    {
      "collectionGroup": "inventory_movements",
      "queryScope": "COLLECTION",
      "fields": [
        { "fieldPath": "location_type", "order": "ASCENDING" },
        { "fieldPath": "location_id", "order": "ASCENDING" },
        { "fieldPath": "created_at", "order": "DESCENDING" }
      ]
    },
    {
      "collectionGroup": "sales",
      "queryScope": "COLLECTION",
      "fields": [
        { "fieldPath": "location_type", "order": "ASCENDING" },
        { "fieldPath": "location_id", "order": "ASCENDING" },
        { "fieldPath": "created_at", "order": "DESCENDING" }
      ]
    },
    {
      "collectionGroup": "sales",
      "queryScope": "COLLECTION",
      "fields": [
        { "fieldPath": "created_at", "order": "ASCENDING" },
        { "fieldPath": "total_amount", "order": "DESCENDING" }
      ]
    },
    {
      "collectionGroup": "supplies",
      "queryScope": "COLLECTION",
      "fields": [
        { "fieldPath": "outlet_id", "order": "ASCENDING" },
        { "fieldPath": "status", "order": "ASCENDING" },
        { "fieldPath": "created_at", "order": "DESCENDING" }
      ]
    },
    {
      "collectionGroup": "supplies",
      "queryScope": "COLLECTION",
      "fields": [
        { "fieldPath": "status", "order": "ASCENDING" },
        { "fieldPath": "created_at", "order": "DESCENDING" }
      ]
    },
    {
      "collectionGroup": "raw_material_stock",
      "queryScope": "COLLECTION",
      "fields": [
        { "fieldPath": "created_at", "order": "DESCENDING" }
      ]
    },
    {
      "collectionGroup": "production_batches",
      "queryScope": "COLLECTION",
      "fields": [
        { "fieldPath": "created_at", "order": "DESCENDING" }
      ]
    },
    {
      "collectionGroup": "credit_accounts",
      "queryScope": "COLLECTION",
      "fields": [
        { "fieldPath": "customer_id", "order": "ASCENDING" },
        { "fieldPath": "balance", "order": "DESCENDING" }
      ]
    },
    {
      "collectionGroup": "audit_logs",
      "queryScope": "COLLECTION",
      "fields": [
        { "fieldPath": "user_id", "order": "ASCENDING" },
        { "fieldPath": "created_at", "order": "DESCENDING" }
      ]
    }
  ],
  "fieldOverrides": []
}
```

Deploy indexes:
```bash
firebase deploy --only firestore:indexes
```

---

## Database Schema

### Complete SQLite Schema (Visual)
```
users
├── id (PK)
├── first_name, last_name, other_name
├── gender, address, phone (UNIQUE)
├── salary, role, outlet_id (FK → outlets)
├── photo_url, firebase_uid (UNIQUE)
├── is_active, created_at, updated_at
└── last_updated_at, is_synced

outlets
├── id (PK)
├── name, location, manager_id
├── is_active, created_at, updated_at
└── last_updated_at, is_synced

products
├── id (PK)
├── name, unit_type, is_packaged
└── created_at

product_variants
├── id (PK)
├── product_id (FK → products)
├── size_kg, label, current_price
├── created_at, updated_at
└── last_updated_at, is_synced

inventory_movements  ← THE LEDGER (never edited)
├── id (PK)
├── product_variant_id (FK → product_variants)
├── location_type (factory | outlet)
├── location_id (outlet id or NULL for factory)
├── movement_type (production|sale|supply_out|supply_in|grant|adjustment|credit_sale)
├── quantity (+ = IN, - = OUT)
├── reference_id, reference_type (links to sale/supply/batch)
├── notes, created_by (FK → users)
├── created_at
└── last_updated_at, is_synced

raw_material_stock
├── id (PK)
├── supplier_name (optional), vehicle_plate (optional)
├── quantity_kg, notes
├── recorded_by (FK → users), created_at
└── last_updated_at, is_synced

production_batches
├── id (PK)
├── batch_number (UNIQUE)
├── raw_material_used_kg
├── total_flour_kg, total_bran_kg
├── notes, recorded_by (FK → users)
├── created_at
└── last_updated_at, is_synced

production_batch_items
├── id (PK)
├── batch_id (FK → production_batches)
├── product_variant_id (FK → product_variants)
└── quantity

supplies
├── id (PK)
├── outlet_id (FK → outlets)
├── dispatched_by (FK → users)
├── confirmed_by (FK → users, nullable)
├── status (pending|dispatched|confirmed)
├── dispatch_notes, confirm_notes
├── dispatched_at, confirmed_at, created_at
└── last_updated_at, is_synced

supply_items
├── id (PK)
├── supply_id (FK → supplies)
├── product_variant_id (FK → product_variants)
└── quantity

customers
├── id (PK)
├── name, phone, address
├── outlet_id (FK → outlets)
├── created_at
└── last_updated_at, is_synced

sales
├── id (PK)
├── location_type, location_id
├── sale_type (retail|wholesale|credit)
├── customer_id (FK → customers, nullable)
├── total_amount, amount_paid, balance
├── is_credit, served_by (FK → users)
├── created_at
└── last_updated_at, is_synced

sale_items
├── id (PK)
├── sale_id (FK → sales)
├── product_variant_id (FK → product_variants)
├── quantity, unit_price, subtotal

credit_accounts
├── id (PK)
├── customer_id (FK → customers, UNIQUE)
├── total_credit, total_paid, balance
├── last_payment_at, created_at, updated_at
└── last_updated_at, is_synced

credit_payments
├── id (PK)
├── credit_account_id (FK → credit_accounts)
├── sale_id (FK → sales, nullable)
├── amount, notes
├── recorded_by (FK → users), created_at
└── last_updated_at, is_synced

grants
├── id (PK)
├── product_variant_id (FK → product_variants)
├── quantity, recipient, reason
├── location_type, location_id
├── granted_by (FK → users), created_at
└── last_updated_at, is_synced

audit_logs
├── id (PK)
├── user_id (FK → users)
├── action, module, description, metadata
├── created_at
└── last_updated_at, is_synced

notifications_store
├── id (PK)
├── title, body, type
├── reference_id, is_read
└── created_at
```

---

## Role-Based Access

| Feature | Manager | Admin | Factory | Outlet |
|---|:---:|:---:|:---:|:---:|
| View Dashboard | ✅ | ✅ | ✅ | ✅ |
| Record Raw Material | ✅ | ✅ | ✅ | ❌ |
| Record Production | ✅ | ✅ | ✅ | ❌ |
| Factory Sales | ✅ | ✅ | ✅ | ❌ |
| Create Supply | ✅ | ✅ | ✅ | ❌ |
| Confirm Supply | ✅ | ✅ | ❌ | ✅ |
| Outlet Sales | ✅ | ✅ | ❌ | ✅ |
| Credit Sales | ✅ | ✅ | ❌ | ✅ |
| Credit Payments | ✅ | ✅ | ❌ | ✅ |
| Free Grants | ✅ | ✅ | ✅ | ✅ |
| View Stock | ✅ | ✅ | ✅ | ✅ |
| Manage Employees | ✅ | ✅ | ❌ | ❌ |
| Manage Outlets | ✅ | ✅ | ❌ | ❌ |
| Update Prices | ✅ | ✅ | ❌ | ❌ |
| View Reports | ✅ | ✅ | ❌ | ❌ |
| View Audit Logs | ✅ | ✅ | ❌ | ❌ |
| Delete Records | ✅ | ❌ | ❌ | ❌ |

---

## Running the App
```bash
# Check connected devices
flutter devices

# Run in debug mode (Android)
flutter run

# Run on specific device
flutter run -d <device-id>

# Run with verbose logging
flutter run -v

# Hot reload (while app is running)
# Press 'r' in terminal

# Hot restart
# Press 'R' in terminal
```

---

## Build & Release

### Android APK (for testing)
```bash
flutter build apk --release
# Output: build/app/outputs/flutter-apk/app-release.apk
```

### Android App Bundle (for Play Store)
```bash
flutter build appbundle --release
# Output: build/app/outputs/bundle/release/app-release.aab
```

### iOS (Mac only)
```bash
flutter build ios --release
```

### Signing the Android APK

1. Generate keystore:
```bash
keytool -genkey -v -keystore eliezer-release.jks \
  -alias eliezer -keyalg RSA -keysize 2048 -validity 10000
```

2. Create `android/key.properties`:
```properties
storePassword=<your-store-password>
keyPassword=<your-key-password>
keyAlias=eliezer
storeFile=../../eliezer-release.jks
```

3. Update `android/app/build.gradle`:
```gradle
def keystoreProperties = new Properties()
def keystorePropertiesFile = rootProject.file('key.properties')
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(new FileInputStream(keystorePropertiesFile))
}

android {
    signingConfigs {
        release {
            keyAlias keystoreProperties['keyAlias']
            keyPassword keystoreProperties['keyPassword']
            storeFile keystoreProperties['storeFile'] ? file(keystoreProperties['storeFile']) : null
            storePassword keystoreProperties['storePassword']
        }
    }
    buildTypes {
        release {
            signingConfig signingConfigs.release
        }
    }
}
```

---

## First Time Setup (In-App)

After installing the app for the first time:

1. **Firebase must have at least one Manager account** — create it manually in Firebase Authentication console, then add the user document to Firestore `users` collection with `role: "manager"`.

2. Or run this one-time seeder in Firebase Console (Firestore → Rules Playground is NOT for this — use Firebase Admin SDK or manually add):
```json
// Firestore → users → Add document
{
  "id": "FIREBASE_UID_HERE",
  "first_name": "Eliezer",
  "last_name": "Admin",
  "phone": "0700000000",
  "role": "manager",
  "gender": "male",
  "is_active": true,
  "salary": 0,
  "created_at": "2025-01-01T00:00:00.000Z",
  "updated_at": "2025-01-01T00:00:00.000Z",
  "last_updated_at": "2025-01-01T00:00:00.000Z",
  "is_synced": true
}
```

3. Login with that phone number and the password you set in Firebase Auth.

4. Start adding outlets and employees from the Management module.

---

## Troubleshooting

### `google-services.json` not found
```
Place google-services.json in android/app/ directory.
```

### Firestore permission denied
```
Check firestore.rules — ensure the user document exists with correct role field.
```

### SQLite database locked
```dart
// Already handled — DatabaseHelper is a singleton.
// If persists, clear app data on device.
```

### FCM notifications not received on Android
```
1. Ensure POST_NOTIFICATIONS permission granted (Android 13+)
2. Check device is not in battery saver mode
3. Verify google-services.json matches your Firebase project
```

### Sync not working
```
1. Check internet connection
2. Verify Firestore rules allow writes
3. Check Firebase project quota limits
```

### Flutter version conflicts
```bash
flutter upgrade
flutter pub upgrade
flutter clean
flutter pub get
```

### Build errors
```bash
flutter clean
flutter pub get
cd android && ./gradlew clean
cd ..
flutter run
```

---

## Environment Notes

- **Minimum Android SDK:** 21 (Android 5.0)
- **Target Android SDK:** 34 (Android 14)
- **Minimum iOS:** 12.0
- **Flutter:** 3.x stable channel
- **Dart:** 3.x

---

## Security Notes

- Never commit `google-services.json` or `GoogleService-Info.plist` to public repos
- Never commit `key.properties` or `.jks` keystore files
- The SQLite encryption password in `app_constants.dart` should be moved to a secure environment variable in production
- Firestore rules prevent unauthorized writes — always deploy rules before production release

---

## License

Private — Eliezer Maize Millers, Maya, Wakiso, Uganda © 2025
```

---

## 📁 `.gitignore`
```
# Flutter
.dart_tool/
.flutter-plugins
.flutter-plugins-dependencies
.packages
.pub-cache/
.pub/
build/
*.iml

# Android
android/.gradle
android/captures/
android/gradlew
android/gradlew.bat
android/local.properties
android/key.properties
*.jks
*.keystore

# iOS
ios/.symlinks/
ios/Flutter/Flutter.framework
ios/Flutter/Flutter.podspec
ios/Pods/
ios/.generated/
ios/Runner/GeneratedPluginRegistrant.h
ios/Runner/GeneratedPluginRegistrant.m

# Firebase — NEVER commit these
google-services.json
GoogleService-Info.plist
lib/firebase_options.dart

# IDE
.idea/
.vscode/
*.swp

# OS
.DS_Store
Thumbs.db

# Environment
.env
.env.local