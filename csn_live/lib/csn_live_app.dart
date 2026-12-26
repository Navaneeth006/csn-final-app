import 'dart:convert';
import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/rendering.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import 'camera_config.dart';
import 'crash_log.dart';
import 'csn_firebase_backend.dart';

const csnRed = Color(0xFFE51B2B);
const csnCard = Color(0xFF151515);
const csnMuted = Color(0xFFAAAAAA);

String friendlySaveError(Object error) {
  if (error is FirebaseException) {
    switch (error.code) {
      case 'permission-denied':
        return 'this account cannot change this event. Sign out, then sign in as the Admin or as the club for this event, and try again.';
      case 'unavailable':
        return 'the cloud is not reachable now. Check the internet and try again.';
      case 'unauthorized':
        return 'the app is not allowed to upload this image. Sign out, sign in again and try again.';
    }
  }
  return error.toString();
}

String friendlySignInError(Object error) {
  final message = error.toString().replaceFirst('Bad state: ', '');
  final code = error is FirebaseAuthException ? error.code : '';
  switch (code) {
    case 'invalid-email':
      return 'Enter a valid email address.';
    case 'user-not-found':
    case 'wrong-password':
    case 'invalid-credential':
      return 'Wrong email or password. Try again.';
    case 'user-disabled':
      return 'This account is turned off. Ask the admin for help.';
    case 'too-many-requests':
      return 'Too many tries. Wait a minute, then try again.';
    case 'network-request-failed':
      return 'No internet. Check the network and try again.';
    case 'missing-role':
      return message;
  }
  if (message.contains('network') || message.contains('SocketException')) {
    return 'No internet. Check the network and try again.';
  }
  return message;
}

final RegExp _csnEmailPattern = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');

/// Returns an error message for a login email, or null when it is valid.
String? csnEmailError(String value) {
  final email = value.trim();
  if (email.isEmpty) return 'Enter your email address.';
  if (email.length > 254 || !_csnEmailPattern.hasMatch(email)) {
    return 'Enter a valid email, like name@gmail.com.';
  }
  return null;
}

/// Password rules for new club logins and password resets.
String? csnPasswordError(String value) {
  if (value.length < 8) return 'Use at least 8 characters.';
  if (!RegExp(r'[A-Za-z]').hasMatch(value) ||
      !RegExp(r'[0-9]').hasMatch(value)) {
    return 'Use at least one letter and one number.';
  }
  return null;
}

/// A random password that passes [csnPasswordError].
String csnSuggestPassword() {
  const letters = 'ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnpqrstuvwxyz';
  const digits = '23456789';
  const marks = '!@#%&*';
  final r = Random.secure();
  String pick(String set, int n) =>
      List.generate(n, (_) => set[r.nextInt(set.length)]).join();
  final chars =
      '${pick(letters, 9)}${pick(digits, 2)}${pick(marks, 1)}'.split('')
        ..shuffle(r);
  return chars.join();
}

class CsnClub {
  CsnClub({
    required this.id,
    required this.name,
    this.about = '',
    this.address = '',
    this.phone = '',
    this.email = '',
    this.logo = '',
  });
  String id, name, about, address, phone, email, logo;
  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'about': about,
    'address': address,
    'phone': phone,
    'email': email,
    'logo': logo,
  };
  factory CsnClub.fromJson(Map<String, dynamic> j) => CsnClub(
    id: j['id'] ?? '',
    name: j['name'] ?? '',
    about: j['about'] ?? '',
    address: j['address'] ?? '',
    phone: j['phone'] ?? '',
    email: j['email'] ?? '',
    logo: j['logo'] ?? '',
  );
}

class CsnEvent {
  CsnEvent({
    required this.id,
    required this.clubId,
    required this.title,
    this.about = '',
    this.status = 'Upcoming',
    this.kind = 'Event',
    this.date = '',
    this.endsAt = '',
    this.autoSchedule = false,
    this.youtube = '',
    this.thumbnail = '',
  });
  String id,
      clubId,
      title,
      about,
      status,
      kind,
      date,
      endsAt,
      youtube,
      thumbnail;
  bool autoSchedule;
  String get currentStatus {
    if (!autoSchedule) return status;
    final start = DateTime.tryParse(date);
    final end = DateTime.tryParse(endsAt);
    if (start == null || end == null) return status;
    final now = DateTime.now();
    if (now.isBefore(start)) return 'Upcoming';
    if (now.isBefore(end)) return 'Live';
    return 'Completed';
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'clubId': clubId,
    'title': title,
    'about': about,
    'status': status,
    'kind': kind,
    'date': date,
    'endsAt': endsAt,
    'autoSchedule': autoSchedule,
    'youtube': youtube,
    'thumbnail': thumbnail,
  };
  factory CsnEvent.fromJson(Map<String, dynamic> j) => CsnEvent(
    id: j['id'] ?? '',
    clubId: j['clubId'] ?? '',
    title: j['title'] ?? '',
    about: j['about'] ?? '',
    status: j['status'] ?? 'Upcoming',
    kind: j['kind'] ?? 'Event',
    date: j['date'] ?? '',
    endsAt: j['endsAt'] ?? '',
    autoSchedule: j['autoSchedule'] ?? false,
    youtube: j['youtube'] ?? '',
    thumbnail: j['thumbnail'] ?? '',
  );
}

class CsnDataStore extends ChangeNotifier {
  CsnDataStore(this.prefs);
  final SharedPreferences prefs;
  final clubs = <CsnClub>[], events = <CsnEvent>[];
  static Future<CsnDataStore>? _pending;
  static Future<CsnDataStore> load() => _pending ??= _read();
  static Future<CsnDataStore> _read() async {
    final p = await SharedPreferences.getInstance(), s = CsnDataStore(p);
    if (CsnFirebaseBackend.ready) {
      try {
        s.clubs.addAll(
          (await CsnFirebaseBackend.getClubs()).map(CsnClub.fromJson),
        );
        s.events.addAll(
          (await CsnFirebaseBackend.getEvents()).map(CsnEvent.fromJson),
        );
      } catch (_) {
        // Keep the public screens available if Firebase is temporarily offline.
      }
      s._watchCloud();
      return s;
    }
    try {
      final c = p.getString('csn_clubs'), e = p.getString('csn_events');
      if (c != null) {
        s.clubs.addAll(
          (jsonDecode(c) as List).map(
            (x) => CsnClub.fromJson(Map<String, dynamic>.from(x)),
          ),
        );
      }
      if (e != null) {
        s.events.addAll(
          (jsonDecode(e) as List).map(
            (x) => CsnEvent.fromJson(Map<String, dynamic>.from(x)),
          ),
        );
      }
    } catch (_) {}
    return s;
  }

  StreamSubscription? _clubSubscription;
  StreamSubscription? _eventSubscription;
  @override
  void dispose() {
    unawaited(_clubSubscription?.cancel());
    unawaited(_eventSubscription?.cancel());
    super.dispose();
  }

  void _watchCloud() {
    _clubSubscription = CsnFirebaseBackend.watchClubs((rows) {
      clubs
        ..clear()
        ..addAll(rows.map(CsnClub.fromJson));
      notifyListeners();
    });
    _eventSubscription = CsnFirebaseBackend.watchEvents((rows) {
      events
        ..clear()
        ..addAll(rows.map(CsnEvent.fromJson));
      notifyListeners();
    });
  }

  Future<void> save({CsnClub? changedClub, CsnEvent? changedEvent}) async {
    if (CsnFirebaseBackend.ready) {
      final clubsToWrite = changedClub == null ? <CsnClub>[] : [changedClub];
      final eventsToWrite = changedEvent == null
          ? <CsnEvent>[]
          : [changedEvent];
      for (final club in clubsToWrite) {
        if (club.logo.isNotEmpty &&
            !club.logo.startsWith('http') &&
            File(club.logo).existsSync()) {
          club.logo = await CsnFirebaseBackend.uploadImage(
            club.logo,
            'club-assets/${club.id}/logo_${DateTime.now().millisecondsSinceEpoch}.jpg',
          );
        }
        await CsnFirebaseBackend.saveClub(club.toJson());
      }
      for (final event in eventsToWrite) {
        if (event.thumbnail.isNotEmpty &&
            !event.thumbnail.startsWith('http') &&
            File(event.thumbnail).existsSync()) {
          event.thumbnail = await CsnFirebaseBackend.uploadImage(
            event.thumbnail,
            'club-assets/${event.clubId}/events/${event.id}_${DateTime.now().millisecondsSinceEpoch}.jpg',
          );
        }
        await CsnFirebaseBackend.saveEvent(event.toJson());
      }
    }
    await _cache();
    notifyListeners();
  }

  Future<void> _cache() async {
    await prefs.setString(
      'csn_clubs',
      jsonEncode(clubs.map((x) => x.toJson()).toList()),
    );
    await prefs.setString(
      'csn_events',
      jsonEncode(events.map((x) => x.toJson()).toList()),
    );
  }

