import 'package:rafiki_app/core/theme/app_theme.dart';
import 'package:rafiki_app/core/theme/theme_provider.dart';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:rafiki_app/core/widgets/category_chips.dart';
import 'package:rafiki_app/core/widgets/glass_panel.dart';
import 'package:rafiki_app/core/widgets/pinned_header.dart';
import 'package:rafiki_app/core/widgets/segmented_tabs.dart';
import 'package:rafiki_app/features/companions/data/models/sahabi_model.dart';
import 'package:rafiki_app/features/companions/data/datasources/sahaba_list_data.dart';

import 'package:rafiki_app/features/companions/presentation/pages/companion_details_page.dart';

// ─── COLOUR TOKENS ────────────────────────────────────────────────────────────

class _C {
  static bool get _l => ThemeProvider.instance.isLight;
  static Color get bg        => _l ? const Color(0xFFF8F6F0) : const Color(0xFF07090F);
  static Color get surface   => _l ? const Color(0xFFFFFFFF) : const Color(0xFF0D1120);
  static Color get gold      => _l ? const Color(0xFF8D5B18) : const Color(0xFFD4A843);
  static Color get goldLight => _l ? const Color(0xFFB48216) : const Color(0xFFF0C870);
  static Color get onCard    => _l ? const Color(0xFF111827) : const Color(0xFFF5EDD8);
  static Color get muted     => _l ? const Color(0xFF6B7280) : const Color(0xFF4A5568);
}

// ─── MAIN WIDGET ──────────────────────────────────────────────────────────────

class CompanionsPage extends StatefulWidget {
  const CompanionsPage({super.key});

  @override
  State<CompanionsPage> createState() => _CompanionsPageState();
}

class _CompanionsPageState extends State<CompanionsPage> with SingleTickerProviderStateMixin {
  late final AnimationController _entryCtrl;
  int _selectedTab = 0; // 0 = الصحابة الكرام, 1 = كبار التابعين
  String _selectedCategory = "الكل";

  final List<String> _categories = [
    "الكل",
    "الخلفاء الراشدون",
    "العشرة المبشرون",
    "آل البيت",
    "المهاجرون",
    "الأنصار",
    "أهل بدر",
    "أهل الرضوان",
    "رواة الحديث",
    "القادة والفرسان",
    "الشهداء",
    "الصحابيات"
  ];

  @override
  void initState() {
    super.initState();
    _entryCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..forward();
  }

