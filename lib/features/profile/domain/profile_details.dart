import 'dart:typed_data';

import '../../../core/utils/lima_time.dart';

/// Datos personales privados (`profile_private`): solo el dueño y el admin los leen.
class ProfileDetails {
  const ProfileDetails({this.birthDate, this.phone, this.address});

  static const empty = ProfileDetails();

  /// Fecha sin hora (UTC marcada).
  final DateTime? birthDate;
  final String? phone;
  final String? address;

  factory ProfileDetails.fromJson(Map<String, dynamic> j) {
    final b = j['birth_date'] as String?;
    final d = b == null ? null : DateTime.parse(b);
    return ProfileDetails(
      birthDate: d == null ? null : DateTime.utc(d.year, d.month, d.day),
      phone: j['phone'] as String?,
      address: j['address'] as String?,
    );
  }
}

/// Años cumplidos entre [from] y hoy (Lima). Sirve para edad y antigüedad.
int completedYears(DateTime from, {DateTime? now}) {
  final today = limaDate(now ?? DateTime.now());
  var years = today.year - from.year;
  final hadAnniversary = today.month > from.month ||
      (today.month == from.month && today.day >= from.day);
  if (!hadAnniversary) years--;
  return years < 0 ? 0 : years;
}

/// Lo único que el acólito puede editar de su perfil.
class ContactDraft {
  const ContactDraft({required this.phone, required this.address});

  final String phone;
  final String address;
}

abstract interface class ProfileRepository {
  Future<ProfileDetails> details();

  Future<void> updateContact(ContactDraft draft);

  /// Sube la foto a `avatars/{uid}/avatar.{ext}` y actualiza `profiles.avatar_path`.
  Future<void> uploadAvatar(Uint8List bytes, {required String extension});

  /// URL firmada (el bucket es privado) o `null` si no hay foto.
  Future<String?> avatarUrl(String? path);
}