  /// Persist the current in-memory lists and notify screens after a rollback.
  Future<void> persistLocalChanges() async {
    await _cache();
    notifyListeners();
  }

  /// Reload the public lists. The live listener keeps them fresh after this.
  Future<void> refresh() async {
    if (!CsnFirebaseBackend.ready) return;
    final loadedClubs = await CsnFirebaseBackend.getClubs();
    final loadedEvents = await CsnFirebaseBackend.getEvents();
    clubs
      ..clear()
      ..addAll(loadedClubs.map(CsnClub.fromJson));
    events
      ..clear()
      ..addAll(loadedEvents.map(CsnEvent.fromJson));
    await _cache();
    notifyListeners();
  }

  Future<void> removeClub(CsnClub club) async {
    // The live Firestore listener replaces the lists while we wait on each
    // delete, so delete from a copy of the event IDs and never loop on the
    // store list itself.
    final eventIds = events
        .where((e) => e.clubId == club.id)
        .map((e) => e.id)
        .toList();
    if (CsnFirebaseBackend.ready) {
      for (final id in eventIds) {
        await CsnFirebaseBackend.deleteEvent(id);
      }
      await CsnFirebaseBackend.deleteClub(club.id);
    }
    clubs.removeWhere((c) => c.id == club.id);
    events.removeWhere((e) => eventIds.contains(e.id) || e.clubId == club.id);
    await _cache();
    notifyListeners();
  }

  Future<void> removeEvent(CsnEvent event) async {
    if (CsnFirebaseBackend.ready) {
      await CsnFirebaseBackend.deleteEvent(event.id);
    }
    events.removeWhere((e) => e.id == event.id);
    await _cache();
    notifyListeners();
  }

  /// Remove a new event the cloud did not save, so the list shows only saved
  /// events.
  void discardNewEvent(CsnEvent event) {
    events.removeWhere((e) => e.id == event.id);
    notifyListeners();
  }

  List<CsnEvent> clubEvents(String id) =>
      events.where((e) => e.clubId == id).toList()
        ..sort((a, b) => a.date.compareTo(b.date));
}

class CsnLiveHome extends StatefulWidget {
  const CsnLiveHome({
    super.key,
    required this.onScan,
    required this.onRecordings,
  });
  final VoidCallback onScan;
  final VoidCallback onRecordings;
  @override
  State<CsnLiveHome> createState() => _CsnLiveHomeState();
}

class _CsnLiveHomeState extends State<CsnLiveHome> {
  int tab = 0;
  Timer? _statusTicker;
  @override
  void initState() {
    super.initState();
    _statusTicker = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _statusTicker?.cancel();
    super.dispose();
  }

  Future<void> _openAccount(CsnDataStore store) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => CsnAccount(store: store)),
    );
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<CsnDataStore>(
    future: CsnDataStore.load(),
    builder: (context, s) {
      if (!s.hasData) {
        return const Scaffold(
          body: Center(child: CircularProgressIndicator(color: csnRed)),
        );
      }
      final store = s.data!;
      return Scaffold(
        appBar: AppBar(
          title: Image.asset(
            'assets/csn_live_logo.png',
            height: 42,
            width: 142,
            fit: BoxFit.contain,
          ),
          actions: [
            IconButton(
              tooltip: 'Scan camera QR',
              onPressed: widget.onScan,
              icon: const Icon(
                Icons.qr_code_scanner_rounded,
                color: csnRed,
                size: 27,
              ),
            ),
            IconButton(
              tooltip: 'Admin / Club sign in',
              onPressed: () => _openAccount(store),
              icon: const Icon(Icons.account_circle_outlined),
            ),
          ],
        ),
        body: AnimatedBuilder(
          animation: store,
          builder: (context, _) => AnimatedSwitcher(
            duration: const Duration(milliseconds: 320),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            transitionBuilder: (child, animation) => FadeTransition(
              opacity: animation,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(.025, 0),
                  end: Offset.zero,
                ).animate(animation),
                child: child,
              ),
            ),
            child: RefreshIndicator(
              color: csnRed,
              onRefresh: store.refresh,
              child: KeyedSubtree(
                key: ValueKey(tab),
                child: switch (tab) {
                  0 => _Home(
                    store: store,
                    events: () => setState(() => tab = 2),
                    clubs: () => setState(() => tab = 3),
                    search: () => setState(() => tab = 1),
                  ),
                  1 => _Search(store: store),
                  2 => _Events(store: store),
                  _ => _Clubs(store: store),
                },
              ),
            ),
          ),
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: switch (tab) {
            2 => 1,
            3 => 3,
            _ => 0,
          },
          onDestinationSelected: (v) {
            switch (v) {
              case 0:
                setState(() => tab = 0);
              case 1:
                setState(() => tab = 2);
              case 2:
                widget.onScan();
              case 3:
                setState(() => tab = 3);
              case 4:
                widget.onRecordings();
            }
          },
          backgroundColor: const Color(0xFF111111),
          indicatorColor: csnRed.withValues(alpha: .2),
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.home_outlined),
              selectedIcon: Icon(Icons.home),
              label: 'Home',
            ),
            NavigationDestination(
              icon: Icon(Icons.event_outlined),
              selectedIcon: Icon(Icons.event),
              label: 'Events',
            ),
            NavigationDestination(
              icon: Icon(Icons.qr_code_scanner_rounded, color: csnRed),
              selectedIcon: Icon(Icons.qr_code_scanner_rounded, color: csnRed),
              label: 'Scan',
            ),
            NavigationDestination(
              icon: Icon(Icons.groups_outlined),
              selectedIcon: Icon(Icons.groups),
              label: 'Clubs',
            ),
            NavigationDestination(
              icon: Icon(Icons.video_library_outlined),
              selectedIcon: Icon(Icons.video_library),
              label: 'Library',
            ),
          ],
        ),
      );
    },
  );
}

class _Home extends StatelessWidget {
  const _Home({
    required this.store,
    required this.events,
    required this.clubs,
    required this.search,
  });
  final CsnDataStore store;
  final VoidCallback events, clubs, search;
  @override
  Widget build(BuildContext context) {
    final live = store.events.where((e) => e.currentStatus == 'Live').toList(),
        next = store.events
            .where((e) => e.currentStatus == 'Upcoming')
            .toList();
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 26),
      children: [
        Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF351014), Color(0xFF171111)],
            ),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: csnRed.withValues(alpha: .35)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'SPORTS. CLUBS. LIVE.',
                style: TextStyle(
                  color: Color(0xFFFF7D85),
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.5,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Your clubs,\nyour events.',
                style: TextStyle(
                  fontSize: 30,
                  height: 1.05,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                'Find live events and what’s coming up.',
                style: TextStyle(color: csnMuted),
              ),
              const SizedBox(height: 17),
              Text(
                '${live.length} LIVE   •   ${next.length} UPCOMING',
                style: const TextStyle(
                  color: Color(0xFFFF7079),
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        InkWell(
          onTap: search,
          borderRadius: BorderRadius.circular(28),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
            decoration: BoxDecoration(
              color: const Color(0xFF202020),
              borderRadius: BorderRadius.circular(28),
            ),
            child: const Row(
              children: [
                Icon(Icons.search, color: csnMuted),
                SizedBox(width: 12),
                Text(
                  'Search clubs and events',
                  style: TextStyle(color: csnMuted, fontSize: 15),
                ),
                Spacer(),
                Icon(Icons.close, color: csnMuted, size: 19),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _CategoryPill(
                'LIVE',
                Icons.circle,
                selected: true,
                onTap: events,
              ),
              _CategoryPill('UPCOMING', Icons.event, onTap: events),
              _CategoryPill(
                'TOURNAMENTS',
                Icons.account_balance,
                onTap: events,
              ),
              _CategoryPill('CLUBS', Icons.flag_outlined, onTap: clubs),
            ],
          ),
        ),
        const SizedBox(height: 21),
        _Heading('Live now', 'View all', events),
        const SizedBox(height: 10),
        if (live.isEmpty) const _Empty('No live events right now.'),
        ...live
            .take(2)
            .map(
              (e) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _EventCard(store: store, event: e),
              ),
            ),
        const SizedBox(height: 8),
        _Heading('Coming up', 'View all', events),
        const SizedBox(height: 10),
        if (next.isEmpty) const _Empty('No upcoming events have been posted.'),
        ...next
            .take(3)
            .map(
              (e) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _EventCard(store: store, event: e),
              ),
            ),
        const SizedBox(height: 8),
        _Heading('Explore clubs', 'See all', clubs),
        const SizedBox(height: 10),
        ...store.clubs
            .take(3)
            .map(
              (c) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _ClubCard(store: store, club: c),
              ),
            ),
      ],
    );
  }
}

class _Search extends StatefulWidget {
  const _Search({required this.store});
  final CsnDataStore store;
  @override
  State<_Search> createState() => _SearchState();
}