  @override
  void dispose() {
    _entryCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final activeList = _selectedTab == 0 ? sahabaList : tabiList;
    final filteredList = _selectedCategory == "الكل"
        ? activeList
        : activeList.where((s) => s.categories.contains(_selectedCategory)).toList();

    return ListenableBuilder(
      listenable: ThemeProvider.instance,
      builder: (context, _) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: AppTheme.overlayStyle(
          isDark: !_C._l,
          navigationBarColor: _C.bg,
        ),
        child: Scaffold(
        backgroundColor: _C.bg,
        body: Stack(
          children: [
            const _Background(),
            SafeArea(
              bottom: false,
              child: NestedScrollView(
                headerSliverBuilder: (context, innerBoxIsScrolled) {
                  return [
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: _buildHeader(),
                      ),
                    ),
                    SliverPersistentHeader(
                      pinned: true,
                      delegate: PinnedHeader(
                        height: 66,
                        background: _C.bg,
                        child: _buildSegmentedControl(),
                      ),
                    ),
                    if (_selectedTab == 0)
                      SliverToBoxAdapter(
                        child: _buildCategoryRow(),
                      ),
                  ];
                },
                body: _buildGrid(filteredList),
              ),
            ),
          ],
        ),
      ),
    ),
    );
  }

  // ── SEGMENTED CONTROL ──────────────────────────────────────────────────────

  Widget _buildSegmentedControl() {
    return SegmentedTabs(
      labels: ['الصحابة الكرام', 'كبار التابعين'],
      index: _selectedTab,
      onChanged: (i) {
        setState(() {
          _selectedTab = i;
          _selectedCategory = 'الكل';
        });
      },
    );
  }

  // ── CATEGORIES ─────────────────────────────────────────────────────────────

  Widget _buildCategoryRow() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: CategoryChips(
        items: _categories,
        selected: _selectedCategory,
        onSelected: (cat) => setState(() => _selectedCategory = cat),
        selectedColor: _C.gold,
        backgroundColor: _C.surface,
        unselectedLabel: _C.goldLight,
        selectedLabel: _C.bg,
      ),
    );
  }

  // ── HEADER ────────────────────────────────────────────────────────────────

  Widget _buildHeader() {
    return AnimatedBuilder(
      animation: _entryCtrl,
      builder: (_, child) => Opacity(
        opacity: (_entryCtrl.value * 2).clamp(0.0, 1.0),
        child: Transform.translate(
          offset: Offset(0, (1 - _entryCtrl.value) * -16),
          child: child,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                SizedBox(width: 40),
                Expanded(
                  child: Text(
                    "الموسوعة الإسلامية",
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: _C.goldLight,
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.5,
                      shadows: [Shadow(color: Color(0x33D4A843), blurRadius: 15)],
                    ),
                  ),
                ),
                GestureDetector(
                  onTap: () {
                    HapticFeedback.lightImpact();
                    Navigator.maybePop(context);
                  },
                  child: Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: _C.surface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: _C.gold.withValues(alpha: 0.35), width: 0.8),
                    ),
                    child: Icon(
                      Icons.arrow_forward_ios_rounded,
                      color: _C.goldLight,
                      size: 18,
                    ),
                  ),
                ),
              ],
            ),
            SizedBox(height: 4),
            Text(
              "سير الأعلام والشخصيات الإسلامية",
              style: TextStyle(color: _C.muted, fontSize: 12.5),
            ),
            SizedBox(height: 12),
            Container(
              height: 1,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Colors.transparent,
                    _C.gold.withValues(alpha: 0.25),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── GRID ──────────────────────────────────────────────────────────────────

  Widget _buildGrid(List<Sahabi> list) {
    if (list.isEmpty) {
      return Center(
        child: Text(
          "لا توجد عناصر في هذا التصنيف",
          style: TextStyle(color: _C.muted, fontSize: 15),
        ),
      );
    }
    return GridView.builder(
      key: ValueKey("$_selectedTab-$_selectedCategory"),
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 28),
      itemCount: list.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        childAspectRatio: 0.72,
      ),
      itemBuilder: (context, index) {
        return SahabiCard(
          sahabi: list[index],
          index: index,
          entryController: _entryCtrl,
          onTap: () => pushPage(
            context,
            SahabiDetails.fromName(list[index].name),
          ),
        );
      },
    );
  }
}

// ─── SAHABI CARD ─────────────────────────────────────────────────────────────

class SahabiCard extends StatefulWidget {
  final Sahabi sahabi;
  final int index;
  final AnimationController entryController;
  final VoidCallback onTap;

  const SahabiCard({
    super.key,
    required this.sahabi,
    required this.index,
    required this.entryController,
    required this.onTap,
  });

  @override
  State<SahabiCard> createState() => SahabiCardState();
}

class SahabiCardState extends State<SahabiCard> with SingleTickerProviderStateMixin {
  late final AnimationController _pressCtrl;
  late final Animation<double> _entryFade;
  late final Animation<double> _entrySlide;

