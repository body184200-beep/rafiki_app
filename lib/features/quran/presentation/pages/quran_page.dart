import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:rafiki_app/core/di/service_locator.dart';
import 'package:rafiki_app/core/theme/app_theme.dart';
import 'package:rafiki_app/core/theme/theme_provider.dart';
import 'package:rafiki_app/features/quran/domain/repositories/quran_repository.dart'
as quran;
import 'package:rafiki_app/features/quran/presentation/pages/quran_details_page.dart';
import 'package:rafiki_app/features/quran/presentation/widgets/quran_audio_player_bar.dart';
import 'package:rafiki_app/features/quran/presentation/widgets/quran_audio_view.dart';

// ── Arabic text normalization (for search) ──────────────────────────────

/// يوحّد النص العربي قبل المقارنة: يشيل التشكيل والتطويل، ويوحّد الهمزات
/// والتاء المربوطة والألف المقصورة، ويحوّل الأرقام العربية لإنجليزية.
String normalizeArabic(String input) {
  var s = input;

  // الأرقام العربية/الهندية -> إنجليزية
  const arabicDigits = '٠١٢٣٤٥٦٧٨٩';
  for (var i = 0; i < arabicDigits.length; i++) {
    s = s.replaceAll(arabicDigits[i], i.toString());
  }

  // التشكيل + التطويل + علامات المصحف
  s = s.replaceAll(
    RegExp(r'[\u0610-\u061A\u064B-\u065F\u0670\u06D6-\u06ED\u0640]'),
    '',
  );

  // توحيد الحروف المتشابهة
  s = s
      .replaceAll(RegExp(r'[أإآٱ]'), 'ا')
      .replaceAll('ة', 'ه')
      .replaceAll('ى', 'ي')
      .replaceAll('ؤ', 'و')
      .replaceAll('ئ', 'ي');

  return s.toLowerCase().trim();
}

final RegExp _surahPrefix = RegExp(r'^سوره\s*');

class MushafPage extends StatefulWidget {
  const MushafPage({super.key});

  @override
  State<MushafPage> createState() => _MushafPageState();
}

class _MushafPageState extends State<MushafPage> {
  final quran.QuranRepository _quranRepository = sl<quran.QuranRepository>();

  // ── Palette ───────────────────────────────────────────────────────────
  static bool get _l => ThemeProvider.instance.isLight;
  static Color get _bg         => _l ? const Color(0xFFF8F6F0) : const Color(0xff070B10);
  static Color get _bgGrad     => _l ? const Color(0xFFF0EBE1) : const Color(0xff0B1220);
  static Color get _surface    => _l ? const Color(0xFFFFFFFF) : const Color(0xff0F1520);
  static Color get _surfaceAlt => _l ? const Color(0xFFF3F4F6) : const Color(0xff131A28);
  static Color get _high       => _l ? const Color(0xFFE5E7EB) : const Color(0xff192035);
  static Color get _border     => _l ? const Color(0xFFE5E7EB) : const Color(0xff1C2540);
  static Color get _accent     => _l ? const Color(0xFF0F4A39) : const Color(0xff5DD3A8);
  static Color get _accentDim  => _l ? const Color(0xFF1D5A46) : const Color(0xff1F9E72);
  static Color get _gold       => _l ? const Color(0xFF8D5B18) : const Color(0xffD4A853);
  static Color get _textPri    => _l ? const Color(0xFF111827) : const Color(0xffEDF1F8);
  static Color get _textSec    => _l ? const Color(0xFF6B7280) : const Color(0xff7A8599);
  static Color get _textDim    => _l ? const Color(0xFF9CA3AF) : const Color(0xff2E3A50);
  static Color get _meccanClr  => const Color(0xff4A9ECC);
  static Color get _medinanClr => const Color(0xff8B6ED4);

