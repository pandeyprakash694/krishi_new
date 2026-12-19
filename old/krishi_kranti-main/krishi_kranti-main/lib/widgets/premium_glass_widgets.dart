import 'dart:ui';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

// ── Shared Colors for the Light Aurora Vibe ────────────────────────────────
const Color _lightBg = Color(0xFFFDFCFE);
const Color _auroraGreen = Color(0xFFD1FAE5); // Mint
const Color _auroraPurple = Color(0xFFEDE9FE); // Lavender
const Color _neonCyan = Color(0xFF0EA5E9);
const Color _neonPink = Color(0xFFD946EF);
const Color _neonPurple = Color(0xFF8B5CF6);
const Color _neonGreen = Color(0xFF10B981);
const Color _neonOrange = Color(0xFFF59E0B);

/// ── 1. Animated Ambient Background ──────────────────────────────────────────
/// A deep, slowly rotating gradient background that makes the glass stand out.
class AnimatedAmbientBackground extends StatefulWidget {
  final Widget child;
  const AnimatedAmbientBackground({super.key, required this.child});

  @override
  State<AnimatedAmbientBackground> createState() =>
      _AnimatedAmbientBackgroundState();
}

class _AnimatedAmbientBackgroundState extends State<AnimatedAmbientBackground>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 25),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned.fill(child: Container(color: _lightBg)),
        // Aurora Blobs (Moving slowly)
        AnimatedBuilder(
          animation: _controller,
          builder: (context, child) {
            return Stack(
              children: [
                _buildBlob(
                  color: _auroraGreen.withValues(alpha: 0.6),
                  size: 400,
                  top: -50 + (50 * _controller.value),
                  left: -100 + (100 * _controller.value),
                ),
                _buildBlob(
                  color: _auroraPurple.withValues(alpha: 0.5),
                  size: 500,
                  bottom: -100 + (80 * (1 - _controller.value)),
                  right: -150 + (100 * _controller.value),
                ),
                _buildBlob(
                  color: _auroraGreen.withValues(alpha: 0.3),
                  size: 300,
                  top: 200 + (100 * (1 - _controller.value)),
                  right: 50,
                ),
              ],
            );
          },
        ),
        // Frosted overlay for the whole background
        Positioned.fill(
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 50, sigmaY: 50),
            child: Container(color: Colors.transparent),
          ),
        ),
        SafeArea(child: widget.child),
      ],
    );
  }

  Widget _buildBlob({
    required Color color,
    required double size,
    double? top,
    double? left,
    double? right,
    double? bottom,
  }) {
    return Positioned(
      top: top,
      left: left,
      right: right,
      bottom: bottom,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      ),
    );
  }
}

/// ── 2. Glass Card Wrapper ───────────────────────────────────────────────────
/// Wraps anything with a frosted glass translucent blur and a subtle glow.
class GlassCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double height;
  final double width;
  final Color glowColor;

  const GlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.height = double.infinity,
    this.width = double.infinity,
    this.glowColor = Colors.white,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height == double.infinity ? null : height,
      width: width == double.infinity ? null : width,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: glowColor.withValues(
              alpha: 0.04,
            ), // Soft shadow for light mode
            blurRadius: 15,
            spreadRadius: 0,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: BackdropFilter(
          filter: ImageFilter.blur(
            sigmaX: 8,
            sigmaY: 8,
          ), // Reduced for performance
          child: Container(
            padding: padding,
            decoration: BoxDecoration(
              color: Colors.white.withValues(
                alpha: 0.7,
              ), // Higher opacity for light theme
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: Colors.white.withValues(
                  alpha: 0.8,
                ), // Clean white border
                width: 1.5,
              ),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Colors.white.withValues(alpha: 0.9),
                  Colors.white.withValues(alpha: 0.5),
                ],
              ),
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// ── 3. Neon Asymmetric Stat Card ───────────────────────────────────────────
/// Taps to pulse, displays a huge, clean number with a dynamic icon.
class NeonStatCard extends StatefulWidget {
  final String title;
  final int value;
  final IconData icon;
  final Color neonColor;
  final bool isLarge;

  const NeonStatCard({
    super.key,
    required this.title,
    required this.value,
    required this.icon,
    required this.neonColor,
    this.isLarge = false,
  });

  @override
  State<NeonStatCard> createState() => _NeonStatCardState();
}

