import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:krishi_kranti/core/theme/app_theme.dart';

/// ── Appointments Donut Chart ────────────────────────────────────────────────
class AppointmentsDonutChart extends StatefulWidget {
  final int completed;
  final int inProgress;
  final int pending;
  final int unassigned;

  const AppointmentsDonutChart({
    super.key,
    required this.completed,
    required this.inProgress,
    required this.pending,
    this.unassigned = 0,
  });

  @override
  State<AppointmentsDonutChart> createState() => _AppointmentsDonutChartState();
}

class _AppointmentsDonutChartState extends State<AppointmentsDonutChart> {
  int touchedIndex = -1;

  @override
  Widget build(BuildContext context) {
    final total = widget.completed + widget.inProgress + widget.pending + widget.unassigned;

    if (total == 0) {
      return Container(
        height: 200,
        alignment: Alignment.center,
        child: const Text('No appointment data available', style: TextStyle(color: AppTheme.textMuted)),
      );
    }

    return AspectRatio(
      aspectRatio: 1.5,
      child: PieChart(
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
                touchedIndex = pieTouchResponse.touchedSection!.touchedSectionIndex;
              });
            },
          ),
          borderData: FlBorderData(show: false),
          sectionsSpace: 4,
          centerSpaceRadius: 40,
          sections: _showingSections(),
        ),
      ),
    );
  }

  List<PieChartSectionData> _showingSections() {
    final sections = <PieChartSectionData>[];
    
    int index = 0;
    
    // Completed
    if (widget.completed > 0) {
      final isTouched = index == touchedIndex;
      final fontSize = isTouched ? 20.0 : 14.0;
      final radius = isTouched ? 60.0 : 50.0;
      sections.add(PieChartSectionData(
        color: AppTheme.statusCompleted,
        value: widget.completed.toDouble(),
        title: '${widget.completed}',
        radius: radius,
        titleStyle: TextStyle(fontSize: fontSize, fontWeight: FontWeight.bold, color: Colors.white),
      ));
      index++;
    }

    // In Progress
    if (widget.inProgress > 0) {
      final isTouched = index == touchedIndex;
      final fontSize = isTouched ? 20.0 : 14.0;
      final radius = isTouched ? 60.0 : 50.0;
      sections.add(PieChartSectionData(
        color: AppTheme.statusInProgress,
        value: widget.inProgress.toDouble(),
        title: '${widget.inProgress}',
        radius: radius,
        titleStyle: TextStyle(fontSize: fontSize, fontWeight: FontWeight.bold, color: Colors.white),
      ));
      index++;
    }

    // Pending
    if (widget.pending > 0) {
      final isTouched = index == touchedIndex;
      final fontSize = isTouched ? 20.0 : 14.0;
      final radius = isTouched ? 60.0 : 50.0;
      sections.add(PieChartSectionData(
        color: AppTheme.statusPending,
        value: widget.pending.toDouble(),
        title: '${widget.pending}',
        radius: radius,
        titleStyle: TextStyle(fontSize: fontSize, fontWeight: FontWeight.bold, color: Colors.white),
      ));
      index++;
    }

    // Unassigned (Admin mostly)
    if (widget.unassigned > 0) {
      final isTouched = index == touchedIndex;
      final fontSize = isTouched ? 20.0 : 14.0;
      final radius = isTouched ? 60.0 : 50.0;
      sections.add(PieChartSectionData(
        color: Colors.redAccent,
        value: widget.unassigned.toDouble(),
        title: '${widget.unassigned}',
        radius: radius,
        titleStyle: TextStyle(fontSize: fontSize, fontWeight: FontWeight.bold, color: Colors.white),
      ));
      index++;
    }

    return sections;
  }
}

/// ── Users Bar Chart ─────────────────────────────────────────────────────────

class UserDemographicsBarChart extends StatefulWidget {
  final int totalFarmers;
  final int totalDoctors;

  const UserDemographicsBarChart({
    super.key,
    required this.totalFarmers,
    required this.totalDoctors,
  });

  @override
  State<UserDemographicsBarChart> createState() => _UserDemographicsBarChartState();
}