  // ── State ─────────────────────────────────────────────────────────────
  List<Map<String, dynamic>> _surahs         = [];
  List<Map<String, dynamic>> _filteredSurahs = [];
  bool   _isLoading   = true;
  bool   _hasError    = false;
  String _searchQuery = '';
  int    _filterIndex = 0; // 0: الكل, 1: مكية, 2: مدنية
  int    _mainTab     = 0; // 0: المصحف, 1: المصحف الصوتي
  int?   _lastReadSurah;
  Map<String, dynamic>? _savedBookmark;

  // ── Controllers ───────────────────────────────────────────────────────
  final TextEditingController _searchCtrl = TextEditingController();
  final ScrollController      _scrollCtrl = ScrollController();
  bool _showScrollTop = false;

  static const List<String> _filterLabels = ['الكل', 'مكية', 'مدنية'];
  static List<Color> get _filterColors => [_accent, _meccanClr, _medinanClr];

  @override
  void initState() {
    super.initState();
    _scrollCtrl.addListener(() {
      if (!_scrollCtrl.hasClients) return;
      final show = _scrollCtrl.offset > 300;
      if (show != _showScrollTop) setState(() => _showScrollTop = show);
    });
    _fetchQuran();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  // ── Data ──────────────────────────────────────────────────────────────

  Map<String, dynamic>? _parseBookmark(String? raw) {
    if (raw == null) return null;
    try {
      final parsed = jsonDecode(raw) as Map<String, dynamic>;
      if (parsed['surahNumber'] is int &&
          parsed['surahName'] is String &&
          parsed['pageIndex'] is int) {
        return parsed;
      }
    } catch (_) {}
    return null;
  }

  Future<void> _fetchQuran() async {
    setState(() {
      _isLoading = true;
      _hasError = false;
    });

    try {
      final list = await _quranRepository.getSurahs();
      final prefs = await SharedPreferences.getInstance();
      final lastRead = prefs.getInt('quran_last_read_surah');
      final bookmark = _parseBookmark(prefs.getString('mushaf_global_bookmark'));

      if (!mounted) return;
      if (list.isNotEmpty) {
        setState(() {
          _surahs = list;
          _lastReadSurah = lastRead;
          _savedBookmark = bookmark;
          _isLoading = false;
        });
        _applyFilters();
      } else {
        setState(() {
          _isLoading = false;
          _hasError = true;
        });
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _hasError = true;
      });
    }
  }

  void _applyFilters() {
    final q = normalizeArabic(_searchQuery).replaceFirst(_surahPrefix, '');

    setState(() {
      _filteredSurahs = _surahs.where((s) {
        final name = normalizeArabic(s['name'] as String)
            .replaceFirst(_surahPrefix, '');
        final eng = normalizeArabic(s['englishName'] as String);
        final number = (s['number'] as int).toString();

        final matches = q.isEmpty ||
            name.contains(q) ||
            eng.contains(q) ||
            number == q;
        if (!matches) return false;

        if (_filterIndex == 0) return true;
        final type = (s['revelationType'] as String).toLowerCase();
        if (_filterIndex == 1) return type == 'meccan';
        if (_filterIndex == 2) return type == 'medinan';
        return true;
      }).toList();
    });
  }

  void _onSearch(String q) {
    _searchQuery = q;
    _applyFilters();
  }

  void _onFilterTap(int i) {
    HapticFeedback.selectionClick();
    _filterIndex = i;
    _applyFilters();
  }

  void _onTabChange(int tab) {
    if (_mainTab == tab) return;
    HapticFeedback.selectionClick();
    setState(() {
      _mainTab = tab;
      _showScrollTop = false; // الـ ScrollController مربوط بتبويب المصحف بس
    });
  }

  Future<void> _openSurah(Map<String, dynamic> surah, {int? initialPage}) async {
    HapticFeedback.selectionClick();
    final surahNum = surah['number'] as int;
    setState(() => _lastReadSurah = surahNum);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt('quran_last_read_surah', surahNum);
    } catch (_) {}
    if (!mounted) return;

    final ayahs = surah['ayahs'] as List?;
    final int startMushafPage = initialPage ??
        (ayahs != null && ayahs.isNotEmpty ? (ayahs[0]['page'] as int) : 1);

