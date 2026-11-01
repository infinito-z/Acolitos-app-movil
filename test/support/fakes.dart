import 'dart:async';
import 'dart:typed_data';

import 'package:acolitos_app/core/errors/failure.dart';
import 'package:acolitos_app/core/utils/lima_time.dart';
import 'package:acolitos_app/features/admin/domain/admin_models.dart';
import 'package:acolitos_app/features/admin/presentation/admin_providers.dart';
import 'package:acolitos_app/features/announcements/domain/announcement.dart';
import 'package:acolitos_app/features/announcements/presentation/announcement_providers.dart';
import 'package:acolitos_app/features/attendance/domain/attendance_history.dart';
import 'package:acolitos_app/features/attendance/domain/attendance_stats.dart';
import 'package:acolitos_app/features/attendance/presentation/attendance_providers.dart';
import 'package:acolitos_app/features/auth/presentation/auth_providers.dart';
import 'package:acolitos_app/features/masses/domain/mass.dart';
import 'package:acolitos_app/features/masses/presentation/mass_providers.dart';
import 'package:acolitos_app/features/auth/domain/profile.dart';
import 'package:acolitos_app/features/notifications/domain/app_notification.dart';
import 'package:acolitos_app/features/notifications/presentation/notification_providers.dart';
import 'package:acolitos_app/features/personal_events/domain/personal_event.dart';
import 'package:acolitos_app/features/personal_events/domain/reminder_scheduler.dart';
import 'package:acolitos_app/features/personal_events/presentation/personal_event_providers.dart';
import 'package:acolitos_app/features/profile/domain/profile_details.dart';
import 'package:acolitos_app/features/profile/presentation/profile_providers.dart';
import 'package:flutter_riverpod/misc.dart' show Override;

import 'fake_auth_repository.dart';

/// Instante UTC de hoy en Lima a la hora indicada (+ [days] días).
DateTime limaToday({int hour = 19, int days = 0}) =>
    startOfTodayLimaUtc().add(Duration(days: days, hours: hour));

Mass testMass(
  String id, {
  DateTime? at,
  String title = 'Vigilia de Todos los Santos',
  String location = 'Templo parroquial',
}) =>
    Mass(
      id: id,
      startsAt: at ?? limaToday(),
      kind: MassKind.vigilia,
      title: title,
      location: location,
    );

Announcement testAnnouncement(
  String id, {
  String title = 'Retiro de acólitos',
  String body = 'Salida a las 7:30 am desde el atrio.',
  AnnouncementCategory category = AnnouncementCategory.aviso,
  bool pinned = false,
}) =>
    Announcement(
      id: id,
      category: category,
      title: title,
      body: body,
      isPinned: pinned,
      publishedAt: DateTime.now().toUtc(),
    );

class FakeAnnouncementRepository implements AnnouncementRepository {
  FakeAnnouncementRepository([List<Announcement> initial = const []])
      : _items = [...initial];

  List<Announcement> _items;
  final _changes = StreamController<List<Announcement>>.broadcast();
  final calls = <String>[];

  /// Si no es nulo, las escrituras fallan con este mensaje.
  String? failWith;

  List<Announcement> get items => _items;

  void _emit() => _changes.add(List.unmodifiable(_items));

  @override
  Stream<List<Announcement>> watchAll() => Stream.multi((c) {
        c.add(List.unmodifiable(_items));
        final sub = _changes.stream.listen(c.add);
        c.onCancel = sub.cancel;
      });

  @override
  Future<void> create(AnnouncementDraft d) async {
    if (failWith != null) throw AppFailure(failWith!);
    calls.add('create:${d.title}');
    _items = [
      Announcement(
        id: 'n${_items.length + 1}',
        category: d.category,
        title: d.title.trim(),
        body: d.body.trim(),
        isPinned: d.pinned,
        publishedAt: DateTime.now().toUtc(),
      ),
      ..._items.map((a) => d.pinned ? _unpin(a) : a),
    ];
    _emit();
  }