class _UserDemographicsBarChartState extends State<UserDemographicsBarChart> {
  final Duration animDuration = const Duration(milliseconds: 250);

  int touchedIndex = -1;

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 1.8,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
        child: BarChart(
          mainBarData(),
          swapAnimationDuration: animDuration,
        ),
      ),
    );
  }

  BarChartGroupData makeGroupData(
    int x,
    double y, {
    bool isTouched = false,
    Color? barColor,
    double width = 36,
    List<int> showTooltips = const [],
  }) {
    barColor ??= AppTheme.primary;
    return BarChartGroupData(
      x: x,
      barRods: [
        BarChartRodData(
          toY: isTouched ? y + 1 : y,
          color: isTouched ? barColor.withOpacity(0.8) : barColor,
          width: width,
          borderSide: isTouched
              ? BorderSide(color: barColor.withOpacity(0.5), width: 1)
              : const BorderSide(color: Colors.white, width: 0),
          backDrawRodData: BackgroundBarChartRodData(
            show: true,
            toY: (widget.totalFarmers > widget.totalDoctors ? widget.totalFarmers : widget.totalDoctors).toDouble() + 5,
            color: Colors.grey.withOpacity(0.1),
          ),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(8)),
        ),
      ],
      showingTooltipIndicators: showTooltips,
    );
  }

  List<BarChartGroupData> showingGroups() => [
        makeGroupData(0, widget.totalFarmers.toDouble(),
            isTouched: i == 0, barColor: AppTheme.accent),
        makeGroupData(1, widget.totalDoctors.toDouble(),
            isTouched: i == 1, barColor: Colors.blue),
      ];

  int i = -1;

  BarChartData mainBarData() {
    return BarChartData(
      barTouchData: BarTouchData(
        touchTooltipData: BarTouchTooltipData(
          getTooltipColor: (_) => Colors.blueGrey,
          tooltipMargin: 8,
          getTooltipItem: (group, groupIndex, rod, rodIndex) {
            String role;
            switch (group.x) {
              case 0:
                role = 'Farmers';
                break;
              case 1:
                role = 'Doctors';
                break;
              default:
                role = '';
            }
            return BarTooltipItem(
              '$role\n',
              const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 14,
              ),
              children: <TextSpan>[
                TextSpan(
                  text: (rod.toY - 1).toInt().toString(),
                  style: const TextStyle(
                    color: Colors.yellow,
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            );
          },
        ),
        touchCallback: (FlTouchEvent event, barTouchResponse) {
          setState(() {
            if (!event.isInterestedForInteractions ||
                barTouchResponse == null ||
                barTouchResponse.spot == null) {
              touchedIndex = -1;
              i = -1;
              return;
            }
            touchedIndex = barTouchResponse.spot!.touchedBarGroupIndex;
            i = touchedIndex;
          });
        },
      ),
      titlesData: FlTitlesData(
        show: true,
        bottomTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            reservedSize: 38,
            getTitlesWidget: getTitles,
          ),
        ),
        leftTitles: const AxisTitles(
          sideTitles: SideTitles(
            showTitles: false,
          ),
        ),
        topTitles: const AxisTitles(
          sideTitles: SideTitles(
            showTitles: false,
          ),
        ),
        rightTitles: const AxisTitles(
          sideTitles: SideTitles(
            showTitles: false,
          ),
        ),
      ),
      borderData: FlBorderData(
        show: false,
      ),
      barGroups: showingGroups(),
      gridData: const FlGridData(show: false),
    );
  }

  Widget getTitles(double value, TitleMeta meta) {
    const style = TextStyle(
      color: AppTheme.textDark,
      fontWeight: FontWeight.bold,
      fontSize: 14,
    );
    Widget text;
    switch (value.toInt()) {
      case 0:
        text = const Text('Farmers', style: style);
        break;
      case 1:
        text = const Text('Doctors', style: style);
        break;
      default:
        text = const Text('', style: style);
        break;
    }
    return SideTitleWidget(
      meta: meta,
      space: 16,
      child: text,
    );
  }
}
