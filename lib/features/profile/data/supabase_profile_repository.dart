import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/errors/failure.dart';
import '../domain/profile_details.dart';

const _bucket = 'avatars';
const _allowedExtensions = {'jpg', 'jpeg', 'png', 'webp'};

class SupabaseProfileRepository implements ProfileRepository {
  SupabaseProfileRepository(this._client);

  final SupabaseClient _client;

  String? get _uid => _client.auth.currentUser?.id;

  @override
  Future<ProfileDetails> details() async {
    final uid = _uid;
    if (uid == null) return ProfileDetails.empty;
    try {
      final row = await _client
          .from('profile_private')
          .select('birth_date,phone,address')
          .eq('id', uid)
          .maybeSingle();
      return row == null ? ProfileDetails.empty : ProfileDetails.fromJson(row);
    } catch (e) {
      throw mapError(e);
    }
  }

  @override
  Future<void> updateContact(ContactDraft draft) async {
    final uid = _uid;
    if (uid == null) return;
    String? clean(String s) => s.trim().isEmpty ? null : s.trim();
    try {
      await _client.from('profile_private').update({
        'phone': clean(draft.phone),
        'address': clean(draft.address),
      }).eq('id', uid);
    } catch (e) {
      throw mapError(e);
    }
  }

  @override
  Future<void> uploadAvatar(Uint8List bytes, {required String extension}) async {
    final uid = _uid;
    if (uid == null) return;
    var ext = extension.toLowerCase().replaceFirst('.', '');
    if (!_allowedExtensions.contains(ext)) {
      throw const AppFailure('Usa una imagen JPG, PNG o WebP.');
    }
    if (ext == 'jpeg') ext = 'jpg';
    final path = '$uid/avatar.$ext';
    try {
      final previous = await _client
          .from('profiles')
          .select('avatar_path')
          .eq('id', uid)
          .maybeSingle();
      await _client.storage.from(_bucket).uploadBinary(
            path,
            bytes,
            fileOptions: FileOptions(
              upsert: true,
              contentType: ext == 'jpg' ? 'image/jpeg' : 'image/$ext',
            ),
          );
      await _client.from('profiles').update({'avatar_path': path}).eq('id', uid);
      final old = previous?['avatar_path'] as String?;
      if (old != null && old != path) {
        // Mejor esfuerzo: no dejar fotos huérfanas con otra extensión.
        try {
          await _client.storage.from(_bucket).remove([old]);
        } catch (_) {}
      }
    } catch (e) {
      throw mapError(e);
    }
  }

  @override
  Future<String?> avatarUrl(String? path) async {
    if (path == null) return null;
    try {
      return await _client.storage.from(_bucket).createSignedUrl(path, 3600);
    } catch (_) {
      return null; // sin foto visible: se muestran las iniciales
    }
  }
}
