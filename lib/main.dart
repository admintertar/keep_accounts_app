import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:package_info_plus/package_info_plus.dart';

void main() {
  runApp(const MyApp());
}

const _surface = Color(0xFFF7F5F0);
const _surfaceElevated = Color(0xFFFFFFFF);
const _ink = Color(0xFF202522);
const _inkMuted = Color(0xFF6E756F);
const _brand = Color(0xFF176B5B);
const _brandSoft = Color(0xFFDDEEE8);
const _expense = Color(0xFFC75B45);
const _expenseSoft = Color(0xFFF7E5DF);
const _pending = Color(0xFFA56A16);
const _pendingSoft = Color(0xFFF8EED9);
const _divider = Color(0xFFE5E2DB);
const _notificationChannel = MethodChannel(
  'com.waitylyou.keep_accounts_app/notifications',
);
const _defaultCategories = ['餐饮', '交通', '购物', '娱乐', '医疗', '教育', '住房', '其他'];

class NotificationDiagnostics {
  const NotificationDiagnostics({
    this.notificationAccessGranted = false,
    this.listenerCurrentlyConnected,
    this.listenerReportedDisconnect = false,
    this.status = 'unknown',
    this.connectedAt = 0,
    this.disconnectedAt = 0,
    this.lastCandidateAt = 0,
    this.backgroundRestricted,
    this.ignoringBatteryOptimizations,
    this.manufacturer = '',
  });

  final bool notificationAccessGranted;
  final bool? listenerCurrentlyConnected;
  final bool listenerReportedDisconnect;
  final String status;
  final int connectedAt;
  final int disconnectedAt;
  final int lastCandidateAt;
  final bool? backgroundRestricted;
  final bool? ignoringBatteryOptimizations;
  final String manufacturer;

  factory NotificationDiagnostics.fromMap(Map<dynamic, dynamic> values) {
    return NotificationDiagnostics(
      notificationAccessGranted: values['notificationAccessGranted'] == true,
      listenerCurrentlyConnected: values['listenerCurrentlyConnected'] as bool?,
      listenerReportedDisconnect: values['listenerReportedDisconnect'] == true,
      status: values['status'] as String? ?? 'unknown',
      connectedAt: values['connectedAt'] as int? ?? 0,
      disconnectedAt: values['disconnectedAt'] as int? ?? 0,
      lastCandidateAt: values['lastCandidateAt'] as int? ?? 0,
      backgroundRestricted: values['backgroundRestricted'] as bool?,
      ignoringBatteryOptimizations:
          values['ignoringBatteryOptimizations'] as bool?,
      manufacturer: values['manufacturer'] as String? ?? '',
    );
  }

  String get connectionStatus {
    if (!notificationAccessGranted) return '未授权';
    if (listenerCurrentlyConnected == true) return '系统已连接';
    if (listenerReportedDisconnect) return '连接中断';
    return switch (status) {
      'connected' => '最近已连接',
      'disconnected' => '连接中断',
      _ => '等待系统连接',
    };
  }
}

Future<List<String>> _readCategories() async {
  try {
    final categories = await _notificationChannel.invokeListMethod<String>(
      'listCategories',
    );
    if (categories == null || categories.isEmpty) return _defaultCategories;
    return categories;
  } on MissingPluginException {
    return _defaultCategories;
  } on PlatformException {
    return _defaultCategories;
  }
}

Future<bool> _saveCategories(List<String> categories) async {
  try {
    final saved = await _notificationChannel.invokeMethod<bool>(
      'saveCategories',
      categories,
    );
    return saved ?? false;
  } on MissingPluginException {
    return true;
  } on PlatformException {
    return false;
  }
}

Future<List<Map<String, String>>> _readMerchantMappings() async {
  try {
    final mappings = await _notificationChannel.invokeListMethod<dynamic>(
      'listMerchantMappings',
    );
    return mappings
            ?.whereType<Map>()
            .map(
              (mapping) => Map<String, String>.from(
                mapping.map((key, value) => MapEntry('$key', '$value')),
              ),
            )
            .where(
              (mapping) =>
                  (mapping['keyword'] ?? '').trim().isNotEmpty &&
                  (mapping['category'] ?? '').trim().isNotEmpty,
            )
            .toList() ??
        [];
  } on MissingPluginException {
    return [];
  } on PlatformException {
    return [];
  }
}

Future<bool> _saveMerchantMappings(List<Map<String, String>> mappings) async {
  try {
    final saved = await _notificationChannel.invokeMethod<bool>(
      'saveMerchantMappings',
      mappings,
    );
    return saved ?? false;
  } on MissingPluginException {
    return true;
  } on PlatformException {
    return false;
  }
}

class MyApp extends StatelessWidget {
  const MyApp({super.key, this.initialEntries = const []});

  final List<LedgerEntry> initialEntries;

  @override
  Widget build(BuildContext context) {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: _brand,
      brightness: Brightness.light,
      surface: _surface,
    );
    return MaterialApp(
      title: '小账本',
      debugShowCheckedModeBanner: false,
      locale: const Locale('zh', 'CN'),
      supportedLocales: const [Locale('zh', 'CN')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: ThemeData(
        colorScheme: colorScheme.copyWith(
          primary: _brand,
          onPrimary: Colors.white,
          surface: _surface,
          onSurface: _ink,
        ),
        scaffoldBackgroundColor: _surface,
        useMaterial3: true,
        fontFamily: 'sans',
        appBarTheme: const AppBarTheme(
          backgroundColor: _surface,
          foregroundColor: _ink,
          elevation: 0,
          centerTitle: false,
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: _surface,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.all(Radius.circular(14)),
            borderSide: BorderSide(color: _divider),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.all(Radius.circular(14)),
            borderSide: BorderSide(color: _divider),
          ),
          focusedBorder: const OutlineInputBorder(
            borderRadius: BorderRadius.all(Radius.circular(14)),
            borderSide: BorderSide(color: _brand, width: 2),
          ),
        ),
      ),
      home: LedgerShell(initialEntries: initialEntries),
    );
  }
}

enum EntrySource { automatic, manual }

enum EntryType { expense, income, refund }

class LedgerEntry {
  const LedgerEntry({
    required this.merchant,
    required this.amount,
    required this.category,
    required this.time,
    required this.channel,
    required this.source,
    this.pending = false,
    this.type = EntryType.expense,
    this.note = '',
    this.candidateKey,
    this.id,
    this.timeEpochMillis,
  });

  final String merchant;
  final double amount;
  final String category;
  final String time;
  final String channel;
  final EntrySource source;
  final bool pending;
  final EntryType type;
  final String note;
  final String? candidateKey;
  final String? id;
  final int? timeEpochMillis;
}

Color _colorForCategory(String category) => switch (category) {
  '餐饮' => _expense,
  '交通' => const Color(0xFF4B88A2),
  '购物' => const Color(0xFF9471B5),
  '娱乐' => const Color(0xFFC49145),
  _ => _brand,
};

IconData _categoryIcon(String category) => switch (category) {
  '餐饮' => Icons.restaurant_rounded,
  '交通' => Icons.directions_car_rounded,
  '购物' => Icons.shopping_bag_rounded,
  '娱乐' => Icons.movie_rounded,
  '住房' => Icons.home_rounded,
  '医疗' => Icons.medical_services_rounded,
  '教育' => Icons.school_rounded,
  _ => Icons.more_horiz_rounded,
};

class LedgerShell extends StatefulWidget {
  const LedgerShell({super.key, this.initialEntries = const []});

  final List<LedgerEntry> initialEntries;

  @override
  State<LedgerShell> createState() => _LedgerShellState();
}

class _LedgerShellState extends State<LedgerShell> with WidgetsBindingObserver {
  int _selectedIndex = 0;
  bool _notificationEnabled = false;
  NotificationDiagnostics _listenerDiagnostics =
      const NotificationDiagnostics();
  bool _restoringNotificationListener = false;
  bool _autoRecordEnabled = true;
  int _autoRecordPreferenceRevision = 0;
  bool _syncingCandidates = false;
  bool _checkingForUpdates = false;
  bool _pendingUpdateInstallPermission = false;
  String _appVersion = '1.0.3';
  String _updateStatus = '点击检查 GitHub 最新版本';
  double? _updateProgress;
  bool _downloadingUpdate = false;
  Map<String, dynamic>? _availableUpdate;
  late DateTime _selectedAnalysisMonth = _monthStart(DateTime.now());
  late final Timer _candidateSyncTimer;
  final List<LedgerEntry> _entries = [];
  List<String> _categories = _defaultCategories;
  List<Map<String, String>> _merchantMappings = [];