    Navigator.push(
      context,
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 400),
        pageBuilder: (_, __, ___) => SurahDetailPage(
          allSurahs: _surahs,
          initialSurahIndex: _surahs.indexWhere((s) => s['number'] == surahNum),
          surahName: surah['name'] as String,
          surahNumber: surahNum,
          ayat: List<String>.from(
            (surah['ayahs'] as List).map((a) => a['text']),
          ),
          initialPage: startMushafPage,
        ),
        transitionsBuilder: (_, anim, __, child) {
          return FadeTransition(
            opacity: CurvedAnimation(parent: anim, curve: Curves.easeOut),
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0.04, 0),
                end: Offset.zero,
              ).animate(CurvedAnimation(parent: anim, curve: Curves.easeOut)),
              child: child,
            ),
          );
        },
      ),
    ).then((_) => _refreshBookmark());
  }

  Future<void> _refreshBookmark() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final bookmark = _parseBookmark(prefs.getString('mushaf_global_bookmark'));
      if (mounted) setState(() => _savedBookmark = bookmark);
    } catch (_) {}
  }

  // ── Header hero ───────────────────────────────────────────────────────

  Widget _headerHero() {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 0),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _border),
      ),
      child: Row(
        children: [
          if (Navigator.canPop(context)) ...[
            GestureDetector(
              onTap: () => Navigator.pop(context),
              child: Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: _high.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: _border),
                ),
                child: Icon(
                  Icons.arrow_back_ios_rounded,
                  color: _textSec,
                  size: 15,
                ),
              ),
            ),
            const SizedBox(width: 14),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'المصحف الشريف',
                  textDirection: TextDirection.rtl,
                  style: TextStyle(
                    color: _textPri,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '١١٤ سورة • ٣٠ جزء • ٦٢٣٦ آية',
                  style: TextStyle(
                    color: _gold,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: _accent.withValues(alpha: 0.08),
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.menu_book_rounded, color: _accent, size: 20),
          ),
        ],
      ),
    );
  }

  // ── Bookmark Card / Continue Reading ──────────────────────────────────

  Widget _bookmarkCard() {
    if (_isLoading || _hasError || _savedBookmark == null) {
      return const SizedBox.shrink();
    }

    final surahNum = _savedBookmark!['surahNumber'] as int?;
    final surahName = _savedBookmark!['surahName'] as String? ?? '';
    final mushafPage = (_savedBookmark!['mushafPage'] as int?) ??
        (_savedBookmark!['pageIndex'] as int? ?? 1);
    final ayahNum = _savedBookmark!['ayahNumber'] as int? ?? 1;

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      child: GestureDetector(
        onTap: () {
          if (surahNum != null && _surahs.isNotEmpty) {
            final surah = _surahs.firstWhere(
                  (s) => s['number'] == surahNum,
              orElse: () => _surahs.first,
            );
            _openSurah(surah, initialPage: mushafPage);
          }
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: _surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: _gold.withValues(alpha: 0.3)),
          ),
          child: Row(
            children: [
              Icon(Icons.bookmark_rounded, color: _gold, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'متابعة القراءة: سورة $surahName • آية $ayahNum',
                  style: TextStyle(
                    color: _textPri,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Icon(Icons.arrow_back_ios_rounded, color: _gold, size: 12),
            ],
          ),
        ),
      ),
    );
  }

  // ── Main Tab Switch (المصحف / المصحف الصوتي) ──────────────────────────

  Widget _tabSwitch() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _border),
      ),
      child: Row(
        children: [
          Expanded(
            child: GestureDetector(
              onTap: () => _onTabChange(0),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                  color: _mainTab == 0
                      ? _accent.withValues(alpha: 0.14)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: _mainTab == 0
                        ? _accent.withValues(alpha: 0.4)
                        : Colors.transparent,
                  ),
                ),
                child: Center(
                  child: Text(
                    'المصحف (${_surahs.isEmpty ? 114 : _surahs.length} سورة)',
                    style: TextStyle(
                      color: _mainTab == 0 ? _accent : _textSec,
                      fontSize: 13,
                      fontWeight:
                      _mainTab == 0 ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: GestureDetector(
              onTap: () => _onTabChange(1),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                  color: _mainTab == 1
                      ? _gold.withValues(alpha: 0.16)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: _mainTab == 1
                        ? _gold.withValues(alpha: 0.45)
                        : Colors.transparent,
                  ),
                ),
                child: Center(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.headphones_rounded,
                        size: 15,
                        color: _mainTab == 1 ? _gold : _textSec,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'المصحف الصوتي',
                        style: TextStyle(
                          color: _mainTab == 1 ? _gold : _textSec,
                          fontSize: 13,
                          fontWeight:
                          _mainTab == 1 ? FontWeight.w700 : FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Search bar ────────────────────────────────────────────────────────

  Widget _searchBar() {
    return Container(
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _border),
      ),
      child: TextField(
        controller: _searchCtrl,
        onChanged: _onSearch,
        textDirection: TextDirection.rtl,
        style: TextStyle(
          color: _textPri,
          fontSize: 14,
          fontWeight: FontWeight.w400,
        ),
        cursorColor: _accent,
        decoration: InputDecoration(
          border: InputBorder.none,
          isDense: true,
          contentPadding:
          const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          hintText: 'ابحث باسم السورة أو رقمها...',
          hintStyle: TextStyle(color: _textDim, fontSize: 13),
          prefixIcon: Padding(
            padding: const EdgeInsets.only(right: 6),
            child: Icon(
              Icons.search_rounded,
              color: _searchQuery.isNotEmpty ? _accent : _textDim,
              size: 20,
            ),
          ),
          suffixIcon: _searchQuery.isNotEmpty
              ? IconButton(
            icon: Icon(Icons.close_rounded, color: _textSec, size: 18),
            onPressed: () {
              _searchCtrl.clear();
              _onSearch('');
            },
          )
              : null,
        ),
      ),
    );
  }

  // ── Filter chips ──────────────────────────────────────────────────────

  Widget _filterRow() {
    return Row(
      children: [
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            reverse: true,
            child: Row(
              children: List.generate(_filterLabels.length, (i) {
                final isSelected = _filterIndex == i;
                final color = _filterColors[i];
                return Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: GestureDetector(
                    onTap: () => _onFilterTap(i),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 6),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? color.withValues(alpha: 0.12)
                            : _surfaceAlt,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: isSelected
                              ? color.withValues(alpha: 0.5)
                              : _border,
                          width: isSelected ? 1.2 : 0.8,
                        ),
                      ),
                      child: Text(
                        _filterLabels[i],
                        style: TextStyle(
                          color: isSelected ? color : _textSec,
                          fontSize: 12,
                          fontWeight:
                          isSelected ? FontWeight.w700 : FontWeight.w400,
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(right: 8),
          child: Text(
            '${_filteredSurahs.length} سورة',
            style: TextStyle(color: _textDim, fontSize: 11),
          ),
        ),
      ],
    );
  }

  // ── Surah card ────────────────────────────────────────────────────────

  Widget _surahCard(Map<String, dynamic> surah) {
    final num = surah['number'] as int;
    final revType = surah['revelationType'] as String;

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: _SurahTile(
        number: num,
        name: surah['name'] as String,
        engName: surah['englishName'] as String,
        ayahCount: surah['numberOfAyahs'] as int,
        isMeccan: revType.toLowerCase() == 'meccan',
        isLastRead: _lastReadSurah == num,
        onTap: () => _openSurah(surah),
        surface: _surface,
        border: _border,
        gold: _gold,
        textPri: _textPri,
        textSec: _textSec,
      ),
    );
  }

  // ── States ────────────────────────────────────────────────────────────

  Widget _errorState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: _surface,
              shape: BoxShape.circle,
              border: Border.all(color: _border),
            ),
            child: Icon(Icons.wifi_off_rounded, color: _textSec, size: 32),
          ),
          const SizedBox(height: 20),
          Text(
            'تعذّر تحميل المصحف',
            style: TextStyle(
              color: _textPri,
              fontSize: 17,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'حدث خطأ أثناء تحميل البيانات المحلية',
            style: TextStyle(color: _textSec, fontSize: 13),
          ),
          const SizedBox(height: 28),
          GestureDetector(
            onTap: _fetchQuran,
            child: Container(
              padding:
              const EdgeInsets.symmetric(horizontal: 28, vertical: 13),
              decoration: BoxDecoration(
                color: _accentDim.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: _accentDim),
              ),
              child: Text(
                'إعادة المحاولة',
                style: TextStyle(
                  color: _accent,
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _emptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.search_off_rounded, color: _textDim, size: 48),
          const SizedBox(height: 14),
          Text(
            'لا نتائج لـ "$_searchQuery"',
            textDirection: TextDirection.rtl,
            style: TextStyle(color: _textSec, fontSize: 15),
          ),
          const SizedBox(height: 6),
          Text(
            'جرّب كلمة أخرى أو رقماً آخر',
            style: TextStyle(color: _textDim, fontSize: 12),
          ),
        ],
      ),
    );
  }

  Widget _loadingState() {
    return ListView.builder(
      itemCount: 10,
      padding: const EdgeInsets.only(top: 4),
      physics: const NeverScrollableScrollPhysics(),
      itemBuilder: (_, i) => _ShimmerCard(
        delay: i * 70,
        surface: _surface,
        high: _high,
        border: _border,
      ),
    );
  }

  // ── Build ─────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: ThemeProvider.instance,
      builder: (context, _) => Directionality(
        textDirection: TextDirection.rtl,
        child: AnnotatedRegion<SystemUiOverlayStyle>(
          value: AppTheme.overlayStyle(
            isDark: !_l,
            navigationBarColor: _bg,
          ),
          child: Scaffold(
            backgroundColor: _bg,
            floatingActionButton: AnimatedScale(
              scale: (_mainTab == 0 && _showScrollTop) ? 1.0 : 0.0,
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOutBack,
              child: FloatingActionButton.small(
                onPressed: () {
                  if (!_scrollCtrl.hasClients) return;
                  _scrollCtrl.animateTo(
                    0,
                    duration: const Duration(milliseconds: 500),
                    curve: Curves.easeOutCubic,
                  );
                },
                backgroundColor: _accentDim,
                elevation: 0,
                child: const Icon(
                  Icons.keyboard_arrow_up_rounded,
                  color: Colors.white,
                ),
              ),
            ),
            body: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [_bg, _bgGrad],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
              ),
              child: SafeArea(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 8),
                    _headerHero(),

                    // Bookmark card (يتحكم في مسافته الداخلية)
                    _bookmarkCard(),

                    const SizedBox(height: 10),
                    _tabSwitch(),
                    const SizedBox(height: 10),

                    // Search & filters (تبويب المصحف فقط)
                    if (_mainTab == 0 && !_isLoading && !_hasError) ...[
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: _searchBar(),
                      ),
                      const SizedBox(height: 10),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: _filterRow(),
                      ),
                      const SizedBox(height: 8),
                    ],

                    // List (السور أو المصحف الصوتي)
                    Expanded(
                      child: _hasError
                          ? _errorState()
                          : _isLoading
                          ? _loadingState()
                          : _mainTab == 0
                          ? (_filteredSurahs.isEmpty
                          ? _emptyState()
                          : ListView.builder(
                        controller: _scrollCtrl,
                        physics:
                        const BouncingScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(
                            16, 4, 16, 32),
                        itemCount: _filteredSurahs.length,
                        itemBuilder: (_, idx) =>
                            _surahCard(_filteredSurahs[idx]),
                      ))
                          : QuranAudioView(
                        surahs: _surahs,
                        surfaceColor: _surface,
                        accentColor: _accent,
                        goldColor: _gold,
                        textColor: _textPri,
                        textMutedColor: _textSec,
                      ),
                    ),

                    // Persistent audio player bar
                    QuranAudioPlayerBar(
                      surfaceColor: _surface,
                      accentColor: _accent,
                      goldColor: _gold,
                      textColor: _textPri,
                      textMutedColor: _textSec,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ── Surah tile ────────────────────────────────────────────────────────────

class _SurahTile extends StatelessWidget {
  final int number;
  final String name;
  final String engName;
  final int ayahCount;
  final bool isMeccan;
  final bool isLastRead;
  final VoidCallback onTap;

  // ألوان الثيم الحالي (بتتبعت من الصفحة الرئيسية)
  final Color surface;
  final Color border;
  final Color gold;
  final Color textPri;
  final Color textSec;

  const _SurahTile({
    required this.number,
    required this.name,
    required this.engName,
    required this.ayahCount,
    required this.isMeccan,
    required this.isLastRead,
    required this.onTap,
    required this.surface,
    required this.border,
    required this.gold,
    required this.textPri,
    required this.textSec,
  });

  @override
  Widget build(BuildContext context) {
    final typeLabel = isMeccan ? 'مكية' : 'مدنية';

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isLastRead ? gold.withValues(alpha: 0.35) : border,
              width: isLastRead ? 1.2 : 0.8,
            ),
          ),
          child: Row(
            children: [
              // رقم السورة
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: isLastRead
                      ? gold.withValues(alpha: 0.12)
                      : textPri.withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: isLastRead
                        ? gold.withValues(alpha: 0.35)
                        : textPri.withValues(alpha: 0.08),
                  ),
                ),
                child: Center(
                  child: Text(
                    '$number',
                    style: TextStyle(
                      color: isLastRead ? gold : textPri,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 14),

              // اسم السورة
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            name,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: textPri,
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        if (isLastRead) ...[
                          const SizedBox(width: 8),
                          Icon(Icons.bookmark_rounded, color: gold, size: 14),
                        ],
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '$typeLabel • $ayahCount آية',
                      style: TextStyle(color: textSec, fontSize: 11.5),
                    ),
                  ],
                ),
              ),

              // الاسم الإنجليزي والسهم
              Text(
                engName,
                style: TextStyle(
                  color: textSec.withValues(alpha: 0.6),
                  fontSize: 11,
                ),
              ),
              const SizedBox(width: 6),
              Icon(
                Icons.arrow_back_ios_rounded,
                color: textSec.withValues(alpha: 0.35),
                size: 11,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Shimmer card ──────────────────────────────────────────────────────────

class _ShimmerCard extends StatefulWidget {
  final int delay;
  final Color surface;
  final Color high;
  final Color border;

  const _ShimmerCard({
    required this.delay,
    required this.surface,
    required this.high,
    required this.border,
  });

  @override
  State<_ShimmerCard> createState() => _ShimmerCardState();
}

class _ShimmerCardState extends State<_ShimmerCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _anim;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );
    _anim = CurvedAnimation(parent: _ctrl, curve: Curves.easeInOut);
    Future.delayed(Duration(milliseconds: widget.delay), () {
      if (mounted) _ctrl.repeat(reverse: true);
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _anim,
      builder: (_, __) {
        final t = _anim.value;
        return Container(
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: widget.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: widget.border),
          ),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: widget.high.withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _shimmerBox(width: 110, height: 13, t: t),
                    const SizedBox(height: 8),
                    _shimmerBox(width: 75, height: 10, t: t, opacity: 0.6),
                  ],
                ),
              ),
              _shimmerBox(width: 26, height: 13, t: t),
            ],
          ),
        );
      },
    );
  }

  Widget _shimmerBox({
    required double width,
    required double height,
    required double t,
    double opacity = 1.0,
  }) {
    return Container(
      height: height,
      width: width,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            widget.high.withValues(alpha: (0.3 + t * 0.35) * opacity),
            widget.high.withValues(alpha: (0.5 + t * 0.2) * opacity),
            widget.high.withValues(alpha: (0.3 + t * 0.35) * opacity),
          ],
          stops: const [0.0, 0.5, 1.0],
        ),
        borderRadius: BorderRadius.circular(6),
      ),
    );
  }
}