class _SearchState extends State<_Search> {
  final query = TextEditingController();
  String category = 'All';
  @override
  void dispose() {
    query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: widget.store,
    builder: (context, _) {
      final q = query.text.trim().toLowerCase();
      final events = widget.store.events.where((e) {
        final club = widget.store.clubs
            .where((c) => c.id == e.clubId)
            .firstOrNull;
        final matchesCategory =
            category == 'All' ||
            category == 'Events' ||
            (category == 'Tournaments' && e.kind == 'Tournament');
        final matchesText =
            q.isEmpty ||
            e.title.toLowerCase().contains(q) ||
            e.about.toLowerCase().contains(q) ||
            (club?.name.toLowerCase().contains(q) ?? false);
        return matchesCategory && matchesText && category != 'Clubs';
      }).toList();
      final clubs = widget.store.clubs
          .where(
            (c) =>
                (category == 'All' || category == 'Clubs') &&
                (q.isEmpty ||
                    c.name.toLowerCase().contains(q) ||
                    c.address.toLowerCase().contains(q) ||
                    c.about.toLowerCase().contains(q)),
          )
          .toList();
      return ListView(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 28),
        children: [
          const Text(
            'Search',
            style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: query,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: 'Search events and clubs',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: query.text.isEmpty
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () {
                        query.clear();
                        setState(() {});
                      },
                    ),
            ),
          ),
          const SizedBox(height: 14),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: ['All', 'Events', 'Tournaments', 'Clubs']
                  .map(
                    (c) => _CategoryPill(
                      c.toUpperCase(),
                      c == 'Clubs'
                          ? Icons.flag_outlined
                          : c == 'Events'
                          ? Icons.event
                          : c == 'Tournaments'
                          ? Icons.account_balance
                          : Icons.grid_view,
                      selected: category == c,
                      onTap: () => setState(() => category = c),
                    ),
                  )
                  .toList(),
            ),
          ),
          const SizedBox(height: 17),
          if (category != 'Clubs' && events.isNotEmpty) ...[
            const _Heading('Events', '', null),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: events.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 10,
                mainAxisSpacing: 12,
                childAspectRatio: .72,
              ),
              itemBuilder: (context, i) =>
                  _EventCard(store: widget.store, event: events[i]),
            ),
          ],
          if (category != 'Tournaments' && clubs.isNotEmpty) ...[
            const SizedBox(height: 14),
            const _Heading('Clubs', '', null),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: clubs.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                crossAxisSpacing: 9,
                mainAxisSpacing: 12,
                childAspectRatio: .78,
              ),
              itemBuilder: (context, i) =>
                  _ClubGridCard(store: widget.store, club: clubs[i]),
            ),
          ],
          if (events.isEmpty && clubs.isEmpty)
            const _Empty('Nothing found. Try another search.'),
        ],
      );
    },
  );
}

class _CategoryPill extends StatelessWidget {
  const _CategoryPill(
    this.label,
    this.icon, {
    this.selected = false,
    this.onTap,
  });
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(right: 9),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(28),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 11),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFF26102A) : Colors.transparent,
          borderRadius: BorderRadius.circular(28),
          border: Border.all(
            color: selected ? const Color(0xFFAF42CE) : const Color(0xFF414141),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 15,
              color: selected ? const Color(0xFFD575F0) : Colors.white,
            ),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                letterSpacing: .7,
                color: selected ? Colors.white : const Color(0xFFDDDDDD),
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Rebuilds every 30 seconds so an event status that depends on time stays
/// fresh on this screen.
class _AutoTick extends StatefulWidget {
  const _AutoTick({required this.builder});
  final WidgetBuilder builder;
  @override
  State<_AutoTick> createState() => _AutoTickState();
}

class _AutoTickState extends State<_AutoTick> {
  Timer? _timer;
  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context);
}

class _Events extends StatefulWidget {
  const _Events({required this.store});
  final CsnDataStore store;
  @override
  State<_Events> createState() => _EventsState();
}

class _EventsState extends State<_Events> {
  String filter = 'All';
  @override
  Widget build(BuildContext context) => _AutoTick(
    builder: (context) {
    final shown =
        widget.store.events
            .where(
              (e) =>
                  filter == 'All' ||
                  (filter == 'Tournaments'
                      ? e.kind == 'Tournament'
                      : e.currentStatus == filter),
            )
            .toList()
          ..sort((a, b) {
            if (a.currentStatus == 'Live' && b.currentStatus != 'Live') {
              return -1;
            }
            if (b.currentStatus == 'Live' && a.currentStatus != 'Live') {
              return 1;
            }
            return a.date.compareTo(b.date);
          });
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(18),
      children: [
        const Text(
          'Events',
          style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900),
        ),
        const SizedBox(height: 5),
        const Text(
                              'Every event, live, upcoming, and completed.',
          style: TextStyle(color: csnMuted),
        ),
        const SizedBox(height: 17),
        Wrap(
          spacing: 8,
          children: ['All', 'Live', 'Upcoming', 'Completed', 'Tournaments']
              .map(
                (f) => ChoiceChip(
                  label: Text(f),
                  selected: filter == f,
                  selectedColor: csnRed.withValues(alpha: .2),
                  onSelected: (_) => setState(() => filter = f),
                ),
              )
              .toList(),
        ),
        const SizedBox(height: 15),
        if (shown.isEmpty) const _Empty('No events in this section yet.'),
        LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth > 650 ? 3 : 2;
            return GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: shown.length,
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: columns,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: .72,
              ),
              itemBuilder: (context, i) =>
                  _EventCard(store: widget.store, event: shown[i]),
            );
          },
        ),
      ],
    );
    },
  );
}

class _Clubs extends StatelessWidget {
  const _Clubs({required this.store});
  final CsnDataStore store;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final columns = constraints.maxWidth > 700 ? 4 : 3;
      return CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          const SliverPadding(
            padding: EdgeInsets.fromLTRB(18, 18, 18, 5),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Clubs',
                    style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900),
                  ),
                  SizedBox(height: 5),
                  Text(
                    'Browse clubs and see only their events.',
                    style: TextStyle(color: csnMuted),
                  ),
                ],
              ),
            ),
          ),
          if (store.clubs.isEmpty)
            const SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.all(18),
                child: _Empty(
                  'No clubs yet. An admin can add the first club from the sign-in screen.',
                ),
              ),
            ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
            sliver: SliverGrid(
              delegate: SliverChildBuilderDelegate(
                (context, i) =>
                    _ClubGridCard(store: store, club: store.clubs[i]),
                childCount: store.clubs.length,
              ),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: columns,
                crossAxisSpacing: 10,
                mainAxisSpacing: 16,
                childAspectRatio: .78,
              ),
            ),
          ),
        ],
      );
    },
  );
}

class _EventCard extends StatelessWidget {
  const _EventCard({required this.store, required this.event});
  final CsnDataStore store;
  final CsnEvent event;
  @override
  Widget build(BuildContext context) {
    final club = store.clubs.where((c) => c.id == event.clubId).firstOrNull;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: .96, end: 1),
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
      builder: (context, scale, child) =>
          Transform.scale(scale: scale, child: child),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => _EventDetail(store: store, event: event),
          ),
        ),
        child: Container(
          decoration: BoxDecoration(
            color: const Color(0xFF111111),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFF252525)),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Stack(
                children: [
                  Hero(
                    tag: 'event-image-${event.id}',
                    child: LayoutBuilder(
                      builder: (context, constraints) => _EventPoster(
                        event: event,
                        height: constraints.maxWidth < 240
                            ? constraints.maxWidth * .72
                            : 205,
                      ),
                    ),
                  ),
                  Positioned(left: 9, top: 9, child: _Tag(event.currentStatus)),
                  Positioned(right: 9, top: 9, child: _Tag(event.kind)),
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    height: 68,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.transparent,
                            Colors.black.withValues(alpha: .82),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(11, 10, 11, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      event.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                        height: 1.15,
                      ),
                    ),
                    const SizedBox(height: 7),
                    Text(
                      club?.name ?? 'Club',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFFFF777F),
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _dateTimeLabel(
                        DateTime.tryParse(event.date) ?? DateTime.now(),
                      ),
                      style: const TextStyle(color: csnMuted, fontSize: 10),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ClubGridCard extends StatelessWidget {
  const _ClubGridCard({required this.store, required this.club});
  final CsnDataStore store;
  final CsnClub club;
  @override
  Widget build(BuildContext context) => InkWell(
    borderRadius: BorderRadius.circular(16),
    onTap: () => Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => _ClubDetail(store: store, club: club),
      ),
    ),
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 12),
      decoration: BoxDecoration(
        color: csnCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF252525)),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(5),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: const Color(0xFF423044), width: 2),
            ),
            child: ClipOval(child: _Avatar(club, size: 72)),
          ),
          const SizedBox(height: 12),
          Text(
            club.name.toUpperCase(),
            maxLines: 2,
            textAlign: TextAlign.center,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 11,
              letterSpacing: .7,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            '${store.clubEvents(club.id).length} EVENTS',
            style: const TextStyle(
              color: Color(0xFFAF7EC6),
              fontSize: 9,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    ),
  );
}