  @override
  void initState() {
    super.initState();
    _entries.addAll(widget.initialEntries);
    WidgetsBinding.instance.addObserver(this);
    _refreshNotificationAccess();
    _refreshListenerDiagnostics();
    _refreshAutoRecordPreference();
    _loadAppVersion();
    _restoreCategorizationSettings();
    _candidateSyncTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
        _syncPaymentCandidates();
        _refreshListenerDiagnostics();
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkForUpdatesAutomatically();
    });
  }

  Future<void> _checkForUpdatesAutomatically() async {
    try {
      final shouldCheck = await _notificationChannel.invokeMethod<bool>(
        'shouldCheckAppUpdateAutomatically',
      );
      if (shouldCheck == true && mounted) {
        await _checkForUpdates(automatic: true);
      }
    } on MissingPluginException {
      // App updates are available only in the native Android application.
    } on PlatformException {
      // Update checking must not interrupt ledger use.
    }
  }

  Future<void> _restoreCategorizationSettings() async {
    final settings = await Future.wait<Object>([
      _readCategories(),
      _readMerchantMappings(),
    ]);
    await _restoreSavedEntries();
    if (!mounted) return;
    setState(() {
      _categories = settings[0] as List<String>;
      _merchantMappings = settings[1] as List<Map<String, String>>;
    });
    await _syncPaymentCandidates();
  }

  Future<void> _loadAppVersion() async {
    try {
      final packageInfo = await PackageInfo.fromPlatform();
      if (mounted) setState(() => _appVersion = packageInfo.version);
    } on PlatformException {
      // Keep the package version fallback if platform metadata is unavailable.
    }
  }

  Future<void> _checkForUpdates({bool automatic = false}) async {
    if (_checkingForUpdates) return;
    setState(() {
      _checkingForUpdates = true;
      _updateStatus = '正在检查更新…';
    });
    try {
      final result = await _notificationChannel
          .invokeMapMethod<String, dynamic>('checkForAppUpdate');
      if (!mounted) return;
      if (automatic) {
        unawaited(
          _notificationChannel.invokeMethod<void>(
            'markAutomaticAppUpdateCheckComplete',
          ),
        );
      }
      setState(() {
        _availableUpdate = result?['available'] == true ? result : null;
        _updateStatus = switch (result?['status']) {
          'available' => '发现新版本 ${result?['versionName'] ?? ''}',
          'current' => '已是最新版本',
          'unavailable' => '暂时无法连接更新服务，可稍后重试',
          _ => '更新服务暂不可用，可稍后重试',
        };
      });
    } on MissingPluginException {
      if (mounted) setState(() => _updateStatus = '请安装 Android 版本后检查更新');
    } on PlatformException {
      if (mounted) setState(() => _updateStatus = '检查失败，可稍后重试');
    } finally {
      if (mounted) setState(() => _checkingForUpdates = false);
    }
  }

  Future<void> _downloadAndInstallUpdate() async {
    final update = _availableUpdate;
    if (update == null) return;
    final accepted = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('更新到 ${update['versionName']}？'),
        content: SingleChildScrollView(
          child: Text(
            '${_formatUpdateSize(update['sizeBytes'])}\n\n'
            '${(update['releaseNotes'] as String?)?.trim().isNotEmpty == true ? update['releaseNotes'] : '此版本没有更新说明。'}',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('稍后'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('下载并安装'),
          ),
        ],
      ),
    );
    if (accepted != true || !mounted) return;
    setState(() {
      _updateStatus = '正在准备下载…';
      _updateProgress = 0;
      _downloadingUpdate = true;
    });
    final progressTimer = Timer.periodic(const Duration(milliseconds: 400), (
      _,
    ) {
      _refreshUpdateDownloadProgress();
    });
    try {
      final result = await _notificationChannel
          .invokeMapMethod<String, dynamic>('downloadAndInstallUpdate', update);
      if (!mounted) return;
      if (result?['status'] == 'permission_required') {
        _pendingUpdateInstallPermission = true;
        setState(() => _updateStatus = '请允许小账本安装外部应用，返回后继续');
        await _notificationChannel.invokeMethod<bool>(
          'requestUpdateInstallPermission',
        );
      } else {
        setState(() => _updateStatus = '已交给 Android 安装程序，请确认安装');
      }
    } on PlatformException catch (error) {
      if (!mounted) return;
      final message = switch (error.code) {
        'install_permission_required' => '请允许小账本安装外部应用后重试',
        'download_failed' when error.message?.contains('cancelled') == true =>
          '下载已取消',
        'download_failed' => '下载失败，可检查网络后重试',
        'verification_failed' => '安装包校验失败，已取消安装',
        _ => '暂时无法启动安装，请稍后重试',
      };
      setState(() => _updateStatus = message);
    } finally {
      progressTimer.cancel();
      _downloadingUpdate = false;
      if (mounted) setState(() => _updateProgress = null);
    }
  }

  Future<void> _refreshUpdateDownloadProgress() async {
    if (!_downloadingUpdate) return;
    try {
      final progress = await _notificationChannel
          .invokeMapMethod<String, dynamic>('appUpdateDownloadProgress');
      if (!mounted || progress == null) return;
      final downloaded = (progress['downloadedBytes'] as num?)?.toDouble() ?? 0;
      final total = (progress['totalBytes'] as num?)?.toDouble() ?? 0;
      setState(() {
        _updateProgress = total > 0 ? (downloaded / total).clamp(0, 1) : null;
        if (total > 0) {
          _updateStatus =
              '正在下载 ${(downloaded / (1024 * 1024)).toStringAsFixed(1)} / ${(total / (1024 * 1024)).toStringAsFixed(1)} MB';
        }
      });
    } on PlatformException {
      // Keep the existing status if progress is temporarily unavailable.
    }
  }

  Future<void> _cancelUpdateDownload() async {
    try {
      await _notificationChannel.invokeMethod<void>('cancelAppUpdateDownload');
    } on PlatformException {
      // The download can still be cancelled by dismissing the progress action.
    }
  }

  String _formatUpdateSize(dynamic value) {
    if (value is! num || value <= 0) return '安装包大小未知';
    final megabytes = value / (1024 * 1024);
    return '${megabytes.toStringAsFixed(1)} MB';
  }

  Future<void> _openVerifiedUpdateInstaller() async {
    _pendingUpdateInstallPermission = false;
    try {
      final opened = await _notificationChannel.invokeMethod<bool>(
        'openUpdateInstaller',
      );
      if (mounted) {
        setState(
          () => _updateStatus = opened == true
              ? '已交给 Android 安装程序，请确认安装'
              : '仍缺少安装权限，可重新下载后重试',
        );
      }
    } on PlatformException {
      if (mounted) setState(() => _updateStatus = '无法启动系统安装程序，请稍后重试');
    }
  }

  Future<void> _openAppReleasePage() async {
    try {
      await _notificationChannel.invokeMethod<bool>('openAppReleasePage');
    } on PlatformException {
      if (mounted) setState(() => _updateStatus = '无法打开浏览器，请稍后重试');
    }
  }

  @override
  void dispose() {
    _candidateSyncTimer.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshNotificationAccess();
      _refreshListenerDiagnostics();
      _refreshAutoRecordPreference();
      _syncPaymentCandidates();
      _checkForUpdatesAutomatically();
      if (_pendingUpdateInstallPermission) _openVerifiedUpdateInstaller();
    }
  }

  Future<void> _refreshAutoRecordPreference() async {
    final revision = _autoRecordPreferenceRevision;
    try {
      final enabled = await _notificationChannel.invokeMethod<bool>(
        'isAutoRecordEnabled',
      );
      if (mounted &&
          enabled != null &&
          revision == _autoRecordPreferenceRevision) {
        setState(() => _autoRecordEnabled = enabled);
      }
    } on MissingPluginException {
      // Non-Android targets default to automatic recording being enabled.
    } on PlatformException {
      // Keep the default enabled state if the native preference cannot be read.
    }
  }

  Future<void> _setAutoRecordPreference(bool enabled) async {
    final revision = ++_autoRecordPreferenceRevision;
    try {
      final saved = await _notificationChannel.invokeMethod<bool>(
        'setAutoRecordEnabled',
        enabled,
      );
      if (saved == false) {
        if (mounted) _showSnack('自动入账设置暂未保存');
        return;
      }
    } on MissingPluginException {
      // Keep the switch usable in Flutter tests and non-Android previews.
      if (mounted && revision == _autoRecordPreferenceRevision) {
        setState(() => _autoRecordEnabled = enabled);
      }
      return;
    } on PlatformException {
      if (mounted) _showSnack('自动入账设置暂未保存');
      return;
    }

    if (mounted && revision == _autoRecordPreferenceRevision) {
      setState(() => _autoRecordEnabled = enabled);
    }
  }

  Future<void> _syncPaymentCandidates() async {
    if (_syncingCandidates) return;
    _syncingCandidates = true;
    try {
      final candidates = await _notificationChannel.invokeListMethod<dynamic>(
        'listPaymentCandidates',
      );
      if (!mounted || candidates == null) return;

      final entries = <LedgerEntry>[];
      for (final rawCandidate in candidates) {
        if (rawCandidate is! Map) continue;
        final candidate = Map<String, dynamic>.from(rawCandidate);
        if (candidate['status'] == 'IGNORED') continue;
        final dedupeKey = candidate['dedupeKey'] as String?;
        if (dedupeKey == null ||
            _entries.any((entry) => entry.candidateKey == dedupeKey)) {
          continue;
        }
        final entry = _entryFromCandidate(candidate, dedupeKey);
        if (entry != null) entries.add(entry);
      }

      if (entries.isNotEmpty && mounted) {
        setState(() => _entries.insertAll(0, entries));
      }
    } on MissingPluginException {
      // Flutter tests and non-Android targets do not have the native bridge.
    } on PlatformException {
      // Keep previously loaded records visible if the native read fails.
    } finally {
      _syncingCandidates = false;
    }
  }

  Future<void> _restoreSavedEntries() async {
    try {
      final savedEntries = await _notificationChannel.invokeListMethod<dynamic>(
        'listLedgerEntries',
      );
      if (!mounted || savedEntries == null) return;

      final restored = savedEntries
          .whereType<Map>()
          .map((entry) => Map<String, dynamic>.from(entry))
          .map(_entryFromSavedMap)
          .whereType<LedgerEntry>()
          .where(
            (entry) => !_entries.any(
              (existing) =>
                  (entry.candidateKey != null &&
                      existing.candidateKey == entry.candidateKey) ||
                  (entry.id != null && existing.id == entry.id),
            ),
          )
          .toList();
      if (restored.isNotEmpty) {
        setState(() => _entries.insertAll(0, restored));
      }
    } on MissingPluginException {
      // Flutter tests and non-Android targets do not have the native bridge.
    } on PlatformException {
      // Keep the current ledger available if local restoration fails.
    }
  }

  LedgerEntry? _entryFromSavedMap(Map<String, dynamic> saved) {
    final amount = saved['amount'];
    if (amount is! num) return null;
    final source = saved['source'] == 'automatic'
        ? EntrySource.automatic
        : EntrySource.manual;
    final time = saved['time'] as String? ?? '刚刚';
    final id = saved['id'] as String?;
    var timestamp = (saved['timeEpochMillis'] as num?)?.toInt();
    if (timestamp == null &&
        source == EntrySource.manual &&
        time == '刚刚' &&
        id != null &&
        id.length == 16) {
      // Legacy manual entries used their creation time in microseconds as the ID.
      final createdAt = int.tryParse(id);
      if (createdAt != null && createdAt > 0) timestamp = createdAt ~/ 1000;
    }
    return LedgerEntry(
      merchant: saved['merchant'] as String? ?? '未命名记录',
      amount: amount.toDouble(),
      category: saved['category'] as String? ?? '其他',
      time: time,
      channel: saved['channel'] as String? ?? '手动添加',
      source: source,
      pending: saved['pending'] == true,
      type: switch (saved['type']) {
        'income' => EntryType.income,
        'refund' => EntryType.refund,
        _ => EntryType.expense,
      },
      note: saved['note'] as String? ?? '',
      candidateKey: saved['candidateKey'] as String?,
      id: id,
      timeEpochMillis: timestamp,
    );
  }

  Future<void> _persistLedgerEntries() async {
    final savedEntries = _entries
        .where(
          (entry) =>
              !entry.pending &&
              (entry.source == EntrySource.manual ||
                  entry.candidateKey != null),
        )
        .map(_entryToSavedMap)
        .toList();
    try {
      final saved = await _notificationChannel.invokeMethod<bool>(
        'saveLedgerEntries',
        {'entries': savedEntries},
      );
      if (saved == false && mounted) _showSnack('本地账本暂未保存成功');
    } on MissingPluginException {
      // Flutter tests and non-Android targets do not have the native bridge.
    } on PlatformException {
      if (mounted) _showSnack('本地账本暂未保存成功');
    }
  }

  Map<String, dynamic> _entryToSavedMap(LedgerEntry entry) => {
    'id': entry.id ?? entry.candidateKey,
    'merchant': entry.merchant,
    'amount': entry.amount,
    'category': entry.category,
    'time': entry.time,
    'channel': entry.channel,
    'source': entry.source.name,
    'pending': entry.pending,
    'type': entry.type.name,
    'note': entry.note,
    'candidateKey': entry.candidateKey,
    'timeEpochMillis': entry.timeEpochMillis,
  };

  LedgerEntry? _entryFromCandidate(
    Map<String, dynamic> candidate,
    String dedupeKey,
  ) {
    final amountCents = candidate['amountCents'];
    if (amountCents is! num || amountCents <= 0) return null;

    final sourcePackage = candidate['sourcePackage'] as String? ?? '';
    final sourceText = '${candidate['title'] ?? ''} ${candidate['text'] ?? ''}'
        .trim();
    final channel = switch (sourcePackage) {
      'com.tencent.mm' => '微信支付',
      'com.eg.android.AlipayGphone' => '支付宝',
      'com.meituan.android.takeout' => '美团外卖',
      'com.sankuai.meituan' => '美团',
      'me.ele' => '饿了么',
      'com.jingdong.app.mall' => '京东',
      'com.taobao.taobao' => '淘宝',
      'com.xunmeng.pinduoduo' => '拼多多',
      'com.ss.android.ugc.aweme' => '抖音',
      'com.suning.mobile.ebuy' => '苏宁易购',
      _ => '其他应用',
    };
    final merchant = _merchantFromCandidate(
      candidate['title'] as String? ?? '',
      candidate['text'] as String? ?? '',
      channel,
    );
    final category = _categoryFromCandidate(sourceText, merchant);
    final candidateTimestamp = candidate['postedAt'];
    final postedAt = candidateTimestamp is num && candidateTimestamp > 0
        ? candidateTimestamp.toInt()
        : null;
    final time = postedAt == null
        ? '刚刚'
        : _formatEntryTime(DateTime.fromMillisecondsSinceEpoch(postedAt));
    final direction = candidate['direction'] as String? ?? 'UNKNOWN';

    return LedgerEntry(
      merchant: merchant,
      amount: amountCents.toDouble() / 100,
      category: category,
      time: time,
      channel: channel,
      source: EntrySource.automatic,
      pending: candidate['status'] == 'PENDING',
      type: switch (direction) {
        'INCOME' => EntryType.income,
        'REFUND' => EntryType.refund,
        _ => EntryType.expense,
      },
      note: sourceText,
      candidateKey: dedupeKey,
      timeEpochMillis: postedAt,
    );
  }

  String _merchantFromCandidate(String title, String text, String channel) {
    final cleanTitle = title.trim();
    if (cleanTitle.isNotEmpty && !_isGenericPaymentText(cleanTitle, channel)) {
      return cleanTitle.length > 24
          ? '${cleanTitle.substring(0, 24)}…'
          : cleanTitle;
    }

    final merchantMatch = RegExp(
      r'(?:向|支付给|付款给|商户[：:])\s*[【「]?([^】」,，。；;\s]{1,24})',
    ).firstMatch(text);
    final merchant = merchantMatch?.group(1)?.trim() ?? '';
    if (merchant.isNotEmpty) return merchant;
    return channel;
  }

  bool _isGenericPaymentText(String text, String channel) {
    return text == channel ||
        text == '微信支付' ||
        text == '支付宝' ||
        text == '支付成功' ||
        text == '付款成功' ||
        text == '交易提醒' ||
        text == '收款成功' ||
        text.startsWith('你有一笔');
  }

  String _categoryFromCandidate(String text, String merchant) {
    final matchedMappings =
        _merchantMappings
            .where(
              (mapping) =>
                  text.toLowerCase().contains(
                    (mapping['keyword'] ?? '').toLowerCase(),
                  ) ||
                  merchant.toLowerCase().contains(
                    (mapping['keyword'] ?? '').toLowerCase(),
                  ),
            )
            .toList()
          ..sort(
            (first, second) => (second['keyword']?.length ?? 0).compareTo(
              first['keyword']?.length ?? 0,
            ),
          );
    if (matchedMappings.isNotEmpty) {
      return matchedMappings.first['category'] ?? '其他';
    }
    if (RegExp(r'餐|外卖|咖啡|奶茶|餐厅|美食|超市|盒马|便利店|美团|饿了么').hasMatch(text)) {
      return '餐饮';
    }
    if (RegExp(r'滴滴|打车|地铁|公交|出行|加油|停车|高德').hasMatch(text)) {
      return '交通';
    }
    if (RegExp(r'淘宝|天猫|京东|拼多多|购物|商城|买').hasMatch(text)) {
      return '购物';
    }
    if (RegExp(r'电影|音乐|游戏|会员|娱乐|视频').hasMatch(text)) {
      return '娱乐';
    }
    if (RegExp(r'医院|药店|医疗|诊所').hasMatch(text)) return '医疗';
    if (RegExp(r'培训|课程|学校|教育|学费').hasMatch(text)) return '教育';
    if (RegExp(r'房租|物业|水费|电费|燃气|住房').hasMatch(text)) return '住房';
    return '其他';
  }

  String _formatEntryTime(DateTime time) {
    final now = DateTime.now();
    final hour = time.hour.toString().padLeft(2, '0');
    final minute = time.minute.toString().padLeft(2, '0');
    if (DateUtils.isSameDay(time, now)) return '今天 $hour:$minute';
    final year = time.year == now.year ? '' : '${time.year}年';
    return '$year${time.month}月${time.day}日 $hour:$minute';
  }

  Future<bool> _updateCandidateStatus(LedgerEntry entry, String status) async {
    final candidateKey = entry.candidateKey;
    if (candidateKey == null) return true;
    try {
      final updated = await _notificationChannel.invokeMethod<bool>(
        'updatePaymentStatus',
        {'dedupeKey': candidateKey, 'status': status},
      );
      return updated ?? false;
    } on MissingPluginException {
      // Demo records do not have a native notification candidate.
      return true;
    } on PlatformException {
      if (mounted) _showSnack('通知状态暂未同步，请稍后重试');
      return false;
    }
  }

  Future<void> _refreshNotificationAccess() async {
    try {
      final enabled = await _notificationChannel.invokeMethod<bool>(
        'isNotificationAccessGranted',
      );
      if (mounted && enabled != null) {
        setState(() => _notificationEnabled = enabled);
      }
    } on MissingPluginException {
      // Flutter tests and non-Android targets do not have the native bridge.
    } on PlatformException {
      // Keep the UI usable if the system settings API is unavailable.
    }
  }

  Future<void> _refreshListenerDiagnostics() async {
    try {
      final values = await _notificationChannel
          .invokeMapMethod<dynamic, dynamic>('listenerDiagnostics');
      if (!mounted || values == null) return;
      final diagnostics = NotificationDiagnostics.fromMap(values);
      setState(() {
        _listenerDiagnostics = diagnostics;
        _notificationEnabled = diagnostics.notificationAccessGranted;
      });
    } on MissingPluginException {
      // Flutter tests and non-Android targets do not have the native bridge.
    } on PlatformException {
      // Keep previously loaded diagnostics visible if the native read fails.
    }
  }

  Future<void> _restoreNotificationListener() async {
    if (_restoringNotificationListener) return;
    setState(() => _restoringNotificationListener = true);
    await _refreshListenerDiagnostics();
    if (!mounted) return;

    if (_listenerDiagnostics.listenerCurrentlyConnected == true) {
      _showSnack('通知读取服务已连接');
    } else if (!_listenerDiagnostics.notificationAccessGranted) {
      _showSnack('请先重新授予通知访问权限');
      await _openNotificationSettings();
    } else {
      _showSnack('请在详情页关闭再开启通知访问，返回后重新检查');
      await _openNotificationSettings();
    }
    if (mounted) setState(() => _restoringNotificationListener = false);
  }

  Future<void> _openAppSettings() async {
    await _openNativeSettings('openAppSettings', '暂时无法打开应用信息');
  }

  Future<void> _openBatterySettings() async {
    await _openNativeSettings('openBatterySettings', '暂时无法打开电池设置');
  }

  Future<void> _openNativeSettings(String method, String errorMessage) async {
    try {
      await _notificationChannel.invokeMethod<void>(method);
    } on MissingPluginException {
      _showSnack('请在 Android 手机的系统设置中查看');
    } on PlatformException {
      _showSnack(errorMessage);
    }
  }

  Future<void> _openNotificationSettings() async {
    try {
      await _notificationChannel.invokeMethod<void>(
        'openNotificationAccessSettings',
      );
    } on MissingPluginException {
      _showSnack('请在 Android 手机上开启通知访问权限');
    } on PlatformException {
      _showSnack('暂时无法打开系统设置');
    }
  }

  List<LedgerEntry> get _pendingEntries =>
      _entries.where((entry) => entry.pending).toList();

  double get _monthlyExpense => _entries
      .where(
        (entry) =>
            !entry.pending &&
            _entryBelongsToMonth(entry, _monthStart(DateTime.now())),
      )
      .fold(0.0, (total, entry) {
        return switch (entry.type) {
          EntryType.expense => total + entry.amount,
          EntryType.refund => total - entry.amount,
          EntryType.income => total,
        };
      });

  double get _monthlyIncome => _entries
      .where(
        (entry) =>
            !entry.pending &&
            entry.type == EntryType.income &&
            _entryBelongsToMonth(entry, _monthStart(DateTime.now())),
      )
      .fold(0, (total, entry) => total + entry.amount);

  double get _monthlyBalance => _monthlyIncome - _monthlyExpense;

  DateTime _weekStart(DateTime date) =>
      DateTime(date.year, date.month, date.day - date.weekday + 1);

  double _expenseForDay(DateTime day) => _entries
      .where(
        (entry) =>
            !entry.pending && DateUtils.isSameDay(_entryDate(entry), day),
      )
      .fold(0.0, (total, entry) {
        return switch (entry.type) {
          EntryType.expense => total + entry.amount,
          EntryType.refund => total - entry.amount,
          EntryType.income => total,
        };
      });

  double _expenseForMonth(DateTime month) => _entries
      .where((entry) => !entry.pending && _entryBelongsToMonth(entry, month))
      .fold(0.0, (total, entry) {
        return switch (entry.type) {
          EntryType.expense => total + entry.amount,
          EntryType.refund => total - entry.amount,
          EntryType.income => total,
        };
      });

  DateTime _monthStart(DateTime date) => DateTime(date.year, date.month);

  bool _entryBelongsToMonth(LedgerEntry entry, DateTime month) {
    final entryDate = _entryDate(entry);
    return entryDate.year == month.year && entryDate.month == month.month;
  }

  DateTime _entryDate(LedgerEntry entry) {
    final timestamp = entry.timeEpochMillis;
    if (timestamp != null) {
      return DateTime.fromMillisecondsSinceEpoch(timestamp).toLocal();
    }

    final label = entry.time;
    final now = DateTime.now();
    var date = now;
    if (label.startsWith('昨天')) {
      date = DateTime(now.year, now.month, now.day - 1);
    } else if (RegExp(r'^(?:(\d{4})年)?(\d{1,2})月(\d{1,2})日').firstMatch(label)
        case final match?) {
      final month = int.parse(match.group(2)!);
      final day = int.parse(match.group(3)!);
      final year =
          int.tryParse(match.group(1) ?? '') ??
          (month > now.month ? now.year - 1 : now.year);
      final latestValidDay = DateTime(year, month + 1, 0).day;
      date = DateTime(year, month, day.clamp(1, latestValidDay));
    }
    final clock = RegExp(r'\b([01]?\d|2[0-3]):([0-5]\d)$').firstMatch(label);
    if (clock == null) return date;
    return DateTime(
      date.year,
      date.month,
      date.day,
      int.parse(clock.group(1)!),
      int.parse(clock.group(2)!),
    );
  }

  Future<void> _selectAnalysisMonth() async {
    final currentMonth = _monthStart(DateTime.now());
    final initialMonth = _selectedAnalysisMonth;
    // Keep last year available even when it has no entries.
    var earliestYear = currentMonth.year - 1;
    for (final entry in _entries) {
      if (entry.pending) continue;
      final year = _entryDate(entry).year;
      if (year < earliestYear) earliestYear = year;
    }
    var selectedYear = initialMonth.year;
    final initialYearChip = GlobalKey();
    final month = await showModalBottomSheet<DateTime>(
      context: context,
      backgroundColor: _surface,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          final chipContext = initialYearChip.currentContext;
          if (chipContext != null) Scrollable.ensureVisible(chipContext);
        });
        return StatefulBuilder(
          builder: (context, setPickerState) => SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    '选择年月',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 8),
                  SingleChildScrollView(
                    key: const ValueKey('analysis-year-strip'),
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      spacing: 8,
                      children: [
                        for (
                          var year = currentMonth.year;
                          year >= earliestYear;
                          year--
                        )
                          ChoiceChip(
                            key: year == initialMonth.year
                                ? initialYearChip
                                : null,
                            label: Text('$year年'),
                            selected: year == selectedYear,
                            showCheckmark: false,
                            onSelected: (_) =>
                                setPickerState(() => selectedYear = year),
                            selectedColor: _brandSoft,
                            backgroundColor: _surfaceElevated,
                            side: BorderSide(
                              color: year == selectedYear ? _brand : _divider,
                            ),
                            labelStyle: TextStyle(
                              color: year == selectedYear ? _brand : _ink,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  GridView.builder(
                    primary: false,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 3,
                      mainAxisSpacing: 8,
                      crossAxisSpacing: 8,
                      mainAxisExtent:
                          36 + MediaQuery.textScalerOf(context).scale(14),
                    ),
                    itemCount: 12,
                    itemBuilder: (context, index) {
                      final monthNumber = index + 1;
                      final candidate = DateTime(selectedYear, monthNumber);
                      final selected = candidate == initialMonth;
                      final isFutureMonth = candidate.isAfter(currentMonth);
                      return OutlinedButton(
                        onPressed: isFutureMonth
                            ? null
                            : () => Navigator.of(context).pop(candidate),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: selected ? _brand : _ink,
                          backgroundColor: selected
                              ? _brandSoft
                              : _surfaceElevated,
                          disabledForegroundColor: _inkMuted,
                          padding: EdgeInsets.zero,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(13),
                          ),
                          side: BorderSide(color: selected ? _brand : _divider),
                        ),
                        child: Text('$monthNumber月'),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
    if (month == null || !mounted) return;
    setState(() => _selectedAnalysisMonth = month);
  }

  Future<void> _confirmEntry(LedgerEntry entry) async {
    final index = _entries.indexOf(entry);
    if (index < 0) return;
    final confirmedEntry = LedgerEntry(
      merchant: entry.merchant,
      amount: entry.amount,
      category: entry.category,
      time: entry.time,
      channel: entry.channel,
      source: entry.source,
      pending: false,
      type: entry.type,
      note: entry.note,
      candidateKey: entry.candidateKey,
      id: entry.id ?? entry.candidateKey,
      timeEpochMillis: entry.timeEpochMillis,
    );
    final updated = entry.candidateKey == null
        ? true
        : await _confirmPaymentCandidate(confirmedEntry);
    if (!updated) return;
    if (!mounted || index >= _entries.length || _entries[index] != entry) {
      return;
    }
    setState(() {
      _entries[index] = confirmedEntry;
    });
    _showSnack('已确认记账 · ${entry.merchant}');
    if (entry.candidateKey == null) unawaited(_persistLedgerEntries());
  }

  Future<bool> _confirmPaymentCandidate(LedgerEntry entry) async {
    final candidateKey = entry.candidateKey;
    if (candidateKey == null) return false;
    try {
      return await _notificationChannel.invokeMethod<bool>(
            'confirmPaymentCandidate',
            {'dedupeKey': candidateKey, 'entry': _entryToSavedMap(entry)},
          ) ??
          false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      if (mounted) _showSnack('确认失败，请稍后重试');
      return false;
    }
  }

  Future<void> _ignoreEntry(LedgerEntry entry) async {
    final updated = entry.candidateKey == null
        ? true
        : await _updateCandidateStatus(entry, 'IGNORED');
    if (!mounted || !updated) return;
    setState(() => _entries.remove(entry));
    _showSnack('已忽略这笔通知');
  }

  void _showSnack(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 3),
          backgroundColor: _ink,
        ),
      );
  }

  Future<void> _openManualEntry() async {
    final result = await showModalBottomSheet<_NewEntry>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: _surfaceElevated,
      showDragHandle: true,
      builder: (context) => _ManualEntrySheet(categories: _categories),
    );
    if (result == null || !mounted) return;
    final now = DateTime.now();
    final transactionTime = result.transactionTime ?? now;
    setState(() {
      _entries.insert(
        0,
        LedgerEntry(
          merchant: result.merchant,
          amount: result.amount,
          category: result.category,
          time: _formatEntryTime(transactionTime),
          channel: '手动添加',
          source: EntrySource.manual,
          type: result.type,
          note: result.note,
          id: now.microsecondsSinceEpoch.toString(),
          timeEpochMillis: transactionTime.millisecondsSinceEpoch,
        ),
      );
    });
    _showSnack(
      _monthStart(transactionTime) == _monthStart(now)
          ? '已添加到本月账本'
          : '已添加到${transactionTime.year}年${transactionTime.month}月账本',
    );
    unawaited(_persistLedgerEntries());
  }

  Future<void> _editEntry(LedgerEntry entry) async {
    if (entry.pending) return;
    final result = await showModalBottomSheet<_NewEntry>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: _surfaceElevated,
      showDragHandle: true,
      builder: (context) => _ManualEntrySheet(
        categories: _categories,
        initialEntry: entry,
        initialTime: _entryDate(entry),
      ),
    );
    if (result == null || !mounted) return;
    final index = _entries.indexOf(entry);
    if (index < 0) return;
    final transactionTime = result.transactionTime;
    setState(() {
      _entries[index] = LedgerEntry(
        merchant: result.merchant,
        amount: result.amount,
        category: result.category,
        time: transactionTime == null
            ? entry.time
            : _formatEntryTime(transactionTime),
        channel: entry.channel,
        source: entry.source,
        pending: entry.pending,
        type: result.type,
        note: result.note,
        candidateKey: entry.candidateKey,
        id: entry.id,
        timeEpochMillis:
            transactionTime?.millisecondsSinceEpoch ?? entry.timeEpochMillis,
      );
    });
    _showSnack('记录已更新');
    unawaited(_persistLedgerEntries());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _selectedIndex,
        children: [
          _buildLedgerPage(),
          _buildAnalysisPage(),
          _buildSettingsPage(),
        ],
      ),
      floatingActionButton: _selectedIndex == 0
          ? FloatingActionButton.extended(
              onPressed: _openManualEntry,
              backgroundColor: _brand,
              foregroundColor: Colors.white,
              elevation: 4,
              icon: const Icon(Icons.add_rounded),
              label: const Text(
                '记一笔',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            )
          : null,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) =>
            setState(() => _selectedIndex = index),
        backgroundColor: _surfaceElevated,
        indicatorColor: _brandSoft,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.receipt_long_outlined),
            selectedIcon: Icon(Icons.receipt_long_rounded),
            label: '账本',
          ),
          NavigationDestination(
            icon: Icon(Icons.insights_outlined),
            selectedIcon: Icon(Icons.insights_rounded),
            label: '分析',
          ),
          NavigationDestination(
            icon: Icon(Icons.tune_outlined),
            selectedIcon: Icon(Icons.tune_rounded),
            label: '设置',
          ),
        ],
      ),
    );
  }

  Widget _pageHeader({
    required String title,
    required String subtitle,
    Widget? trailing,
  }) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  subtitle,
                  style: const TextStyle(color: _inkMuted, fontSize: 14),
                ),
              ],
            ),
          ),
          if (trailing != null) trailing,
        ],
      ),
    );
  }

  Widget _buildLedgerPage() {
    return SafeArea(
      child: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: _pageHeader(
              title: '我的账本',
              subtitle:
                  '${DateTime.now().year}年${DateTime.now().month}月 · 本月概览',
              trailing: IconButton(
                onPressed: () => _showSnack('搜索功能即将上线'),
                icon: const Icon(Icons.search_rounded),
                tooltip: '搜索记录',
              ),
            ),
          ),
          SliverToBoxAdapter(child: _summaryCard()),
          if (_pendingEntries.isNotEmpty)
            SliverToBoxAdapter(child: _pendingCard(_pendingEntries.first)),
          SliverToBoxAdapter(child: _weeklyExpenseCard()),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 10),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      '最近记录',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () => _showSnack('已显示全部记录'),
                    child: const Text('查看全部'),
                  ),
                ],
              ),
            ),
          ),
          if (_entries.isEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(32, 22, 32, 110),
                child: Column(
                  children: [
                    Icon(
                      Icons.receipt_long_outlined,
                      size: 38,
                      color: _inkMuted.withValues(alpha: 0.65),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      '还没有账目',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      '开启支付通知读取，或手动记下第一笔',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: _inkMuted, fontSize: 13),
                    ),
                  ],
                ),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 110),
              sliver: SliverList.builder(
                itemCount: _entries.length,
                itemBuilder: (context, index) => _entryTile(_entries[index]),
              ),
            ),
        ],
      ),
    );
  }

  Widget _weeklyExpenseCard() {
    final now = DateTime.now();
    final weekStart = _weekStart(now);
    final dailyExpenses = List.generate(
      7,
      (index) => _expenseForDay(weekStart.add(Duration(days: index))),
    );
    final weeklyExpense = dailyExpenses.fold(
      0.0,
      (total, amount) => total + amount,
    );
    final chartMaximum = dailyExpenses.fold<double>(
      0,
      (maximum, amount) => amount > maximum ? amount : maximum,
    );
    final weekEnd = weekStart.add(const Duration(days: 6));
    final dateRange =
        '${weekStart.month}月${weekStart.day}日 — '
        '${weekEnd.month}月${weekEnd.day}日';
    const weekdays = ['一', '二', '三', '四', '五', '六', '日'];

    return Container(
      margin: const EdgeInsets.fromLTRB(20, 18, 20, 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _surfaceElevated,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const Expanded(
                child: Text(
                  '本周花销',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                ),
              ),
              Text(
                '¥${weeklyExpense.toStringAsFixed(2)}',
                style: const TextStyle(
                  color: _ink,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Align(
            alignment: Alignment.centerRight,
            child: Text(
              dateRange,
              style: const TextStyle(color: _inkMuted, fontSize: 12),
            ),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.fromLTRB(8, 12, 8, 10),
            decoration: BoxDecoration(
              color: _surface,
              borderRadius: BorderRadius.circular(19),
            ),
            child: SizedBox(
              height: 139,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var index = 0; index < weekdays.length; index++)
                    Expanded(
                      child: _weeklyDayColumn(
                        weekday: weekdays[index],
                        amount: dailyExpenses[index],
                        maximum: chartMaximum,
                        date: weekStart.add(Duration(days: index)),
                        isToday: DateUtils.isSameDay(
                          weekStart.add(Duration(days: index)),
                          now,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _weeklyDayColumn({
    required String weekday,
    required double amount,
    required double maximum,
    required DateTime date,
    required bool isToday,
  }) {
    final hasExpense = amount.abs() >= 0.005;
    final barHeight = !hasExpense
        ? 8.0
        : 20 + 62 * (amount.abs() / (maximum > 0 ? maximum : 1));
    final amountLabel = !hasExpense
        ? '—'
        : amount.abs() >= 10000
        ? '${(amount / 10000).toStringAsFixed(1)}万'
        : amount.abs() >= 1000
        ? '${(amount / 1000).toStringAsFixed(1)}k'
        : amount == amount.roundToDouble()
        ? amount.toStringAsFixed(0)
        : amount.toStringAsFixed(1);

    return Semantics(
      label: '${date.month}月${date.day}日周$weekday',
      value: hasExpense ? '净支出 ${amount.toStringAsFixed(2)} 元' : '无支出',
      child: Tooltip(
        message: hasExpense ? '¥${amount.toStringAsFixed(2)}' : '无支出',
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 1),
          child: Column(
            children: [
              SizedBox(
                height: 18,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    amountLabel,
                    style: TextStyle(
                      color: hasExpense ? _brand : _inkMuted,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              const Spacer(),
              AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                width: 22,
                height: barHeight,
                decoration: BoxDecoration(
                  color: isToday ? _brand : _brand.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              const Spacer(),
              SizedBox(
                height: 18,
                child: Text(
                  weekday,
                  style: TextStyle(
                    color: isToday ? _brand : _inkMuted,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _summaryCard() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20),
      padding: const EdgeInsets.fromLTRB(20, 19, 20, 18),
      decoration: BoxDecoration(
        color: _brand,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: _brand.withValues(alpha: 0.18),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  '本月支出',
                  style: TextStyle(color: Colors.white70, fontSize: 14),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.13),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.calendar_today_rounded,
                      size: 13,
                      color: Colors.white,
                    ),
                    SizedBox(width: 5),
                    Text(
                      '${DateTime.now().month}月',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '¥${_monthlyExpense.toStringAsFixed(2)}',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 32,
              fontWeight: FontWeight.w800,
              letterSpacing: -1,
            ),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              _summaryMetric('本月收入', '¥${_monthlyIncome.toStringAsFixed(2)}'),
              const SizedBox(width: 32),
              _summaryMetric('结余', '¥${_monthlyBalance.toStringAsFixed(2)}'),
              const Spacer(),
            ],
          ),
        ],
      ),
    );
  }

  Widget _summaryMetric(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(color: Colors.white60, fontSize: 12),
        ),
        const SizedBox(height: 3),
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }

  Widget _pendingCard(LedgerEntry entry) {
    return Container(
      margin: const EdgeInsets.fromLTRB(20, 16, 20, 0),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _pendingSoft,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFEEDDBA)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.7),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.auto_awesome_rounded,
                  color: _pending,
                  size: 20,
                ),
              ),
              const SizedBox(width: 11),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '有一笔待确认',
                      style: TextStyle(
                        color: _pending,
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      '通知已识别，确认后会加入账本',
                      style: TextStyle(color: Color(0xFF87621E), fontSize: 12),
                    ),
                  ],
                ),
              ),
              Text(
                '¥${entry.amount.toStringAsFixed(2)}',
                style: const TextStyle(
                  color: _ink,
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 13),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.65),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                CategoryIcon(category: entry.category, size: 34),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        entry.merchant,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${entry.time} · ${entry.channel}',
                        style: const TextStyle(color: _inkMuted, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                Text(
                  entry.category,
                  style: const TextStyle(color: _inkMuted, fontSize: 12),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => _ignoreEntry(entry),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _pending,
                    side: const BorderSide(color: Color(0xFFD9BF87)),
                    minimumSize: const Size(0, 44),
                  ),
                  child: const Text('忽略'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton(
                  onPressed: () => _confirmEntry(entry),
                  style: FilledButton.styleFrom(
                    backgroundColor: _pending,
                    minimumSize: const Size(0, 44),
                  ),
                  child: const Text('确认记账'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _entryTile(LedgerEntry entry) {
    final isIncome = entry.type == EntryType.income;
    final isRefund = entry.type == EntryType.refund;
    final source = entry.source == EntrySource.automatic ? '自动识别' : '手动添加';
    final time = entry.timeEpochMillis != null
        ? _formatEntryTime(_entryDate(entry))
        : entry.time;
    return Container(
      margin: const EdgeInsets.only(bottom: 9),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        color: _surfaceElevated,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: _divider),
      ),
      child: Row(
        children: [
          CategoryIcon(category: entry.category),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry.merchant,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '$time · $source',
                  style: const TextStyle(color: _inkMuted, fontSize: 12),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${isIncome
                    ? '+'
                    : isRefund
                    ? '↩'
                    : '-'}¥${entry.amount.toStringAsFixed(2)}',
                style: TextStyle(
                  color: isIncome || isRefund ? _brand : _expense,
                  fontWeight: FontWeight.w800,
                  fontSize: 15,
                ),
              ),
              const SizedBox(height: 4),
              if (entry.pending)
                _statusPill('待确认')
              else
                Text(
                  isRefund ? '退款 · ${entry.category}' : entry.category,
                  style: const TextStyle(color: _inkMuted, fontSize: 11),
                ),
            ],
          ),
          if (!entry.pending) ...[
            const SizedBox(width: 4),
            IconButton(
              tooltip: '编辑记录',
              onPressed: () => _editEntry(entry),
              visualDensity: VisualDensity.compact,
              iconSize: 19,
              color: _inkMuted,
              icon: const Icon(Icons.edit_outlined),
            ),
          ],
        ],
      ),
    );
  }

  Widget _statusPill(String text) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
    decoration: BoxDecoration(
      color: _pendingSoft,
      borderRadius: BorderRadius.circular(6),
    ),
    child: Text(
      text,
      style: const TextStyle(
        color: _pending,
        fontSize: 10,
        fontWeight: FontWeight.w700,
      ),
    ),
  );

  Widget _buildAnalysisPage() {
    final expenseByCategory = <String, double>{};
    final amountByChannel = <String, double>{};
    for (final entry in _entries.where(
      (entry) =>
          !entry.pending &&
          entry.type == EntryType.expense &&
          _entryBelongsToMonth(entry, _selectedAnalysisMonth),
    )) {
      expenseByCategory.update(
        entry.category,
        (amount) => amount + entry.amount,
        ifAbsent: () => entry.amount,
      );
      amountByChannel.update(
        entry.channel,
        (amount) => amount + entry.amount,
        ifAbsent: () => entry.amount,
      );
    }
    final rankedCategories = expenseByCategory.entries.toList()
      ..sort((left, right) => right.value.compareTo(left.value));
    final largestCategoryAmount = rankedCategories.isEmpty
        ? 0.0
        : rankedCategories.first.value;
    final channelTotal = amountByChannel.values.fold<double>(
      0,
      (sum, value) => sum + value,
    );
    final selectedMonthExpense = _expenseForMonth(_selectedAnalysisMonth);
    final now = DateTime.now();
    final selectedMonthDays = DateTime(
      _selectedAnalysisMonth.year,
      _selectedAnalysisMonth.month + 1,
      0,
    ).day;
    final elapsedDays =
        _selectedAnalysisMonth.year == now.year &&
            _selectedAnalysisMonth.month == now.month
        ? now.day
        : selectedMonthDays;
    final dailyAverage = selectedMonthExpense / elapsedDays;

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
        children: [
          _pageHeader(
            title: '分析',
            subtitle: '看见每一笔钱的去向',
            trailing: _monthSelector(),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: _surfaceElevated,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: _divider),
            ),
            child: Row(
              children: [
                Expanded(
                  child: _analysisMetric(
                    '总支出',
                    '¥${selectedMonthExpense.toStringAsFixed(2)}',
                    _expense,
                  ),
                ),
                Container(width: 1, height: 42, color: _divider),
                Expanded(
                  child: _analysisMetric(
                    '日均支出',
                    '¥${dailyAverage.toStringAsFixed(2)}',
                    _inkMuted,
                  ),
                ),
                Container(width: 1, height: 42, color: _divider),
                Expanded(child: _analysisMetric('较上月', '—', _brand)),
              ],
            ),
          ),
          const SizedBox(height: 24),
          const Text(
            '分类排行',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 12),
          if (rankedCategories.isEmpty)
            const Text(
              '确认或添加支出后，这里会显示分类排行',
              style: TextStyle(color: _inkMuted, fontSize: 13),
            )
          else
            ...rankedCategories.map(
              (category) => _categoryBar(
                category.key,
                largestCategoryAmount == 0
                    ? 0
                    : category.value / largestCategoryAmount,
                '¥${category.value.toStringAsFixed(2)}',
                _colorForCategory(category.key),
                _categoryIcon(category.key),
              ),
            ),
          const SizedBox(height: 25),
          const Text(
            '支付渠道',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 12),
          if (amountByChannel.isEmpty)
            const Text(
              '确认或添加支出后，这里会显示支付渠道',
              style: TextStyle(color: _inkMuted, fontSize: 13),
            )
          else
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: _surfaceElevated,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: _divider),
              ),
              child: Column(
                children: amountByChannel.entries.map((channel) {
                  final progress = channelTotal == 0
                      ? 0.0
                      : channel.value / channelTotal;
                  return Padding(
                    padding: EdgeInsets.only(
                      bottom: channel.key == amountByChannel.keys.last ? 0 : 15,
                    ),
                    child: _channelRow(
                      channel.key,
                      '¥${channel.value.toStringAsFixed(2)}',
                      progress,
                      channel.key == '支付宝' ? const Color(0xFF4B88A2) : _brand,
                    ),
                  );
                }).toList(),
              ),
            ),
        ],
      ),
    );
  }

  Widget _monthSelector() {
    final label =
        '${_selectedAnalysisMonth.year}年${_selectedAnalysisMonth.month}月';
    return Tooltip(
      message: '选择分析月份',
      child: Material(
        color: _surfaceElevated,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: _selectAnalysisMonth,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _divider),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(width: 4),
                const Icon(Icons.keyboard_arrow_down_rounded, size: 18),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _analysisMetric(String label, String value, Color color) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 5),
    child: Column(
      children: [
        Text(label, style: const TextStyle(color: _inkMuted, fontSize: 11)),
        const SizedBox(height: 5),
        Text(
          value,
          style: TextStyle(
            color: color,
            fontSize: 16,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    ),
  );

  Widget _categoryBar(
    String label,
    double progress,
    String amount,
    Color color,
    IconData icon,
  ) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Row(
      children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.13),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, size: 17, color: color),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      label,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                  ),
                  Text(
                    amount,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 7),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 6,
                  backgroundColor: _divider,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _channelRow(
    String label,
    String amount,
    double progress,
    Color color,
  ) => Row(
    children: [
      Container(
        width: 10,
        height: 10,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: Text(
          label,
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
        ),
      ),
      Text(
        amount,
        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
      ),
      const SizedBox(width: 10),
      SizedBox(
        width: 56,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: progress,
            minHeight: 6,
            color: color,
            backgroundColor: _divider,
          ),
        ),
      ),
    ],
  );

  Widget _buildSettingsPage() {
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 120),
        children: [
          _pageHeader(title: '设置', subtitle: '让小账本更懂你的习惯'),
          const SizedBox(height: 10),
          _notificationReliabilityCard(),
          _settingsSection('自动识别', [
            _settingTile(
              icon: Icons.notifications_active_outlined,
              color: _brand,
              title: '支付通知读取',
              subtitle: _notificationEnabled ? '已开启 · 微信、支付宝' : '未开启，打开后自动识别支付',
              trailing: Switch(
                value: _notificationEnabled,
                onChanged: (value) async {
                  await _openNotificationSettings();
                  await _refreshNotificationAccess();
                },
              ),
            ),
            _settingTile(
              icon: Icons.auto_mode_rounded,
              color: const Color(0xFFC49145),
              title: '自动入账',
              subtitle: _autoRecordEnabled
                  ? '后续成功通知直接入账；已有待确认记录保持原状态'
                  : '后续通知进入待确认队列；已有记录保持原状态',
              trailing: Switch(
                value: _autoRecordEnabled,
                onChanged: _setAutoRecordPreference,
              ),
            ),
            _settingTile(
              icon: Icons.rule_rounded,
              color: const Color(0xFF9471B5),
              title: '识别规则',
              subtitle: '管理商户关键词和分类映射',
              trailing: const Icon(
                Icons.chevron_right_rounded,
                color: _inkMuted,
              ),
              onTap: _openMerchantMappings,
            ),
          ]),
          _settingsSection('分类与规则', [
            _settingTile(
              icon: Icons.category_outlined,
              color: _expense,
              title: '分类管理',
              subtitle: '查看内置分类并添加自定义分类',
              trailing: const Icon(
                Icons.chevron_right_rounded,
                color: _inkMuted,
              ),
              onTap: _openCategoryManagement,
            ),
            _settingTile(
              icon: Icons.storefront_outlined,
              color: const Color(0xFFC49145),
              title: '商户映射',
              subtitle: '已设置 ${_merchantMappings.length} 条规则',
              trailing: const Icon(
                Icons.chevron_right_rounded,
                color: _inkMuted,
              ),
              onTap: _openMerchantMappings,
            ),
          ]),
          _settingsSection('账本与数据', [
            _settingTile(
              icon: Icons.import_export_rounded,
              color: const Color(0xFF4B88A2),
              title: '导入与导出',
              subtitle: 'CSV、Excel 文件',
              trailing: const Icon(
                Icons.chevron_right_rounded,
                color: _inkMuted,
              ),
            ),
            _settingTile(
              icon: Icons.lock_outline_rounded,
              color: _brand,
              title: '隐私与本地数据',
              subtitle: '通知内容只保存在设备上',
              trailing: const Icon(
                Icons.chevron_right_rounded,
                color: _inkMuted,
              ),
            ),
          ]),
          _settingsSection('应用更新', [
            _settingTile(
              icon: Icons.system_update_alt_rounded,
              color: _brand,
              title: '小账本 v$_appVersion',
              subtitle: _updateStatus,
              trailing: _downloadingUpdate
                  ? IconButton(
                      tooltip: '取消下载',
                      onPressed: _cancelUpdateDownload,
                      icon: const Icon(Icons.close_rounded),
                    )
                  : _checkingForUpdates
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Icon(
                      _availableUpdate == null
                          ? Icons.refresh_rounded
                          : Icons.download_rounded,
                      color: _brand,
                    ),
              onTap: _downloadingUpdate
                  ? null
                  : _availableUpdate == null
                  ? _checkForUpdates
                  : _downloadAndInstallUpdate,
            ),
            if (_updateStatus.contains('连接更新服务') ||
                _updateStatus.contains('更新服务暂不可用') ||
                _updateStatus.contains('检查失败') ||
                _updateStatus.contains('下载失败'))
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: _openAppReleasePage,
                  icon: const Icon(Icons.open_in_browser_rounded, size: 18),
                  label: const Text('打开 GitHub 发布页'),
                ),
              ),
            if (_downloadingUpdate)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                child: LinearProgressIndicator(value: _updateProgress),
              ),
          ]),
          const SizedBox(height: 4),
          ExpansionTile(
            leading: const Icon(Icons.battery_saver_outlined, color: _inkMuted),
            title: const Text('后台运行设置'),
            subtitle: const Text('查看通知监听中断后的恢复步骤'),
            childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            children: [
              Text(
                _backgroundSettingsGuidance(_listenerDiagnostics.manufacturer),
                style: const TextStyle(color: _inkMuted, height: 1.5),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: _openAppSettings,
                    icon: const Icon(Icons.settings_outlined),
                    label: const Text('应用信息'),
                  ),
                  OutlinedButton.icon(
                    onPressed: _openBatterySettings,
                    icon: const Icon(Icons.battery_saver_outlined),
                    label: const Text('电池优化'),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 10),
          Center(
            child: Text(
              '小账本 v$_appVersion',
              style: TextStyle(
                color: _inkMuted.withValues(alpha: 0.7),
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _notificationReliabilityCard() {
    final diagnostics = _listenerDiagnostics;
    final connected = diagnostics.listenerCurrentlyConnected == true;
    final hasGap = diagnostics.listenerReportedDisconnect;
    final color = connected
        ? _brand
        : hasGap
        ? _pending
        : _inkMuted;
    final detail = !diagnostics.notificationAccessGranted
        ? '需要在系统设置授予通知访问权限'
        : hasGap
        ? '系统报告监听连接中断'
        : connected
        ? diagnostics.backgroundRestricted == true
              ? '系统报告后台受限，休眠或清理后台后留意通知接收'
              : 'Android 系统已连接监听服务'
        : '打开应用时会检查系统通知访问与服务状态';
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      color: _surfaceElevated,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: _divider),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.notifications_active_outlined, color: color),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    '通知服务 · ${diagnostics.connectionStatus}',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
                IconButton(
                  tooltip: '刷新状态',
                  onPressed: _refreshListenerDiagnostics,
                  icon: const Icon(Icons.refresh_rounded),
                ),
              ],
            ),
            Text(detail, style: const TextStyle(color: _inkMuted, height: 1.4)),
            if (diagnostics.connectedAt > 0)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  '最近连接 ${_formatDiagnosticsTime(diagnostics.connectedAt)}',
                  style: const TextStyle(color: _inkMuted, fontSize: 12),
                ),
              ),
            if (diagnostics.lastCandidateAt > 0)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  '最近候选通知 ${_formatDiagnosticsTime(diagnostics.lastCandidateAt)}',
                  style: const TextStyle(color: _inkMuted, fontSize: 12),
                ),
              ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _restoringNotificationListener
                        ? null
                        : _restoreNotificationListener,
                    icon: _restoringNotificationListener
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.restart_alt_rounded),
                    label: const Text('检查并恢复'),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton(
                  onPressed: _openNotificationSettings,
                  child: const Text('权限设置'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _formatDiagnosticsTime(int timestamp) {
    final time = DateTime.fromMillisecondsSinceEpoch(timestamp).toLocal();
    final now = DateTime.now();
    final date =
        time.year == now.year && time.month == now.month && time.day == now.day
        ? '今天'
        : '${time.month}月${time.day}日';
    return '$date ${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
  }

  String _backgroundSettingsGuidance(String manufacturer) {
    final brand = manufacturer.toLowerCase();
    if (brand.contains('xiaomi') || brand.contains('redmi')) {
      return '小米 / Redmi：在系统设置中搜索「自启动」并允许小账本后台自启动。再搜索「应用智能省电」或「省电策略」，按需将小账本设为无限制。';
    }
    if (brand.contains('huawei')) {
      return '华为：搜索「应用启动管理」，为小账本关闭自动管理，并允许自启动、关联启动和后台活动。';
    }
    if (brand.contains('honor')) {
      return '荣耀：搜索「应用启动管理」，为小账本允许后台活动、自启动和关联启动。';
    }
    if (brand.contains('oppo') ||
        brand.contains('oneplus') ||
        brand.contains('realme')) {
      return 'OPPO / 一加 / realme：搜索「自启动」和「后台活动」，允许小账本后台运行；在电池应用管理中检查后台耗电限制。';
    }
    if (brand.contains('vivo') || brand.contains('iqoo')) {
      return 'vivo / iQOO：在应用权限中允许自启动，并在电池后台耗电管理中允许小账本后台活动。';
    }
    if (brand.contains('samsung')) {
      return '三星：打开「电池 → 后台使用限制」，将小账本移出休眠和深度休眠应用。';
    }
    return '在系统设置中搜索「自启动」「后台运行」「电池优化」，允许小账本在后台接收系统通知。菜单名称会因品牌和系统版本而不同。';
  }

  Widget _settingsSection(String title, List<Widget> children) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Padding(
        padding: const EdgeInsets.only(top: 18, bottom: 9),
        child: Text(
          title,
          style: const TextStyle(
            color: _inkMuted,
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      Container(
        decoration: BoxDecoration(
          color: _surfaceElevated,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: _divider),
        ),
        child: Column(children: children),
      ),
    ],
  );

  Widget _settingTile({
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
    required Widget trailing,
    VoidCallback? onTap,
  }) => ListTile(
    onTap: onTap,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
    leading: Container(
      width: 38,
      height: 38,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        shape: BoxShape.circle,
      ),
      child: Icon(icon, color: color, size: 20),
    ),
    title: Text(
      title,
      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
    ),
    subtitle: Padding(
      padding: const EdgeInsets.only(top: 3),
      child: Text(
        subtitle,
        style: const TextStyle(color: _inkMuted, fontSize: 12),
      ),
    ),
    trailing: trailing,
  );

  Future<void> _openCategoryManagement() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (context) => const _CategoryManagementPage(),
      ),
    );
    final settings = await Future.wait<Object>([
      _readCategories(),
      _readMerchantMappings(),
    ]);
    if (!mounted) return;
    setState(() {
      _categories = settings[0] as List<String>;
      _merchantMappings = settings[1] as List<Map<String, String>>;
    });
    await _syncPaymentCandidates();
  }

  Future<void> _openMerchantMappings() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (context) => const _MerchantMappingsPage(),
      ),
    );
    final mappings = await _readMerchantMappings();
    if (mounted) {
      setState(() => _merchantMappings = mappings);
      await _syncPaymentCandidates();
    }
  }
}

