class AppConstants {
  // App Info
  static const String appName = 'Eliezer Maize Millers';
  static const String appVersion = '1.0.0';
  static const String companyLocation = 'Maya, Wakiso, Uganda';

  // DB
  static const String dbName = 'eliezer_erp.db';
  static const int dbVersion = 6;
  static const String dbPassword = 'E1i3z3r@M@iz3_S3cur3'; // Change in prod

  // Firestore Collections
  static const String usersCollection = 'users';
  static const String outletsCollection = 'outlets';
  static const String productsCollection = 'products';
  static const String movementsCollection = 'inventory_movements';
  static const String salesCollection = 'sales';
  static const String suppliesCollection = 'supplies';
  static const String productionCollection = 'production_batches';
  static const String notificationsCollection = 'notifications';

  // FCM Topics
  static const String topicManager = 'manager';
  static const String topicFactory = 'factory';
  static const String topicAdmin = 'admin';
  static const String fcmTopicPrefix = 'outlet_'; // + outlet_id

  // Roles
  static const String roleManager = 'manager';
  static const String roleAdmin = 'admin';
  static const String roleFactory = 'factory';
  static const String roleOutlet = 'outlet';
  static const String roleOther = 'other';

  // Movement Types
  static const String movementProduction = 'production';
  static const String movementSale = 'sale';
  static const String movementSupplyOut = 'supply_out';
  static const String movementSupplyIn = 'supply_in';
  static const String movementGrant = 'grant';
  static const String movementAdjustment = 'adjustment';
  static const String movementCreditSale = 'credit_sale';

  // Location Types
  static const String locationFactory = 'factory';
  static const String locationOutlet = 'outlet';

  // Sale Types
  static const String saleRetail = 'retail';
  static const String saleWholesale = 'wholesale';
  static const String saleCredit = 'credit';

  // Supply Status
  static const String supplyPending = 'pending';
  static const String supplyDispatched = 'dispatched';
  static const String supplyDelivered = 'delivered';
  static const String supplyConfirmed = 'confirmed';

  // Pagination
  static const int pageSize = 20;

  // Snackbar undo duration
  static const int undoDurationSeconds = 5;

  // Phone validation
  static const String ugPhonePattern = r'^07\d{8}$';
}