class _ClubCard extends StatelessWidget {
  const _ClubCard({required this.store, required this.club});
  final CsnDataStore store;
  final CsnClub club;
  @override
  Widget build(BuildContext context) => InkWell(
    borderRadius: BorderRadius.circular(17),
    onTap: () => Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => _ClubDetail(store: store, club: club),
      ),
    ),
    child: Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: csnCard,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: const Color(0xFF292929)),
      ),
      child: Row(
        children: [
          _Avatar(club, size: 54),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  club.name,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  club.address.isEmpty
                      ? 'Club events and updates'
                      : club.address,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: csnMuted, fontSize: 12),
                ),
                const SizedBox(height: 5),
                Text(
                  'View club events',
                  style: const TextStyle(
                    color: Color(0xFFFF7079),
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right, color: csnMuted),
        ],
      ),
    ),
  );
}

class _ClubDetail extends StatelessWidget {
  const _ClubDetail({required this.store, required this.club});
  final CsnDataStore store;
  final CsnClub club;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(club.name)),
    body: AnimatedBuilder(
      animation: store,
      builder: (context, _) => _AutoTick(
        builder: (context) => ListView(
        padding: const EdgeInsets.all(18),
        children: [
          Center(child: _Avatar(club, size: 100)),
          const SizedBox(height: 15),
          Text(
            club.name,
            style: const TextStyle(fontSize: 27, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 8),
          Text(
            club.about.isEmpty
                ? 'Club information will appear here.'
                : club.about,
            style: const TextStyle(color: csnMuted, height: 1.5),
          ),
          if (club.address.isNotEmpty)
            _Line(Icons.location_on_outlined, club.address),
          if (club.phone.isNotEmpty) _Line(Icons.phone_outlined, club.phone),
          if (club.email.isNotEmpty) _Line(Icons.mail_outline, club.email),
          const SizedBox(height: 20),
          const Text(
            'Events from this club',
            style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 12),
          if (store.clubEvents(club.id).isEmpty)
            const _Empty('This club has not posted events yet.'),
          ...store
              .clubEvents(club.id)
              .map(
                (e) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _EventCard(store: store, event: e),
                ),
              ),
        ],
      ),
      ),
    ),
  );
}

class _EventDetail extends StatelessWidget {
  const _EventDetail({required this.store, required this.event});
  final CsnDataStore store;
  final CsnEvent event;
  @override
  Widget build(BuildContext context) {
    final club = store.clubs.where((c) => c.id == event.clubId).firstOrNull;
    return Scaffold(
      appBar: AppBar(title: const Text('Event details')),
      body: _AutoTick(
        builder: (context) => ListView(
        padding: const EdgeInsets.all(18),
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: Hero(
              tag: 'event-image-${event.id}',
              child: _EventPoster(event: event, height: 235),
            ),
          ),
          const SizedBox(height: 17),
          _Tag(event.currentStatus),
          const SizedBox(height: 10),
          Text(
            event.title,
            style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 6),
          if (club != null)
            InkWell(
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => _ClubDetail(store: store, club: club),
                ),
              ),
              child: Text(
                club.name,
                style: const TextStyle(
                  color: Color(0xFFFF7079),
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          _Line(
            Icons.calendar_month_outlined,
            event.autoSchedule && DateTime.tryParse(event.endsAt) != null
                ? '${_dateTimeLabel(DateTime.tryParse(event.date) ?? DateTime.now())} – ${_dateTimeLabel(DateTime.parse(event.endsAt))}'
                : _dateTimeLabel(
                    DateTime.tryParse(event.date) ?? DateTime.now(),
                  ),
          ),
          const SizedBox(height: 12),
          Text(
            event.about.isEmpty
                ? 'More event information will be added soon.'
                : event.about,
            style: const TextStyle(color: csnMuted, height: 1.5),
          ),
          const SizedBox(height: 22),
          if (event.youtube.isNotEmpty)
            FilledButton.icon(
              onPressed: () async {
                final u = Uri.tryParse(event.youtube);
                if (u != null) {
                  await launchUrl(u, mode: LaunchMode.externalApplication);
                }
              },
              icon: const Icon(Icons.play_circle_outline),
              label: const Text('Watch on YouTube'),
              style: FilledButton.styleFrom(
                backgroundColor: csnRed,
                padding: const EdgeInsets.symmetric(vertical: 15),
              ),
            )
          else
            const _Empty('YouTube link has not been added yet.'),
        ],
      ),
      ),
    );
  }
}

class CsnAccount extends StatelessWidget {
  const CsnAccount({super.key, required this.store});
  final CsnDataStore store;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Account access')),
    body: Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Manage CSN.Live',
            style: TextStyle(fontSize: 25, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 8),
          const Text(
            'Browse publicly. Sign in only to manage clubs or events.',
            style: TextStyle(color: csnMuted, height: 1.45),
          ),
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => CsnLogin(store: store)),
            ),
            icon: const Icon(Icons.login),
            label: const Text('Admin / Club sign in'),
            style: FilledButton.styleFrom(backgroundColor: csnRed),
          ),
        ],
      ),
    ),
  );
}

class CsnLogin extends StatefulWidget {
  const CsnLogin({super.key, required this.store});
  final CsnDataStore store;
  @override
  State<CsnLogin> createState() => _CsnLoginState();
}

class _CsnLoginState extends State<CsnLogin> {
  final formKey = GlobalKey<FormState>();
  final email = TextEditingController(), password = TextEditingController();
  String? error;
  bool busy = false;
  bool showPassword = false;
  @override
  void dispose() {
    email.dispose();
    password.dispose();
    super.dispose();
  }

  Future<void> signIn() async {
    if (busy) return;
    FocusScope.of(context).unfocus();
    if (!(formKey.currentState?.validate() ?? false)) return;
    final e = email.text.trim().toLowerCase();
    setState(() {
      busy = true;
      error = null;
    });
    String? role, clubId;
    try {
      if (CsnFirebaseBackend.ready) {
        final access = await CsnFirebaseBackend.signIn(e, password.text);
        role = access.role;
        clubId = access.clubId;
      }
      if (role == null) {
        throw StateError(
          CsnFirebaseBackend.ready
              ? 'Check your account details and assigned CSN.Live role.'
              : 'Sign-in is not set up in this build.',
        );
      }
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) =>
              CsnManage(store: widget.store, role: role!, clubId: clubId),
        ),
      );
    } catch (e) {
      if (mounted) {
        setState(() => error = friendlySignInError(e));
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> forgotPassword() async {
    final entered = await showDialog<String>(
      context: context,
      builder: (_) => _ForgotPasswordDialog(initialEmail: email.text.trim()),
    );
    if (entered == null || !mounted) return;
    try {
      await CsnFirebaseBackend.sendPasswordReset(entered);
    } catch (_) {
      // Show the same message for every email, so the app does not reveal
      // which addresses have an account.
    }
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'If $entered has a CSN.Live login, a reset link is on its way. Check the inbox.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Sign in')),
    body: Form(
      key: formKey,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
        const Text(
          'Welcome back',
          style: TextStyle(fontSize: 25, fontWeight: FontWeight.w900),
        ),
        const SizedBox(height: 8),
                  const Text(
            'Use your CSN.Live Admin or Club account.',
            style: TextStyle(color: csnMuted),
          ),
          const SizedBox(height: 6),
          const Text(
            'A club account can change only its own club and events.',
            style: TextStyle(color: csnMuted, fontSize: 12),
          ),
        const SizedBox(height: 20),
        TextFormField(
          controller: email,
          keyboardType: TextInputType.emailAddress,
          autocorrect: false,
          textInputAction: TextInputAction.next,
          autofillHints: const [AutofillHints.email],
          decoration: const InputDecoration(labelText: 'Email'),
          validator: (value) => csnEmailError(value ?? ''),
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: password,
          obscureText: !showPassword,
          autocorrect: false,
          enableSuggestions: false,
          onFieldSubmitted: (_) => signIn(),
          autofillHints: const [AutofillHints.password],
          decoration: InputDecoration(
            labelText: 'Password',
            suffixIcon: IconButton(
              tooltip: showPassword ? 'Hide password' : 'Show password',
              onPressed: () => setState(() => showPassword = !showPassword),
              icon: Icon(
                showPassword
                    ? Icons.visibility_off_outlined
                    : Icons.visibility_outlined,
              ),
            ),
          ),
          validator: (value) => (value == null || value.isEmpty)
              ? 'Enter your password.'
              : null,
        ),
        if (error != null)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(
              error!,
              style: const TextStyle(color: Color(0xFFFF7777)),
            ),
          ),
        const SizedBox(height: 18),
        FilledButton(
          onPressed: busy ? null : signIn,
          style: FilledButton.styleFrom(
            backgroundColor: csnRed,
            padding: const EdgeInsets.symmetric(vertical: 15),
          ),
          child: Text(busy ? 'Signing in…' : 'Sign in'),
        ),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            onPressed: busy ? null : forgotPassword,
            child: const Text('Forgot password?'),
          ),
        ),
        const SizedBox(height: 4),
        OutlinedButton.icon(
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const CsnQrSetupPage()),
          ),
          icon: const Icon(Icons.qr_code_2),
          label: const Text('Set up a camera QR'),
          style: OutlinedButton.styleFrom(
            foregroundColor: Colors.white,
            side: BorderSide(color: csnRed.withValues(alpha: .7)),
            padding: const EdgeInsets.symmetric(vertical: 14),
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'For initial camera setup: enter the camera RTSP address and optional overlay link, then share or print its QR label.',
          style: TextStyle(color: csnMuted, fontSize: 12, height: 1.4),
        ),
        ],
      ),
    ),
  );
}