class _CategoryManagementPage extends StatefulWidget {
  const _CategoryManagementPage();

  @override
  State<_CategoryManagementPage> createState() =>
      _CategoryManagementPageState();
}

class _CategoryManagementPageState extends State<_CategoryManagementPage> {
  List<String> _categories = _defaultCategories;
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _loadCategories();
  }

  Future<void> _loadCategories() async {
    final categories = await _readCategories();
    if (!mounted) return;
    setState(() {
      _categories = categories;
      _loading = false;
    });
  }

  Future<void> _addCategory() async {
    final category = await showDialog<String>(
      context: context,
      builder: (context) => const _CategoryDialog(),
    );
    final name = category?.trim() ?? '';
    if (name.isEmpty || _categories.contains(name)) return;
    await _persistCategories([name, ..._categories]);
  }

  Future<void> _removeCategory(String category) async {
    if (_defaultCategories.contains(category)) return;
    await _persistCategories(
      _categories.where((item) => item != category).toList(),
    );
  }

  Future<void> _persistCategories(List<String> categories) async {
    if (_saving) return;
    setState(() => _saving = true);
    final saved = await _saveCategories(categories);
    if (!mounted) return;
    setState(() {
      if (saved) _categories = categories;
      _saving = false;
    });
    if (!saved) _showError('分类暂未保存，请重试');
  }

  void _showError(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('分类管理'),
        actions: [
          TextButton.icon(
            onPressed: _saving ? null : _addCategory,
            icon: const Icon(Icons.add_rounded),
            label: const Text('添加分类'),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
              children: [
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: _brandSoft,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.category_rounded, color: _brand, size: 28),
                      SizedBox(width: 14),
                      Expanded(
                        child: Text(
                          '管理账本常用分类',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                for (final category in _categories)
                  Card(
                    elevation: 0,
                    color: _surfaceElevated,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: const BorderSide(color: _divider),
                    ),
                    child: ListTile(
                      leading: CategoryIcon(category: category, size: 38),
                      title: Text(category),
                      subtitle: _defaultCategories.contains(category)
                          ? const Text('内置分类')
                          : const Text('自定义分类'),
                      trailing: _defaultCategories.contains(category)
                          ? const Icon(Icons.lock_outline_rounded, size: 18)
                          : IconButton(
                              tooltip: '删除$category',
                              onPressed: _saving
                                  ? null
                                  : () => _removeCategory(category),
                              icon: const Icon(Icons.delete_outline_rounded),
                            ),
                    ),
                  ),
              ],
            ),
    );
  }
}

