import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'models/txn.dart';

class AppStore extends ChangeNotifier {
  static const _legacyTxnKey = 'transactions';
  static const _legacyBackupKey = 'transactions_migrated_backup';
  static const _themeKey = 'theme_mode';
  static const _avatarKeyPrefix = 'avatar_';
  static const _batchLimit = 450;

  late SharedPreferences _prefs;
  List<Txn> _txns = [];
  ThemeMode _themeMode = ThemeMode.system;
  User? _user;
  bool _authReady = false;
  bool _googleInitialized = false;
  bool _txnsLoaded = false;
  Uint8List? _avatar;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _txnSub;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _profileSub;
  String? _carrier;
  List<Recurring> _recurring = [];
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _recurSub;

  List<Txn> get txns => List.unmodifiable(_txns);
  String? get carrier => _carrier;
  List<Recurring> get recurring => List.unmodifiable(_recurring);
  ThemeMode get themeMode => _themeMode;
  User? get user => _user;
  bool get authReady => _authReady;
  bool get txnsLoaded => _txnsLoaded;
  Uint8List? get avatar => _avatar;

  Future<void> load() async {
    _prefs = await SharedPreferences.getInstance();
    final theme = _prefs.getString(_themeKey);
    if (theme != null) {
      _themeMode = ThemeMode.values.byName(theme);
    }
    FirebaseFirestore.instance.settings = const Settings(
      persistenceEnabled: true,
      cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
    );
    FirebaseAuth.instance.authStateChanges().listen(_onUserChanged);
    AppLifecycleListener(onResume: _generateRecurring);
  }

  CollectionReference<Map<String, dynamic>> get _recurCol => FirebaseFirestore.instance
      .collection('users')
      .doc(_user!.uid)
      .collection('recurring');

  void _generateRecurring() {
    if (_user == null) return;
    final now = DateTime.now();
    final current = monthKey(now);
    final batch = FirebaseFirestore.instance.batch();
    var changed = false;
    for (var i = 0; i < _recurring.length; i++) {
      final r = _recurring[i];
      var last = r.lastMonth;
      for (var m = (r.startMonth > last + 1 ? r.startMonth : last + 1); m <= current; m++) {
        final due = r.dueDate(m);
        if (due.isAfter(now)) break;
        final txn = Txn(
          id: 'rec_${r.id}_$m',
          type: r.type,
          amount: r.amount,
          category: r.category,
          note: r.note.isEmpty ? r.category : r.note,
          date: due,
          recurringId: r.id,
        );
        _txns.removeWhere((t) => t.id == txn.id);
        _txns.add(txn);
        batch.set(_col.doc(txn.id), txn.toJson());
        last = m;
      }
      if (last != r.lastMonth) {
        _recurring[i] = r.copyWith(lastMonth: last);
        batch.update(_recurCol.doc(r.id), {'lastMonth': last});
        changed = true;
      }
    }
    if (!changed) return;
    _sort();
    notifyListeners();
    unawaited(batch.commit());
  }

  void upsertRecurring(Recurring r) {
    final i = _recurring.indexWhere((x) => x.id == r.id);
    if (i >= 0) {
      _recurring[i] = r;
    } else {
      _recurring.add(r);
    }
    notifyListeners();
    unawaited(_recurCol.doc(r.id).set(r.toJson()));
    _generateRecurring();
  }

  void deleteRecurring(String id, {required bool deleteRecords}) {
    _recurring.removeWhere((r) => r.id == id);
    unawaited(_recurCol.doc(id).delete());
    if (deleteRecords) {
      final ids = _txns.where((t) => t.recurringId == id).map((t) => t.id).toList();
      _txns.removeWhere((t) => t.recurringId == id);
      for (final tid in ids) {
        unawaited(_col.doc(tid).delete());
      }
    }
    notifyListeners();
  }

  CollectionReference<Map<String, dynamic>> get _col => FirebaseFirestore.instance
      .collection('users')
      .doc(_user!.uid)
      .collection('transactions');

  DocumentReference<Map<String, dynamic>> get _profile =>
      FirebaseFirestore.instance.collection('users').doc(_user!.uid);

  Future<void> setCarrier(String? code) async {
    _carrier = code;
    notifyListeners();
    unawaited(_profile.set({'carrier': code}, SetOptions(merge: true)));
  }

  Future<void> _onUserChanged(User? user) async {
    await _txnSub?.cancel();
    await _profileSub?.cancel();
    await _recurSub?.cancel();
    _txnSub = null;
    _profileSub = null;
    _recurSub = null;
    _recurring = [];
    _user = user;
    _txns = [];
    _txnsLoaded = false;
    _authReady = true;
    _avatar = null;
    _carrier = null;
    if (user != null) {
      _loadCachedAvatar(user);
      unawaited(_refreshAvatar(user));
      _profileSub = _profile.snapshots().listen((d) {
        _carrier = d.data()?['carrier'] as String?;
        notifyListeners();
      });
      await _migrateLegacy();
      _txnSub = _col.snapshots().listen((snap) {
        _txns = snap.docs.map((d) => Txn.fromJson(d.data())).toList();
        _txnsLoaded = true;
        _sort();
        notifyListeners();
      });
      _recurSub = _recurCol.snapshots().listen((snap) {
        _recurring = snap.docs.map((d) => Recurring.fromJson(d.data())).toList()
          ..sort((a, b) => a.day.compareTo(b.day));
        notifyListeners();
        _generateRecurring();
      });
    }
    notifyListeners();
  }

