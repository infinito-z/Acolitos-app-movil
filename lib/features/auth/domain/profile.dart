enum AppRole { acolito, admin }

enum AcolyteCategory {
  menores('Menores'),
  intermedios('Intermedios'),
  mayores('Mayores'),
  coordinacion('Coordinación');

  const AcolyteCategory(this.label);
  final String label;
}

/// Perfil del usuario autenticado (tabla `profiles` + correo de `auth.users`).
class Profile {
  const Profile({
    required this.id,
    required this.firstNames,
    required this.lastNames,
    required this.category,
    required this.role,
    required this.joinedOn,
    required this.isActive,
    this.email,
    this.avatarPath,
  });

  final String id;
  final String firstNames;
  final String lastNames;
  final AcolyteCategory category;
  final AppRole role;
  final DateTime joinedOn;
  final bool isActive;
  final String? email;
  final String? avatarPath;

  bool get isAdmin => role == AppRole.admin;

  String get firstName => firstNames.trim().split(' ').first;
  String get fullName => '$firstNames $lastNames';

  /// Iniciales: primer nombre + primer apellido.
  String get initials {
    final a = firstName;
    final b = lastNames.trim().split(' ').first;
    return '${a.isEmpty ? '' : a[0]}${b.isEmpty ? '' : b[0]}'.toUpperCase();
  }
}