class _ForgotPasswordDialog extends StatefulWidget {
  const _ForgotPasswordDialog({required this.initialEmail});
  final String initialEmail;
  @override
  State<_ForgotPasswordDialog> createState() => _ForgotPasswordDialogState();
}

class _ForgotPasswordDialogState extends State<_ForgotPasswordDialog> {
  final formKey = GlobalKey<FormState>();
  late final email = TextEditingController(text: widget.initialEmail);
  @override
  void dispose() {
    email.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    backgroundColor: csnCard,
    title: const Text('Forgot password'),
    content: Form(
      key: formKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'Enter the email of your admin or club login. We send a reset link to that email. Use a real inbox, like Gmail, to get the link. If the email has no inbox, ask the admin to set a new password.',
            style: TextStyle(color: csnMuted, fontSize: 12),
          ),
          const SizedBox(height: 8),
          TextFormField(
            controller: email,
            keyboardType: TextInputType.emailAddress,
            autocorrect: false,
            decoration: const InputDecoration(labelText: 'Email'),
            validator: (value) => csnEmailError(value ?? ''),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: () {
          if (!(formKey.currentState?.validate() ?? false)) return;
          Navigator.pop(context, email.text.trim().toLowerCase());
        },
        child: const Text('Send reset link'),
      ),
    ],
  );
}

