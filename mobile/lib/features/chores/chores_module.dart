import 'dart:math' as math;
import 'dart:ui';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/auth/session.dart';
import '../../core/modules/app_module.dart';
import '../auth/application/session_controller.dart';

enum ChoreStatus { done, upNext, pending }

enum ChoreIconType { trash, kitchen, bathroom, broom }

class RoommateMember {
  final String id;
  final String initials;
  final String name;
  final Color badgeColor;

  const RoommateMember({
    required this.id,
    required this.initials,
    required this.name,
    required this.badgeColor,
  });
}

class ChoreItem {
  final String id;
  final String title;
  final String assignee;
  final String scheduleText;
  final ChoreIconType iconType;
  ChoreStatus status;

  ChoreItem({
    required this.id,
    required this.title,
    required this.assignee,
    required this.scheduleText,
    required this.iconType,
    required this.status,
  });
}

/// Mock veri ve state katmanı (`--dart-define=USE_MOCK=true` ile veya bağımsız çalışır).
class ChoresController extends ChangeNotifier {
  static const bool useMockDefault = bool.fromEnvironment(
    'USE_MOCK',
    defaultValue: true,
  );

  int navIndex =
      3; // 0: Ana Sayfa, 1: Giderler, 2: Borçlar, 3: Görevler, 4: Diğer

  final List<RoommateMember> roommates = const [
    RoommateMember(
      id: '1',
      initials: 'ÖY',
      name: 'Öykü',
      badgeColor: Color(0xFF1F3824),
    ),
    RoommateMember(
      id: '2',
      initials: 'BU',
      name: 'Buse',
      badgeColor: Color(0xFF5D8A5E),
    ),
    RoommateMember(
      id: '3',
      initials: 'ME',
      name: 'Mert',
      badgeColor: Color(0xFF47694E),
    ),
    RoommateMember(
      id: '4',
      initials: 'SE',
      name: 'Selin',
      badgeColor: Color(0xFF395840),
    ),
  ];

  final List<ChoreItem> _chores = useMockDefault
      ? [
          ChoreItem(
            id: 'c1',
            title: 'Çöpü çıkar',
            assignee: 'Öykü',
            scheduleText: 'Bugün · 18:00',
            iconType: ChoreIconType.trash,
            status: ChoreStatus.done,
          ),
          ChoreItem(
            id: 'c2',
            title: 'Mutfağı temizle',
            assignee: 'Buse',
            scheduleText: 'Bugün · 20:00',
            iconType: ChoreIconType.kitchen,
            status: ChoreStatus.upNext,
          ),
          ChoreItem(
            id: 'c3',
            title: 'Banyo temizleme',
            assignee: 'Mert',
            scheduleText: 'Yarın · 14:00',
            iconType: ChoreIconType.bathroom,
            status: ChoreStatus.pending,
          ),
          ChoreItem(
            id: 'c4',
            title: 'Salon süpürme',
            assignee: 'Öykü',
            scheduleText: 'Perşembe · 19:00',
            iconType: ChoreIconType.broom,
            status: ChoreStatus.pending,
          ),
        ]
      : [];

  List<ChoreItem> get chores => List.unmodifiable(_chores);

  int get completedCount =>
      _chores.where((c) => c.status == ChoreStatus.done).length;

  int get totalCount => _chores.length;

  double get completionRatio =>
      totalCount == 0 ? 0.0 : completedCount / totalCount;

  int get completionPercent => (completionRatio * 100).round();

  void toggleChoreStatus(String id) {
    final index = _chores.indexWhere((c) => c.id == id);
    if (index == -1) return;

    final current = _chores[index].status;
    _chores[index].status = switch (current) {
      ChoreStatus.pending => ChoreStatus.upNext,
      ChoreStatus.upNext => ChoreStatus.done,
      ChoreStatus.done => ChoreStatus.pending,
    };
    notifyListeners();
  }

