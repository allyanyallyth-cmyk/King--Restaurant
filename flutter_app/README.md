# King Restaurant Flutter App

Flutter Android client with shared, real-time Cloud Firestore data. This app is added under `flutter_app/`; the existing Capacitor app and `main` branch remain unchanged.

## Shared phone architecture

All Android phones must install this same Flutter app, sign in to Firebase Authentication accounts provisioned by the restaurant administrator, and have a `users/{uid}` profile containing the same `restaurantId`. Firestore is the shared source of truth:
- Cashier creates an order and a separate kitchen ticket in one Firestore transaction.
- Kitchen phones receive `kitchen_orders` through live Firestore snapshots and can mark tickets ready.
- Cashier phones see ticket status changes immediately.
- Inventory, attendance, cash-drawer and supervisor screens subscribe to Firestore snapshots.
- Every query is scoped by `restaurantId`; Firestore rules enforce role boundaries. Kitchen tickets contain names and quantities only, never prices or totals.

## Firebase project to use

The existing Firebase project previously used by the Capacitor version is **`restaurants-d6b4e`**. Its existing Realtime Database must remain untouched. Enable **Cloud Firestore** in this same Firebase project for the Flutter app; this does not delete or replace Realtime Database. The Flutter app uses Firestore, while the old Capacitor client currently uses Realtime Database. They will not share live records with each other until a separate migration/bridge is implemented.

Firebase Console: https://console.firebase.google.com/project/restaurants-d6b4e

## One-time Android Firebase setup

1. Open the Firebase Console project above.
2. Go to **Build → Firestore Database → Create database** and create the database (choose the production mode; rules are supplied in `firestore.rules`). Select the appropriate region carefully; Firestore's database location cannot be changed after creation.
3. Go to **Build → Authentication → Get started → Sign-in method**, enable **Email/Password**.
4. Go to **Project settings → Your apps → Add app → Android**.
5. Register this exact Android package name: **`com.example.king_restaurant_app`**. Do not use a different spelling or capitalization.
6. Download `google-services.json`.
7. In GitHub, open repository **Settings → Secrets and variables → Actions → New repository secret**. Name it **`GOOGLE_SERVICES_JSON_BASE64`** and set its value to the Base64 encoding of the complete JSON file. On a computer with the file, run:
   ```bash
   base64 -w 0 google-services.json
   ```
   On macOS use `base64 google-services.json | tr -d '\\n'`. Paste the output as the secret value. Never commit the JSON file or paste its contents into chat.
8. Re-run the **Build Flutter Restaurant APK** workflow. When the secret exists, the workflow injects the file only into the temporary build runner and enables the Google Services Gradle plugin. Without this secret, CI can still produce a non-connected debug APK.
9. Publish `firestore.rules` to Firestore → Rules.

## Provisioning users and data

Create each Firebase Authentication user in Authentication → Users, then create a Firestore document at `users/{the exact Auth UID}` with:
```json
{
  "uid": "AUTH_UID",
  "name": "اسم الموظف",
  "phone": "05xxxxxxxx",
  "role": "cashier",
  "restaurantId": "branch1"
}
```
Use one of these exact role values: `cashier`, `kitchen`, `inventory`, `supervisor`, `manager`. Use the same `restaurantId` for every staff member and data record belonging to the same restaurant/branch. A different branch ID isolates its data.

Create menu documents in `menu` with `restaurantId,name,price,image,active,recipe`. The `recipe` map keys must be the document IDs of inventory records, and values are quantities consumed per menu item. Example: `{"meat-stock":1,"bread-stock":1}`.
Create inventory documents in `inventory` with `restaurantId,itemName,quantity,minQuantity,unit`. The app reads these records and applies recipe deductions when the cashier places an order.

## Build and test

```bash
cd flutter_app
flutter pub get
flutter analyze
flutter test
flutter run
```

GitHub Actions builds a debug APK. Firebase config is deliberately stored as a GitHub Actions secret and is not committed to source control.

## Collections

- `users`: Auth UID, name, phone, role, restaurantId.
- `menu`: menu items and recipes (kitchen role cannot read this collection).
- `orders`: financial order records.
- `kitchen_orders`: non-financial kitchen tickets.
- `inventory`, `inventory_movements`: current stock and receiving audit.
- `cancelled_orders`: cancellation reason/audit.
- `cash_drawer`: cash/card ledger, shift opening and closing audit.
- `attendance`: check-in/out.
- `raw_inventory`: daily opening stock, incoming quantities, kitchen withdrawals and current balance.
- `daily_cooking`: approved cooking batches, cooked dish quantities and raw material pending in the kitchen.
- `daily_closing`: prepared, sold, waste, actual remaining and variance per cooked dish.
- `daily_reports`: daily manager submission timestamp and immutable day-lock state.

## Daily reports module