class CsnManage extends StatelessWidget {
  const CsnManage({
    super.key,
    required this.store,
    required this.role,
    this.clubId,
  });
  final CsnDataStore store;
  final String role;
  final String? clubId;
  bool get admin => role == 'admin';
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(admin ? 'CSN.Live Admin' : 'Club dashboard'),
      actions: [
        TextButton(
          onPressed: () async {
            if (CsnFirebaseBackend.ready) {
              await CsnFirebaseBackend.signOut();
            }
            if (context.mounted) Navigator.pop(context);
          },
          child: const Text('Sign out'),
        ),
      ],
    ),
    body: AnimatedBuilder(
      animation: store,
      builder: (context, _) {
        final clubs = admin
                ? store.clubs
                : store.clubs.where((c) => c.id == clubId).toList(),
            events = store.events
                .where((e) => admin || e.clubId == clubId)
                .toList();
        return ListView(
          padding: const EdgeInsets.all(18),
          children: [
            Text(
              admin ? 'Platform management' : 'Manage your club',
              style: const TextStyle(fontSize: 25, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 5),
            Text(
              admin
                  ? 'Manage clubs and all events.'
                  : 'Edit your club page and its events.',
              style: const TextStyle(color: csnMuted),
            ),
            const SizedBox(height: 17),
            if (admin)
              Row(
                children: [
                  Expanded(
                    child: _Metric('Clubs', store.clubs.length.toString()),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _Metric('Events', store.events.length.toString()),
                  ),
                ],
              ),
            const SizedBox(height: 18),
            _Heading(
              admin ? 'Clubs' : 'Your club',
              admin ? 'Add club' : 'Edit',
              () => editClub(context, admin ? null : clubs.firstOrNull),
            ),
            const SizedBox(height: 10),
            Card(
              color: const Color(0xFF201012),
              child: ListTile(
                leading: const Icon(Icons.qr_code_2, color: csnRed, size: 30),
                title: const Text('Camera QR labels'),
                subtitle: const Text(
                  'Create and share a QR for RTSP camera setup.',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const CsnQrSetupPage()),
                ),
              ),
            ),
            ...clubs.map(
              (c) => Card(
                color: csnCard,
                child: ListTile(
                  leading: _Avatar(c, size: 44),
                  title: Text(c.name),
                  subtitle: Text(
                    c.email.isEmpty ? 'Club account email not set' : c.email,
                    style: const TextStyle(color: csnMuted),
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: 'Edit club',
                        icon: const Icon(Icons.edit_outlined),
                        onPressed: () => editClub(context, c),
                      ),
                      IconButton(
                        tooltip: 'Delete club',
                        icon: const Icon(
                          Icons.delete_outline,
                          color: Color(0xFFFF8A8A),
                        ),
                        onPressed: () => deleteClub(context, c),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 15),
            _Heading(
              'Events',
              'Add event',
              () => editEvent(context, null, admin ? null : clubId),
            ),
            ...events.map(
              (e) => Card(
                color: csnCard,
                child: ListTile(
                  title: Text(e.title),
                  subtitle: Text(
                    '${e.currentStatus} · ${_dateTimeLabel(DateTime.tryParse(e.date) ?? DateTime.now())}',
                    style: const TextStyle(color: csnMuted),
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: 'Edit event',
                        icon: const Icon(Icons.edit_outlined),
                        onPressed: () => editEvent(context, e, e.clubId),
                      ),
                      IconButton(
                        tooltip: 'Delete event',
                        icon: const Icon(
                          Icons.delete_outline,
                          color: Color(0xFFFF8A8A),
                        ),
                        onPressed: () => deleteEvent(context, e),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    ),
  );
  Future<void> editClub(BuildContext context, CsnClub? c) async {
    final r = await showDialog<({CsnClub club, String password})>(
      context: context,
      builder: (_) => _ClubEditor(club: c),
    );
    if (r == null) return;
    final edited = r.club, password = r.password;
    final isNew = c == null;
    final previous = c == null ? null : CsnClub.fromJson(c.toJson());
    final previousEmail = previous?.email.trim().toLowerCase() ?? '';
    final loginEmailChanged = previousEmail != edited.email;
    final replacingExistingLogin =
        previousEmail.isNotEmpty && loginEmailChanged;

    if (replacingExistingLogin && CsnFirebaseBackend.ready) {
      try {
        await CsnFirebaseBackend.saveClubLogin(
          email: edited.email,
          password: password,
          clubId: edited.id,
        );
        await CsnFirebaseBackend.deleteClubLogin(
          email: previousEmail,
          clubId: edited.id,
        );
      } catch (error) {
        if (context.mounted) {
          _toast(
            context,
            'Could not change the club login email: ${friendlySignInError(error)}',
            error: true,
          );
        }
        return;
      }
    }

    if (isNew) {
      store.clubs.add(edited);
    } else {
      c.name = edited.name;
      c.about = edited.about;
      c.address = edited.address;
      c.phone = edited.phone;
      c.email = edited.email;
      c.logo = edited.logo;
    }
    final saved = c ?? edited;
    try {
      await store.save(changedClub: saved);
    } catch (error) {
      if (isNew) {
        store.clubs.removeWhere((club) => club.id == edited.id);
      } else if (previous != null) {
        final current = store.clubs.where((club) => club.id == previous.id).firstOrNull;
        if (current != null) {
          current
            ..name = previous.name
            ..about = previous.about
            ..address = previous.address
            ..phone = previous.phone
            ..email = previous.email
            ..logo = previous.logo;
        }
      }
      await store.persistLocalChanges();
      if (context.mounted) {
        _toast(context, 'Could not save the club: $error', error: true);
      }
      return;
    }
    if (password.isEmpty) {
      if (context.mounted) {
        _toast(context, 'Club saved. Every phone updates now.');
      }
      return;
    }
    if (!CsnFirebaseBackend.ready) {
      if (context.mounted) {
        _toast(
          context,
          'Club saved on this device. A Firebase connection is needed to update the login.',
          error: true,
        );
      }
      return;
    }
    try {
      if (!replacingExistingLogin) {
        await CsnFirebaseBackend.saveClubLogin(
          email: saved.email,
          password: password,
          clubId: saved.id,
        );
      }
      if (!context.mounted) return;
      await _showLoginDetails(
        context,
        isNew
            ? 'Club and login saved'
            : loginEmailChanged
            ? 'Club login email changed'
            : 'New club password saved',
        saved.email,
        password,
      );
    } catch (error) {
      if (context.mounted) {
        _toast(
          context,
          'Club saved, but the login was not changed: ${friendlySignInError(error)}',
          error: true,
        );
      }
    }
  }

  Future<void> _showLoginDetails(
    BuildContext pageContext,
    String title,
    String email,
    String password,
  ) => showDialog<void>(
    context: pageContext,
    builder: (dialogContext) => AlertDialog(
      backgroundColor: csnCard,
      title: Text(title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Give these details to the club. They can sign in now.',
            style: TextStyle(color: csnMuted),
          ),
          const SizedBox(height: 12),
          SelectableText('Email: $email'),
          const SizedBox(height: 6),
          SelectableText('Password: $password'),
          const SizedBox(height: 8),
          const Text(
            'The password is not saved in the app. Copy it before you close this box.',
            style: TextStyle(color: csnMuted, fontSize: 12),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () {
            Clipboard.setData(
              ClipboardData(
                text: 'CSN.Live club login\nEmail: $email\nPassword: $password',
              ),
            );
            Navigator.pop(dialogContext);
            _toast(pageContext, 'Login details copied.');
          },
          child: const Text('Copy'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: const Text('Done'),
        ),
      ],
    ),
  );

  void _toast(BuildContext context, String message, {bool error = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: error ? const Color(0xFF7A1420) : null,
      ),
    );
  }

  Future<bool> _confirm(
    BuildContext context,
    String title,
    String body,
  ) async {
    final answer = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: csnCard,
        title: Text(title),
        content: Text(body, style: const TextStyle(color: csnMuted)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: csnRed),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    return answer ?? false;
  }

  Future<void> deleteClub(BuildContext context, CsnClub club) async {
    final events = store.events.where((e) => e.clubId == club.id).length;
    final loginEmail = club.email.trim();
    final ok = await _confirm(
      context,
      'Delete ${club.name}?',
      loginEmail.isEmpty
          ? (events == 0
              ? 'This removes the club from every phone.'
              : 'This removes the club and its $events event(s) from every phone.')
          : (events == 0
              ? 'This removes the club and its login from every phone.'
              : 'This removes the club, its login and its $events event(s) from every phone.'),
    );
    if (!ok) return;
    try {
      if (loginEmail.isNotEmpty && CsnFirebaseBackend.ready) {
        // Remove the account before deleting its club data. If Auth deletion
        // fails, keep the Firestore documents so the account cannot recreate a
        // club that the UI already considers deleted.
        await CsnFirebaseBackend.deleteClubLogin(
          email: loginEmail,
          clubId: club.id,
        );
      }
      await store.removeClub(club);
      if (context.mounted) _toast(context, 'Club deleted.');
    } catch (error) {
      if (context.mounted) {
        _toast(context, 'Could not delete the club: $error', error: true);
      }
    }
  }

  Future<void> deleteEvent(BuildContext context, CsnEvent event) async {
    final ok = await _confirm(
      context,
      'Delete "${event.title}"?',
      'This removes the event from every phone.',
    );
    if (!ok) return;
    try {
      await store.removeEvent(event);
      if (context.mounted) _toast(context, 'Event deleted.');
    } catch (error) {
      if (context.mounted) {
        _toast(context, 'Could not delete the event: $error', error: true);
      }
    }
  }

  Future<void> editEvent(BuildContext context, CsnEvent? e, String? c) async {
    if (store.clubs.isEmpty) return;
    final r = await showDialog<CsnEvent>(
      context: context,
      builder: (_) => _EventEditor(store: store, event: e, clubId: c),
    );
    if (r == null) return;
    final previous = e == null ? null : CsnEvent.fromJson(e.toJson());
    if (e == null) {
      store.events.add(r);
    } else {
      e.clubId = r.clubId;
      e.title = r.title;
      e.about = r.about;
      e.status = r.status;
      e.endsAt = r.endsAt;
      e.autoSchedule = r.autoSchedule;
      e.kind = r.kind;
      e.date = r.date;
      e.youtube = r.youtube;
      e.thumbnail = r.thumbnail;
    }
    try {
      await store.save(changedEvent: e ?? r);
      if (context.mounted) _toast(context, 'Event saved. Every phone updates now.');
    } catch (error, stack) {
      CrashLog.record('event save', error, stack);
      if (e == null) {
        // The cloud refused the new event. Remove the local copy so the list
        // shows only events that are saved in Firestore.
        store.discardNewEvent(r);
      } else if (previous != null) {
        final current = store.events.where((event) => event.id == previous.id).firstOrNull;
        if (current != null) {
          current
            ..clubId = previous.clubId
            ..title = previous.title
            ..about = previous.about
            ..status = previous.status
            ..endsAt = previous.endsAt
            ..autoSchedule = previous.autoSchedule
            ..kind = previous.kind
            ..date = previous.date
            ..youtube = previous.youtube
            ..thumbnail = previous.thumbnail;
        }
        await store.persistLocalChanges();
      }
      if (context.mounted) {
        _toast(
          context,
          'Could not save the event: ${friendlySaveError(error)}',
          error: true,
        );
      }
    }
  }
}

class _ClubEditor extends StatefulWidget {
  const _ClubEditor({this.club});
  final CsnClub? club;
  @override
  State<_ClubEditor> createState() => _ClubEditorState();
}

class _ClubEditorState extends State<_ClubEditor> {
  final formKey = GlobalKey<FormState>();
  late final name = TextEditingController(text: widget.club?.name ?? ''),
      about = TextEditingController(text: widget.club?.about ?? ''),
      address = TextEditingController(text: widget.club?.address ?? ''),
      phone = TextEditingController(text: widget.club?.phone ?? ''),
      email = TextEditingController(text: widget.club?.email ?? '');
  late final password = TextEditingController(
    text: widget.club == null ? csnSuggestPassword() : '',
  );
  String logo = '';
  bool showPassword = false;

  bool get isNew => widget.club == null;

  @override
  void initState() {
    super.initState();
    logo = widget.club?.logo ?? '';
  }

  @override
  void dispose() {
    name.dispose();
    about.dispose();
    address.dispose();
    phone.dispose();
    email.dispose();
    password.dispose();
    super.dispose();
  }

  Future<void> pick() async {
    final x = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 1200,
      imageQuality: 85,
    );
    if (x != null) setState(() => logo = x.path);
  }

  void save() {
    if (!(formKey.currentState?.validate() ?? false)) return;
    final previousEmail = widget.club?.email.trim().toLowerCase() ?? '';
    final updatedEmail = email.text.trim().toLowerCase();
    if (previousEmail.isNotEmpty &&
        previousEmail != updatedEmail &&
        password.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Enter a new password to change the login email.'),
        ),
      );
      return;
    }
    Navigator.pop(context, (
      club: CsnClub(
        id: widget.club?.id ?? 'club_${DateTime.now().millisecondsSinceEpoch}',
        name: name.text.trim(),
        about: about.text.trim(),
        address: address.text.trim(),
        phone: phone.text.trim(),
        email: email.text.trim().toLowerCase(),
        logo: logo,
      ),
      password: password.text,
    ));
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    backgroundColor: csnCard,
    title: Text(isNew ? 'Add club' : 'Edit club'),
    content: SingleChildScrollView(
      child: Form(
        key: formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            InkWell(
              onTap: pick,
              child: _Avatar(
                CsnClub(id: '', name: name.text, logo: logo),
                size: 65,
              ),
            ),
            const Text(
              'Tap to upload club logo',
              style: TextStyle(color: csnMuted, fontSize: 11),
            ),
            TextFormField(
              controller: name,
              decoration: const InputDecoration(labelText: 'Club name'),
              validator: (value) => (value == null || value.trim().isEmpty)
                  ? 'Enter the club name.'
                  : null,
            ),
            _Input(about, 'About', lines: 3),
            _Input(address, 'Address'),
            _Input(phone, 'Phone'),
            TextFormField(
              controller: email,
              keyboardType: TextInputType.emailAddress,
              autocorrect: false,
              decoration: const InputDecoration(
                labelText: 'Club login email',
                helperText:
                    'This email is the club login. Gmail or any valid email works.',
                helperMaxLines: 2,
              ),
              validator: (value) {
                final text = (value ?? '').trim();
                if (!isNew && text.isEmpty) {
                  if (widget.club!.email.trim().isNotEmpty) {
                    return 'A club login email is required.';
                  }
                  return password.text.isEmpty
                      ? null
                      : 'Enter an email for the club login.';
                }
                return csnEmailError(text);
              },
            ),
            const SizedBox(height: 6),
            TextFormField(
              controller: password,
              obscureText: !showPassword,
              autocorrect: false,
              enableSuggestions: false,
              decoration: InputDecoration(
                labelText: isNew
                    ? 'Club login password'
                    : 'New login password (optional)',
                helperText: isNew
                    ? 'At least 8 characters, with a letter and a number.'
                    : 'Fill this only to set a new password for this club login.',
                helperMaxLines: 2,
                suffixIcon: IconButton(
                  tooltip: showPassword ? 'Hide password' : 'Show password',
                  onPressed: () => setState(() => showPassword = !showPassword),
                  icon: Icon(
                    showPassword
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                  ),
                ),
              ),
              validator: (value) {
                final text = value ?? '';
                if (!isNew && text.isEmpty) return null;
                return csnPasswordError(text);
              },
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () => setState(() {
                  password.text = csnSuggestPassword();
                  showPassword = true;
                }),
                icon: const Icon(Icons.casino_outlined, size: 18),
                label: Text(
                  isNew ? 'Suggest a password' : 'Suggest a new password',
                ),
              ),
            ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(onPressed: save, child: const Text('Save')),
    ],
  );
}

class _EventEditor extends StatefulWidget {
  const _EventEditor({required this.store, this.event, this.clubId});
  final CsnDataStore store;
  final CsnEvent? event;
  final String? clubId;
  @override
  State<_EventEditor> createState() => _EventEditorState();
}

class _EventEditorState extends State<_EventEditor> {
  late final title = TextEditingController(text: widget.event?.title ?? ''),
      about = TextEditingController(text: widget.event?.about ?? ''),
      youtube = TextEditingController(text: widget.event?.youtube ?? '');
  late String club =
          widget.event?.clubId ?? widget.clubId ?? widget.store.clubs.first.id,
      status = widget.event?.status ?? 'Upcoming',
      kind = widget.event?.kind ?? 'Event';
  late DateTime date =
      DateTime.tryParse(widget.event?.date ?? '')?.toLocal() ??
      DateTime.now().add(const Duration(days: 1));
  late DateTime endDate =
      DateTime.tryParse(widget.event?.endsAt ?? '')?.toLocal() ??
      date.add(const Duration(hours: 2));
  late bool autoSchedule = widget.event?.autoSchedule ?? true;
  String image = '';
  @override
  void initState() {
    super.initState();
    image = widget.event?.thumbnail ?? '';
  }

  @override
  void dispose() {
    title.dispose();
    about.dispose();
    youtube.dispose();
    super.dispose();
  }

  Future<void> pickImage() async {
    final x = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 1600,
      imageQuality: 85,
    );
    if (x != null) setState(() => image = x.path);
  }

  Future<DateTime?> pickDateTime(DateTime current) async {
    final d = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: DateTime(2020),
      lastDate: DateTime(2040),
    );
    if (d == null || !mounted) return null;
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(current),
    );
    if (t == null) return null;
    return DateTime(d.year, d.month, d.day, t.hour, t.minute);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    backgroundColor: csnCard,
    title: Text(widget.event == null ? 'Add event' : 'Edit event'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          InkWell(
            onTap: pickImage,
            child: _Image(path: image, height: 105),
          ),
          const Text(
            'Tap to upload thumbnail',
            style: TextStyle(color: csnMuted, fontSize: 11),
          ),
          _Input(title, 'Event title'),
          DropdownButtonFormField<String>(
            initialValue: club,
            decoration: const InputDecoration(labelText: 'Club'),
            items: widget.store.clubs
                .map((c) => DropdownMenuItem(value: c.id, child: Text(c.name)))
                .toList(),
            onChanged: widget.clubId == null
                ? (v) {
                    if (v != null) setState(() => club = v);
                  }
                : null,
          ),
          const SizedBox(height: 10),
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            value: autoSchedule,
            title: const Text('Auto update event status'),
            subtitle: const Text('Use the start and end times below.'),
            activeTrackColor: csnRed,
            onChanged: (v) => setState(() => autoSchedule = v),
          ),
          if (!autoSchedule)
            DropdownButtonFormField<String>(
              initialValue: status,
              decoration: const InputDecoration(labelText: 'Manual status'),
              items: [
                'Upcoming',
                'Live',
                'Completed',
              ].map((x) => DropdownMenuItem(value: x, child: Text(x))).toList(),
              onChanged: (v) {
                if (v != null) setState(() => status = v);
              },
            ),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            initialValue: kind,
            decoration: const InputDecoration(labelText: 'Content type'),
            items: [
              'Event',
              'Tournament',
            ].map((x) => DropdownMenuItem(value: x, child: Text(x))).toList(),
            onChanged: (v) {
              if (v != null) setState(() => kind = v);
            },
          ),
          TextButton.icon(
            onPressed: () async {
              final selected = await pickDateTime(date);
              if (selected != null) setState(() => date = selected);
            },
            icon: const Icon(Icons.play_arrow_rounded),
            label: Text('Starts · ${_dateTimeLabel(date)}'),
          ),
          if (autoSchedule)
            TextButton.icon(
              onPressed: () async {
                final selected = await pickDateTime(endDate);
                if (selected != null) setState(() => endDate = selected);
              },
              icon: const Icon(Icons.stop_rounded),
              label: Text('Ends · ${_dateTimeLabel(endDate)}'),
            ),
          _Input(about, 'Event description', lines: 3),
          _Input(youtube, 'YouTube link'),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: () {
          final cleanTitle = title.text.trim();
          if (cleanTitle.isEmpty) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Enter an event title.')),
            );
            return;
          }
          if (cleanTitle.length > 160) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  'Use an event title with 160 characters or fewer.',
                ),
              ),
            );
            return;
          }
          if (!widget.store.clubs.any((c) => c.id == club)) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Choose a club for this event.')),
            );
            return;
          }
          if (autoSchedule && !endDate.isAfter(date)) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('End time must be after start time.'),
              ),
            );
            return;
          }
          Navigator.pop(
            context,
            CsnEvent(
              id:
                  widget.event?.id ??
                  'event_${DateTime.now().millisecondsSinceEpoch}',
              clubId: club,
              title: cleanTitle,
              about: about.text.trim(),
              status: status,
              kind: kind,
              date: date.toUtc().toIso8601String(),
              endsAt: autoSchedule ? endDate.toUtc().toIso8601String() : '',
              autoSchedule: autoSchedule,
              youtube: youtube.text.trim(),
              thumbnail: image,
            ),
          );
        },
        child: const Text('Save'),
      ),
    ],
  );
}

