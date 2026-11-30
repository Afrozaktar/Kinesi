/// Helpers for athlete name search when adding friends in FormFit.
library;

/// Normalizes a display name for Firestore prefix search on [UserProfile.searchName].
String searchNameFor(String displayName) {
  return displayName.trim().toLowerCase();
}
