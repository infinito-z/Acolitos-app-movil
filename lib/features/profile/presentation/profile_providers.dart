import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/supabase/supabase_providers.dart';
import '../../auth/presentation/auth_providers.dart';
import '../data/supabase_profile_repository.dart';
import '../domain/profile_details.dart';

final profileRepositoryProvider = Provider<ProfileRepository>(
  (ref) => SupabaseProfileRepository(ref.watch(supabaseClientProvider)),
);

/// Datos privados del usuario actual (nacimiento, teléfono, dirección).
final profileDetailsProvider = FutureProvider<ProfileDetails>((ref) async {
  if (ref.watch(authControllerProvider) != AuthStatus.signedIn) {
    return ProfileDetails.empty;
  }
  return ref.watch(profileRepositoryProvider).details();
});

/// URL firmada de una foto de perfil (por ruta), o `null`.
final avatarUrlProvider =
    FutureProvider.family<String?, String?>((ref, path) async {
  if (path == null) return null;
  return ref.watch(profileRepositoryProvider).avatarUrl(path);
});

/// Foto elegida de la galería.
class PickedImage {
  const PickedImage(this.bytes, this.extension);

  final Uint8List bytes;
  final String extension;
}

/// Selector de imagen. Se sobrescribe en tests (no hay galería).
final imagePickerProvider = Provider<Future<PickedImage?> Function()>(
  (ref) => () async {
    final file = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 800,
      maxHeight: 800,
      imageQuality: 85,
    );
    if (file == null) return null;
    final name = file.name;
    final dot = name.lastIndexOf('.');
    return PickedImage(
      await file.readAsBytes(),
      dot < 0 ? 'jpg' : name.substring(dot + 1),
    );
  },
);