class _Input extends StatelessWidget {
  const _Input(this.controller, this.label, {this.lines = 1, this.onChanged});
  final TextEditingController controller;
  final String label;
  final int lines;
  final ValueChanged<String>? onChanged;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 9),
    child: TextField(
      controller: controller,
      onChanged: onChanged,
      maxLines: lines,
      decoration: InputDecoration(labelText: label),
    ),
  );
}

class _Image extends StatelessWidget {
  const _Image({required this.path, required this.height});
  final String path;
  final double height;
  @override
  Widget build(BuildContext context) {
    if (path.startsWith('http')) {
      return SizedBox(
        height: height,
        width: double.infinity,
        child: Image.network(path, fit: BoxFit.cover),
      );
    }
    final f = path.isNotEmpty && File(path).existsSync() ? File(path) : null;
    return SizedBox(
      height: height,
      width: double.infinity,
      child: f != null
          ? Image.file(f, fit: BoxFit.cover)
          : Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [Color(0xFF351014), Color(0xFF151515)],
                ),
              ),
              child: Center(
                child: Image.asset(
                  'assets/csn_live_logo.png',
                  width: 145,
                  fit: BoxFit.contain,
                ),
              ),
            ),
    );
  }
}

class _EventPoster extends StatelessWidget {
  const _EventPoster({required this.event, required this.height});
  final CsnEvent event;
  final double height;
  @override
  Widget build(BuildContext context) {
    if (event.thumbnail.startsWith('http')) {
      return SizedBox(
        height: height,
        width: double.infinity,
        child: Image.network(
          event.thumbnail,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) => _fallback(),
        ),
      );
    }
    final file =
        event.thumbnail.isNotEmpty && File(event.thumbnail).existsSync()
        ? File(event.thumbnail)
        : null;
    if (file != null) {
      return SizedBox(
        height: height,
        width: double.infinity,
        child: Image.file(file, fit: BoxFit.cover),
      );
    }
    return _fallback();
  }

  Widget _fallback() {
    return SizedBox(
      height: height,
      width: double.infinity,
      child: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF113429), Color(0xFF07100E), Color(0xFF28100F)],
          ),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Positioned(
              right: -22,
              top: -28,
              child: Icon(
                Icons.sports_baseball_rounded,
                size: height * .8,
                color: const Color(0x18E3C05B),
              ),
            ),
            Positioned(
              left: 14,
              top: 12,
              child: Image.asset(
                'assets/csn_live_logo.png',
                width: 80,
                height: 38,
                fit: BoxFit.contain,
              ),
            ),
            Positioned(
              left: 16,
              right: 14,
              bottom: 18,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    event.kind.toUpperCase(),
                    style: const TextStyle(
                      color: Color(0xFFEAC56E),
                      fontSize: 9,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.5,
                    ),
                  ),
                  const SizedBox(height: 7),
                  Text(
                    event.title.toUpperCase(),
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: height > 220 ? 20 : 16,
                      fontWeight: FontWeight.w900,
                      height: 1.05,
                      letterSpacing: .5,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    _dateTimeLabel(
                      DateTime.tryParse(event.date) ?? DateTime.now(),
                    ).toUpperCase(),
                    style: const TextStyle(
                      color: Color(0xFFD5C69E),
                      fontSize: 9,
                      letterSpacing: 1,
                    ),
                  ),
                ],
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: 6,
              child: ColoredBox(color: csnRed.withValues(alpha: .85)),
            ),
          ],
        ),
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar(this.club, {required this.size});
  final CsnClub club;
  final double size;
  @override
  Widget build(BuildContext context) {
    if (club.logo.startsWith('http')) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(size * .22),
        child: Image.network(
          club.logo,
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) => _fallback(),
        ),
      );
    }
    final f = club.logo.isNotEmpty && File(club.logo).existsSync()
        ? File(club.logo)
        : null;
    return ClipRRect(
      borderRadius: BorderRadius.circular(size * .22),
      child: Container(
        width: size,
        height: size,
        color: const Color(0xFF241012),
        child: f != null
            ? Image.file(f, fit: BoxFit.cover)
            : const Icon(
                Icons.apartment_rounded,
                color: Color(0xFFFF6A74),
                size: 34,
              ),
      ),
    );
  }

  Widget _fallback() => ClipRRect(
    borderRadius: BorderRadius.circular(size * .22),
    child: Container(
      width: size,
      height: size,
      color: const Color(0xFF241012),
      child: const Icon(
        Icons.apartment_rounded,
        color: Color(0xFFFF6A74),
        size: 34,
      ),
    ),
  );
}

