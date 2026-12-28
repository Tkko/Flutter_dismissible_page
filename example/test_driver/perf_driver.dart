import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter_driver/flutter_driver.dart' as driver;
import 'package:integration_test/integration_test_driver.dart';

/// The median of each value in the [runs] of a scenario.
Map<String, dynamic> _medianOf(List<dynamic> runs) {
  num pick(String key) {
    final values = [
      for (final run in runs) (run as Map<String, dynamic>)[key] as num,
    ]..sort();
    return values[values.length ~/ 2];
  }

  final first = runs.first as Map<String, dynamic>;
  return {for (final key in first.keys) key: pick(key)};
}

/// Whether only the build times count, as on an emulator.
///
/// It draws without a real GPU, so its raster times and dropped frames say
/// nothing about a phone.
final _buildOnly = Platform.environment['PERF_BUILD_ONLY'] == 'true';

/// Whether frames took too long, other than those that build new content.
bool _isSlow(Map<String, dynamic> values, int contentBuilds) {
  num value(String key) => values[key] as num;
  const budget = 1000 / 60;
  if (value('missed_frame_build_budget_count') > contentBuilds ||
      value('worst_frame_build_time_millis') > 2 * budget ||
      value('90th_percentile_frame_build_time_millis') > budget) {
    return true;
  }
  if (_buildOnly) return false;
  return value('90th_percentile_frame_rasterizer_time_millis') > budget ||
      value('missed_frame_rasterizer_budget_count') > 0;
}

/// Judges a scenario with several runs.
///
/// Jank that comes from the code is there in every run and fails. Dropped frames
/// only warn if the frames themselves were fast: CI starts frames late in most
/// runs. `gaps` in the report tells where.
String _sheetStatus(List<dynamic> runs, int contentBuilds) {
  // Not the best value of each metric, which can come from different runs.
  final allSlow = runs.every(
    (run) => _isSlow(run as Map<String, dynamic>, contentBuilds),
  );
  if (allSlow) return 'FAIL [Jank]';
  final median = _medianOf(runs);
  final dropped = median['dropped_frame_count'] as num;
  if (_isSlow(median, contentBuilds) ||
      !_buildOnly && dropped > contentBuilds) {
    return 'WARN [Stalls]';
  }
  if (_buildOnly) return 'PASS [build]';
  const fast = 1000 / 120;
  return (median['90th_percentile_frame_build_time_millis'] as num) <= fast &&
          (median['90th_percentile_frame_rasterizer_time_millis'] as num) <=
              fast
      ? 'PASS [120fps*]'
      : 'PASS [60fps]';
}

