# King Restaurant — Flutter client

This is an additive Flutter application under `flutter_app/`. The existing Capacitor application, its workflows, and its source files remain separate and unchanged.

## Current functionality

- Firebase Authentication email/password sign-in and role routing from `users/{uid}`.
- Roles: `cashier`, `kitchen`, `inventory`, `supervisor`, `manager`.
- Cashier: menu stream, cart, order creation, recipe-based inventory deduction in a Firestore transaction, recent orders, reason-required cancellation.
- Kitchen: real-time `kitchen_orders` stream and ready action. Kitchen tickets contain item names and quantities only; no price, total, or payment fields.
- Inventory: live stock view, low-stock warnings, and receipt entry for inventory role.
- Attendance: check-in/check-out, duplicate open-check prevention, and delay calculation against 09:00 local device time.
- Cash drawer: immutable shift-open and shift-close audit documents, expected cash = opening amount + recorded sales during the shift, shortage = expected - actual.
- Supervisor/manager: live sales, order, cancellation, cash-drawer, low-stock and attendance/late-worker summaries.

## Firebase setup

1. Enable Email/Password in Firebase Authentication.
2. Create Firestore and register Android and iOS apps in the same Firebase project.
3. Put `google-services.json` in `android/app/` and `GoogleService-Info.plist` in the iOS Runner target after generating native folders.
4. Generate platform folders if missing: `flutter create . --platforms=android,ios --project-name=king_restaurant_app`.
5. Run `flutter pub get`, then `flutter run`.
6. Publish `firestore.rules` in Firebase Console.

The GitHub Actions workflow `.github/workflows/build-flutter-apk.yml` builds a debug APK and runs `flutter analyze` on pushes to this feature branch. The build does not include Firebase project credentials; install the Firebase configuration files before running the app on a device. iOS archive/signing requires macOS and Apple signing credentials.

## Firestore data shape

- `users/{uid}`: `uid,name,phone,role,restaurantId`. Provision roles through a trusted administrator process; never expose role selection in the client.
- `menu/{id}`: `restaurantId,name,price,image,active,recipe`. Recipe is a map of inventory document IDs to required quantities, e.g. `{ "meatId": 1, "breadId": 1, "cheeseId": 1 }`.
- `inventory/{id}`: `restaurantId,itemName,quantity,minQuantity,unit`.
- `orders/{id}`: financial order record.
- `kitchen_orders/{id}`: separate non-financial kitchen ticket.
- `cancelled_orders/{id}`: immutable cancellation reason/audit record.
- `cash_drawer/{id}`: immutable sale ledger, shift opening, and shift closing records.
- `attendance/{id}`: employee check-in/check-out and delay record.
- `inventory_movements/{id}`: immutable stock receipt audit entries.

## Important operational/security limits

- Firestore Security Rules are included, but a client-only app cannot provide the same trust boundary as server-side transaction validation. In particular, a modified client could attempt to falsify order totals or manipulate recipe inputs. A trusted Cloud Function/server is the normal production enforcement point; this project intentionally avoids adding one per the current requirement.
- The 09:00 lateness threshold uses the device's local clock. For payroll-grade attendance, use trusted server time and a restaurant shift calendar.
- The dashboard reports workers who checked in late and attendance records. It does not label someone definitively absent unless expected work schedules/rest days are configured.
- Low-stock condition is quantity less than or equal to minQuantity.
- Firestore may request composite indexes for compound queries; create the indexes indicated by Firebase's error link.
- The cashier sales ledger currently treats every completed order total as a cash sale. Card/network tenders and split payments need explicit payment-method fields before the drawer can calculate cash-only expectations correctly.
- No production APK/IPA or on-device test should be considered complete until Firebase configuration is installed and the app is tested on real Android and iOS devices.
