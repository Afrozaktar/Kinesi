# FormFit AI

## How to run the app

### 1. Install Flutter

Install the stable version of the Flutter SDK. For Android, set up Android Studio and the Android SDK.

Check your setup:

```bash
flutter doctor
```

### 2. Open the project and install dependencies

Open a terminal in the project folder that contains `pubspec.yaml` and run:

```bash
flutter pub get
```

### 3. Set up Firebase

The project includes a Firebase configuration in `lib/firebase_options.dart`. If you have access to that Firebase project, you can use the included configuration.

To use your own Firebase project:

1. Create a project in the Firebase Console.
2. In Firebase Authentication, enable Google and Anonymous sign-in.
3. Create a Cloud Firestore database and apply the project's Firestore rules so signed-in users can read the leaderboard and save their own workouts.
4. Install the Firebase CLI, sign in, and configure FlutterFire for Android or iOS from the project folder:

   ```bash
   firebase login
   dart pub global activate flutterfire_cli
   flutterfire configure
   ```

5. If you’re testing Google sign-in on Android, add your app’s debug SHA-1 fingerprint in Firebase Project Settings.

### 4. Connect your phone

Use a physical Android phone or iPhone to test the camera and pose detection. Enable USB debugging on Android. On iPhone, trust your Mac and enable Developer Mode if prompted.

Check that Flutter sees your phone:

```bash
flutter devices
```

### 5. Run the app

```bash
flutter run
```

When the app opens, sign in with Google or continue as a guest. Start a workout and allow camera access when prompted.

## Author

Afroza Aktar