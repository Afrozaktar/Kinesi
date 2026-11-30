/// Account type: patients train; doctors assign exercises and manage groups.
library;

enum UserRole {
  patient,
  doctor;

  static UserRole fromString(String? value) {
    switch (value) {
      case 'doctor':
        return UserRole.doctor;
      case 'patient':
      default:
        return UserRole.patient;
    }
  }

  String get firestoreValue => name;

  bool get isDoctor => this == UserRole.doctor;
  bool get isPatient => this == UserRole.patient;
}