The **تقارير مطعمي Reports** module is available from the report icon in the AppBar of the existing role screens. It preserves the cashier, cash drawer and attendance workflows, while linking the existing inventory and kitchen roles to the new daily raw-stock and cooking screens. Supervisors and managers can access all four tabs: raw inventory, morning cooking, end-of-day closing and the final daily report. The module uses the same `restaurantId` and daily date key across phones. Number fields normalize Arabic and Persian numerals to English digits. Its `raw_inventory` daily ledger is intentionally separate from the existing `inventory` collection used by cashier recipe deductions; automatic cross-ledger reconciliation has not been enabled.

Before using it, publish the updated Firestore rules and composite indexes. From the repository root, run `firebase deploy --only firestore:rules,firestore:indexes --project restaurants-d6b4e` (after installing Firebase CLI and authenticating). The repository now includes `firebase.json` and `firestore.indexes.json` for this deployment. The daily module reads and writes `raw_inventory`, `daily_cooking`, `daily_closing` and `daily_reports`; all are scoped by `restaurantId`. Daily inventory snapshots are stored with the `date` field so a new business day does not mix its opening balance with the previous day's report. The PDF export loads the Noto Naskh Arabic font when creating the document, so first-time PDF export requires an internet connection.


## Staff sign-in and supervisor user management

The login screen provides four selectable sections: supervisor, inventory, kitchen and cashier. Employees sign in with the username and password created by the supervisor. The selected section is checked against the role stored in `users/{uid}`; a mismatch signs the account back out. Existing non-manager Firebase email/password accounts remain supported by entering their email address in the username field.

Only a `supervisor` sees the separate **إدارة المستخدمين** screen. It creates staff accounts, assigns one of the four roles, and can reset an employee password. Passwords are never stored in Firestore. These operations use trusted Firebase Cloud Functions with the Admin SDK; every request verifies the caller's supervisor role and restaurant scope. The Firestore rules also restrict employee data and operational collections by role; the supervisor is the only elevated role.

The supervisor role now has a dedicated navigation drawer covering the supervisor dashboard, cashier, kitchen, daily raw-stock and cooking workflow, daily reports, attendance, cash drawer, and user management. The cash-drawer screen also includes a supervisor-only restaurant-wide ledger view, showing open/closed shifts, sales entries, and cash/card reversals for all cashiers, with the ability to close an employee's open shift and save an audited expected-versus-actual cash result. Supervisor access is also granted in Firestore for the corresponding operational actions (order creation/updates, kitchen tickets, stock receipts, cash-drawer entries, and attendance administration), while non-supervisor employee roles remain restricted to their assigned workflows.

### One-time deployment required for account management

1. Install Firebase CLI and authenticate with an account that can deploy functions to project `restaurants-d6b4e`.
2. Confirm Cloud Functions deployment prerequisites for the Firebase project (the project may need the Blaze billing plan; Firebase will show this during deployment).
3. From repository root run:
   ```bash
   npm --prefix functions install
   firebase deploy --only functions,firestore:rules,firestore:indexes --project restaurants-d6b4e
   ```
4. Rebuild and install the Flutter APK after the workflow completes.

The callable functions are deployed in `us-central1`. Firebase Authentication **Email/Password** must remain enabled. New accounts use an internal Firebase Auth email derived from the unique username; staff enter only their username in the app and do not need a real email address. Usernames are globally unique, 3–24 English letters/numbers/dots/underscores/hyphens. Passwords must be at least 8 characters. Do not store passwords in Firestore.

A supervisor must already have a valid `users/{uid}` profile with role `supervisor` and the correct `restaurantId` before using this screen. Existing accounts with the legacy `manager` role must be migrated to `supervisor` in the trusted Firebase console before using the new four-role login. The Functions source is committed but is not deployed to Firebase by GitHub Actions. Until the one-time deployment above is completed, account creation and password changes will return a service-not-available error; existing Firebase sign-in remains available.

## Important production boundaries

- This client-only architecture cannot authoritatively verify prices, recipe contents or stock changes against a modified client. Firestore transactions prevent ordinary concurrent-update races, but do not replace trusted server validation. Enforcing financial integrity requires Cloud Functions or another trusted server.
- Lateness uses the phone's local clock. Payroll-grade attendance needs trusted time and shift schedules. Absence cannot be calculated accurately until work schedules, rest days and approved leave exist.
- Cash drawer expected cash = opening amount + cash sales + cash reversals; card payments are excluded.
- Cancellation records a financial reversal but does not automatically restore ingredients because food may already have been prepared.
- Composite queries may prompt Firebase to create indexes. Follow the index link shown in the app/log.
- Existing Capacitor phones use Realtime Database and are not automatically synchronized with this Firestore schema.


### Integrated daily stock workflow

The inventory role opens the integrated daily reports screen. Raw stock balances, receipts, kitchen cooking consumption, closing counts, and the daily report are managed in the same dated Firestore workflow. The legacy `inventory` collection remains in place for cashier recipe deductions during migration; it is not automatically reconciled with `raw_inventory`. Do not remove the legacy collection until recipe deduction migration and reconciliation are implemented and verified.