class _NeonStatCardState extends State<NeonStatCard>
    with SingleTickerProviderStateMixin {
  late AnimationController _pulse;
  late Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 150),
    );
    _scale = Tween<double>(
      begin: 1.0,
      end: 0.94,
    ).animate(CurvedAnimation(parent: _pulse, curve: Curves.easeOut));
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => _pulse.forward(),
      onTapUp: (_) => _pulse.reverse(),
      onTapCancel: () => _pulse.reverse(),
      child: ScaleTransition(
        scale: _scale,
        child: GlassCard(
          height: widget.isLarge
              ? 170
              : 130, // Fixed height to stop unbounded exception
          glowColor: widget.neonColor,
          padding: EdgeInsets.all(widget.isLarge ? 24 : 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: widget.neonColor.withValues(alpha: 0.15),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: widget.neonColor.withValues(alpha: 0.5),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: widget.neonColor.withValues(alpha: 0.4),
                          blurRadius: 10,
                        ),
                      ],
                    ),
                    child: Icon(
                      widget.icon,
                      color: widget.neonColor,
                      size: widget.isLarge ? 28 : 20,
                    ),
                  ),
                  if (widget.isLarge)
                    Icon(
                      Icons.arrow_outward,
                      color: widget.neonColor.withValues(alpha: 0.3),
                      size: 24,
                    ),
                ],
              ),
              const Spacer(),
              TweenAnimationBuilder<int>(
                tween: IntTween(begin: 0, end: widget.value),
                duration: const Duration(milliseconds: 1200),
                curve: Curves.easeOutCubic,
                builder: (context, val, child) {
                  return Text(
                    val.toString(),
                    style: TextStyle(
                      fontSize: widget.isLarge ? 48 : 32,
                      fontWeight: FontWeight.w900,
                      color: const Color(0xFF1A1A2E), // textDark
                      letterSpacing: -1,
                    ),
                  );
                },
              ),
              Text(
                widget.title,
                style: TextStyle(
                  fontSize: widget.isLarge ? 14 : 12,
                  color: const Color(0xFF6B6B8A), // textMuted
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.5,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// ── 4. Glowing Neon Bar Chart ────────────────────────────────────────────────
class NeonBarChart extends StatelessWidget {
  final int totalFarmers;
  final int totalTechnicians;
  final int totalDoctors;

  const NeonBarChart({
    super.key,
    required this.totalFarmers,
    required this.totalTechnicians,
    required this.totalDoctors,
  });

  String _formatCompactCount(int value) {
    if (value >= 1000) {
      return '${(value / 1000).toStringAsFixed(3)}k';
    }
    return value.toString();
  }

  Widget _countPill({
    required String label,
    required int value,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: RichText(
        text: TextSpan(
          style: const TextStyle(fontSize: 12, color: Color(0xFF1A1A2E)),
          children: [
            TextSpan(
              text: '$label: ',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            TextSpan(
              text: _formatCompactCount(value),
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final peakCount = [
      totalFarmers,
      totalTechnicians,
      totalDoctors,
    ].reduce((a, b) => a > b ? a : b);
    final chartMaxY = (peakCount == 0 ? 1 : peakCount).toDouble() * 1.2;

    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Platform Demographics',
            style: TextStyle(
              color: Color(0xFF1A1A2E),
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 24),
          SizedBox(
            height: 200,
            child: BarChart(
              BarChartData(
                alignment: BarChartAlignment.spaceEvenly,
                maxY: chartMaxY,
                barTouchData: BarTouchData(
                  touchTooltipData: BarTouchTooltipData(
                    getTooltipColor: (_) => Colors.black87,
                    getTooltipItem: (group, groupIndex, rod, rodIndex) {
                      return BarTooltipItem(
                        _formatCompactCount(rod.toY.toInt()),
                        const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      );
                    },
                  ),
                ),
                titlesData: FlTitlesData(
                  show: true,
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 30,
                      getTitlesWidget: (val, meta) {
                        return SideTitleWidget(
                          meta: meta,
                          child: Text(
                            switch (val.toInt()) {
                              0 => 'Farmers',
                              1 => 'Technicians',
                              _ => 'Doctors',
                            },
                            style: const TextStyle(
                              color: Color(0xFF6B6B8A),
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  leftTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  topTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  rightTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                ),
                borderData: FlBorderData(show: false),
                gridData: const FlGridData(show: false),
                barGroups: [
                  BarChartGroupData(
                    x: 0,
                    barRods: [
                      BarChartRodData(
                        toY: totalFarmers.toDouble(),
                        width: 28,
                        gradient: const LinearGradient(
                          colors: [_neonCyan, _neonPurple],
                          begin: Alignment.bottomCenter,
                          end: Alignment.topCenter,
                        ),
                        borderRadius: BorderRadius.circular(6),
                        backDrawRodData: BackgroundBarChartRodData(
                          show: true,
                          toY: chartMaxY,
                          color: Colors.white10,
                        ),
                      ),
                    ],
                  ),
                  BarChartGroupData(
                    x: 1,
                    barRods: [
                      BarChartRodData(
                        toY: totalTechnicians.toDouble(),
                        width: 28,
                        gradient: const LinearGradient(
                          colors: [Colors.teal, Color(0xFF6EE7B7)],
                          begin: Alignment.bottomCenter,
                          end: Alignment.topCenter,
                        ),
                        borderRadius: BorderRadius.circular(6),
                        backDrawRodData: BackgroundBarChartRodData(
                          show: true,
                          toY: chartMaxY,
                          color: Colors.white10,
                        ),
                      ),
                    ],
                  ),
                  BarChartGroupData(
                    x: 2,
                    barRods: [
                      BarChartRodData(
                        toY: totalDoctors.toDouble(),
                        width: 28,
                        gradient: const LinearGradient(
                          colors: [_neonOrange, _neonPink],
                          begin: Alignment.bottomCenter,
                          end: Alignment.topCenter,
                        ),
                        borderRadius: BorderRadius.circular(6),
                        backDrawRodData: BackgroundBarChartRodData(
                          show: true,
                          toY: chartMaxY,
                          color: Colors.white10,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _countPill(
                label: 'Farmers',
                value: totalFarmers,
                color: _neonCyan,
              ),
              _countPill(
                label: 'Technicians',
                value: totalTechnicians,
                color: Colors.teal,
              ),
              _countPill(
                label: 'Doctors',
                value: totalDoctors,
                color: _neonOrange,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// ── 5. Glass Donut Chart ───────────────────────────────────────────────────
class GlassDonutChart extends StatefulWidget {
  final int completed;
  final int inProgress;
  final int pending;
  final int unassigned;

  const GlassDonutChart({
    super.key,
    required this.completed,
    required this.inProgress,
    required this.pending,
    this.unassigned = 0,
  });

  @override
  State<GlassDonutChart> createState() => _GlassDonutChartState();
}

class _GlassDonutChartState extends State<GlassDonutChart> {
  int touchedIndex = -1;

  @override
  Widget build(BuildContext context) {
    final total =
        widget.completed +
        widget.inProgress +
        widget.pending +
        widget.unassigned;

    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Appointment Breakdown',
            style: TextStyle(
              color: Color(0xFF1A1A2E),
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 24),
          if (total == 0)
            const SizedBox(
              height: 200,
              child: Center(
                child: Text(
                  'No data recorded yet.',
                  style: TextStyle(color: Color(0xFF6B6B8A)),
                ),
              ),
            )
          else
            SizedBox(
              height: 200,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  // Center Text Element
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        total.toString(),
                        style: const TextStyle(
                          fontSize: 32,
                          fontWeight: FontWeight.w900,
                          color: Color(0xFF1A1A2E),
                        ),
                      ),
                      const Text(
                        'Total',
                        style: TextStyle(
                          fontSize: 12,
                          color: Color(0xFF6B6B8A),
                        ),
                      ),
                    ],
                  ),
                  PieChart(
                    PieChartData(
                      pieTouchData: PieTouchData(
                        touchCallback: (FlTouchEvent event, pieTouchResponse) {
                          setState(() {
                            if (!event.isInterestedForInteractions ||
                                pieTouchResponse == null ||
                                pieTouchResponse.touchedSection == null) {
                              touchedIndex = -1;
                              return;
                            }
                            touchedIndex = pieTouchResponse
                                .touchedSection!
                                .touchedSectionIndex;
                          });
                        },
                      ),
                      startDegreeOffset: 180,
                      borderData: FlBorderData(show: false),
                      sectionsSpace: 6,
                      centerSpaceRadius: 65,
                      sections: _buildSections(),
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 24),
          // Custom Neon Legends
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              if (widget.completed > 0) _LegendItem('Completed', _neonGreen),
              if (widget.inProgress > 0) _LegendItem('Active', _neonCyan),
              if (widget.pending > 0) _LegendItem('Pending', _neonOrange),
              if (widget.unassigned > 0) _LegendItem('Unassigned', _neonPink),
            ],
          ),
        ],
      ),
    );
  }

  List<PieChartSectionData> _buildSections() {
    final sections = <PieChartSectionData>[];
    int index = 0;

    void addSection(int value, Color color) {
      if (value > 0) {
        final isTouched = index == touchedIndex;
        sections.add(
          PieChartSectionData(
            color: color,
            value: value.toDouble(),
            title: '', // We hide title because we use hover and center text
            radius: isTouched ? 30 : 20,
            borderSide: BorderSide(
              color: color.withValues(alpha: 0.5),
              width: 3,
            ),
          ),
        );
        index++;
      }
    }

    addSection(widget.completed, _neonGreen);
    addSection(widget.inProgress, _neonCyan);
    addSection(widget.pending, _neonOrange);
    addSection(widget.unassigned, _neonPink);

    return sections;
  }
}

class _LegendItem extends StatelessWidget {
  final String label;
  final Color color;
  const _LegendItem(this.label, this.color);

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: color,
            boxShadow: [
              BoxShadow(color: color.withValues(alpha: 0.8), blurRadius: 6),
            ],
          ),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: const TextStyle(
            color: Color(0xFF6B6B8A),
            fontSize: 11,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }
}

/// ── 6. Service Split Chart (Medical vs Consulting) ─────────────────────────
/// Side-by-side donut charts comparing Medical and Consulting appointments.
class ServiceSplitChart extends StatefulWidget {
  final int medicalTotal;
  final int medicalCompleted;
  final int medicalLive;
  final int consultingTotal;
  final int consultingCompleted;
  final int consultingLive;

  const ServiceSplitChart({
    super.key,
    required this.medicalTotal,
    required this.medicalCompleted,
    required this.medicalLive,
    required this.consultingTotal,
    required this.consultingCompleted,
    required this.consultingLive,
  });

  @override
  State<ServiceSplitChart> createState() => _ServiceSplitChartState();
}

class _ServiceSplitChartState extends State<ServiceSplitChart> {
  int _touchedMedical = -1;
  int _touchedConsulting = -1;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Service Breakdown',
            style: TextStyle(
              color: Color(0xFF1A1A2E),
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Medical vs Consulting appointments',
            style: TextStyle(color: Color(0xFF6B6B8A), fontSize: 12),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: _ServiceDonut(
                  label: 'Medical',
                  total: widget.medicalTotal,
                  completed: widget.medicalCompleted,
                  live: widget.medicalLive,
                  primaryColor: const Color(0xFF2E7D32),
                  secondaryColor: const Color(0xFF66BB6A),
                  touchedIndex: _touchedMedical,
                  onTouch: (i) => setState(() => _touchedMedical = i),
                  icon: Icons.medical_services_outlined,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: _ServiceDonut(
                  label: 'Consulting',
                  total: widget.consultingTotal,
                  completed: widget.consultingCompleted,
                  live: widget.consultingLive,
                  primaryColor: const Color(0xFF0B4F6C),
                  secondaryColor: const Color(0xFF1A759F),
                  touchedIndex: _touchedConsulting,
                  onTouch: (i) => setState(() => _touchedConsulting = i),
                  icon: Icons.support_agent_outlined,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          // Combined summary bar
          _SummaryBar(
            medicalTotal: widget.medicalTotal,
            consultingTotal: widget.consultingTotal,
          ),
        ],
      ),
    );
  }
}

class _ServiceDonut extends StatelessWidget {
  final String label;
  final int total;
  final int completed;
  final int live;
  final Color primaryColor;
  final Color secondaryColor;
  final int touchedIndex;
  final ValueChanged<int> onTouch;
  final IconData icon;

  const _ServiceDonut({
    required this.label,
    required this.total,
    required this.completed,
    required this.live,
    required this.primaryColor,
    required this.secondaryColor,
    required this.touchedIndex,
    required this.onTouch,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final pending = total - completed - live;
    final isEmpty = total == 0;

    return Column(
      children: [
        // Label chip
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: primaryColor.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: primaryColor.withValues(alpha: 0.3)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 13, color: primaryColor),
              const SizedBox(width: 5),
              Text(
                label,
                style: TextStyle(
                  color: primaryColor,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 130,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    total.toString(),
                    style: TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w900,
                      color: primaryColor,
                    ),
                  ),
                  const Text(
                    'Total',
                    style: TextStyle(fontSize: 10, color: Color(0xFF6B6B8A)),
                  ),
                ],
              ),
              if (isEmpty)
                Container(
                  width: 110,
                  height: 110,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: const Color(0xFFE4E7EC),
                      width: 12,
                    ),
                  ),
                )
              else
                PieChart(
                  PieChartData(
                    pieTouchData: PieTouchData(
                      touchCallback: (FlTouchEvent event, resp) {
                        if (!event.isInterestedForInteractions ||
                            resp == null ||
                            resp.touchedSection == null) {
                          onTouch(-1);
                          return;
                        }
                        onTouch(resp.touchedSection!.touchedSectionIndex);
                      },
                    ),
                    startDegreeOffset: 180,
                    borderData: FlBorderData(show: false),
                    sectionsSpace: 4,
                    centerSpaceRadius: 38,
                    sections: [
                      if (completed > 0)
                        PieChartSectionData(
                          color: _neonGreen,
                          value: completed.toDouble(),
                          title: '',
                          radius: touchedIndex == 0 ? 24 : 16,
                          borderSide: BorderSide(
                            color: _neonGreen.withValues(alpha: 0.4),
                            width: 2,
                          ),
                        ),
                      if (live > 0)
                        PieChartSectionData(
                          color: secondaryColor,
                          value: live.toDouble(),
                          title: '',
                          radius: touchedIndex == (completed > 0 ? 1 : 0)
                              ? 24
                              : 16,
                          borderSide: BorderSide(
                            color: secondaryColor.withValues(alpha: 0.4),
                            width: 2,
                          ),
                        ),
                      if (pending > 0)
                        PieChartSectionData(
                          color: _neonOrange,
                          value: pending.toDouble(),
                          title: '',
                          radius:
                              touchedIndex ==
                                  ([
                                    completed > 0,
                                    live > 0,
                                  ].where((b) => b).length)
                              ? 24
                              : 16,
                          borderSide: BorderSide(
                            color: _neonOrange.withValues(alpha: 0.4),
                            width: 2,
                          ),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 4,
          alignment: WrapAlignment.center,
          children: [
            if (completed > 0) _miniLegend('Done', completed, _neonGreen),
            if (live > 0) _miniLegend('Live', live, secondaryColor),
            if (pending > 0) _miniLegend('Pending', pending, _neonOrange),
          ],
        ),
      ],
    );
  }

  Widget _miniLegend(String label, int count, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: color,
            boxShadow: [
              BoxShadow(color: color.withValues(alpha: 0.7), blurRadius: 4),
            ],
          ),
        ),
        const SizedBox(width: 3),
        Text(
          '$label $count',
          style: const TextStyle(fontSize: 10, color: Color(0xFF6B6B8A)),
        ),
      ],
    );
  }
}

class _SummaryBar extends StatelessWidget {
  final int medicalTotal;
  final int consultingTotal;
  const _SummaryBar({
    required this.medicalTotal,
    required this.consultingTotal,
  });

  @override
  Widget build(BuildContext context) {
    final total = medicalTotal + consultingTotal;
    if (total == 0) return const SizedBox.shrink();
    final medicalFraction = medicalTotal / total;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: Color(0xFF2E7D32),
                  ),
                ),
                const SizedBox(width: 4),
                Text(
                  'Medical ${(medicalFraction * 100).round()}%',
                  style: const TextStyle(
                    fontSize: 11,
                    color: Color(0xFF6B6B8A),
                  ),
                ),
              ],
            ),
            Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: Color(0xFF0B4F6C),
                  ),
                ),
                const SizedBox(width: 4),
                Text(
                  'Consulting ${((1 - medicalFraction) * 100).round()}%',
                  style: const TextStyle(
                    fontSize: 11,
                    color: Color(0xFF6B6B8A),
                  ),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LayoutBuilder(
            builder: (ctx, constraints) {
              return Row(
                children: [
                  Container(
                    width: constraints.maxWidth * medicalFraction,
                    height: 6,
                    color: const Color(0xFF2E7D32),
                  ),
                  Expanded(
                    child: Container(height: 6, color: const Color(0xFF0B4F6C)),
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}