class _MerchantMappingsPage extends StatefulWidget {
  const _MerchantMappingsPage();

  @override
  State<_MerchantMappingsPage> createState() => _MerchantMappingsPageState();
}

class _MerchantMappingsPageState extends State<_MerchantMappingsPage> {
  List<String> _categories = _defaultCategories;
  List<Map<String, String>> _mappings = [];
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _loadMappings();
  }

  Future<void> _loadMappings() async {
    final results = await Future.wait<Object>([
      _readCategories(),
      _readMerchantMappings(),
    ]);
    if (!mounted) return;
    setState(() {
      _categories = results[0] as List<String>;
      _mappings = results[1] as List<Map<String, String>>;
      _loading = false;
    });
  }

  Future<void> _addMapping() async {
    final mapping = await showDialog<Map<String, String>>(
      context: context,
      builder: (context) => _MerchantMappingDialog(categories: _categories),
    );
    if (mapping == null) return;
    final keyword = mapping['keyword']?.trim() ?? '';
    if (keyword.isEmpty) return;
    final nextMappings = [
      {'keyword': keyword, 'category': mapping['category'] ?? _categories.last},
      ..._mappings.where(
        (existing) =>
            existing['keyword']?.toLowerCase() != keyword.toLowerCase(),
      ),
    ];
    await _persistMappings(nextMappings);
  }

  Future<void> _removeMapping(String keyword) async {
    await _persistMappings(
      _mappings.where((item) => item['keyword'] != keyword).toList(),
    );
  }

  Future<void> _persistMappings(List<Map<String, String>> mappings) async {
    if (_saving) return;
    setState(() => _saving = true);
    final saved = await _saveMerchantMappings(mappings);
    if (!mounted) return;
    setState(() {
      if (saved) _mappings = mappings;
      _saving = false;
    });
    if (!saved) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('商户映射暂未保存，请重试')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('商户映射'),
        actions: [
          TextButton.icon(
            onPressed: _saving ? null : _addMapping,
            icon: const Icon(Icons.add_rounded),
            label: const Text('添加映射'),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
              children: [
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF7EFDE),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.storefront_rounded, color: _pending, size: 28),
                      SizedBox(width: 14),
                      Expanded(
                        child: Text(
                          '包含关键词的支付通知将优先使用这里设置的分类。',
                          style: TextStyle(fontSize: 14, height: 1.4),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                if (_mappings.isEmpty)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      vertical: 32,
                      horizontal: 18,
                    ),
                    decoration: BoxDecoration(
                      color: _surfaceElevated,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: _divider),
                    ),
                    child: const Column(
                      children: [
                        Icon(Icons.search_rounded, color: _inkMuted, size: 30),
                        SizedBox(height: 10),
                        Text(
                          '还没有商户映射',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                        SizedBox(height: 4),
                        Text(
                          '添加关键词，让常去商户自动归类',
                          style: TextStyle(color: _inkMuted),
                        ),
                      ],
                    ),
                  )
                else
                  for (final mapping in _mappings)
                    Card(
                      elevation: 0,
                      color: _surfaceElevated,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                        side: const BorderSide(color: _divider),
                      ),
                      child: ListTile(
                        leading: const CircleAvatar(
                          backgroundColor: _brandSoft,
                          foregroundColor: _brand,
                          child: Icon(Icons.storefront_outlined),
                        ),
                        title: Text(mapping['keyword'] ?? ''),
                        subtitle: Text('自动分类为 ${mapping['category'] ?? '其他'}'),
                        trailing: IconButton(
                          tooltip: '删除${mapping['keyword'] ?? ''}',
                          onPressed: _saving
                              ? null
                              : () => _removeMapping(mapping['keyword'] ?? ''),
                          icon: const Icon(Icons.delete_outline_rounded),
                        ),
                      ),
                    ),
              ],
            ),
    );
  }
}