  String _avatarKey(User user) => '$_avatarKeyPrefix${user.uid}';

  void _loadCachedAvatar(User user) {
    final raw = _prefs.getString(_avatarKey(user));
    if (raw == null) return;
    try {
      _avatar = base64Decode(raw);
    } catch (_) {
      _avatar = null;
    }
  }

  Future<void> _refreshAvatar(User user) async {
    final url = user.photoURL;
    if (url == null) return;
    try {
      final client = HttpClient()..connectionTimeout = const Duration(seconds: 10);
      try {
        final response = await (await client.getUrl(Uri.parse(url))).close();
        if (response.statusCode != 200) return;
        final bytes = Uint8List.fromList(
          await response.fold<List<int>>([], (acc, chunk) => acc..addAll(chunk)),
        );
        if (_user?.uid != user.uid) return;
        _avatar = bytes;
        await _prefs.setString(_avatarKey(user), base64Encode(bytes));
        notifyListeners();
      } finally {
        client.close();
      }
    } catch (_) {}
  }

  Future<void> _migrateLegacy() async {
    final raw = _prefs.getString(_legacyTxnKey);
    if (raw == null) return;
    final list = (jsonDecode(raw) as List<dynamic>)
        .map((e) => Txn.fromJson(e as Map<String, dynamic>))
        .toList();
    for (var i = 0; i < list.length; i += _batchLimit) {
      final batch = FirebaseFirestore.instance.batch();
      for (final t in list.skip(i).take(_batchLimit)) {
        batch.set(_col.doc(t.id), t.toJson());
      }
      unawaited(batch.commit());
    }
    await _prefs.setString(_legacyBackupKey, raw);
    await _prefs.remove(_legacyTxnKey);
  }

  Future<void> signInWithGoogle() async {
    final google = GoogleSignIn.instance;
    if (!_googleInitialized) {
      await google.initialize();
      _googleInitialized = true;
    }
    final account = await google.authenticate();
    final idToken = account.authentication.idToken;
    await FirebaseAuth.instance.signInWithCredential(
      GoogleAuthProvider.credential(idToken: idToken),
    );
  }

  Future<void> signOut() async {
    if (_googleInitialized) {
      await GoogleSignIn.instance.signOut();
    }
    await FirebaseAuth.instance.signOut();
  }

  List<Txn> txnsInMonth(DateTime month) => _txns
      .where((t) => t.date.year == month.year && t.date.month == month.month)
      .toList();

  void upsert(Txn txn) {
    final i = _txns.indexWhere((t) => t.id == txn.id);
    if (i >= 0) {
      _txns[i] = txn;
    } else {
      _txns.add(txn);
    }
    _sort();
    notifyListeners();
    unawaited(_col.doc(txn.id).set(txn.toJson()));
  }

  void delete(String id) {
    _txns.removeWhere((t) => t.id == id);
    notifyListeners();
    unawaited(_col.doc(id).delete());
  }

  void clearAll() {
    final ids = _txns.map((t) => t.id).toList();
    _txns.clear();
    notifyListeners();
    for (var i = 0; i < ids.length; i += _batchLimit) {
      final batch = FirebaseFirestore.instance.batch();
      for (final id in ids.skip(i).take(_batchLimit)) {
        batch.delete(_col.doc(id));
      }
      unawaited(batch.commit());
    }
  }

  void setThemeMode(ThemeMode mode) {
    _themeMode = mode;
    _prefs.setString(_themeKey, mode.name);
    notifyListeners();
  }

  void _sort() => _txns.sort((a, b) => b.date.compareTo(a.date));
}

class StoreScope extends InheritedNotifier<AppStore> {
  const StoreScope({super.key, required AppStore store, required super.child})
      : super(notifier: store);

  static AppStore of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<StoreScope>()!.notifier!;
}

String formatMoney(double v) {
  final units = (v * 10000).round();
  final negative = units < 0;
  final s = (units.abs() ~/ 10000).toString();
  final frac = (units.abs() % 10000).toString().padLeft(4, '0').replaceFirst(RegExp(r'0+$'), '');
  final buf = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) buf.write(',');
    buf.write(s[i]);
  }
  if (frac.isNotEmpty) buf.write('.$frac');
  return '${negative ? '-' : ''}\$$buf';
}

int _idCounter = 0;

String newTxnId() =>
    '${DateTime.now().microsecondsSinceEpoch}-${_idCounter++}';

const monthNames = [
  'January', 'February', 'March', 'April', 'May', 'June',
  'July', 'August', 'September', 'October', 'November', 'December',
];

String formatDate(DateTime d) {
  const weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  return '${weekdays[d.weekday - 1]}, ${monthNames[d.month - 1].substring(0, 3)} ${d.day}';
}

String formatMonth(DateTime d) => '${monthNames[d.month - 1]} ${d.year}';