  @override
  Future<void> update(Announcement existing, AnnouncementDraft d) async {
    if (failWith != null) throw AppFailure(failWith!);
    calls.add('update:${existing.id}');
    _items = [
      for (final a in _items)
        if (a.id == existing.id)
          Announcement(
            id: a.id,
            category: d.category,
            title: d.title.trim(),
            body: d.body.trim(),
            isPinned: d.pinned,
            publishedAt: a.publishedAt,
          )
        else
          d.pinned ? _unpin(a) : a,
    ];
    _emit();
  }

  @override
  Future<void> delete(String id) async {
    if (failWith != null) throw AppFailure(failWith!);
    calls.add('delete:$id');
    _items = _items.where((a) => a.id != id).toList();
    _emit();
  }

  Announcement _unpin(Announcement a) => Announcement(
        id: a.id,
        category: a.category,
        title: a.title,
        body: a.body,
        isPinned: false,
        publishedAt: a.publishedAt,
      );
}

List<AcolyteSummary> defaultAcolytes() => const [
      AcolyteSummary(id: 'u1', firstNames: 'Mateo Alonso', lastNames: 'Quispe Vargas'),
      AcolyteSummary(id: 'u2', firstNames: 'Sebastián', lastNames: 'Rojas Díaz'),
      AcolyteSummary(id: 'u3', firstNames: 'Valeria', lastNames: 'Huamán Soto'),
    ];

class FakeMassRepository implements MassRepository {
  FakeMassRepository([List<MassEntry> entries = const []]) {
    for (final e in entries) {
      _masses.add(e.mass);
      if (e.assigned) _mine[e.mass.id] = e.status;
    }
  }

  final _masses = <Mass>[];
  final _mine = <String, AttendanceStatus?>{};
  final _crew = <String, Set<String>>{};
  final _changes = StreamController<List<Mass>>.broadcast();
  int _seq = 0;

  List<AcolyteSummary> acolytes = defaultAcolytes();
  final saved = <MassDraft>[];
  final deleted = <String>[];

  /// Si no es nulo, las escrituras fallan con este mensaje.
  String? failWith;

  List<Mass> get masses => List.unmodifiable(_masses);

  void setCrew(String massId, Set<String> ids) => _crew[massId] = ids;

  void setStatus(String massId, AttendanceStatus? status) {
    _mine[massId] = status;
  }

  void _emit() => _changes.add(List.unmodifiable(_masses));

  @override
  Stream<List<Mass>> watchMasses() => Stream.multi((c) {
        c.add(List.unmodifiable(_masses));
        final sub = _changes.stream.listen(c.add);
        c.onCancel = sub.cancel;
      });

  @override
  Future<Map<String, AttendanceStatus?>> myAssignments() async =>
      Map.of(_mine);

  @override
  Future<List<AcolyteSummary>> activeAcolytes() async => acolytes;

  @override
  Future<List<AcolyteSummary>> crew(String massId) async => [
        for (final a in acolytes)
          if (_crew[massId]?.contains(a.id) ?? false) a,
      ];

  @override
  Future<String> save(MassDraft d) async {
    if (failWith != null) throw AppFailure(failWith!);
    saved.add(d);
    final id = d.id ?? 'new${++_seq}';
    final mass = Mass(
      id: id,
      startsAt: d.startsAt,
      kind: d.kind,
      title: d.title,
      location: d.location.isEmpty ? 'Templo parroquial' : d.location,
      notes: d.notes.isEmpty ? null : d.notes,
    );
    final i = _masses.indexWhere((m) => m.id == id);
    if (i >= 0) {
      _masses[i] = mass;
    } else {
      _masses.add(mass);
    }
    _masses.sort((a, b) => a.startsAt.compareTo(b.startsAt));
    _crew[id] = {...d.acolyteIds};
    _emit();
    return id;
  }