class _CategoryDialog extends StatefulWidget {
  const _CategoryDialog();

  @override
  State<_CategoryDialog> createState() => _CategoryDialogState();
}

class _CategoryDialogState extends State<_CategoryDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('添加分类'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        maxLength: 12,
        decoration: const InputDecoration(labelText: '分类名称', hintText: '例如：宠物'),
        onSubmitted: (_) => Navigator.of(context).pop(_controller.text),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_controller.text),
          child: const Text('保存'),
        ),
      ],
    );
  }
}

class _MerchantMappingDialog extends StatefulWidget {
  const _MerchantMappingDialog({required this.categories});

  final List<String> categories;

  @override
  State<_MerchantMappingDialog> createState() => _MerchantMappingDialogState();
}

class _MerchantMappingDialogState extends State<_MerchantMappingDialog> {
  final _controller = TextEditingController();
  late String _category = widget.categories.first;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('添加映射'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _controller,
            autofocus: true,
            decoration: const InputDecoration(
              labelText: '商户关键词',
              hintText: '例如：星巴克',
            ),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 14),
          DropdownButtonFormField<String>(
            initialValue: _category,
            decoration: const InputDecoration(labelText: '分类'),
            items: widget.categories
                .map(
                  (category) =>
                      DropdownMenuItem(value: category, child: Text(category)),
                )
                .toList(),
            onChanged: (category) {
              if (category != null) setState(() => _category = category);
            },
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: _controller.text.trim().isEmpty
              ? null
              : () => Navigator.of(
                  context,
                ).pop({'keyword': _controller.text, 'category': _category}),
          child: const Text('保存'),
        ),
      ],
    );
  }
}