class _Tag extends StatelessWidget {
  const _Tag(this.status);
  final String status;
  @override
  Widget build(BuildContext context) {
    final c = status == 'Live'
        ? csnRed
        : status == 'Completed'
        ? Colors.grey
        : const Color(0xFFE5A544);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: c.withValues(alpha: .16),
        borderRadius: BorderRadius.circular(25),
      ),
      child: Text(
        status.toUpperCase(),
        style: TextStyle(
          color: c,
          fontSize: 9,
          fontWeight: FontWeight.w900,
          letterSpacing: .6,
        ),
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.title, this.action, this.onTap);
  final String title, action;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Text(
          title,
          style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
        ),
      ),
      if (onTap != null)
        TextButton(
          onPressed: onTap,
          child: Text(action, style: const TextStyle(color: Color(0xFFFF7079))),
        ),
    ],
  );
}

class _Metric extends StatelessWidget {
  const _Metric(this.name, this.value);
  final String name, value;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(15),
    decoration: BoxDecoration(
      color: csnCard,
      borderRadius: BorderRadius.circular(15),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900),
        ),
        Text(name, style: const TextStyle(color: csnMuted)),
      ],
    ),
  );
}

class _Line extends StatelessWidget {
  const _Line(this.icon, this.text);
  final IconData icon;
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 10),
    child: Row(
      children: [
        Icon(icon, size: 18, color: const Color(0xFFFF7079)),
        const SizedBox(width: 9),
        Expanded(
          child: Text(text, style: const TextStyle(color: csnMuted)),
        ),
      ],
    ),
  );
}

class _Empty extends StatelessWidget {
  const _Empty(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(17),
    decoration: BoxDecoration(
      color: csnCard,
      borderRadius: BorderRadius.circular(15),
      border: Border.all(color: const Color(0xFF292929)),
    ),
    child: Text(
      text,
      textAlign: TextAlign.center,
      style: const TextStyle(color: csnMuted, height: 1.5, fontSize: 13),
    ),
  );
}

String _date(String raw) {
  final d = DateTime.tryParse(raw)?.toLocal();
  if (d == null) return 'Date to be announced';
  const m = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  return '${d.day} ${m[d.month - 1]} ${d.year}';
}

String _dateTimeLabel(DateTime value) {
  value = value.toLocal();
  final hour = value.hour % 12 == 0 ? 12 : value.hour % 12;
  final minute = value.minute.toString().padLeft(2, '0');
  final period = value.hour < 12 ? 'AM' : 'PM';
  return '${_date(value.toIso8601String())} · $hour:$minute $period';
}

class CsnQrSetupPage extends StatefulWidget {
  const CsnQrSetupPage({super.key});
  @override
  State<CsnQrSetupPage> createState() => _CsnQrSetupPageState();
}

class _CsnQrSetupPageState extends State<CsnQrSetupPage> {
  final name = TextEditingController();
  final rtsp = TextEditingController();
  final overlay = TextEditingController();
  final qrKey = GlobalKey();
  double overlayScale = .75;
  bool watermark = true;
  String? qrValue, error;

  @override
  void dispose() {
    name.dispose();
    rtsp.dispose();
    overlay.dispose();
    super.dispose();
  }

  void generate() {
    if (name.text.trim().isEmpty || !isStreamAddress(rtsp.text)) {
      setState(
        () => error =
            'Enter a camera name and a full link (rtsp, rtmp, or http/https).',
      );
      return;
    }
    final overlayText = overlay.text.trim();
    final overlayUri = overlayText.isEmpty ? null : Uri.tryParse(overlayText);
    if (overlayText.isNotEmpty &&
        (overlayUri == null ||
            overlayUri.host.isEmpty ||
            !{'http', 'https'}.contains(overlayUri.scheme.toLowerCase()))) {
      setState(
        () => error = 'Overlay link must start with https:// or http://.',
      );
      return;
    }
    setState(() {
      qrValue = CameraConfig(
        name: name.text.trim(),
        rtspUrl: rtsp.text.trim(),
        overlayUrl: overlayText,
        overlayScale: overlayScale,
        watermarkEnabled: watermark,
      ).encodeQr();
      error = null;
    });
  }

  Future<void> shareQr() async {
    try {
      final boundary =
          qrKey.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 3);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) throw StateError('Could not create QR image.');
      final fileName =
          '${name.text.trim().replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_')}_camera_qr.png';
      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile.fromData(
              data.buffer.asUint8List(),
              name: fileName,
              mimeType: 'image/png',
            ),
          ],
          fileNameOverrides: [fileName],
          text: 'CSN.Live camera QR: ${name.text.trim()}',
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Could not share QR image: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Camera QR setup')),
    body: ListView(
      padding: const EdgeInsets.all(18),
      children: [
        const Text(
          'Create a camera label',
          style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900),
        ),
        const SizedBox(height: 7),
        const Text(
          'Enter the same camera link that plays in VLC. RTSP, RTMP and HLS links work. Add an optional OBS overlay link if this camera uses one.',
          style: TextStyle(color: csnMuted, height: 1.45),
        ),
        const SizedBox(height: 17),
        _Input(
          name,
          'Camera name',
          onChanged: (_) => setState(() => qrValue = null),
        ),
        _Input(
          rtsp,
          'Camera stream link',
          onChanged: (_) => setState(() => qrValue = null),
        ),
        _Input(
          overlay,
          'OBS overlay URL (optional)',
          onChanged: (_) => setState(() => qrValue = null),
        ),
        if (overlay.text.trim().isNotEmpty) ...[
          const SizedBox(height: 12),
          Row(
            children: [
              const Expanded(child: Text('Overlay size')),
              Text('${(overlayScale * 100).round()}%'),
            ],
          ),
          Slider(
            value: overlayScale,
            min: .35,
            max: 1,
            divisions: 13,
            activeColor: csnRed,
            label: '${(overlayScale * 100).round()}%',
            onChanged: (value) => setState(() {
              overlayScale = value;
              qrValue = null;
            }),
          ),
        ],
        SwitchListTile.adaptive(
          contentPadding: EdgeInsets.zero,
          value: watermark,
          title: const Text('CSN.Live logo on recordings'),
          subtitle: const Text('Adds the brand mark to the top-right.'),
          activeTrackColor: csnRed,
          onChanged: (value) => setState(() {
            watermark = value;
            qrValue = null;
          }),
        ),
        if (error != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              error!,
              style: const TextStyle(color: Color(0xFFFF7777)),
            ),
          ),
        const SizedBox(height: 8),
        FilledButton.icon(
          onPressed: generate,
          icon: const Icon(Icons.qr_code_2),
          label: const Text('Generate QR'),
          style: FilledButton.styleFrom(
            backgroundColor: csnRed,
            padding: const EdgeInsets.symmetric(vertical: 14),
          ),
        ),
        if (qrValue != null) ...[
          const SizedBox(height: 20),
          RepaintBoundary(
            key: qrKey,
            child: Container(
              color: Colors.white,
              padding: const EdgeInsets.all(18),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  QrImageView(
                    data: qrValue!,
                    size: 235,
                    backgroundColor: Colors.white,
                  ),
                  Text(
                    name.text.trim(),
                    style: const TextStyle(
                      color: Colors.black,
                      fontWeight: FontWeight.bold,
                      fontSize: 18,
                    ),
                  ),
                  const Text(
                    'Scan with CSN.Live',
                    style: TextStyle(color: Colors.black54, fontSize: 12),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: shareQr,
            icon: const Icon(Icons.ios_share),
            label: const Text('Share or print QR image'),
          ),
        ],
        const SizedBox(height: 12),
        const _Empty(
          'Camera addresses and any login details are inside the QR. Treat the printed label as private.',
        ),
      ],
    ),
  );
}
