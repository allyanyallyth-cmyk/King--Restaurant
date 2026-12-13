# King Restaurant Flutter app

This folder is an additive Flutter client. It does not replace the existing Capacitor app.

## Setup
1. Install Flutter stable and run `flutter create . --platforms=android,ios` from this folder (only if native platform folders are not already generated).
2. In Firebase Console enable Email/Password in Authentication and create a Cloud Firestore database.
3. Register Android and iOS apps in the same Firebase project. Add `google-services.json` under `android/app/` and `GoogleService-Info.plist` to the iOS Runner target.
4. Run `flutter pub get`, then `flutter run`.
5. Publish `firestore.rules` to the Firestore Rules tab.

## Required data
Create `users/{Firebase Auth UID}` with `uid,name,phone,role,restaurantId`. Role must be one of cashier, kitchen, inventory, supervisor, manager.
Each menu document should contain `restaurantId,name,price,active,recipe`; recipe maps inventory document IDs to required quantities, e.g. {`meatId`:1,`breadId`:1,`cheeseId`:1}.
Inventory documents need `restaurantId,itemName,quantity,minQuantity,unit`.

## Security and production notes
- Never let a user choose their own role during sign-up. Provision roles from a trusted Firebase Console/admin process.
- Client-side Firestore transactions keep order creation, recipe stock deductions, and the sales ledger atomic for normal app use. For strong adversarial integrity, Firestore Security Rules alone cannot fully validate arbitrary recipe-driven multi-document deductions; a trusted server/Cloud Function would normally enforce this. This client-only build is therefore a functional starter, not a certified POS security boundary.
- Cashier screens intentionally do not render inventory money totals; kitchen UI only renders order item names and quantities. The rules also deny kitchen access to monetary order fields only if orders are stored without total for kitchen-facing reads; consider splitting kitchen tickets from financial orders for strict field-level confidentiality.
- Queries may require composite indexes; use the Firestore index link shown in runtime errors.