class CategoryIcon extends StatelessWidget {
  const CategoryIcon({super.key, required this.category, this.size = 42});

  final String category;
  final double size;

  @override
  Widget build(BuildContext context) {
    final data = switch (category) {
      '餐饮' => (Icons.restaurant_rounded, _expenseSoft, _expense),
      '交通' => (
        Icons.directions_car_rounded,
        const Color(0xFFE2EFF2),
        const Color(0xFF4B88A2),
      ),
      '购物' => (
        Icons.shopping_bag_rounded,
        const Color(0xFFF0E9F5),
        const Color(0xFF9471B5),
      ),
      '娱乐' => (
        Icons.movie_rounded,
        const Color(0xFFF7EFDE),
        const Color(0xFFC49145),
      ),
      '住房' => (Icons.home_rounded, const Color(0xFFE7EFE8), _brand),
      _ => (Icons.more_horiz_rounded, _brandSoft, _brand),
    };
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: data.$2, shape: BoxShape.circle),
      child: Icon(data.$1, color: data.$3, size: size * 0.48),
    );
  }
}

class _NewEntry {
  const _NewEntry({
    required this.merchant,
    required this.amount,
    required this.category,
    required this.type,
    required this.note,
    required this.transactionTime,
  });

  final String merchant;
  final double amount;
  final String category;
  final EntryType type;
  final String note;
  final DateTime? transactionTime;
}