  @override
  Future<void> delete(String massId) async {
    if (failWith != null) throw AppFailure(failWith!);
    deleted.add(massId);
    _masses.removeWhere((m) => m.id == massId);
    _mine.remove(massId);
    _emit();
  }
}

class FakeAttendanceRepository implements AttendanceRepository {
  FakeAttendanceRepository([this.stats = AttendanceStats.empty, this.masses]);

  AttendanceStats stats;

  /// Si se pasa, `record`/`clear` actualizan "mi asistencia" de esa fuente.
  final FakeMassRepository? masses;
  final calls = <String>[];
  String? failWith;

  @override
  Future<AttendanceStats> myStats() async => stats;

  @override
  Future<void> record(String massId, AttendanceStatus status) async {
    if (failWith != null) throw AppFailure(failWith!);
    calls.add('record:$massId:${status.db}');
    masses?.setStatus(massId, status);
  }

  @override
  Future<void> clear(String massId) async {
    if (failWith != null) throw AppFailure(failWith!);
    calls.add('clear:$massId');
    masses?.setStatus(massId, null);
  }

  List<MonthlyPoint> monthly = const [];

  /// Roster por misa; `setForAcolyte` lo modifica en memoria.
  final rosters = <String, List<RosterRow>>{};

  @override
  Future<List<MonthlyPoint>> myMonthly({int months = 5}) async => monthly;

  @override
  Future<List<RosterRow>> roster(String massId) async =>
      List.of(rosters[massId] ?? const []);

  @override
  Future<void> setForAcolyte(
    String massId,
    String acolyteId,
    AttendanceStatus? status,
  ) async {
    if (failWith != null) throw AppFailure(failWith!);
    calls.add('set:$massId:$acolyteId:${status?.db ?? 'pendiente'}');
    final list = rosters[massId] ?? const <RosterRow>[];
    rosters[massId] = [
      for (final r in list)
        if (r.acolyteId == acolyteId)
          RosterRow(
            acolyteId: r.acolyteId,
            firstNames: r.firstNames,
            lastNames: r.lastNames,
            category: r.category,
            status: status,
            yearlyPct: r.yearlyPct,
          )
        else
          r,
    ];
  }
}

class FakePersonalEventRepository implements PersonalEventRepository {
  FakePersonalEventRepository([List<PersonalEvent> initial = const []])
      : _items = [...initial];

  List<PersonalEvent> _items;
  int _seq = 0;
  final saved = <PersonalEventDraft>[];
  final deleted = <String>[];

  /// Si no es nulo, las escrituras fallan con este mensaje.
  String? failWith;

  List<PersonalEvent> get items => List.unmodifiable(_items);

  @override
  Future<List<PersonalEvent>> list() async =>
      [..._items]..sort((a, b) => a.startsAt.compareTo(b.startsAt));

  @override
  Future<PersonalEvent> save(PersonalEventDraft d) async {
    if (failWith != null) throw AppFailure(failWith!);
    saved.add(d);
    final event = PersonalEvent(
      id: d.id ?? 'e${++_seq}',
      title: d.title.trim(),
      startsAt: d.startsAt,
      location: d.location.trim().isEmpty ? null : d.location.trim(),
      reminder: d.reminder,
    );
    _items = [
      for (final e in _items)
        if (e.id != event.id) e,
      event,
    ];
    return event;
  }

  @override
  Future<void> delete(String id) async {
    if (failWith != null) throw AppFailure(failWith!);
    deleted.add(id);
    _items = _items.where((e) => e.id != id).toList();
  }
}

/// Imita a la implementación real: solo queda programado lo que tiene aviso futuro.
class FakeReminderScheduler implements ReminderScheduler {
  final scheduled = <String, PersonalEvent>{};
  final calls = <String>[];
  int cancelAllCalls = 0;
  int permissionRequests = 0;
  bool permissionGranted = true;