  /// Seçilen görevin sorumlusunu yeni kişiye atar.
  void reassignChore(String choreId, String newAssignee) {
    final index = _chores.indexWhere((c) => c.id == choreId);
    if (index == -1) return;

    _chores[index] = ChoreItem(
      id: _chores[index].id,
      title: _chores[index].title,
      assignee: newAssignee,
      scheduleText: _chores[index].scheduleText,
      iconType: _chores[index].iconType,
      status: _chores[index].status,
    );
    notifyListeners();
  }

  void addChore({
    required String title,
    required String assignee,
    required String scheduleText,
    ChoreIconType iconType = ChoreIconType.broom,
  }) {
    final trimmed = title.trim();
    if (trimmed.isEmpty) return;

    _chores.add(
      ChoreItem(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        title: trimmed,
        assignee: assignee,
        scheduleText: scheduleText.trim().isEmpty
            ? 'Bugün · 21:00'
            : scheduleText.trim(),
        iconType: iconType,
        status: ChoreStatus.pending,
      ),
    );
    notifyListeners();
  }

  void setNavIndex(int index) {
    navIndex = index;
    notifyListeners();
  }
}

final choresModule = AppModule(
  id: 'chores',
  title: 'Görevler',
  ucCode: 'UC7',
  owner: 'Öykü',
  icon: Icons.cleaning_services_outlined,
  placement: ModulePlacement.tab,
  screenBuilder: (_) => const ChoresScreen(),
);

class ChoresScreen extends ConsumerStatefulWidget {
  final VoidCallback? onNavigateHome;
  final ValueChanged<int>? onTabSelected;

  const ChoresScreen({super.key, this.onNavigateHome, this.onTabSelected});

  @override
  ConsumerState<ChoresScreen> createState() => _ChoresScreenState();
}

class _ChoresScreenState extends ConsumerState<ChoresScreen> {
  final ChoresController _controller = ChoresController();
  final TextEditingController _newTitleController = TextEditingController();
  final TextEditingController _newTimeController = TextEditingController(
    text: 'Bugün · 21:00',
  );

  bool _isShiftPanelOpen = false;
  bool _isAddPanelOpen = false;
  String? _selectedChoreId;
  String? _selectedMemberName;
  String _newChoreMember = 'Öykü';
  ChoreIconType _newChoreIcon = ChoreIconType.broom;
  String? _statusBannerText;

  // Tasarım renk paleti
  static const Color _limePrimary = Color(0xFFB6FF47);
  static const Color _limeSoft = Color(0xFFE7FFB8);
  static const Color _limeBorder = Color(0xFFD8F5A2);
  static const Color _bgTop = Color(0xFFFDFEFE);
  static const Color _bgTopLeftGlow = Color(0xFFD8FF82);
  static const Color _bgBottomRightGlow = Color(0xFFD9FF8C);
  static const Color _bgBottomLeftGlow = Color(0xFFE9FFBC);
  static const Color _cardBg = Color(0xFFF9FBF7);
  static const Color _textDark = Color(0xFF1F2421);
  static const Color _textMuted = Color(0xFF7B827D);