class _ManualEntrySheet extends StatefulWidget {
  const _ManualEntrySheet({
    required this.categories,
    this.initialEntry,
    this.initialTime,
  });

  final List<String> categories;
  final LedgerEntry? initialEntry;
  final DateTime? initialTime;

  @override
  State<_ManualEntrySheet> createState() => _ManualEntrySheetState();
}

class _ManualEntrySheetState extends State<_ManualEntrySheet> {
  late final TextEditingController _amountController;
  late final TextEditingController _merchantController;
  late final TextEditingController _noteController;
  late final List<String> _categories = [
    ...widget.categories,
    if (widget.initialEntry case final entry?)
      if (!widget.categories.contains(entry.category)) entry.category,
  ];
  late String _category = widget.initialEntry?.category ?? _categories.first;
  late EntryType _type = widget.initialEntry?.type ?? EntryType.expense;
  late DateTime _transactionTime;
  String? _amountError;
  String? _merchantError;

  @override
  void initState() {
    super.initState();
    final entry = widget.initialEntry;
    _transactionTime = widget.initialTime ?? DateTime.now();
    _amountController = TextEditingController(
      text: entry?.amount.toStringAsFixed(2) ?? '',
    );
    _merchantController = TextEditingController(text: entry?.merchant ?? '');
    _noteController = TextEditingController(text: entry?.note ?? '');
  }