  @override
  Future<bool> requestPermission() async {
    permissionRequests++;
    return permissionGranted;
  }

  @override
  Future<void> schedule(PersonalEvent event) async {
    calls.add('schedule:${event.id}');
    scheduled.remove(event.id);
    if (reminderFireTime(event) != null) scheduled[event.id] = event;
  }

  @override
  Future<void> cancel(String eventId) async {
    calls.add('cancel:$eventId');
    scheduled.remove(eventId);
  }

  @override
  Future<void> replaceAll(List<PersonalEvent> events) async {
    calls.add('replaceAll:${events.length}');
    scheduled.clear();
    for (final e in events) {
      if (reminderFireTime(e) != null) scheduled[e.id] = e;
    }
  }

  @override
  Future<void> cancelAll() async {
    cancelAllCalls++;
    scheduled.clear();
  }
}

PersonalEvent testEvent(
  String id, {
  String title = 'Examen de Matemática',
  DateTime? at,
  String? location,
  ReminderOption reminder = ReminderOption.min15,
}) =>
    PersonalEvent(
      id: id,
      title: title,
      startsAt: at ?? limaToday(hour: 16),
      location: location,
      reminder: reminder,
    );

class FakeProfileRepository implements ProfileRepository {
  FakeProfileRepository([this.current = ProfileDetails.empty]);

  ProfileDetails current;
  final calls = <String>[];
  String? failWith;

  @override
  Future<ProfileDetails> details() async => current;

  @override
  Future<void> updateContact(ContactDraft draft) async {
    if (failWith != null) throw AppFailure(failWith!);
    calls.add('contact:${draft.phone}|${draft.address}');
    current = ProfileDetails(
      birthDate: current.birthDate,
      phone: draft.phone.isEmpty ? null : draft.phone,
      address: draft.address.isEmpty ? null : draft.address,
    );
  }

  @override
  Future<void> uploadAvatar(Uint8List bytes, {required String extension}) async {
    if (failWith != null) throw AppFailure(failWith!);
    calls.add('avatar:${bytes.length}:$extension');
  }

  @override
  Future<String?> avatarUrl(String? path) async => null;
}

class FakeAdminRepository implements AdminRepository {
  FakeAdminRepository({
    this.kpisValue = AdminKpis.empty,
    List<AcolyteRecord>? records,
  }) : records = records ?? [];

  AdminKpis kpisValue;
  List<MonthlyPoint> monthly = const [];
  List<AcolyteRecord> records;
  DateTime? birth;
  final calls = <String>[];
  String? failWith;

  @override
  Future<AdminKpis> kpis() async => kpisValue;

  @override
  Future<List<MonthlyPoint>> groupMonthly({int months = 5}) async => monthly;

  @override
  Future<List<AcolyteRecord>> acolytes() async => List.of(records);

  @override
  Future<DateTime?> birthDate(String id) async => birth;

  @override
  Future<void> invite(AcolyteDraft d) async {
    if (failWith != null) throw AppFailure(failWith!);
    calls.add('invite:${d.email}:${d.firstNames}:${d.category.name}');
  }

  @override
  Future<void> update(AcolyteRecord existing, AcolyteDraft d) async {
    if (failWith != null) throw AppFailure(failWith!);
    calls.add('update:${existing.id}:${d.firstNames}:${d.category.name}:'
        '${d.isActive ? 'activo' : 'inactivo'}');
    records = [
      for (final r in records)
        if (r.id == existing.id)
          AcolyteRecord(
            id: r.id,
            firstNames: d.firstNames,
            lastNames: d.lastNames,
            category: d.category,
            role: r.role,
            joinedOn: d.joinedOn,
            isActive: d.isActive,
          )
        else
          r,
    ];
  }
}