  @override
  void initState() {
    super.initState();
    if (_controller.chores.isNotEmpty) {
      _selectedChoreId = _controller.chores.first.id;
    }
    if (_controller.roommates.isNotEmpty) {
      _selectedMemberName = _controller.roommates.first.name;
      _newChoreMember = _controller.roommates.first.name;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _newTitleController.dispose();
    _newTimeController.dispose();
    super.dispose();
  }

  String _resolveActiveUserName(SessionState session) {
    if (session is SessionAuthenticated) {
      final user = session.user;
      try {
        final dynamic dynUser = user;
        final candidate =
            dynUser.displayName ?? dynUser.name ?? dynUser.fullName;
        if (candidate is String && candidate.trim().isNotEmpty) {
          return candidate.trim();
        }
      } catch (_) {}

      final email = user.email.trim();
      if (email.contains('@')) {
        final prefix = email.split('@').first;
        if (prefix.isNotEmpty) {
          return '${prefix[0].toUpperCase()}${prefix.substring(1)}';
        }
      }
    }
    return 'Demo Kullanıcı';
  }

  void _toggleShiftPanel() {
    if (_controller.chores.isEmpty || _controller.roommates.isEmpty) return;
    setState(() {
      _isShiftPanelOpen = !_isShiftPanelOpen;
      if (_isShiftPanelOpen) {
        _isAddPanelOpen = false;
        _selectedChoreId ??= _controller.chores.first.id;
        _selectedMemberName ??= _controller.roommates.first.name;
      }
    });
  }

  void _toggleAddPanel() {
    setState(() {
      _isAddPanelOpen = !_isAddPanelOpen;
      if (_isAddPanelOpen) {
        _isShiftPanelOpen = false;
      }
    });
  }

  String _iconLabel(ChoreIconType type) {
    return switch (type) {
      ChoreIconType.trash => 'Çöp',
      ChoreIconType.kitchen => 'Mutfak',
      ChoreIconType.bathroom => 'Banyo',
      ChoreIconType.broom => 'Süpürge',
    };
  }

  IconData _iconData(ChoreIconType type) {
    return switch (type) {
      ChoreIconType.trash => Icons.delete_outline_rounded,
      ChoreIconType.kitchen => Icons.kitchen_outlined,
      ChoreIconType.bathroom => Icons.bathtub_outlined,
      ChoreIconType.broom => Icons.cleaning_services_outlined,
    };
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionControllerProvider);
    final activeUserName = _resolveActiveUserName(session);

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        return Scaffold(
          backgroundColor: _bgTop,
          body: Stack(
            children: [
              // Sol üst fıstık yeşili yumuşak blur ışıma
              Positioned(
                left: -105,
                top: -85,
                child: IgnorePointer(
                  child: ImageFiltered(
                    imageFilter: ImageFilter.blur(sigmaX: 90, sigmaY: 90),
                    child: Container(
                      width: 240,
                      height: 240,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(
                          colors: [
                            _bgTopLeftGlow.withValues(alpha: 0.45),
                            _bgTopLeftGlow.withValues(alpha: 0.0),
                          ],
                          stops: const [0.0, 1.0],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              // Sağ alt fıstık yeşili yumuşak blur ışıma
              Positioned(
                right: -120,
                bottom: 20,
                child: IgnorePointer(
                  child: ImageFiltered(
                    imageFilter: ImageFilter.blur(sigmaX: 95, sigmaY: 95),
                    child: Container(
                      width: 280,
                      height: 380,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(
                          colors: [
                            _bgBottomRightGlow.withValues(alpha: 0.48),
                            _bgBottomRightGlow.withValues(alpha: 0.0),
                          ],
                          stops: const [0.0, 1.0],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              // Sol alt açık yeşil yumuşak blur ışıma
              Positioned(
                left: -105,
                bottom: -50,
                child: IgnorePointer(
                  child: ImageFiltered(
                    imageFilter: ImageFilter.blur(sigmaX: 90, sigmaY: 90),
                    child: Container(
                      width: 240,
                      height: 300,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(
                          colors: [
                            _bgBottomLeftGlow.withValues(alpha: 0.55),
                            _bgBottomLeftGlow.withValues(alpha: 0.0),
                          ],
                          stops: const [0.0, 1.0],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              SafeArea(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(18, 10, 18, 32),
                  children: [
                    // Üst sağ bildirim butonu
                    Align(
                      alignment: Alignment.centerRight,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(20),
                        onTap: () {
                          setState(() {
                            _statusBannerText =
                                'Tüm görev bildirimleri güncel.';
                          });
                        },
                        child: Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.85),
                            shape: BoxShape.circle,
                            border: Border.all(color: const Color(0xFFEAECE8)),
                          ),
                          child: const Icon(
                            Icons.notifications_none_rounded,
                            size: 20,
                            color: _textDark,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Merhaba $activeUserName',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF282D2A),
                        letterSpacing: -0.5,
                      ),
                    ),
                    if (_statusBannerText != null) ...[
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: _limeSoft.withValues(alpha: 0.85),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: _limeBorder),
                        ),
                        child: Row(
                          children: [
                            const Expanded(
                              child: Text('', style: TextStyle(fontSize: 0)),
                            ),
                            Expanded(
                              flex: 20,
                              child: Text(
                                _statusBannerText!,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: _textDark,
                                ),
                              ),
                            ),
                            InkWell(
                              onTap: () =>
                                  setState(() => _statusBannerText = null),
                              child: const Icon(
                                Icons.close_rounded,
                                size: 16,
                                color: _textDark,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),

                    // 1. Haftalık Ev Nöbeti Kartı
                    _buildWeeklyShiftCard(),

                    // Görev Değiştir İsim Seçim Paneli
                    if (_isShiftPanelOpen) ...[
                      const SizedBox(height: 12),
                      _buildInlineShiftChanger(),
                    ],

                    // Yeni Görev Ekle Paneli
                    if (_isAddPanelOpen) ...[
                      const SizedBox(height: 12),
                      _buildInlineAddChorePanel(),
                    ],

                    const SizedBox(height: 22),

                    // 2. Haftalık Görevler Başlığı
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Haftalık Görevler',
                          style: TextStyle(
                            fontSize: 21,
                            fontWeight: FontWeight.w700,
                            color: _textDark,
                            letterSpacing: -0.3,
                          ),
                        ),
                        Row(
                          children: [
                            InkWell(
                              borderRadius: BorderRadius.circular(12),
                              onTap: _toggleAddPanel,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: _limeSoft,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: _limeBorder),
                                ),
                                child: const Row(
                                  children: [
                                    Icon(
                                      Icons.add_rounded,
                                      size: 15,
                                      color: _textDark,
                                    ),
                                    SizedBox(width: 2),
                                    Text(
                                      'Ekle',
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                        color: _textDark,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              '${_controller.totalCount} görev',
                              style: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w500,
                                color: Color(0xFF5A615C),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // Görev Kartları
                    ..._controller.chores.map(
                      (chore) => Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: _buildChoreTile(chore),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildInlineShiftChanger() {
    final activeChore = _controller.chores.firstWhere(
      (c) => c.id == _selectedChoreId,
      orElse: () => _controller.chores.first,
    );

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.95),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: _limeBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Görev Değiştir',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: _textDark,
                ),
              ),
              InkWell(
                onTap: () => setState(() => _isShiftPanelOpen = false),
                child: const Icon(
                  Icons.close_rounded,
                  size: 18,
                  color: _textMuted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _controller.chores.map((chore) {
              final isSelected = chore.id == activeChore.id;
              return Material(
                color: isSelected ? _limePrimary : _cardBg,
                borderRadius: BorderRadius.circular(14),
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () {
                    setState(() {
                      _selectedChoreId = chore.id;
                      _selectedMemberName = chore.assignee;
                    });
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: isSelected
                            ? const Color(0xFF8CD926)
                            : const Color(0xFFE3E8E1),
                      ),
                    ),
                    child: Text(
                      chore.title,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: isSelected
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: _textDark,
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 12),
          const Text(
            'Kişi Seç:',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: _textDark,
            ),
          ),
          const SizedBox(height: 8),
          ..._controller.roommates.map((member) {
            final isPicked = member.name == _selectedMemberName;
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => setState(() => _selectedMemberName = member.name),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: isPicked
                        ? _limeSoft.withValues(alpha: 0.75)
                        : _cardBg,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: isPicked ? _limePrimary : const Color(0xFFE5EAE2),
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 32,
                        height: 32,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: member.badgeColor,
                          shape: BoxShape.circle,
                        ),
                        child: Text(
                          member.initials,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          member.name,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: _textDark,
                          ),
                        ),
                      ),
                      Icon(
                        isPicked
                            ? Icons.check_circle_rounded
                            : Icons.radio_button_unchecked_rounded,
                        size: 19,
                        color: const Color(0xFF284718),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
          const SizedBox(height: 6),
          SizedBox(
            width: double.infinity,
            height: 42,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: _limePrimary,
                foregroundColor: _textDark,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
              ),
              onPressed: () {
                final targetName =
                    _selectedMemberName ?? _controller.roommates.first.name;
                _controller.reassignChore(activeChore.id, targetName);
                setState(() {
                  _isShiftPanelOpen = false;
                  _statusBannerText =
                      '${activeChore.title} görevi $targetName kişisine atandı.';
                });
              },
              child: const Text(
                'Görevi Ata',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInlineAddChorePanel() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.95),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: _limeBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Yeni Görev Ekle',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: _textDark,
                ),
              ),
              InkWell(
                onTap: () => setState(() => _isAddPanelOpen = false),
                child: const Icon(
                  Icons.close_rounded,
                  size: 18,
                  color: _textMuted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: _cardBg,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFE3E8E1)),
            ),
            child: EditableText(
              controller: _newTitleController,
              focusNode: FocusNode(),
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: _textDark,
              ),
              cursorColor: _textDark,
              backgroundCursorColor: Colors.transparent,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _controller.roommates.map((member) {
              final isSelected = member.name == _newChoreMember;
              return Material(
                color: isSelected ? _limePrimary : _cardBg,
                borderRadius: BorderRadius.circular(14),
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => setState(() => _newChoreMember = member.name),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: isSelected
                            ? const Color(0xFF8CD926)
                            : const Color(0xFFE3E8E1),
                      ),
                    ),
                    child: Text(
                      member.name,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: isSelected
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: _textDark,
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: ChoreIconType.values.map((icon) {
              final active = _newChoreIcon == icon;
              return Material(
                color: active ? _limePrimary : _cardBg,
                borderRadius: BorderRadius.circular(14),
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => setState(() => _newChoreIcon = icon),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: active
                            ? const Color(0xFF8CD926)
                            : const Color(0xFFE3E8E1),
                      ),
                    ),
                    child: Text(
                      _iconLabel(icon),
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                        color: _textDark,
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 42,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: _limePrimary,
                foregroundColor: _textDark,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
              ),
              onPressed: () {
                final title = _newTitleController.text.trim();
                if (title.isEmpty) return;
                _controller.addChore(
                  title: title,
                  assignee: _newChoreMember,
                  scheduleText: _newTimeController.text,
                  iconType: _newChoreIcon,
                );
                _newTitleController.clear();
                setState(() {
                  _isAddPanelOpen = false;
                  _statusBannerText = '$title görevi eklendi.';
                });
              },
              child: const Text(
                'Kaydet',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWeeklyShiftCard() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.90),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFE7EDE3)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF1F2421).withValues(alpha: 0.03),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Haftalık Ev Nöbeti',
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w700,
                  color: _textDark,
                  letterSpacing: -0.3,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFEAF7D4),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Text(
                  'Bu hafta',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF2B4229),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Tamamlanan Görev',
                      style: TextStyle(
                        fontSize: 13,
                        color: _textMuted,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 4),
                    RichText(
                      text: TextSpan(
                        children: [
                          TextSpan(
                            text:
                                '${_controller.completedCount} / ${_controller.totalCount} ',
                            style: const TextStyle(
                              fontSize: 28,
                              fontWeight: FontWeight.w800,
                              color: _textDark,
                              letterSpacing: -0.6,
                            ),
                          ),
                          const TextSpan(
                            text: 'Görev',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w500,
                              color: _textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        const Text(
                          'Nöbet Ekibi',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: _textMuted,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(width: 8),
                        ..._controller.roommates.map(
                          (m) => Container(
                            margin: const EdgeInsets.only(right: 4),
                            width: 24,
                            height: 24,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: m.badgeColor,
                              shape: BoxShape.circle,
                            ),
                            child: Text(
                              m.initials,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 9.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              SizedBox(
                width: 108,
                height: 108,
                child: CustomPaint(
                  painter: _CompletionRingPainter(
                    progress: _controller.completionRatio,
                    ringBg: const Color(0xFFC8FF66),
                    arcColor: const Color(0xFF3A5A28),
                  ),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${_controller.completionPercent}%',
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: _textDark,
                            height: 1.05,
                          ),
                        ),
                        const SizedBox(height: 2),
                        const Text(
                          'tamamlandı',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w500,
                            color: Color(0xFF475049),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            height: 46,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: _limePrimary,
                foregroundColor: _textDark,
                elevation: 0,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(23),
                ),
              ),
              onPressed: _toggleShiftPanel,
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Görev Değiştir',
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Icon(Icons.arrow_forward_rounded, size: 20),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildChoreTile(ChoreItem chore) {
    final bool isDone = chore.status == ChoreStatus.done;
    final bool isUpNext = chore.status == ChoreStatus.upNext;

    final String badgeLabel = switch (chore.status) {
      ChoreStatus.done => 'Tamam',
      ChoreStatus.upNext => 'Sırada',
      ChoreStatus.pending => 'Bekliyor',
    };

    final Color badgeBg = switch (chore.status) {
      ChoreStatus.done => _limePrimary,
      ChoreStatus.upNext => const Color(0xFFF3F6F1),
      ChoreStatus.pending => const Color(0xFFF4F6F3),
    };

    final Color badgeText = switch (chore.status) {
      ChoreStatus.done => _textDark,
      ChoreStatus.upNext => const Color(0xFF4A504C),
      ChoreStatus.pending => const Color(0xFF5B625D),
    };

    final BorderSide badgeBorder = switch (chore.status) {
      ChoreStatus.done => BorderSide.none,
      ChoreStatus.upNext => const BorderSide(color: Color(0xFFE2E7DF)),
      ChoreStatus.pending => const BorderSide(color: Color(0xFFE5EAE2)),
    };

    return Material(
      color: isDone
          ? _limeSoft.withValues(alpha: 0.72)
          : Colors.white.withValues(alpha: 0.90),
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => _controller.toggleChoreStatus(chore.id),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isDone ? _limeBorder : const Color(0xFFE7EDE3),
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: isDone
                      ? Colors.white.withValues(alpha: 0.7)
                      : const Color(0xFFF4F6F3),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(
                  isDone ? Icons.check_rounded : _iconData(chore.iconType),
                  size: 20,
                  color: isDone
                      ? const Color(0xFF284718)
                      : const Color(0xFF3E4540),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      chore.title,
                      style: const TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                        color: _textDark,
                        letterSpacing: -0.2,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${chore.assignee} · ${chore.scheduleText}',
                      style: TextStyle(
                        fontSize: 12,
                        color: isDone ? const Color(0xFF47593C) : _textMuted,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: EdgeInsets.symmetric(
                  horizontal: isUpNext ? 14 : 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: badgeBg,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.fromBorderSide(badgeBorder),
                ),
                child: Text(
                  badgeLabel,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: badgeText,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CompletionRingPainter extends CustomPainter {
  final double progress;
  final Color ringBg;
  final Color arcColor;

  _CompletionRingPainter({
    required this.progress,
    required this.ringBg,
    required this.arcColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const double strokeWidth = 10.0;
    final Offset center = Offset(size.width / 2, size.height / 2);
    final double radius = (math.min(size.width, size.height) - strokeWidth) / 2;

    final Paint basePaint = Paint()
      ..color = ringBg
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    canvas.drawCircle(center, radius, basePaint);

    if (progress > 0) {
      final Paint progressPaint = Paint()
        ..color = arcColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round;

      final double sweepAngle = 2 * math.pi * progress.clamp(0.0, 1.0);
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        -math.pi / 2,
        sweepAngle,
        false,
        progressPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _CompletionRingPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.ringBg != ringBg ||
        oldDelegate.arcColor != arcColor;
  }
}