  @override
  void dispose() {
    _amountController.dispose();
    _merchantController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _pickTransactionDate() async {
    FocusScope.of(context).unfocus();
    final today = DateUtils.dateOnly(DateTime.now());
    final initialDate = DateUtils.dateOnly(_transactionTime);
    final earliestDate = DateTime(1900);
    final date = await showDatePicker(
      context: context,
      initialDate: initialDate.isAfter(today) ? today : initialDate,
      firstDate: initialDate.isBefore(earliestDate)
          ? initialDate
          : earliestDate,
      lastDate: today,
      helpText: '选择交易日期',
    );
    if (date == null ||
        !mounted ||
        DateUtils.isSameDay(date, _transactionTime)) {
      return;
    }
    _setTransactionTime(date, TimeOfDay.fromDateTime(_transactionTime));
  }

  Future<void> _pickTransactionTime() async {
    FocusScope.of(context).unfocus();
    final initialTime = TimeOfDay.fromDateTime(_transactionTime);
    final time = await showTimePicker(
      context: context,
      initialTime: initialTime,
      helpText: '选择交易时间',
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (time == null || !mounted || time == initialTime) return;
    _setTransactionTime(_transactionTime, time);
  }

  void _setTransactionTime(DateTime date, TimeOfDay time) {
    setState(() {
      _transactionTime = DateTime(
        date.year,
        date.month,
        date.day,
        time.hour,
        time.minute,
      );
    });
  }

  void _save() {
    final amount = double.tryParse(_amountController.text.trim());
    final merchant = _merchantController.text.trim();
    if (amount == null || amount <= 0) {
      setState(() => _amountError = '请输入有效金额');
      return;
    }
    if (merchant.isEmpty) {
      setState(() => _merchantError = '请填写商户或用途');
      return;
    }
    Navigator.of(context).pop(
      _NewEntry(
        merchant: merchant,
        amount: amount,
        category: _category,
        type: _type,
        note: _noteController.text.trim(),
        transactionTime: _transactionTime == widget.initialTime
            ? null
            : _transactionTime,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final localizations = MaterialLocalizations.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 4, 20, bottomInset + 20),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.initialEntry == null ? '记一笔' : '编辑记录',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 18),
            SegmentedButton<EntryType>(
              segments: const [
                ButtonSegment(
                  value: EntryType.expense,
                  label: Text('支出'),
                  icon: Icon(Icons.arrow_upward_rounded),
                ),
                ButtonSegment(
                  value: EntryType.income,
                  label: Text('收入'),
                  icon: Icon(Icons.arrow_downward_rounded),
                ),
                ButtonSegment(
                  value: EntryType.refund,
                  label: Text('退款'),
                  icon: Icon(Icons.replay_rounded),
                ),
              ],
              selected: {_type},
              onSelectionChanged: (value) =>
                  setState(() => _type = value.first),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _amountController,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              onChanged: (_) {
                if (_amountError != null) setState(() => _amountError = null);
              },
              decoration: InputDecoration(
                labelText: '金额',
                prefixText: '¥  ',
                prefixStyle: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
                hintText: '0.00',
                errorText: _amountError,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _merchantController,
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(
                labelText: '商户 / 用途（必填）',
                hintText: '例如：午餐、房租',
                errorText: _merchantError,
              ),
              onChanged: (_) {
                if (_merchantError != null) {
                  setState(() => _merchantError = null);
                }
              },
            ),
            const SizedBox(height: 14),
            const Text(
              '交易时间',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
            ),
            Wrap(
              spacing: 8,
              children: [
                Tooltip(
                  message: '选择日期',
                  child: OutlinedButton.icon(
                    onPressed: _pickTransactionDate,
                    icon: const Icon(Icons.calendar_today_outlined, size: 16),
                    label: Text(
                      localizations.formatCompactDate(_transactionTime),
                    ),
                  ),
                ),
                Tooltip(
                  message: '选择时间',
                  child: OutlinedButton.icon(
                    onPressed: _pickTransactionTime,
                    icon: const Icon(Icons.schedule_rounded, size: 16),
                    label: Text(
                      localizations.formatTimeOfDay(
                        TimeOfDay.fromDateTime(_transactionTime),
                        alwaysUse24HourFormat: true,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            const Text(
              '选择分类',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
            ),
            const SizedBox(height: 9),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _categories
                  .map(
                    (category) => ChoiceChip(
                      label: Text(category),
                      avatar: Icon(_categoryIcon(category), size: 16),
                      selected: _category == category,
                      onSelected: (_) => setState(() => _category = category),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _noteController,
              decoration: const InputDecoration(
                labelText: '备注（可选）',
                hintText: '添加一点说明',
              ),
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _save,
                icon: const Icon(Icons.check_rounded),
                label: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Text(
                    widget.initialEntry == null ? '保存记录' : '保存修改',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
