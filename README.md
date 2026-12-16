# TOTAL-X — Flutter User Management Application

A production-quality Flutter User Management application built with **MVVM architecture**, **Provider** state management, and **Firebase** (**Authentication**, **Google Sign-In**, **Cloud Firestore**, and **Firebase Storage**), implemented to closely match the provided TOTAL-X Figma design.

---

## Table of Contents

- [Features](#features)
- [Technology Stack](#technology-stack)
- [Architecture Overview (MVVM)](#architecture-overview-mvvm)
- [Folder Structure](#folder-structure)
- [Firestore Data Model & Query Strategy](#firestore-data-model--query-strategy)
- [Firebase Setup Instructions](#firebase-setup-instructions)
- [Installation & Running Locally](#installation--running-locally)
- [Screenshots](#screenshots)
- [Development Workflow & Commit History](#development-workflow--commit-history)

---

## Features

- **Google Authentication (`LoginView`)**
  - Sign in with Google via `google_sign_in` + `firebase_auth`.
  - Session persistence: authenticated users automatically skip the login screen and navigate directly to Home.
  - Loading indicator during sign-in, cancellation handling, and user-friendly error messages.
  - Logout confirmation dialog from the Home header.

- **Add New User (`AddUserView`)**
  - Pick a profile image from the gallery (`image_picker`) and preview it immediately before saving.
  - Upload profile images to Firebase Storage (`profile_images/`) and persist the download URL in Firestore.
  - Input validation for Name, Phone Number, Date of Birth, and Profile Image.
  - Duplicate phone number prevention before uploading media.
  - Dynamic age calculation from Date of Birth.

- **Display Users (`HomeView` & `UserCard`)**
  - Card-based user list displaying cached circular profile avatar (`cached_network_image`), name, dynamically calculated age, and phone number.
  - Pull-to-refresh support, empty states, and inline error retry banners.

- **Dynamic Search**
  - Case-insensitive partial name search and phone number search.
  - Debounced (`350ms`) queries backed by normalized Firestore fields (`nameLowercase` & `searchKeywords`) to minimize unnecessary Firestore reads.

- **Age-Based Sorting / Filtering**
  - Clean bottom sheet (`Sort`) matching the Figma UI:
    - **All**: Displays all registered users.
    - **Younger (`Age: Below 60`)**: Users strictly younger than 60.
    - **Older (`Age: Above 60`)**: Users strictly older than 60.
  - Users aged exactly **60** are excluded from both Younger and Older categories and remain visible under **All**.

- **Firestore Lazy Loading / Pagination**
  - Initial fetch loads **10** users (`limit(10)`).
  - Automatically loads the next 10 users using `startAfterDocument()` as the user scrolls near the bottom.
  - Prevents duplicate records, blocks concurrent pagination requests, stops cleanly when `hasMoreData` is `false`, and preserves loaded items on pagination errors.

---

## Technology Stack

| Layer | Technology |
| --- | --- |
| Framework | Flutter (`3.47.x`) & Dart (`3.13.x`) |
| State Management | `provider` (`ChangeNotifier`, `Consumer`, `Selector`) |
| Architecture | MVVM (Model – View – ViewModel – Repository – Service) |
| Authentication | `firebase_auth`, `google_sign_in` |
| Database | `cloud_firestore` (with `limit` + `startAfterDocument` pagination) |
| Media Storage | `firebase_storage` |
| Image Handling | `image_picker`, `cached_network_image` |

---

## Architecture Overview (MVVM)

Responsibilities are strictly separated across layers:

1. **Models (`lib/models/`)**: Immutable data models (`UserModel`) with `fromJson`, `toJson`, dynamic age computation, and search/category helpers.
2. **Services (`lib/services/`)**: Platform and Firebase integrations (`FirebaseService`, `AuthService`, `StorageService`) with structured exception mapping.
3. **Repositories (`lib/repositories/`)**: `UserRepository` owns all Cloud Firestore queries, duplicate checks, normalized search queries, age-range queries, and cursor-based pagination (`limit` + `startAfterDocument`).
4. **ViewModels (`lib/viewmodels/`)**: `AuthViewModel` and `UserViewModel` manage reactive UI state (`isLoading`, `isAddingUser`, `isLoadingMore`, `users`, `searchQuery`, `selectedAgeCategory`, `hasMoreData`, `errorMessage`) via `ChangeNotifier`.
5. **Views & Widgets (`lib/views/`, `lib/widgets/`)**: Declarative UI screens (`LoginView`, `HomeView`, `AddUserView`) and reusable components (`UserCard`, `CustomTextField`, `LoadingWidget`, `EmptyStateWidget`) with zero Firebase logic inside UI files.

---

## Folder Structure

```text
lib/
  main.dart
  models/
    user_model.dart
  views/
    auth/
      login_view.dart
    home/
      home_view.dart
    add_user/
      add_user_view.dart
  viewmodels/
    auth_viewmodel.dart
    user_viewmodel.dart
  repositories/
    user_repository.dart
  services/
    auth_service.dart
    firebase_service.dart
    storage_service.dart
  widgets/
    user_card.dart
    custom_textfield.dart
    loading_widget.dart
    empty_state_widget.dart
  utils/
    app_colors.dart
    app_constants.dart
    app_validators.dart
  routes/
    app_routes.dart
```

---

## Firestore Data Model & Query Strategy

Documents in the `users` collection follow this structure:

```json
{
  "id": "auto_generated_id",
  "name": "John",
  "nameLowercase": "john",
  "searchKeywords": ["j", "jo", "joh", "john", "9", "98", "987", "9876543210"],
  "phoneNumber": "9876543210",
  "dateOfBirth": "1990-01-01",
  "profileImage": "https://firebasestorage.googleapis.com/...",
  "createdAt": "Timestamp"
}
```

- **Pagination**: Uses `orderBy(...).limit(10)` and `startAfterDocument(lastDoc)` inside `UserRepository`.
- **Age Filtering**: Uses ISO `yyyy-MM-dd` string range filters against dynamic cutoff dates for `< 60` and `> 60`.
- **Search**: Single-token queries match `searchKeywords` (`arrayContains`) for partial name and phone matching; multi-word queries use `nameLowercase` prefix range (`startAt` / `endAt`).

---

## Firebase Setup Instructions

> **Note:** Sensitive Firebase configuration files (`google-services.json`, `GoogleService-Info.plist`, `lib/firebase_options.dart`) are intentionally not committed to the repository.

1. **Create a Firebase Project** in the [Firebase Console](https://console.firebase.google.com/).
2. **Enable Services**:
   - **Authentication** -> Sign-in method -> Enable **Google** (add your support email and Android SHA-1 fingerprint).
   - **Cloud Firestore** -> Create database and deploy security rules requiring `request.auth != null`.
   - **Firebase Storage** -> Enable Storage and deploy rules allowing authenticated reads/writes to `profile_images/`.
3. **Configure FlutterFire CLI** (recommended):
   ```bash
   dart pub global activate flutterfire_cli
   flutterfire configure
   ```
   Pass `DefaultFirebaseOptions.currentPlatform` to `FirebaseService.instance.initialize(options: DefaultFirebaseOptions.currentPlatform)` in `lib/main.dart`.
4. **Or Configure Android Manually**:
   - Place `google-services.json` into `android/app/google-services.json`.
   - Add the Google Services Gradle plugin (`com.google.gms.google-services`) to `android/settings.gradle.kts` and `android/app/build.gradle.kts`.
5. **Recommended Security Rules**:
   ```text
   // Firestore Rules
   rules_version = '2';
   service cloud.firestore {
     match /databases/{database}/documents {
       match /users/{userId} {
         allow read, write: if request.auth != null;
       }
     }
   }
   ```

---

## Installation & Running Locally

1. **Clone the repository**
   ```bash
   git clone <repository-url>
   cd total_x_task_1
   ```
2. **Install dependencies**
   ```bash
   flutter pub get
   ```
3. **Configure Firebase** (see [Firebase Setup Instructions](#firebase-setup-instructions)).
4. **Run static analysis and tests**
   ```bash
   flutter analyze
   flutter test
   ```
5. **Run the application**
   ```bash
   flutter run
   ```

---

## Screenshots

| Login Screen | Home User List | Add A New User | Age Sort Filter |
| --- | --- | --- | --- |
| *Add screenshot after running with Firebase config* | *Add screenshot after running with Firebase config* | *Add screenshot after running with Firebase config* | *Add screenshot after running with Firebase config* |

---

## Development Workflow & Commit History

Built progressively across 14 structured commits:

1. `Initial Flutter project setup`
2. `Configure project architecture and dependencies`
3. `Integrate Firebase`
4. `Implement Google authentication`
5. `Create user model and repository`
6. `Implement Firebase image upload`
7. `Implement Add User functionality`
8. `Implement user listing`
9. `Implement search functionality`
10. `Implement age-based filtering`
11. `Implement Firestore lazy loading`
12. `Improve error handling and loading states`
13. `Final UI refinements and code cleanup`
14. `Update README documentation`
