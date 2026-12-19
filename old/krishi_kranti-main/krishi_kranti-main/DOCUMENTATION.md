# Krishi Kranti — Technical Documentation

> **Version:** 2.0.1+51 | **SDK:** Flutter ^3.10.7 | **Platform:** Android

---

## Table of Contents

1. [Project Overview](#1-project-overview)
2. [Architecture & Folder Structure](#2-architecture--folder-structure)
3. [Dependencies](#3-dependencies)
4. [Firebase Configuration](#4-firebase-configuration)
5. [Authentication Flow](#5-authentication-flow)
6. [Role-Based Routing](#6-role-based-routing)
7. [Firestore Collections & Schema](#7-firestore-collections--schema)
8. [Core Layer](#8-core-layer)
9. [Models](#9-models)
10. [Services](#10-services)
11. [Screens — Auth](#11-screens--auth)
12. [Screens — Farmer](#12-screens--farmer)
13. [Screens — Doctor](#13-screens--doctor)
14. [Screens — Admin](#14-screens--admin)
15. [Screens — Customer](#15-screens--customer)
16. [Screens — Chat](#16-screens--chat)
17. [Reusable Widgets](#17-reusable-widgets)
18. [Features Module](#18-features-module)
19. [Push Notifications](#19-push-notifications)
20. [In-App Notifications](#20-in-app-notifications)
21. [Performance Patterns](#21-performance-patterns)
22. [CSV Data Import](#22-csv-data-import)
23. [Security Considerations](#23-security-considerations)
24. [Current Release Update](#24-current-release-update-v20151)
25. [File-by-File Function Catalog](#25-file-by-file-function-catalog)

---

## 1. Project Overview

**Krishi Kranti** is a multi-role agricultural services platform connecting **farmers**, **veterinary doctors**, **customers** (marketplace buyers), and **administrators**. The app enables:

- Farmers to book veterinary consultations, upload payment receipts, track prescriptions, and browse the marketplace.
- Doctors to manage assigned cases, chat with farmers, issue prescriptions, and view ads.
- Customers to browse and discover agricultural products.
- Admins to manage users, assign/reassign cases, approve doctors, manage products/ads/news, broadcast notifications, and import data via CSV.

---

## 2. Architecture & Folder Structure

```
lib/
├── main.dart                     # App entry point
├── firebase_options.dart         # Firebase config (auto-generated)
├── core/
│   ├── theme/
│   │   └── app_theme.dart        # Colors, text styles, InputDecoration theme
│   └── utils/
│       ├── sample_data_seeder.dart   # CSV import utility (CsvDataSeeder)
│       └── image_cache_service.dart  # LRU in-memory base64 image cache
├── models/
│   └── appointment.dart          # Appointment data model
├── providers/                    # (Reserved for state management)
├── features/
│   └── marketplace/
│       ├── data/product_data.dart            # Product categories constant
│       └── presentation/product_detail_screen.dart  # Product detail page
├── screens/
│   ├── auth/
│   │   ├── auth_gate.dart        # Root routing widget (role-based)
│   │   ├── login_screen.dart     # Email/phone + password login
│   │   ├── register_screen.dart  # Multi-role registration
│   │   ├── phone_login_screen.dart  # OTP-based phone auth
│   │   ├── otp_screen.dart       # OTP verification
│   │   ├── complete_profile_screen.dart  # Post-OTP profile completion
│   │   └── pending_doctor_screen.dart    # Waiting for admin approval
│   ├── farmer/
│   │   ├── farmer_home_screen.dart       # 5-tab farmer shell
│   │   ├── farmer_home_tab.dart          # Dashboard (ads, doctors, status)
│   │   ├── doctors_list_tab.dart         # Browse & book doctors
│   │   ├── farmer_appointments_tab.dart  # Appointment list & management
│   │   ├── farmer_profile_tab.dart       # View/edit profile
│   │   └── book_appointment_screen.dart  # Booking form with OCR receipt
│   ├── doctor/
│   │   ├── doctor_home_screen.dart       # 4-tab doctor shell
│   │   ├── doctor_case_detail_screen.dart  # Case detail + prescription
│   │   └── doctor_profile_tab.dart       # Doctor profile editor
│   ├── admin/
│   │   ├── admin_home_screen.dart        # 6-tab admin shell
│   │   ├── admin_products_tab.dart       # Product CRUD
│   │   ├── admin_ads_tab.dart            # Ad CRUD
│   │   └── admin_news_tab.dart           # News/video post CRUD
│   ├── customer/
│   │   ├── customer_home_screen.dart     # 3-tab customer shell
│   │   └── customer_doctors_screen.dart  # Browse doctors by category
│   └── chat/
│       └── chat_screen.dart              # Real-time messaging
├── services/
│   ├── auth_service.dart                 # Firebase Auth wrapper
│   ├── onesignal_service.dart            # Push notification service
│   ├── in_app_notification_service.dart  # Real-time in-app banners
│   ├── firestore_cache_service.dart      # TTL document cache
│   └── force_update_gate.dart            # Startup force-update enforcement
└── widgets/
    ├── dashboard_widgets.dart            # Animated stat cards, banners
    ├── dashboard_charts.dart             # fl_chart donut + bar charts
    ├── empty_state.dart                  # Empty state placeholder
    ├── marketplace_bridge_panel.dart     # Social media links panel
    ├── voice_player_widget.dart          # Base64 audio player
    ├── premium_glass_widgets.dart        # Glassmorphism UI components
    └── news_videos_tab.dart              # News & videos feed widget
```

---

## 3. Dependencies

| Package | Purpose |
|---------|---------|
| `firebase_core` | Firebase initialization |
| `firebase_auth` | Email/password & phone authentication |
| `cloud_firestore` | Real-time database (all app data) |
| `firebase_storage` | (Available but images use base64 in Firestore) |
| `image_picker` | Camera/gallery image selection |
| `flutter_sound` | Audio recording & playback |
| `audioplayers` | Secondary audio playback |
| `path_provider` | Temp file storage for audio |
| `permission_handler` | Microphone, camera permissions |
| `onesignal_flutter` | Push notifications |
| `http` | HTTP requests (OneSignal REST API) |
| `url_launcher` | Opening URLs, phone dialer, WhatsApp |
| `google_mlkit_text_recognition` | OCR for payment receipt validation |
| `google_fonts` | Typography (Poppins) |
| `fl_chart` | Pie charts and bar charts |
| `file_picker` | CSV file selection for data import |
| `csv` | CSV parsing |

---

## 4. Firebase Configuration

### `main.dart`

```
main() →
  WidgetsFlutterBinding.ensureInitialized()
  Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform)
  FirebaseFirestore.instance.settings = Settings(persistenceEnabled: true, cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED)
  OneSignalService().initialize()
  runApp(KrishiKrantiApp())
```

**`KrishiKrantiApp`** — `MaterialApp` with:
- `navigatorKey` — Global key for navigation from services
- Theme from `AppTheme.lightTheme`
- Home: `AuthGate()`

### `firebase_options.dart`
Auto-generated platform options for Android. Contains API keys, project ID, messaging sender ID, app ID, and storage bucket.

---

## 5. Authentication Flow

### Path A: Email / Phone + Password

1. **`LoginScreen`** — User enters phone number or email + password
2. `AuthService.login(identifier, password)`:
   - If identifier has no `@`, queries Firestore `users` where `phone == identifier` to resolve email
   - Calls `FirebaseAuth.signInWithEmailAndPassword()`
3. **`AuthGate`** `StreamBuilder<User?>` detects auth state change → routes by role

### Path B: Phone OTP

1. **`PhoneLoginScreen`** — User enters phone number
2. `FirebaseAuth.verifyPhoneNumber()` → sends SMS OTP
3. **`OTPScreen`** — User enters 6-digit code
4. `signInWithCredential(PhoneAuthProvider.credential(...))`
5. Checks if `users/{uid}` document exists:
   - **Exists:** `AuthGate` routes to role-based home
   - **Doesn't exist:** Navigates to `CompleteProfileScreen`

### Path C: Registration

1. **`RegisterScreen`** — Name, email, phone, password, role selection
   - Doctor role requires invitation code (checked against `doctor_invitations`)
2. `AuthService.register()`:
   - `createUserWithEmailAndPassword()`
   - Writes `users/{uid}` document with role, name, email, phone, etc.
   - Doctors: `isApproved: false`; Others: immediate access
3. Navigates back to `LoginScreen`

### Password Reset

- `LoginScreen._showForgotPasswordDialog()` → resolves phone to email → `sendPasswordResetEmail()`

### Logout

- `AuthService.logout()`:
  - Clears OneSignal external user ID
  - Calls `FirebaseAuth.signOut()`
  - Navigates to `AuthGate` via `navigatorKey` (pushAndRemoveUntil)

---

## 6. Role-Based Routing

**`AuthGate`** (StatelessWidget) is the root widget controlling access.

### Logic Flow

```
StreamBuilder<User?>(stream: authStateChanges())
  ├── null → LoginScreen
  └── User exists →
       ├── Check _UserCache (in-memory role cache)
       │   ├── cached → _buildHome(role, data)
       │   └── not cached →
       │       StreamBuilder<DocumentSnapshot>(stream: users/{uid})
       │           ├── isBanned == true → _BannedScreen
       │           └── Cache role → _buildHome(role, data)
       └── Loading → _SplashScreen (logo + spinner)
```

### Role → Screen Mapping

| Role | `isApproved` | Screen |
|------|-------------|--------|
| `farmer` | — | `FarmerHomeScreen` |
| `doctor` | `true` | `DoctorHomeScreen` |
| `doctor` | `false` | `PendingDoctorScreen` |
| `admin` | — | `AdminHomeScreen` |
| `buyer` / `customer` / default | — | `CustomerHomeScreen` |

### `_UserCache`

Singleton in-memory cache storing: `role`, `isApproved`, `isBanned`, and full `data` map. Persists until app process dies. Prevents repeated Firestore reads on hot restarts.

---

## 7. Firestore Collections & Schema

### `users`
| Field | Type | Description |
|-------|------|-------------|
| `uid` | String | Firebase Auth UID (document ID) |
| `name` | String | Full name |
| `email` | String | Email address |
| `phone` | String | Phone number |
| `address` | String | Location/address |
| `role` | String | `farmer`, `doctor`, `admin`, `buyer`, `customer` |
| `isApproved` | bool | Doctor approval status |
| `isBanned` | bool | Account ban status |
| `isOnline` | bool | Online status |
| `expertise` | String | Doctor's area of expertise |
| `experience` | String | Years of experience |
| `categories` | List<String> | Doctor's specialization categories |
| `subSpecializations` | List<String> | Doctor's sub-specializations |
| `photoBase64` | String | Profile photo (base64 encoded) |
| `createdAt` | Timestamp | Account creation time |

### `appointments`
| Field | Type | Description |
|-------|------|-------------|
| `farmerId` | String | Booking farmer's UID |
| `farmerName` | String | Farmer's name |
| `farmerPhone` | String | Farmer's phone |
| `address` | String | Farm location |
| `doctorId` | String? | Assigned doctor's UID |
| `doctorName` | String? | Assigned doctor's name |
| `doctorPhone` | String? | Doctor's phone |
| `problem` | String | Problem description |
| `problemVoiceBase64` | String? | Voice recording (base64 AAC) |
| `images` | List<String> | Problem images (base64 encoded) |
| `preferredDate` | String | Preferred appointment date |
| `status` | String | `pending`, `approved`, `in_progress`, `completed`, `cancelled` |
| `paymentStatus` | String | `pending`, `verified`, `rejected` |
| `receiptBase64` | String? | Payment receipt image (base64) |
| `receiptUploadedAt` | Timestamp? | Receipt upload time |
| `prescriptionBase64` | String? | Prescription image (base64) |
| `prescriptionText` | String? | Text prescription |
| `prescribedAt` | Timestamp? | Prescription issued time |
| `createdAt` | Timestamp | Booking creation time |
| `rescheduledAt` | Timestamp? | Last reschedule time |
| `rescheduledByFarmer` | bool? | Whether farmer requested reschedule |

### `appointments/{id}/messages` (subcollection)
| Field | Type | Description |
|-------|------|-------------|
| `text` | String | Message content |
| `senderId` | String | Sender's UID |
| `senderName` | String | Sender's display name |
| `timestamp` | Timestamp | Send time |
| `read` | bool | Message read status |

### `products`
| Field | Type | Description |
|-------|------|-------------|
| `name` | String | Product name |
| `category` | String | Category (Vegetables, Fruits, etc.) |
| `price` | double | Price in NPR |
| `unit` | String | Unit (kg, litre, piece, etc.) |
| `description` | String | Product description |
| `available` | bool | Availability status |
| `imageBase64` | String? | Product image (base64) |
| `createdAt` | Timestamp | Creation time |

### `ads`
| Field | Type | Description |
|-------|------|-------------|
| `title` | String | Ad title |
| `description` | String | Ad body text |
| `link` | String | External URL |
| `imageBase64` | String? | Ad banner image (base64) |
| `targetAudience` | String | `all`, `farmer`, or `doctor` |
| `active` | bool | Active/paused status |
| `createdAt` | Timestamp | Creation time |

### `news_videos`
| Field | Type | Description |
|-------|------|-------------|
| `title` | String | Post title |
| `description` | String | Post description |
| `link` | String | External URL (Facebook/TikTok post) |
| `platform` | String | `facebook`, `tiktok`, or `other` |
| `imageBase64` | String? | Cover image (base64) |
| `createdAt` | Timestamp | Creation time |

### `doctor_invitations`
| Field | Type | Description |
|-------|------|-------------|
| `email` | String | Invited doctor's email |
| `isUsed` | bool | Whether invitation has been consumed |
| `registeredUid` | String? | UID of doctor who used it |

---

## 8. Core Layer

### `app_theme.dart` — `AppTheme`

| Constant | Value | Usage |
|----------|-------|-------|
| `primary` | `Color(0xFF5B2C8D)` | Purple — primary brand color |
| `accent` | `Color(0xFF22C55E)` | Green — success/accent |
| `textDark` | `Color(0xFF1E293B)` | Primary text |
| `textMuted` | `Color(0xFF94A3B8)` | Secondary/muted text |
| `cardBg` | `Color(0xFFF8FAFC)` | Card backgrounds |
| `lightTheme` | `ThemeData` | Complete Material theme using Poppins font |

`lightTheme` configures:
- `ColorScheme.fromSeed(seedColor: primary)`
- Google Fonts Poppins for all text
- Rounded `InputDecorationTheme` (radius 14, filled, grey background)
- Rounded `ElevatedButtonThemeData` (radius 12, primary background)
- Rounded `CardTheme` (radius 16, elevation 0.5)

### `image_cache_service.dart` — `ImageCacheService`

Singleton LRU cache for decoded base64 images.

| Method | Description |
|--------|-------------|
| `getImage(base64String)` | Returns cached `Image` widget or decodes + caches (max 150 items) |

Uses `LinkedHashMap` with access-order for LRU eviction. Avoids repeated `base64Decode` on scroll.

### `sample_data_seeder.dart` — `CsvDataSeeder`

| Method | Description |
|--------|-------------|
| `pickAndSeed(collection)` | Opens file picker for CSV, parses headers, maps rows to Firestore docs, bulk-inserts. Returns row count or -1 if cancelled. |

Type inference:
- `price` field → `double`
- `available` / `active` fields → `bool`
- All others → `String`
- Auto-adds `createdAt: FieldValue.serverTimestamp()` to each document

---

## 9. Models

### `appointment.dart` — `Appointment`

Data class with factory constructor `Appointment.fromDoc(DocumentSnapshot)`.

| Field | Type |
|-------|------|
| `id` | String |
| `farmerId` | String |
| `farmerName` | String |
| `doctorId` | String? |
| `doctorName` | String? |
| `problem` | String |
| `status` | String |
| `paymentStatus` | String |
| `preferredDate` | String |
| `createdAt` | DateTime? |

---

## 10. Services

### `auth_service.dart` — `AuthService`

| Method | Description |
|--------|-------------|
| `login(identifier, password)` | Resolves phone → email via Firestore, then `signInWithEmailAndPassword()` |
| `register({name, email, phone, password, role, invitationCode?})` | Creates auth user + `users` doc. Marks doctor invitation as used if applicable. |
| `logout()` | Clears OneSignal ID → `signOut()` → navigates to `AuthGate` |

Uses `navigatorKey` (global `GlobalKey<NavigatorState>`) for post-logout navigation.

### `onesignal_service.dart` — `OneSignalService`

Singleton managing push notifications via OneSignal REST API.

| Method | Description |
|--------|-------------|
| `initialize()` | Inits OneSignal SDK with app ID, requests permission |
| `setExternalUserId(uid)` | Links device to Firebase UID |
| `clearExternalUserId()` | Unlinks on logout |
| `sendToUser(uid, title, body)` | Push to specific user via `include_external_user_ids` |
| `sendToDoctors(title, body)` | Queries Firestore for doctor UIDs → push to all |
| `sendToAdmins(title, body)` | Queries Firestore for admin UIDs → push to all |
| `sendToAll(title, body)` | Push to "Subscribed Users" segment |

### `in_app_notification_service.dart` — `InAppNotificationService`

Singleton that creates real-time Firestore listeners and shows overlay banners.

| Method | Description |
|--------|-------------|
| `start(uid, role)` | Sets up role-appropriate Firestore watchers |
| `stop()` | Cancels all subscriptions |

**Role-based watchers:**

| Role | Watches | Triggers On |
|------|---------|-------------|
| Farmer | `appointments` where `farmerId == uid` | Status change, payment verification, prescription upload |
| Doctor | `users/{uid}` + `appointments` where `doctorId == uid` | Approval status, new case assignment, receipt upload |
| Admin | `appointments` where `status == pending` + `users` where `role == doctor & !isApproved` | New unassigned appointment, new doctor registration |

Uses `_lastKnownValues` map to detect actual field changes vs. initial load.

### `firestore_cache_service.dart` — `FirestoreCacheService`

Singleton TTL cache (default 60 seconds) for Firestore document reads.

| Method | Description |
|--------|-------------|
| `getDoc(collection, docId)` | Returns cached doc or fetches from Firestore |
| `invalidate(collection, docId)` | Removes specific cache entry |
| `clearAll()` | Clears entire cache |

### `force_update_gate.dart` — `ForceUpdateGate`

Startup guard widget that blocks outdated app builds based on Firestore config.

| Method | Description |
|--------|-------------|
| `initState()` | Starts startup version check |
| `_checkForceUpdate()` | Reads local build number and Firestore `app_config/force_update` policy |
| `_openStore()` | Opens Play Store/App Store URL from config |
| `build(context)` | Shows loading, normal child flow, or blocking update screen |

---

## 11. Screens — Auth

### `auth_gate.dart` — `AuthGate`

Root routing widget. See [Section 6](#6-role-based-routing) for full details.

### `login_screen.dart` — `LoginScreen`

| Element | Description |
|---------|-------------|
| Form fields | Phone/email identifier, password (with toggle visibility) |
| `_login()` | Validates form → `AuthService.login()` → navigates to `AuthGate` |
| `_showForgotPasswordDialog()` | Resolves phone → email → `sendPasswordResetEmail()` |
| Navigation | "Create Account" → `RegisterScreen`, "Login with OTP" → `PhoneLoginScreen` |

### `register_screen.dart` — `RegisterScreen`

| Element | Description |
|---------|-------------|
| Form fields | Name, email, phone, address, password, role dropdown |
| Role dropdown | Farmer, Doctor (requires invitation code), Buyer |
| `_register()` | Validates → `AuthService.register()` → navigates back to `LoginScreen` |
| Doctor invitation | Checks `doctor_invitations` collection for valid, unused code |

### `phone_login_screen.dart` — `PhoneLoginScreen`

| Element | Description |
|---------|-------------|
| Form field | Phone number with +977 prefix |
| `_sendOtp()` | `FirebaseAuth.verifyPhoneNumber()` → on code sent: navigates to `OTPScreen` |
| Callbacks | `verificationCompleted` (auto-verify), `verificationFailed` (error snackbar), `codeSent` (navigate) |

### `otp_screen.dart` — `OTPScreen`

| Element | Description |
|---------|-------------|
| Input | 6-digit OTP entry fields |
| `_verifyOtp()` | Creates `PhoneAuthCredential` → `signInWithCredential()` |
| Post-verify | Checks `users/{uid}` existence → existing: `AuthGate`, new: `CompleteProfileScreen` |
| Resend timer | 60-second countdown for OTP resend |

### `complete_profile_screen.dart` — `CompleteProfileScreen`

| Element | Description |
|---------|-------------|
| Form fields | Name, email, address, role selector |
| `_saveProfile()` | Writes `users/{uid}` document → navigates to `AuthGate` |
| Context | Shown after first OTP login when no user document exists |

### `pending_doctor_screen.dart` — `PendingDoctorScreen`

| Element | Description |
|---------|-------------|
| Display | "Awaiting Approval" message, animated hourglass |
| StreamBuilder | Watches `users/{uid}` for `isApproved` change |
| Auto-redirect | When `isApproved == true`, navigates to `AuthGate` |
| Logout button | Available while waiting |

---

## 12. Screens — Farmer

### `farmer_home_screen.dart` — `FarmerHomeScreen`

5-tab bottom navigation shell.

| Index | Tab | Widget |
|-------|-----|--------|
| 0 | Home | `FarmerHomeTab` |
| 1 | Doctors | `DoctorsListTab` |
| 2 | Appointments | `FarmerAppointmentsTab` |
| 3 | News | `NewsVideosTab` |
| 4 | Profile | `FarmerProfileTab` |

Starts `InAppNotificationService` on init. Stops on dispose.

### `farmer_home_tab.dart` — `FarmerHomeTab`

| Section | Description |
|---------|-------------|
| Greeting banner | "Hello, {name}" with current date |
| Quick stats | Active appointments count, upcoming appointments |
| Active ads carousel | StreamBuilder on `ads` where `active && targetAudience in [all, farmer]` |
| Recent doctors | Top approved doctors from `users` collection |
| Marketplace bridge | `MarketplaceBridgePanel` with social links |

### `doctors_list_tab.dart` — `DoctorsListTab`

| Element | Description |
|---------|-------------|
| StreamBuilder | `users` where `role == doctor & isApproved == true` |
| Doctor cards | Photo, name, expertise, experience, category chips |
| Category filter | Horizontal chip strip to filter by category |
| "Book Appointment" | Navigates to `BookAppointmentScreen(doctorId, doctorName)` |

### `book_appointment_screen.dart` — `BookAppointmentScreen`

| Element | Description |
|---------|-------------|
| Constructor | `{doctorId, doctorName}` — pre-selects doctor. If null, shows doctor picker. |
| Form fields | Problem description, preferred date, address |
| Voice recording | `FlutterSoundRecorder` with microphone permission → base64 AAC |
| Image upload | Up to 3 images via `ImagePicker` → base64 encoded |
| Payment QR | Shows QR code with payment instructions |
| Receipt upload | `ImagePicker` → base64 → OCR validation via `google_mlkit_text_recognition` |
| `_submitBooking()` | Writes `appointments` doc → notifies admins + selected doctor via push |

### `farmer_appointments_tab.dart` — `FarmerAppointmentsTab`

| Element | Description |
|---------|-------------|
| StreamBuilder | `appointments` where `farmerId == uid`, ordered by `createdAt` desc |
| Tabs | All, Pending, Active, Completed |
| `OptimizedAppointmentCard` | `RepaintBoundary`-wrapped card with status badge, doctor info, actions |
| Actions per status | Upload receipt (pending payment), Chat (approved/in_progress), Cancel (pending), View prescription (completed) |
| `_cancelAppointment()` | Updates status to `cancelled`, notifies doctor/admin |
| Chat | Opens `ChatScreen(appointmentId, doctorName, doctorPhone, 'doctor')` |

### `farmer_profile_tab.dart` — `FarmerProfileTab`

| Element | Description |
|---------|-------------|
| StreamBuilder | `users/{uid}` real-time |
| Display | Avatar (from base64 or initial), name, email, phone, address, role badge |
| Edit mode | Toggle to edit name, phone, address, photo |
| Photo | `ImagePicker` → base64 → saved to `users/{uid}.photoBase64` |
| Logout | Calls `AuthService.logout()` |

---

## 13. Screens — Doctor

### `doctor_home_screen.dart` — `DoctorHomeScreen`

4-tab bottom navigation shell.

| Index | Tab | Widget |
|-------|-----|--------|
| 0 | Dashboard | Inline — stats + case list |
| 1 | My Cases | Inline — filtered appointments |
| 2 | News | `NewsVideosTab` |
| 3 | Profile | `DoctorProfileTab` |

**Dashboard tab:**
- Quick stats: Total cases, pending, in-progress, completed
- Active ads carousel for doctors (`targetAudience in [all, doctor]`)
- Recent assigned cases with quick-action buttons

**My Cases tab:**
- StreamBuilder on `appointments` where `doctorId == uid`
- Filter chips: All, Pending, In Progress, Completed
- Each card shows farmer info, problem summary, status badge
- Tap → `DoctorCaseDetailScreen`

### `doctor_case_detail_screen.dart` — `DoctorCaseDetailScreen`

| Element | Description |
|---------|-------------|
| Constructor | `{appointmentId}` |
| StreamBuilder | `appointments/{appointmentId}` real-time |
| Sections | Farmer info, problem details, voice player, image viewer, receipt viewer, prescription section |
| Voice playback | `VoicePlayerWidget(base64)` for farmer's voice recording |
| Status actions | Approve (pending→approved), Start (approved→in_progress), Complete (in_progress→completed) |
| Payment actions | Verify/reject receipt, view receipt image |
| Prescription | Write text prescription, upload prescription image, or both |
| Chat | Opens `ChatScreen` with farmer details |
| Push notifications | Notifies farmer on each status change, payment action, and prescription |

### `doctor_profile_tab.dart` — `DoctorProfileTab`

Same pattern as `FarmerProfileTab` with additional fields:
- Expertise, experience, category chips, sub-specialization display
- Online status toggle (`isOnline` field)

---

## 14. Screens — Admin

### `admin_home_screen.dart` — `AdminHomeScreen`

6-tab admin panel with `TabController`.

| Index | Tab | Content |
|-------|-----|---------|
| 0 | Overview | `_overviewTab()` — inline |
| 1 | Doctors | `_doctorsTab()` — inline |
| 2 | Assign | `_appointmentsTab()` — inline |
| 3 | Products | `AdminProductsTab` |
| 4 | Ads | `AdminAdsTab` |
| 5 | News | `AdminNewsTab` |

**FAB (Floating Action Button)** is context-aware:
| Tab Index | FAB Label | Action |
|-----------|-----------|--------|
| 3 | "Add Product" | Opens `ProductFormSheet` |
| 4 | "Create Ad" | Opens `AdFormSheet` |
| 5 | "Add Post" | Opens `NewsFormSheet` |

#### Overview Tab (`_overviewTab`)

| Section | Description |
|---------|-------------|
| `AppointmentsDonutChart` | PieChart: completed, in_progress, pending, unassigned counts |
| `UserDemographicsBarChart` | BarChart: farmer vs doctor user counts |
| `GlowingAlertBanner` | Shows when unassigned appointments exist |
| Manage Users | Opens `_manageUsersSheet()` — list all users with ban/unban toggle |
| Broadcast | `_sendBroadcast()` — title + body → `OneSignalService.sendToAll()` |
| CSV Import | Two buttons: "Import Products CSV" + "Import Ads CSV" → `CsvDataSeeder.pickAndSeed()` |
| Create Doctor | `_createDoctorAccount()` — uses **secondary Firebase app** to create auth user without logging out admin |

#### Doctors Tab (`_doctorsTab`)

| Section | Description |
|---------|-------------|
| Pending doctors | Cards with "Approve" / "Reject" buttons |
| Active doctors | Cards with category chips, case count, edit profile button |
| `_approveDoctor(uid, name)` | Sets `isApproved: true` → notifies doctor |
| `_rejectDoctor(uid, name)` | Sets `role: buyer, isApproved: false` → notifies |
| `_editDoctorProfile(uid, data)` | Bottom sheet: name, expertise, experience, photo, categories, sub-specs |

#### Assign Tab (`_appointmentsTab`)

| Section | Description |
|---------|-------------|
| Unassigned cases | Cards with "Manual Assign" + "Auto Assign" buttons |
| Assigned cases | Cards with "Reassign" + "Drop" buttons |
| `_showManualAssignDialog(apptId, farmerName)` | Bottom sheet listing doctors with active case count. Scrollable via `Flexible` + `ListView`. |
| `_autoAssign(apptId, farmerName)` | Queries approved doctors → picks one with least active cases → assigns |
| `_assignToDoctor({...})` | Updates appointment doc → notifies farmer + doctor |
| `_dropAppointment(apptId)` | Deletes appointment document |

#### Key Admin Methods

| Method | Description |
|--------|-------------|
| `_createDoctorAccount()` | Creates secondary Firebase app instance → `createUserWithEmailAndPassword()` → writes `users` doc (role: doctor, isApproved: true) → deletes secondary app. Prevents admin logout. |
| `_sendBroadcast()` | Dialog with title + body fields → `OneSignalService().sendToAll()` |
| `_manageUsersSheet()` | StreamBuilder on all `users` → list tiles with ban/unban switch |
| `_importCsv(collection)` | Confirmation dialog showing expected CSV columns → `CsvDataSeeder.pickAndSeed()` |

### `admin_products_tab.dart` — `AdminProductsTab`

| Element | Description |
|---------|-------------|
| Category filter | Horizontal chip strip (8 categories + "All") |
| StreamBuilder | `products` collection, optional `where category ==` filter |
| Product card | Image, name, category badge, price, availability, edit/toggle/delete |
| `_toggleAvailability(docId, bool)` | Toggles `available` field |
| `_deleteProduct(docId, name)` | Confirmation → deletes document |
| `ProductFormSheet` | Modal form: name, category dropdown, price, unit dropdown, description, image upload |

**Constants:**
- `kProductCategories` = Vegetables, Fruits, Grains & Rice, Dairy & Eggs, Spices, Pulses, Herbs, Other
- `kUnits` = kg, g, litre, piece, dozen, bundle, quintal

### `admin_ads_tab.dart` — `AdminAdsTab`

| Element | Description |
|---------|-------------|
| Stats header | Total / Live / Paused counts, audience breakdown bar |
| Filter chips | All, Active, Inactive, Farmers, Doctors |
| `_applyFilter(docs)` | Filters by targetAudience or active status |
| `_AdListCard` | Ad card with image, title, audience badge, toggle active, edit, delete |
| `AdFormSheet` | Modal form: title, description, link, target audience selector (Everyone/Farmers/Doctors), image upload |

### `admin_news_tab.dart` — `AdminNewsTab`

| Element | Description |
|---------|-------------|
| StreamBuilder | `news_videos` ordered by `createdAt` desc |
| `_AdminNewsCard` | Card with platform badge (Facebook blue/TikTok black), thumbnail, title, link, timestamp, edit/delete |
| `static showCreateForm(context)` | Opens `NewsFormSheet` for creating |
| `static _confirmDelete(context, docId, title)` | Delete confirmation dialog |
| `NewsFormSheet` | Modal form: platform selector (Facebook/TikTok/Other chips), title, description, post link, cover image |

---

## 15. Screens — Customer

### `customer_home_screen.dart` — `CustomerHomeScreen`

3-tab bottom navigation shell.

| Index | Tab | Widget |
|-------|-----|--------|
| 0 | Home | `CustomerDashboardWidget` |
| 1 | Marketplace | `_CustomerMarketplace` |
| 2 | Profile | `_CustomerProfile` |

**Constructor:** `{showPendingBanner, initialIndex}` — optional pending banner and start tab.

**Dashboard:** Greeting banner, category grid (`kProductCategories`), recent products (limit 6).

**Marketplace:** Search bar + category chips + product grid from `products` collection. Tap → `ProductDetailScreen`.

**Profile:** Same view/edit pattern as farmer profile.

### `customer_doctors_screen.dart` — `CustomerDoctorsScreen`

| Element | Description |
|---------|-------------|
| Constructor | `{category}` |
| SliverAppBar | Category emoji + Nepali label + sub-spec chips |
| StreamBuilder | `users` where `role == doctor & isApproved & categories arrayContains category` |
| Doctor cards | Photo, name, expertise → "Book Appointment" → `BookAppointmentScreen` |

---

## 16. Screens — Chat

### `chat_screen.dart` — `ChatScreen`

| Element | Description |
|---------|-------------|
| Constructor | `{appointmentId, otherPersonName, otherPersonPhone, otherPersonRole}` |
| StreamBuilder | `appointments/{appointmentId}/messages` ordered by `timestamp` asc |
| Message bubble | Sender-aligned (right = me, left = other), name label, time |
| `_sendMessage()` | Adds doc: `{text, senderId, senderName, timestamp, read: false}` |
| `_getCurrentUserName()` | Reads `users/{uid}.name` |
| AppBar actions | Phone call (`tel:{phone}`) + WhatsApp (`wa.me/{phone}?text=...`) via `url_launcher` |
| Auto-scroll | `ScrollController` jumps to bottom on new messages |

---

## 17. Reusable Widgets

### `dashboard_widgets.dart`

| Widget | Type | Description |
|--------|------|-------------|
| `DashboardHeroBanner` | StatefulWidget | Animated gradient banner (primary → accent) with pulsing animation, title + subtitle |
| `AnimatedStatCard` | StatefulWidget | Tap-to-pulse stat card showing icon, label, count with animated counter |
| `MainStatCard` | StatelessWidget | Large stat card variant with animated counter and color theming |
| `GlowingAlertBanner` | StatefulWidget | Pulsating glow alert with icon, title, subtitle, and action button |

### `dashboard_charts.dart`

| Widget | Type | Description |
|--------|------|-------------|
| `AppointmentsDonutChart` | StatefulWidget | `fl_chart` PieChart showing appointment status distribution (completed/in_progress/pending/unassigned) |
| `UserDemographicsBarChart` | StatefulWidget | `fl_chart` BarChart comparing farmer vs doctor user counts |

### `empty_state.dart`

| Widget | Type | Description |
|--------|------|-------------|
| `EmptyStateWidget` | StatelessWidget | Centered icon + title + optional subtitle for empty list states |

### `marketplace_bridge_panel.dart`

| Widget | Type | Description |
|--------|------|-------------|
| `MarketplaceBridgePanel` | StatelessWidget | Gradient card with social media links (Website, Facebook, TikTok, YouTube) + optional "Open Customer Marketplace" button. Opens links via `url_launcher`. |

Social media URLs:
- Facebook: `https://www.facebook.com/agrovetkranti`
- TikTok: `https://www.tiktok.com/@krishi.kranti_dr.bhat`

### `voice_player_widget.dart`

| Widget | Type | Description |
|--------|------|-------------|
| `VoicePlayerWidget` | StatefulWidget | Standalone base64 AAC audio player. Decodes base64 → temp file → `FlutterSoundPlayer` play/stop toggle. Shows play/stop icon button. |

### `premium_glass_widgets.dart`

| Widget | Type | Description |
|--------|------|-------------|
| `AnimatedAmbientBackground` | StatefulWidget | Aurora-style animated background with floating gradient blobs + `BackdropFilter` blur |
| `GlassCard` | StatelessWidget | Frosted glass translucent card wrapper with optional blur |
| `NeonStatCard` | StatefulWidget | Tap-to-pulse glass stat card with neon glow effect |
| `GlassDonutChart` | StatefulWidget | fl_chart donut chart inside glass card with legend labels |
| `SectionHeader` | StatelessWidget | Reusable styled section header text |
| `StatusBadge` | StatelessWidget | Colored status badge chip (pill shape) |

### `news_videos_tab.dart` — `NewsVideosTab`

| Widget | Type | Description |
|--------|------|-------------|
| `NewsVideosTab` | StatelessWidget | Firestore-powered news feed. StreamBuilder on `news_videos` collection (limit 20, ordered by createdAt desc). Shows cards with thumbnail, platform badge, title, description, relative timestamp. Tap opens link via `url_launcher`. |

---

## 18. Features Module

### `features/marketplace/data/product_data.dart`

Contains `kProductCategories` constant — a list of 8 product category maps, each with `name`, `icon` (emoji), and `nepaliName`:

| Category | Icon | Nepali |
|----------|------|--------|
| Vegetables | 🥬 | तरकारी |
| Fruits | 🍎 | फलफूल |
| Grains & Rice | 🌾 | अन्न तथा चामल |
| Dairy & Eggs | 🥛 | दूध/दुग्ध |
| Spices | 🌶️ | मसला |
| Pulses | 🫘 | दाल |
| Herbs | 🌿 | जडीबुटी |
| Other | 📦 | अन्य |

### `features/marketplace/presentation/product_detail_screen.dart`

| Element | Description |
|---------|-------------|
| Constructor | `{productId}` or `{productData}` |
| Display | Full product image, name, category, price per unit, availability status, description |
| Contact seller | "Contact via WhatsApp" / call buttons (if seller info available) |

---

## 19. Push Notifications

**Provider:** OneSignal

### Flow

1. `main()` → `OneSignalService().initialize()` — sets up SDK, requests permission
2. On login: `AuthGate` → `OneSignalService().setExternalUserId(uid)` — links device to user
3. On events: Services call `sendToUser()`, `sendToDoctors()`, `sendToAdmins()`, or `sendToAll()`
4. On logout: `clearExternalUserId()` — unlinks device

### Notification Triggers

| Event | Recipients | Title |
|-------|-----------|-------|
| New appointment booked | Admin(s) + selected doctor | "New Appointment" |
| Doctor assigned | Farmer | "Doctor Assigned" |
| Appointment approved | Farmer | "Appointment Approved" |
| Payment verified/rejected | Farmer | "Payment Status Update" |
| Prescription uploaded | Farmer | "Prescription Ready" |
| Receipt uploaded | Doctor | "Receipt Uploaded" |
| Doctor approved | Doctor | "Account Approved" |
| Admin broadcast | All users | Custom title |

---

## 20. In-App Notifications

**Service:** `InAppNotificationService` (singleton)

Creates real-time Firestore listeners per role and shows **overlay banners** (animated slide-in from top) when data changes.

### Change Detection

Uses `_lastKnownValues` cache keyed by `{collection}/{docId}/{field}`. On first snapshot, values are cached without triggering notifications. On subsequent changes, compares new value to cached value — only shows banner if actually different.

### Banner UI

- Slides in from top with spring animation
- Purple gradient background with icon
- Title + body text
- Auto-dismisses after 4 seconds
- Tap to dismiss

---

## 21. Performance Patterns

| Pattern | Location | Purpose |
|---------|----------|---------|
| `RepaintBoundary` | `OptimizedAppointmentCard`, doctor case cards | Isolates widget repaints during list scrolling |
| `ImageCacheService` (LRU) | All base64 image displays | Avoids repeated `base64Decode()` on scroll, max 150 items |
| `_UserCache` | `AuthGate` | Caches user role in memory, skips Firestore on subsequent reads |
| `_doctorPhoneCache` | `FarmerAppointmentsTab` | Caches doctor phone lookups |
| `FirestoreCacheService` (TTL) | Various Firestore reads | 60-second cached document reads |
| Firestore offline persistence | `main()` | `cacheSizeBytes: CACHE_SIZE_UNLIMITED` for offline support |
| `const` constructors | Throughout widgets | Prevents unnecessary rebuilds |
| Lazy tab building | Admin/Farmer/Doctor shells | TabBarView + IndexedStack loads tabs on demand |

---

## 22. CSV Data Import

### How It Works

1. Admin taps "Import Products CSV" or "Import Ads CSV" in Overview tab
2. Confirmation dialog shows expected CSV column format
3. `CsvDataSeeder.pickAndSeed(collection)`:
   - Opens native file picker (`.csv` extension filter)
   - Reads file bytes → UTF-8 decode → CSV parse
   - First row = headers (auto-lowercased)
   - Each subsequent row → Firestore document with type inference
   - `createdAt: FieldValue.serverTimestamp()` auto-added

### Expected CSV Formats

**Products CSV:**
```
name,category,price,unit,description,available
Fresh Tomatoes,Vegetables,65,kg,Juicy tomatoes,true
Mustang Apples,Fruits,240,kg,Sweet crunchy apples,true
```

**Ads CSV:**
```
title,description,link,targetAudience,active
Farmer Loan,Flexible loans up to 15L,https://adbl.gov.np/,farmer,true
Mobile Banking,Safe banking for all,https://adbl.gov.np/,all,true
```

---

## 23. Security Considerations

| Aspect | Implementation |
|--------|---------------|
| Authentication | Firebase Auth (email/password + phone OTP) |
| Role enforcement | `AuthGate` checks role from Firestore; banned users see `_BannedScreen` |
| Doctor gating | Doctors require admin approval before accessing doctor features |
| Doctor registration | Requires invitation code from `doctor_invitations` collection |
| Admin account creation | Uses secondary Firebase app to avoid session hijacking |
| Data validation | Form validation on all inputs; OCR validation on payment receipts |
| Image handling | Base64 encoded in Firestore (no public URLs) |
| Firestore rules | Should be configured server-side (not in app code) to enforce read/write permissions per role |
| Push notifications | External user IDs cleared on logout to prevent notification leakage |

---

## 24. Current Release Update (v2.0.1+51)

### 24.1 Startup & Routing Flow (Current)

1. main.dart initializes Firebase, image cache, system UI, OneSignal, and launches KrishiKrantiApp.
2. KrishiKrantiApp now wraps AuthGate inside ForceUpdateGate:
   - ForceUpdateGate checks app_config/force_update in Firestore.
   - If enabled and app build is below platform min build, a blocking update screen is shown.
   - If update is not required, app proceeds to AuthGate.
3. AuthGate routes users by auth + role:
   - logged out -> LoginScreen
   - farmer -> FarmerHomeScreen
   - doctor approved -> DoctorHomeScreen
   - doctor not approved -> PendingDoctorScreen
   - admin -> AdminHomeScreen
   - customer/buyer -> static coming-soon screen (customer panel disabled to reduce reads)

### 24.2 Force Update System

Implemented files:
- lib/services/force_update_gate.dart
- lib/main.dart
- lib/screens/admin/admin_home_screen.dart (admin settings UI)

Behavior:
1. Reads runtime app build number via package_info_plus.
2. Reads config doc: app_config/force_update.
3. Uses platform-specific keys:
   - Android: androidMinBuild, androidStoreUrl
   - iOS: iosMinBuild, iosStoreUrl
4. Controlled by enabled toggle.
5. Fail-open behavior: if config fetch fails, app is not blocked.

### 24.3 Farmer Appointment Booking Changes

In lib/screens/farmer/book_appointment_screen.dart:
1. Receipt validation is OCR-based and currently amount-only (250 or 260).
2. Date freshness check has been removed (per latest requirement).
3. Name-based receipt text validation has been removed (per latest requirement).
4. QR is shown as static image (assets/images/qr.jpg) before receipt upload.
5. QR image rendering changed to BoxFit.contain in a fixed panel so full image is visible.

### 24.4 Admin Changes

In lib/screens/admin/admin_home_screen.dart:
1. Heavy "Manage Users" action was removed from overview actions.
2. Doctor management uses split tabs:
   - Pending tab with pagination (10 per page, oldest registrations first)
   - Registered tab with overflow-safe card layout
3. Added Force Update Settings admin action with save dialog for:
   - enabled
   - androidMinBuild / iosMinBuild
   - androidStoreUrl / iosStoreUrl
   - title / message
4. Updated some appointment load queries to avoid index-prone whereIn patterns.

### 24.5 Query & Index Safety Adjustments

1. Active appointment checks were changed from index-prone multi-filter queries to safer single-field fetch + local filtering in key flows.
2. This reduces risk of Firestore failed-precondition errors in live traffic for unindexed combinations.

### 24.6 News & Media UI Updates

1. News thumbnail presentation was standardized to 16:9 using AspectRatio in both user and admin news cards.
2. This aligns with YouTube-like media layout and avoids mixed-height cards.

## 25. File-by-File Function Catalog

> Auto-generated from active lib code.

### lib/core/doctor_categories.dart
- L92: DoctorCategory? getCategoryById(String id) {
- L101: List<SubSpecialization> getSubSpecsForCategories(List<String> categoryIds) {

### lib/core/navigation.dart
- No function declarations detected.

### lib/core/services/image_cache_service.dart
- L20: Future<void> init() async {
- L29: String _key(String b64) {
- L38: Uint8List getSync(String b64) {
- L59: Future<Uint8List> get(String b64) async {
- L86: static Uint8List _decodeBase64(String b64) => base64Decode(b64);
- L88: void _putMemory(String key, Uint8List bytes) {
- L97: void _touch(String key) {
- L102: void _writeDisk(String key, Uint8List bytes) {
- L108: void clearAll() {

### lib/core/theme/app_theme.dart
- L53: static Color statusColor(String status) {
- L70: static String statusLabel(String status) {
- L85: static String getGreeting() {
- L391: Widget build(BuildContext context) {
- L418: Widget build(BuildContext context) {
- L449: Widget build(BuildContext context) {

### lib/core/utils/sample_data_seeder.dart
- L22: static Future<int> pickAndSeed(String collection) async {

### lib/core/widgets/cached_base64_image.dart
- L27: State<CachedBase64Image> createState() => _CachedBase64ImageState();
- L34: void initState() {
- L40: void didUpdateWidget(CachedBase64Image oldWidget) {
- L47: void _loadImage() {
- L54: static void clearCache() => ImageCacheService.instance.clearAll();
- L57: Widget build(BuildContext context) {

### lib/core/widgets/optimized_appointment_card.dart
- L45: Widget build(BuildContext context) {
- L198: Widget _infoRow(IconData icon, String text) {
- L251: Widget build(BuildContext context) {

### lib/firebase_options.dart
- No function declarations detected.

### lib/main.dart
- L13: void main() async {
- L60: Widget build(BuildContext context) {

### lib/models/appointment_model.dart
- No function declarations detected.

### lib/models/user_model.dart
- L59: Map<String, dynamic> toMap() {

### lib/screens/admin/admin_ads_tab.dart
- L16: State<AdminAdsTab> createState() => _AdminAdsTabState();
- L24: Widget build(BuildContext context) {
- L291: List<QueryDocumentSnapshot> _applyFilter(List<QueryDocumentSnapshot> docs) {
- L327: Widget build(BuildContext context) {
- L378: Widget build(BuildContext context) {
- L405: Widget build(BuildContext context) {
- L438: Widget build(BuildContext context) {
- L492: String _formatDate(dynamic timestamp) {
- L504: String _timeAgo(dynamic timestamp) {
- L517: Widget build(BuildContext context) {
- L810: Widget _gradientHeader(String title, Color color) {
- L844: Future<void> _toggleActive(bool current) async {
- L850: Future<void> _deleteAd(BuildContext context) async {
- L943: Widget build(BuildContext context) {
- L990: Widget build(BuildContext context) {
- L1030: State<AdFormSheet> createState() => _AdFormSheetState();
- L1046: void initState() {
- L1060: void dispose() {
- L1067: Future<void> _pickImage() async {
- L1076: setState(() => _imageBase64 = base64Encode(bytes));
- L1079: void _removeImage() {
- L1080: setState(() => _imageBase64 = null);
- L1083: Future<void> _save() async {
- L1085: setState(() => _isSaving = true);
- L1139: Widget build(BuildContext context) {
- L1392: setState(() => _targetAudience = 'farmer'),
- L1401: setState(() => _targetAudience = 'doctor'),
- L1527: Widget build(BuildContext context) {
- L1573: Widget build(BuildContext context) {
- L1628: Widget build(BuildContext context) {

### lib/screens/admin/admin_home_screen.dart
- L26: State<AdminHomeScreen> createState() => _AdminHomeScreenState();
- L35: void initState() {
- L41: void _onTabChanged() {
- L44: setState(() => _currentTabIndex = _tabController.index);
- L49: void dispose() {
- L57: Future<void> _showManualAssignDialog(String apptId, String farmerName) async {
- L191: Future<void> _importCsv(String collection) async {
- L264: Future<void> _autoAssign(String apptId, String farmerName) async {
- L397: Future<void> _approveDoctor(String uid, String name) async {
- L428: Future<void> _rejectDoctor(String uid, String name) async {
- L489: Future<void> _deleteDoctor(String uid, String name) async {
- L531: Future<void> _dropAppointment(String apptId) async {
- L575: Future<void> _createDoctorAccount() async {
- L719: setModalState(() {
- L758: setModalState(() {
- L787: setModalState(() => isSaving = true);
- L839: setModalState(() => isSaving = false);
- L866: Future<void> _sendBroadcast() async {
- L933: Future<void> _manageForceUpdateSettings() async {
- L997: setModalState(() => enabled = v),
- L1070: setModalState(() => isSaving = true);
- L1099: setModalState(() => isSaving = false);
- L1131: Widget _overviewTab() {
- L1305: Widget _doctorsTab() {
- L1419: Widget _appointmentsTab() {
- L1511: Widget _buildApptListView(List<DocumentSnapshot> docs, String emptyMsg) {
- L1530: Widget _buildApptCard(DocumentSnapshot doc) {
- L1745: Widget build(BuildContext context) {
- L1795: Widget _productsTab() => const AdminProductsTab();
- L1796: Widget _adsTab() => const AdminAdsTab();
- L1797: Widget _newsTab() => const AdminNewsTab();
- L1799: Widget? _buildFab() {
- L1837: Future<void> _editDoctorProfile(String uid, Map<String, dynamic> data) async {
- L1871: Future<void> pickImage() async {
- L1880: setModalState(() {
- L1887: Future<void> saveProfile() async {
- L1907: setModalState(() => isSaving = true);
- L1937: setModalState(() => isSaving = false);
- L2038: setModalState(() {
- L2078: setModalState(() {
- L2135: State<_DoctorPendingTab> createState() => _DoctorPendingTabState();
- L2143: Widget build(BuildContext context) {
- L2344: Widget build(BuildContext context) {

### lib/screens/admin/admin_news_tab.dart
- L16: Widget build(BuildContext context) {
- L76: static void showCreateForm(BuildContext context) {
- L143: Widget build(BuildContext context) {
- L289: String _formatDate(Timestamp ts) {
- L304: State<NewsFormSheet> createState() => _NewsFormSheetState();
- L321: void initState() {
- L332: void dispose() {
- L339: Future<void> _pickImage() async {
- L347: setState(() => _selectedImage = File(picked.path));
- L351: Future<void> _save() async {
- L353: setState(() => _isSaving = true);
- L393: Widget build(BuildContext context) {
- L623: Widget build(BuildContext context) {

### lib/screens/admin/admin_products_tab.dart
- L33: State<AdminProductsTab> createState() => _AdminProductsTabState();
- L40: Widget build(BuildContext context) {
- L131: Widget _filterChip(String label) {
- L145: setState(() => _selectedCategory = label),
- L154: Widget _productCard(Map<String, dynamic> data, String docId) {
- L299: Future<void> _deleteProduct(String docId, String name) async {
- L347: State<ProductFormSheet> createState() => ProductFormSheetState();
- L364: void initState() {
- L379: void dispose() {
- L386: Future<void> _pickImage() async {
- L394: setState(() => _imageBase64 = base64Encode(bytes));
- L397: Future<void> _save() async {
- L399: setState(() => _isSaving = true);
- L435: Widget build(BuildContext context) {
- L551: setState(() => _selectedCategory = v!),
- L590: setState(() => _selectedUnit = v!),
- L618: setState(() => _available = v),

### lib/screens/auth/complete_profile_screen.dart
- L13: State<CompleteProfileScreen> createState() => _CompleteProfileScreenState();
- L25: void dispose() {
- L31: Future<void> _saveProfile() async {
- L33: setState(() => _isLoading = true);
- L86: Widget _roleOption(UserRole role, String label, IconData icon) {
- L125: Widget build(BuildContext context) {

### lib/screens/auth/login_screen.dart
- L13: State<LoginScreen> createState() => _LoginScreenState();
- L25: void dispose() {
- L31: Future<void> _login() async {
- L33: setState(() => _isLoading = true);
- L49: Future<void> _showForgotPasswordDialog() async {
- L183: setDialogState(() => isLoading = true);
- L188: setDialogState(() {
- L195: setDialogState(() => isLoading = false);
- L223: String _mapError(String code) {
- L241: void _showError(String message) {
- L258: Widget build(BuildContext context) {

### lib/screens/auth/otp_screen.dart
- L20: State<OTPScreen> createState() => _OTPScreenState();
- L33: void dispose() {
- L45: Future<void> _verifyOTP() async {
- L53: setState(() => _isLoading = true);
- L81: MaterialPageRoute(builder: (_) => const CompleteProfileScreen()),
- L98: Widget _buildOtpBox(int index) {
- L134: Widget build(BuildContext context) {

### lib/screens/auth/phone_login_screen.dart
- L12: State<PhoneLoginScreen> createState() => _PhoneLoginScreenState();
- L21: void dispose() {
- L26: Future<void> _sendOTP() async {
- L28: setState(() => _isLoading = true);
- L76: Widget build(BuildContext context) {

### lib/screens/auth/register_screen.dart
- L13: State<RegisterScreen> createState() => _RegisterScreenState();
- L32: void dispose() {
- L42: Future<void> _register() async {
- L44: setState(() => _isLoading = true);
- L76: String _mapAuthError(String code) {
- L87: void _showError(String msg) {
- L156: Widget build(BuildContext context) {
- L224: setState(() => _farmerType = value);
- L438: setState(() => _obscureConfirm = !_obscureConfirm),

### lib/screens/chat/chat_screen.dart
- L24: State<ChatScreen> createState() => _ChatScreenState();
- L35: void dispose() {
- L43: Future<void> _sendMessage() async {
- L47: setState(() => _isSending = true);
- L83: Future<String?> _getCurrentUserName() async {
- L93: Future<void> _openWhatsApp() async {
- L129: Future<void> _makePhoneCall() async {
- L158: Widget build(BuildContext context) {
- L381: String _formatTime(DateTime dt) {
- L415: Widget build(BuildContext context) {

### lib/screens/customer/customer_home_screen.dart
- L24: State<CustomerHomeScreen> createState() => _CustomerHomeScreenState();
- L32: void initState() {
- L37: List<Widget> _buildPages() {
- L41: setState(() {
- L47: setState(() {
- L59: Widget build(BuildContext context) {
- L166: Widget build(BuildContext context) {
- L333: Widget _categoryCard(String title, IconData icon, Color color) {
- L359: Widget _productMiniCard(BuildContext context, Map<String, dynamic> data) {
- L449: State<_CustomerMarketplace> createState() => _CustomerMarketplaceState();
- L459: void initState() {
- L465: void didUpdateWidget(covariant _CustomerMarketplace oldWidget) {
- L473: void dispose() {
- L479: void _onSearchChanged(String value) {
- L487: Widget build(BuildContext context) {
- L504: setState(() => _searchQuery = '');
- L620: Widget _filterChip(String label) {
- L648: Widget _productCard(BuildContext context, Map<String, dynamic> data) {
- L750: void _showDetail(BuildContext context, Map<String, dynamic> data) {
- L862: Widget build(BuildContext context) {
- L978: Widget _tile(String label, String value, IconData icon) {

### lib/screens/doctor/doctor_home_screen.dart
- L28: State<DoctorHomeScreen> createState() => _DoctorHomeScreenState();
- L56: TextEditingController _prescriptionController(String apptId) {
- L64: void initState() {
- L69: Future<void> _initVoicePlayer() async {
- L78: void dispose() {
- L97: setState(() => _playingApptId = null);
- L113: setState(() => _playingApptId = appt.id);
- L123: setState(() => _playingApptId = null);
- L132: Widget _voiceMessageWidget(AppointmentModel appt) {
- L183: void _openChat(AppointmentModel appt) {
- L197: Future<void> _callPhone(String phone) async {
- L219: Future<void> _openWhatsApp(String phone) async {
- L246: Future<void> _pickAndUploadDoctorPhoto() async {
- L255: setState(() => _isUploadingPhoto = true);
- L282: Future<void> _removeDoctorPhoto() async {
- L318: Future<void> _markInProgress(AppointmentModel appt) async {
- L350: Future<void> _approvePayment(AppointmentModel appt) async {
- L384: Future<void> _pickPrescriptionImage(String apptId) async {
- L392: setState(() {
- L398: void _removePrescriptionImage() {
- L399: setState(() => _selectedPrescription = null);
- L403: Future<void> _submitPrescription(AppointmentModel appt) async {
- L419: setState(() => _isUploading = true);
- L440: setState(() => _isUploading = false);
- L453: setState(() {
- L485: void _showImageDialog(String base64Image, String title) {
- L522: Widget _contactButtons(AppointmentModel appt) {
- L674: Widget _prescriptionWriteSection(AppointmentModel appt) {
- L758: setState(() => _selectedApptId = appt.id);
- L797: Widget _dashboardPage() {
- L909: Widget _appointmentsPage() {
- L972: Widget _appointmentCard(AppointmentModel appt) {
- L1095: setState(() => _expandedCompleted.remove(appt.id)),
- L1177: Widget _closedPrescriptionSection(AppointmentModel appt) {
- L1232: Widget _infoRow(IconData icon, String text) {
- L1252: Widget _profilePage() {
- L1424: setLocal(() => isSaving = true);
- L1436: setLocal(() => isEditing = false);
- L1456: setLocal(() => isSaving = false);
- L1459: setLocal(() => isEditing = true);
- L1581: Widget build(BuildContext context) {
- L1692: State<_DoctorAdBanner> createState() => _DoctorAdBannerState();
- L1700: void initState() {
- L1705: void _startAutoPlay() {
- L1721: void dispose() {
- L1727: Widget build(BuildContext context) {
- L1784: Widget build(BuildContext context) {
- L1888: void _showDetails(BuildContext context) {

### lib/screens/doctor/pending_doctor_screen.dart
- L10: Widget build(BuildContext context) {

### lib/screens/farmer/book_appointment_screen.dart
- L31: State<BookAppointmentScreen> createState() => _BookAppointmentScreenState();
- L58: void initState() {
- L66: Future<void> _initRecorder() async {
- L70: setState(() => _recorderReady = true);
- L74: void dispose() {
- L84: Future<void> _pickDateTime() async {
- L111: setState(() {
- L126: Future<void> _startRecording() async {
- L141: setState(() => _recorderReady = true);
- L153: setState(() => _recordDuration += const Duration(seconds: 1));
- L156: setState(() {
- L162: Future<void> _stopRecording() async {
- L165: setState(() {
- L171: Future<void> _togglePlayback() async {
- L175: setState(() => _isPlaying = false);
- L178: setState(() => _isPlaying = true);
- L182: void _deleteRecording() {
- L185: setState(() {
- L193: String _formatDuration(Duration d) {
- L201: Future<bool> _hasActiveAppointment(String farmerId) async {
- L216: Future<void> _submit() async {
- L262: setState(() => _isLoading = true);
- L296: setState(() => _isLoading = false);
- L324: setState(() => _isLoading = false);
- L351: setState(() => _isLoading = false);
- L404: Widget build(BuildContext context) {
- L603: setState(() => _selectedReceipt = File(picked.path));
- L668: Widget _modeTab(String mode, IconData icon, String label) {
- L675: setState(() {
- L711: Widget _voiceRecorderSection() {
- L842: Widget _recorderBox({required Widget child}) {
- L870: Widget build(BuildContext context) {

### lib/screens/farmer/category_doctors_screen.dart
- L16: Widget build(BuildContext context) {
- L200: Widget build(BuildContext context) {

### lib/screens/farmer/farmer_home_screen.dart
- L14: State<FarmerHomeScreen> createState() => FarmerHomeScreenState();
- L23: void initState() {
- L29: void dispose() {
- L34: void changeTab(int index) {
- L35: setState(() {
- L71: Widget build(BuildContext context) {

### lib/screens/farmer/tabs/appointments_tab.dart
- L21: State<FarmerAppointmentsTab> createState() => _FarmerAppointmentsTabState();
- L50: void initState() {
- L55: Future<void> _loadAppointments() async {
- L56: setState(() {
- L91: setState(() {
- L102: setState(() {
- L109: Future<void> _loadCompletedHistory() async {
- L110: setState(() => _isLoadingCompletedHistory = true);
- L128: setState(() {
- L134: setState(() => _isLoadingCompletedHistory = false);
- L140: void _openChat(AppointmentModel appt) {
- L154: Future<void> _callDoctor(String phone) async {
- L176: Future<void> _openWhatsApp(String phone) async {
- L202: Future<String> _getDoctorPhone(AppointmentModel appt) async {
- L236: Future<void> _pickReceipt(String apptId) async {
- L244: setState(() {
- L250: Future<void> _uploadReceipt(AppointmentModel appt) async {
- L269: setState(() => _isUploading = true);
- L286: setState(() => _isUploading = false);
- L299: setState(() {
- L340: void _showImageDialog(String base64Image, String title) {
- L377: Future<void> _rescheduleAppointment(AppointmentModel appt) async {
- L475: setState(() => _isRescheduling = true);
- L604: Widget _contactDoctorSection(AppointmentModel appt) {
- L738: Widget _paymentSection(AppointmentModel appt) {
- L759: Widget _prescriptionSection(AppointmentModel appt) {
- L816: Widget _appointmentCard(AppointmentModel appt) {
- L923: setState(() => _expandedCompleted.remove(appt.id)),
- L1016: Widget _infoRow(IconData icon, String text) {
- L1037: Widget build(BuildContext context) {
- L1168: setState(() => _showAllCompleted = true);
- L1171: setState(() => _showAllCompleted = false);

### lib/screens/farmer/tabs/dashboard_tab.dart
- L12: Widget build(BuildContext context) {
- L177: Widget _statCard(String title, int value, IconData icon, Color color) {
- L216: Widget _recentCard(DocumentSnapshot doc) {

### lib/screens/farmer/tabs/doctors_list_tab.dart
- L13: State<DoctorsListTab> createState() => _DoctorsListTabState();
- L21: void initState() {
- L31: void dispose() {
- L37: Widget build(BuildContext context) {
- L93: State<_DoctorsList> createState() => _DoctorsListState();
- L102: void initState() {
- L107: Future<void> _fetchDoctors() async {
- L108: setState(() {
- L124: setState(() {
- L131: setState(() {
- L140: Widget build(BuildContext context) {
- L210: Widget build(BuildContext context) {

### lib/screens/farmer/tabs/home_tab.dart
- L20: Widget build(BuildContext context) {
- L122: Widget build(BuildContext context) {
- L233: Widget build(BuildContext context) {
- L260: void _showHowToBookSheet(BuildContext context) {
- L320: void _showQRSheet(BuildContext context) {
- L407: Widget build(BuildContext context) {
- L443: Widget build(BuildContext context) {
- L523: Widget build(BuildContext context) {
- L603: State<_AdsCarousel> createState() => _AdsCarouselState();
- L613: Uint8List? _getDecodedImage(Map<String, dynamic> data) {
- L620: void initState() {
- L630: void _startAutoPlay() {
- L644: void dispose() {
- L650: Widget build(BuildContext context) {
- L700: void _showAdDetails(BuildContext context, Color themeColor) {
- L822: Widget _fallbackBanner(Color color) {
- L834: Widget build(BuildContext context) {
- L1014: Widget build(BuildContext context) {
- L1032: Widget build(BuildContext context) {

### lib/screens/farmer/tabs/market_tab.dart
- L15: State<FarmerMarketTab> createState() => _FarmerMarketTabState();
- L23: Widget build(BuildContext context) {
- L51: State<_FilteredMarketplace> createState() => _FilteredMarketplaceState();
- L61: void initState() {
- L67: void dispose() {
- L73: void _onSearchChanged(String value) {
- L81: Widget build(BuildContext context) {
- L127: setState(() => _searchQuery = '');
- L225: Widget _chip(String label) {
- L246: Widget _productCard(BuildContext context, Map<String, dynamic> data) {
- L335: void _showDetail(BuildContext context, Map<String, dynamic> data) {

### lib/screens/farmer/tabs/products_tab.dart
- L9: Widget build(BuildContext context) {

### lib/screens/farmer/tabs/profile_tab.dart
- L16: State<FarmerProfileTab> createState() => _FarmerProfileTabState();
- L34: void initState() {
- L40: void dispose() {
- L48: Future<void> _loadProfile() async {
- L49: setState(() => _isLoadingProfile = true);
- L58: setState(() {
- L67: setState(() {
- L75: String _profileTagText(Map<String, dynamic> data) {
- L87: Future<void> _pickAndUploadPhoto() async {
- L96: setState(() => _isUploadingPhoto = true);
- L125: Future<void> _removePhoto() async {
- L161: Future<void> _saveChanges() async {
- L162: setState(() => _isSaving = true);
- L170: setState(() => _isEditing = false);
- L192: Widget _buildAvatar(Map<String, dynamic> data) {
- L263: Widget build(BuildContext context) {
- L342: setState(() => _isEditing = true);

### lib/screens/temp/placeholder_home_screen.dart
- L9: Widget build(BuildContext context) {

### lib/services/auth_gate.dart
- L29: void set(String uid, String role, bool isApproved, bool isBanned) {
- L38: void clear() {
- L52: Widget build(BuildContext context) {
- L130: Widget _buildHome(String role, bool isApproved) {
- L158: Widget build(BuildContext context) {
- L254: Widget build(BuildContext context) {
- L314: Widget build(BuildContext context) {
- L365: Widget build(BuildContext context) {
- L425: MaterialPageRoute(builder: (_) => const RegisterScreen()),

### lib/services/auth_service.dart
- L104: Future<void> logout() async {
- L112: MaterialPageRoute(builder: (_) => const AuthGate()),
- L121: Future<UserModel?> fetchCurrentUserModel() async {
- L130: Future<void> sendPasswordReset(String loginId) async {
- L168: Future<String?> getRealEmailForDialog(String loginId) async {

### lib/services/firestore_cache_service.dart
- L39: void invalidate(String collection, String docId) {
- L44: void clearAll() => _cache.clear();

### lib/services/force_update_gate.dart
- L17: State<ForceUpdateGate> createState() => _ForceUpdateGateState();
- L29: void initState() {
- L34: Future<void> _checkForceUpdate() async {
- L74: setState(() {
- L90: Future<void> _openStore() async {
- L98: Widget build(BuildContext context) {

### lib/services/in_app_notification_service.dart
- L23: Future<void> start(BuildContext context) async {
- L53: void stop() {
- L64: void _watchFarmerEvents(BuildContext context, String uid) {
- L161: void _watchDoctorEvents(BuildContext context, String uid) {
- L261: void _watchAdminEvents(BuildContext context) {
- L388: State<_InAppBanner> createState() => _InAppBannerState();
- L398: void initState() {
- L427: void _dismiss() async {
- L434: void dispose() {
- L440: Widget build(BuildContext context) {

### lib/services/onesignal_service.dart
- L25: Future<void> initialize() async {
- L27: assert(() {
- L54: Future<void> setExternalUserId(String uid) async {
- L64: Future<void> clearExternalUserId() async {

### lib/widgets/dashboard_charts.dart
- L21: State<AppointmentsDonutChart> createState() => _AppointmentsDonutChartState();
- L28: Widget build(BuildContext context) {
- L45: setState(() {
- L65: List<PieChartSectionData> _showingSections() {
- L147: State<UserDemographicsBarChart> createState() => _UserDemographicsBarChartState();
- L156: Widget build(BuildContext context) {
- L200: List<BarChartGroupData> showingGroups() => [
- L209: BarChartData mainBarData() {
- L248: setState(() {
- L294: Widget getTitles(double value, TitleMeta meta) {

### lib/widgets/dashboard_widgets.dart
- L20: State<DashboardHeroBanner> createState() => _DashboardHeroBannerState();
- L28: void initState() {
- L36: void dispose() {
- L42: Widget build(BuildContext context) {
- L127: State<AnimatedStatCard> createState() => _AnimatedStatCardState();
- L137: void initState() {
- L147: void dispose() {
- L153: Widget build(BuildContext context) {
- L266: Widget build(BuildContext context) {
- L347: State<GlowingAlertBanner> createState() => _GlowingAlertBannerState();
- L356: void initState() {
- L366: void dispose() {
- L372: Widget build(BuildContext context) {

### lib/widgets/empty_state.dart
- L19: Widget build(BuildContext context) {

### lib/widgets/marketplace_bridge_panel.dart
- L21: Future<void> _openUrl(BuildContext context, String url) async {
- L35: Widget build(BuildContext context) {

### lib/widgets/news_videos_tab.dart
- L14: State<NewsVideosTab> createState() => _NewsVideosTabState();
- L28: void initState() {
- L33: Future<void> _loadFromCache() async {
- L54: setState(() {
- L60: Future<void> _refreshFromServer() async {
- L61: setState(() {
- L92: setState(() {
- L98: setState(() {
- L103: setState(() {
- L110: Future<void> _openUrl(BuildContext context, String url) async {
- L125: Widget build(BuildContext context) {
- L258: Widget build(BuildContext context) {
- L419: String _formatTime(DateTime dt) {

### lib/widgets/premium_glass_widgets.dart
- L22: State<AnimatedAmbientBackground> createState() =>
- L31: void initState() {
- L40: void dispose() {
- L46: Widget build(BuildContext context) {
- L131: Widget build(BuildContext context) {
- L200: State<NeonStatCard> createState() => _NeonStatCardState();
- L209: void initState() {
- L222: void dispose() {
- L228: Widget build(BuildContext context) {
- L323: Widget build(BuildContext context) {
- L471: State<GlassDonutChart> createState() => _GlassDonutChartState();
- L478: Widget build(BuildContext context) {
- L539: setState(() {
- L578: List<PieChartSectionData> _buildSections() {
- L582: void addSection(int value, Color color) {
- L613: Widget build(BuildContext context) {

### lib/widgets/voice_player_widget.dart
- L23: State<VoicePlayerWidget> createState() => _VoicePlayerWidgetState();
- L33: void initState() {
- L38: Future<void> _init() async {
- L54: void dispose() {
- L60: Future<void> _toggle() async {
- L65: setState(() => _isPlaying = false);
- L67: setState(() => _isPlaying = true);
- L79: Widget build(BuildContext context) {

*Documentation updated for Krishi Kranti v2.0.1+51 (April 2026).*