Future<void> main() => integrationDriver(
      responseDataCallback: (data) async {
        if (data == null || data.isEmpty) {
          stderr.writeln('No performance data collected.');
          return;
        }

        final summaryList = <Map<String, dynamic>>[];
        var totalMissedBuildBudgets = 0;
        var totalMissedRasterBudgets = 0;
        // Scenarios with several runs are reliable enough to fail the script.
        var hasFailedSheet = false;

        stdout.writeln(
          '\n===========================================================================================================================',
        );
        stdout.writeln(
          '                                             E2E PERFORMANCE BENCHMARK REPORT                                              ',
        );
        stdout.writeln(
          '===========================================================================================================================',
        );
        stdout.writeln(
          sprintfHeader(
            'Scenario',
            'Avg Build',
            'Worst Build',
            'Worst Raster',
            'Build Budget',
            'Raster Target',
            'Dropped',
            'Status',
          ),
        );
        stdout.writeln(
          '---------------------------------------------------------------------------------------------------------------------------',
        );

        for (final entry in data.entries) {
          if (entry.value is! Map<String, dynamic>) continue;
          final reportData = entry.value as Map<String, dynamic>;

          Map<String, dynamic> summaryJson;

          // If the entry contains raw timeline events from binding.traceAction,
          // summarize with TimelineSummary as described in Flutter Cookbook.
          if (reportData.containsKey('traceEvents')) {
            final timeline = driver.Timeline.fromJson(reportData);
            final summary = driver.TimelineSummary.summarize(timeline);

            await summary.writeTimelineToFile(
              entry.key,
              pretty: true,
              includeSummary: true,
            );
            summaryJson = summary.summaryJson;
          } else if (reportData['runs'] case final List<dynamic> runs) {
            summaryJson = _medianOf(runs);
          } else {
            summaryJson = reportData;
          }

          final avgBuild =
              (summaryJson['average_frame_build_time_millis'] as num?)
                      ?.toDouble() ??
                  0.0;
          final p90Build =
              (summaryJson['90th_percentile_frame_build_time_millis'] as num?)
                      ?.toDouble() ??
                  0.0;
          final worstBuild =
              (summaryJson['worst_frame_build_time_millis'] as num?)
                      ?.toDouble() ??
                  0.0;
          final missedBuild =
              (summaryJson['missed_frame_build_budget_count'] as num?)
                      ?.toInt() ??
                  0;

          final avgRaster =
              (summaryJson['average_frame_rasterizer_time_millis'] as num?)
                      ?.toDouble() ??
                  0.0;
          final p90Raster =
              (summaryJson['90th_percentile_frame_rasterizer_time_millis']
                          as num?)
                      ?.toDouble() ??
                  (summaryJson['p90_frame_rasterizer_time_millis'] as num?)
                      ?.toDouble() ??
                  0.0;
          final worstRaster =
              (summaryJson['worst_frame_rasterizer_time_millis'] as num?)
                      ?.toDouble() ??
                  0.0;
          final missedRaster =
              (summaryJson['missed_frame_rasterizer_budget_count'] as num?)
                      ?.toInt() ??
                  0;

          final dropped = (summaryJson['dropped_frame_count'] as num?)?.toInt();
          final firstRun = reportData['first_run'] as Map<String, dynamic>?;

          final contentBuilds =
              (reportData['content_build_count'] as int?) ?? 0;
          totalMissedBuildBudgets += max(0, missedBuild - contentBuilds);
          totalMissedRasterBudgets += missedRaster;

          // Realistic tiered performance budgets:
          // Build Budget: < 4.0ms (leaves ample headroom for 120Hz/60Hz frame budgets)
          // 120 FPS Target: P90 Raster <= 8.33ms and Worst Build <= 4.0ms
          // 60 FPS Target:  P90 Raster <= 16.67ms and Worst Build <= 8.0ms
          final String status;
          if (firstRun != null) {
            status = _sheetStatus(
              reportData['runs'] as List<dynamic>,
              contentBuilds,
            );
          } else if (missedBuild > 0 ||
              worstBuild > 8.0 ||
              !_buildOnly && (missedRaster > 1 || p90Raster > 16.67)) {
            status = 'FAIL [Jank]';
          } else if (_buildOnly) {
            status = 'PASS [build]';
          } else if (worstRaster <= 8.33 && worstBuild <= 4.0) {
            status = 'PASS [120fps]';
          } else if (p90Raster <= 8.33 && worstBuild <= 4.0) {
            status = 'PASS [120fps*]';
          } else {
            status = 'PASS [60fps]';
          }

          // Debug mode is slow by itself.
          if (firstRun != null &&
              reportData['is_debug'] != true &&
              status.startsWith('FAIL')) {
            hasFailedSheet = true;
          }

          summaryList.add({
            'scenario': entry.key,
            'avg_build_ms': avgBuild,
            'p90_build_ms': p90Build,
            'worst_build_ms': worstBuild,
            'missed_build_budget_count': missedBuild,
            'avg_raster_ms': avgRaster,
            'p90_raster_ms': p90Raster,
            'worst_raster_ms': worstRaster,
            'missed_raster_budget_count': missedRaster,
            if (firstRun != null) ...{
              'refresh_rate': reportData['refresh_rate'],
              'content_build_count': reportData['content_build_count'],
              'dropped_frame_count': dropped,
              'first_run': firstRun,
              'runs': reportData['runs'],
              'gaps': reportData['gaps'],
            },
            'build_budget': '< 4.00ms',
            'raster_target': _buildOnly ? '-' : '< 8.33ms (120fps)',
            'status': status,
          });

          stdout.writeln(
            sprintfRow(
              entry.key,
              '${avgBuild.toStringAsFixed(2)}ms',
              '${worstBuild.toStringAsFixed(2)}ms',
              '${worstRaster.toStringAsFixed(2)}ms',
              '< 4.00ms',
              _buildOnly ? '-' : '< 8.33ms (120fps)',
              dropped?.toString() ?? '-',
              status,
            ),
          );
        }

        stdout.writeln(
          '===========================================================================================================================\n',
        );

        // Write consolidated report to build/performance_summary.json
        final outputDir = Directory('build');
        if (!outputDir.existsSync()) {
          outputDir.createSync(recursive: true);
        }
        final reportFile = File(
          Platform.environment['PERF_SUMMARY_FILE'] ??
              'build/performance_summary.json',
        );
        final reportData = {
          'timestamp': DateTime.now().toIso8601String(),
          'total_missed_build_budgets': totalMissedBuildBudgets,
          'total_missed_raster_budgets': totalMissedRasterBudgets,
          'scenarios': summaryList,
        };
        reportFile.writeAsStringSync(
          const JsonEncoder.withIndent('  ').convert(reportData),
        );
        stdout.writeln('Performance summary written to ${reportFile.path}');

        final hasFailed = summaryList.any(
          (s) => !(s['status'] as String).startsWith('PASS'),
        );
        if (hasFailed || totalMissedBuildBudgets > 0) {
          stderr.writeln(
            'WARNING: Frame performance dropped below the acceptable budget.',
          );
          // integrationDriver ends with exit(0), which ignores exitCode.
          if (hasFailedSheet) {
            await stderr.flush();
            await stdout.flush();
            exit(1);
          }
        } else {
          stdout.writeln(
            'SUCCESS: All scenarios stayed within the performance budget.',
          );
        }
      },
    );

String sprintfHeader(
  String col1,
  String col2,
  String col3,
  String col4,
  String col5,
  String col6,
  String col7,
  String col8,
) {
  return '${col1.padRight(36)} '
      '${col2.padLeft(10)} '
      '${col3.padLeft(12)} '
      '${col4.padLeft(13)} '
      '${col5.padLeft(14)} '
      '${col6.padLeft(18)} '
      '${col7.padLeft(8)} '
      '${col8.padLeft(15)}';
}

String sprintfRow(
  String col1,
  String col2,
  String col3,
  String col4,
  String col5,
  String col6,
  String col7,
  String col8,
) {
  return '${col1.padRight(36)} '
      '${col2.padLeft(10)} '
      '${col3.padLeft(12)} '
      '${col4.padLeft(13)} '
      '${col5.padLeft(14)} '
      '${col6.padLeft(18)} '
      '${col7.padLeft(8)} '
      '${col8.padLeft(15)}';
}