  @override
  void initState() {
    super.initState();

    _pressCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 130),
      lowerBound: 0.0,
      upperBound: 0.04,
    );

    final start = (widget.index * 0.065).clamp(0.0, 0.82);
    final end   = (start + 0.30).clamp(0.0, 1.0);
    final curve = CurvedAnimation(
      parent: widget.entryController,
      curve: Interval(start, end, curve: Curves.easeOutCubic),
    );
    _entryFade  = curve;
    _entrySlide = Tween<double>(begin: 28, end: 0).animate(curve);
  }

  @override
  void dispose() {
    _pressCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([widget.entryController, _pressCtrl]),
      builder: (_, __) => Opacity(
        opacity: _entryFade.value.clamp(0.0, 1.0),
        child: Transform.translate(
          offset: Offset(0, _entrySlide.value),
          child: Transform.scale(
            scale: 1.0 - _pressCtrl.value,
            child: _buildCard(),
          ),
        ),
      ),
    );
  }

  Widget _buildCard() {
    final s = widget.sahabi;
    return GestureDetector(
      onTapDown: (_) => _pressCtrl.forward(),
      onTapUp: (_) { _pressCtrl.reverse(); widget.onTap(); },
      onTapCancel: () => _pressCtrl.reverse(),
      child: Hero(
        tag: s.name,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            color: _C.surface,
            border: Border.all(color: s.accent.withValues(alpha: 0.28), width: 1.2),
            boxShadow: [
              BoxShadow(
                color: s.accent.withValues(alpha: 0.14),
                blurRadius: 16,
                offset: const Offset(0, 5),
              ),
              BoxShadow(
                color: Colors.black.withValues(alpha: _C._l ? 0.04 : 0.35),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: Stack(
              children: [
                Positioned(
                  top: -24,
                  right: -24,
                  child: Container(
                    width: 80,
                    height: 80,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: s.accent.withValues(alpha: 0.12),
                    ),
                  ),
                ),
                Positioned(
                  top: 0, left: 0, right: 0,
                  child: Container(
                    height: 2.5,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          Colors.transparent,
                          s.accent.withValues(alpha: 0.9),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                ),
                Positioned.fill(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: s.accent.withValues(alpha: 0.12),
                            border: Border.all(color: s.accent.withValues(alpha: 0.45), width: 1.5),
                            boxShadow: [
                              BoxShadow(
                                color: s.accent.withValues(alpha: 0.25),
                                blurRadius: 10,
                                spreadRadius: 1,
                              ),
                            ],
                          ),
                          child: Center(
                            child: Text(
                              s.initial,
                              style: TextStyle(
                                color: s.accent,
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                        SizedBox(height: 6),
                        Text(
                          s.name,
                          textDirection: TextDirection.rtl,
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: _C.onCard,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            height: 1.25,
                          ),
                        ),
                        SizedBox(height: 3),
                        Text(
                          s.title,
                          textDirection: TextDirection.rtl,
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: s.accent.withValues(alpha: 0.9),
                            fontSize: 9.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        SizedBox(height: 5),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.arrow_back_ios_new_rounded, color: _C.muted, size: 9),
                            SizedBox(width: 4),
                            Text(
                              "اقرأ السيرة",
                              textDirection: TextDirection.rtl,
                              style: TextStyle(color: _C.muted, fontSize: 9.5),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ─── BACKGROUND ───────────────────────────────────────────────────────────────

class _Background extends StatelessWidget {
  const _Background();

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: RepaintBoundary(child: CustomPaint(painter: _BgPainter())),
    );
  }
}

class _BgPainter extends CustomPainter {
  static final _stars = List.generate(60, (i) {
    final r = math.Random(i * 37 + 11);
    return (
      x: r.nextDouble(),
      y: r.nextDouble(),
      rad: r.nextDouble() * 1.2 + 0.2,
      o: r.nextDouble() * 0.28 + 0.05,
    );
  });

  @override
  void paint(Canvas canvas, Size sz) {
    if (_C._l) {
      canvas.drawRect(
        Rect.fromLTWH(0, 0, sz.width, sz.height),
        Paint()..color = const Color(0xFFF8F6F0),
      );
      return;
    }
    canvas.drawRect(
      Rect.fromLTWH(0, 0, sz.width, sz.height),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF080A12), Color(0xFF07090F)],
        ).createShader(Rect.fromLTWH(0, 0, sz.width, sz.height)),
    );

    canvas.drawRect(
      Rect.fromLTWH(0, 0, sz.width, sz.height),
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(0.75, -0.75),
          radius: 0.55,
          colors: [const Color(0xFFD4A843).withValues(alpha: 0.055), Colors.transparent],
        ).createShader(Rect.fromLTWH(0, 0, sz.width, sz.height)),
    );

    final p = Paint()..style = PaintingStyle.fill;
    for (final s in _stars) {
      p.color = Colors.white.withValues(alpha: s.o);
      canvas.drawCircle(Offset(s.x * sz.width, s.y * sz.height), s.rad, p);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter _) => false;
}
