# 1. Install Firebase CLI (if not done)
npm install -g firebase-tools

# 2. Login
firebase login

# 3. Init Firebase in your project root
firebase init
# Select: Firestore, Functions, Storage
# Use existing project: eliezer-maize-millers
# Firestore rules file: firestore.rules
# Firestore indexes file: firestore.indexes.json
# Functions language: JavaScript

# 4. Install functions dependencies
cd functions
npm install
cd ..

# 5. Deploy Firestore rules
firebase deploy --only firestore:rules

# 6. Deploy Firestore indexes
firebase deploy --only firestore:indexes

# 7. Deploy Storage rules
firebase deploy --only storage

# 8. Deploy Cloud Functions
firebase deploy --only functions

# 9. Deploy everything at once
firebase deploy