AcolyteRecord testRecord(
  String id,
  String first, {
  AcolyteCategory category = AcolyteCategory.menores,
  bool active = true,
}) =>
    AcolyteRecord(
      id: id,
      firstNames: first,
      lastNames: 'Quispe',
      category: category,
      role: AppRole.acolito,
      joinedOn: DateTime.utc(2022, 3, 5),
      isActive: active,
    );

AppNotification testNotification(
  String id, {
  NotificationType type = NotificationType.announcement,
  String title = 'Retiro de acólitos',
  String body = 'Salida a las 7:30 am.',
  String? massId,
  bool read = false,
  DateTime? at,
}) =>
    AppNotification(
      id: id,
      type: type,
      title: title,
      body: body,
      createdAt: at ?? DateTime.now().toUtc().subtract(const Duration(minutes: 5)),
      massId: massId,
      readAt: read ? DateTime.now().toUtc() : null,
    );

class FakeNotificationRepository implements NotificationRepository {
  FakeNotificationRepository([List<AppNotification> initial = const []])
      : _items = [...initial];

  List<AppNotification> _items;
  final _changes = StreamController<List<AppNotification>>.broadcast();
  final calls = <String>[];
  String? failWith;

  List<AppNotification> get items => List.unmodifiable(_items);

  void _emit() => _changes.add(List.unmodifiable(_items));

  /// Simula una notificación nueva que llega por Realtime.
  void push(AppNotification n) {
    _items = [n, ..._items];
    _emit();
  }

  @override
  Stream<List<AppNotification>> watch() => Stream.multi((c) {
        c.add(List.unmodifiable(_items));
        final sub = _changes.stream.listen(c.add);
        c.onCancel = sub.cancel;
      });

  @override
  Future<void> markRead(String id) async {
    if (failWith != null) throw AppFailure(failWith!);
    calls.add('read:$id');
    final now = DateTime.now().toUtc();
    _items = [for (final n in _items) n.id == id ? n.markedRead(now) : n];
    _emit();
  }

  @override
  Future<void> markAllRead() async {
    if (failWith != null) throw AppFailure(failWith!);
    calls.add('readAll');
    final now = DateTime.now().toUtc();
    _items = [for (final n in _items) n.markedRead(now)];
    _emit();
  }

  @override
  Future<void> delete(String id) async {
    if (failWith != null) throw AppFailure(failWith!);
    calls.add('delete:$id');
    _items = _items.where((n) => n.id != id).toList();
    _emit();
  }
}

/// Overrides listos para montar la app con datos de prueba.
List<Override> appOverrides({
  required FakeAuthRepository auth,
  FakeAnnouncementRepository? announcements,
  FakeMassRepository? masses,
  FakeAttendanceRepository? attendance,
  FakePersonalEventRepository? events,
  FakeReminderScheduler? reminders,
  FakeProfileRepository? profileRepo,
  FakeAdminRepository? admin,
  FakeNotificationRepository? notifications,
  Future<PickedImage?> Function()? picker,
}) =>
    [
      authRepositoryProvider.overrideWithValue(auth),
      announcementRepositoryProvider
          .overrideWithValue(announcements ?? FakeAnnouncementRepository()),
      massRepositoryProvider.overrideWithValue(masses ?? FakeMassRepository()),
      attendanceRepositoryProvider
          .overrideWithValue(attendance ?? FakeAttendanceRepository()),
      personalEventRepositoryProvider
          .overrideWithValue(events ?? FakePersonalEventRepository()),
      reminderSchedulerProvider
          .overrideWithValue(reminders ?? FakeReminderScheduler()),
      profileRepositoryProvider
          .overrideWithValue(profileRepo ?? FakeProfileRepository()),
      adminRepositoryProvider.overrideWithValue(admin ?? FakeAdminRepository()),
      notificationRepositoryProvider
          .overrideWithValue(notifications ?? FakeNotificationRepository()),
      if (picker != null) imagePickerProvider.overrideWithValue(picker),
    ];
