import 'package:flutter_test/flutter_test.dart';
import 'package:mileaf/src/owner_contract.g.dart' as dto;
import 'package:mileaf/src/vehicle_detail.dart';

import 'support/owner_fixtures.dart';

Map<String, dynamic> _point(
  String at, {
  num? inside = 0,
  num? outside = -4.5,
  int id = 1,
}) => {
  'at': at,
  'source': 'position',
  'source_id': id,
  'inside_temp_c': inside,
  'outside_temp_c': outside,
};

dto.OwnerResultEnvironmentHistoryPoint _env(
  List<Map<String, dynamic>> items, {
  Map<String, dynamic>? gaps,
  bool truncated = false,
  bool includeGaps = true,
}) {
  return dto.OwnerResultEnvironmentHistoryPoint.fromJson({
    ...ownerResult('environment-history-v1', items: items),
    'gaps': includeGaps
        ? (gaps ?? {'truncated': truncated, 'items': <Map<String, dynamic>>[]})
        : null,
  });
}

final _from = DateTime.utc(2026, 12, 1);
final _to = DateTime.utc(2026, 12, 2);

void main() {
  group('environmentRange', () {
    test('24 小时与 7 天窗口都以 now 为终点并沿用请求时区', () {
      final now = DateTime.utc(2026, 12, 2, 8, 30);
      final day = environmentRange(
        now: now,
        window: EnvironmentWindow.recentDay,
        timeZone: 'Asia/Shanghai',
      );
      expect(day.from, DateTime.utc(2026, 12, 1, 8, 30));
      expect(day.to, now);
      expect(day.tz, 'Asia/Shanghai');
      final week = environmentRange(
        now: now,
        window: EnvironmentWindow.recentWeek,
        timeZone: 'Asia/Shanghai',
      );
      expect(week.from, DateTime.utc(2026, 11, 25, 8, 30));
      expect(week.to, now);
    });
  });

  group('environmentSeries', () {
    test('半开窗口内排序去重，保留真实零与负温度', () {
      final data = _env([
        _point('2026-12-01T05:00:00Z', inside: 0, outside: -7.5, id: 3),
        _point('2026-12-01T00:00:00Z', inside: 21.5, outside: 3, id: 1),
        _point('2026-12-01T05:00:00Z', inside: 99, outside: 99, id: 4),
        _point('2026-12-01T00:00:00Z', inside: 99, outside: 99, id: 5),
      ]);
      final series = environmentSeries(data, from: _from, to: _to);
      expect(series.points, 2);
      expect(series.samples.first.at, _from);
      expect(series.samples.first.insideTempC, 21.5);
      expect(series.samples.last.insideTempC, 0);
      expect(series.samples.last.outsideTempC, -7.5);
      expect(series.readablePoints, 2);
      expect(series.isEmpty, isFalse);
    });

    test('窗口外的点与端点之后的点都不进入系列', () {
      final data = _env([
        _point('2026-11-30T23:59:59Z'),
        _point('2026-12-02T00:00:00Z'),
        _point('2026-12-01T12:00:00Z'),
      ]);
      final series = environmentSeries(data, from: _from, to: _to);
      expect(series.points, 1);
      expect(series.samples.single.at, DateTime.utc(2026, 12, 1, 12));
    });

    test('两项都缺失的时刻保留为样本但不计可读点，也不补旧值', () {
      final data = _env([
        _point('2026-12-01T00:00:00Z', inside: 20, outside: 1),
        _point('2026-12-01T01:00:00Z', inside: null, outside: null, id: 2),
        _point('2026-12-01T02:00:00Z', inside: null, outside: -4, id: 3),
      ]);
      final series = environmentSeries(data, from: _from, to: _to);
      expect(series.points, 3);
      expect(series.readablePoints, 2);
      expect(series.insideReadablePoints, 1);
      expect(series.outsideReadablePoints, 2);
      expect(series.samples[1].hasAny, isFalse);
      expect(series.samples[2].hasInside, isFalse);
      expect(series.samples[2].outsideTempC, -4);
    });
  });

  group('environmentRuns', () {
    test('车内缺一项只断车内，车外连续', () {
      final data = _env([
        _point('2026-12-01T00:00:00Z', inside: 20, outside: 1),
        _point('2026-12-01T01:00:00Z', inside: null, outside: 2, id: 2),
        _point('2026-12-01T02:00:00Z', inside: 21, outside: 3, id: 3),
      ]);
      final series = environmentSeries(data, from: _from, to: _to);
      expect(series.insideRuns.map((run) => run.length), [1, 1]);
      expect(series.outsideRuns.map((run) => run.length), [3]);
    });

    test('服务端 gaps 标的区间让两条线都断', () {
      final gapStart = DateTime.utc(2026, 12, 1, 1);
      final gapEnd = DateTime.utc(2026, 12, 1, 3);
      final data = _env(
        [
          _point('2026-12-01T00:00:00Z'),
          _point('2026-12-01T01:00:00Z', id: 2),
          _point('2026-12-01T02:00:00Z', id: 3),
          _point('2026-12-01T03:00:00Z', id: 4),
        ],
        gaps: {
          'truncated': false,
          'items': [
            {
              'started_at': gapStart.toIso8601String(),
              'ended_at': gapEnd.toIso8601String(),
            },
          ],
        },
      );
      final series = environmentSeries(data, from: _from, to: _to);
      expect(series.insideRuns.map((run) => run.length), [2, 1, 1]);
      expect(series.outsideRuns.map((run) => run.length), [2, 1, 1]);
    });

    test('覆盖未知时每个点各自成段，不从点间距推断连续', () {
      final data = _env([
        _point('2026-12-01T00:00:00Z'),
        _point('2026-12-01T01:00:00Z', id: 2),
      ], includeGaps: false);
      final series = environmentSeries(data, from: _from, to: _to);
      expect(series.gapsKnown, isFalse);
      expect(series.insideRuns.map((run) => run.length), [1, 1]);
    });

    test('gaps 截断时最后一个 gap 之后不再从点距推断连续', () {
      final gapEnd = DateTime.utc(2026, 12, 1, 1);
      final data = _env(
        [
          _point('2026-12-01T00:00:00Z'),
          _point('2026-12-01T01:00:00Z', id: 2),
          _point('2026-12-01T01:30:00Z', id: 3),
          _point('2026-12-01T02:00:00Z', id: 4),
        ],
        gaps: {
          'truncated': true,
          'items': [
            {
              'started_at': DateTime.utc(2026, 12, 1, 0, 30).toIso8601String(),
              'ended_at': gapEnd.toIso8601String(),
            },
          ],
        },
      );
      final series = environmentSeries(data, from: _from, to: _to);
      expect(series.truncated, isTrue);
      expect(series.insideRuns.map((run) => run.length), [1, 1, 1, 1]);
    });
  });

  group('温度竖轴与读数', () {
    test('内外温共用一个含负数的温标，不把负温夹到 0', () {
      final data = _env([
        _point('2026-12-01T00:00:00Z', inside: 20, outside: -12),
        _point('2026-12-01T01:00:00Z', inside: 25, outside: 0, id: 2),
      ]);
      final series = environmentSeries(data, from: _from, to: _to);
      final domain = temperatureDomain(series);
      expect(domain.low, lessThan(-12));
      expect(domain.low, lessThan(0));
      expect(domain.high, greaterThan(25));
      expect(domain.low, lessThanOrEqualTo(-12));
      expect(domain.high, greaterThanOrEqualTo(25));
      final labels = temperatureAxisLabels(domain);
      expect(labels.length, 3);
      final top = double.parse(labels.first.replaceAll('−', '-'));
      final bottom = double.parse(labels.last.replaceAll('−', '-'));
      expect(top, greaterThanOrEqualTo(25));
      expect(bottom, lessThan(-12));
    });

    test('只有一个点时仍给出有宽度的温标', () {
      final data = _env([
        _point('2026-12-01T00:00:00Z', inside: 0, outside: 0),
      ]);
      final series = environmentSeries(data, from: _from, to: _to);
      final domain = temperatureDomain(series);
      expect(domain.high, greaterThan(domain.low));
      expect(domain.low, lessThanOrEqualTo(0));
      expect(domain.high, greaterThanOrEqualTo(0));
    });

    test('负温读数使用真正减号，零与整数不补小数', () {
      expect(temperatureText(0), '0');
      expect(temperatureText(-4.5), '−4.5');
      expect(temperatureText(-12), '−12');
      expect(temperatureText(20), '20');
    });

    test('相邻步进跳过完全没有温度读数的时刻', () {
      final samples = [
        EnvironmentSample(
          at: DateTime.utc(2026, 12, 1),
          insideTempC: 20,
          outsideTempC: 1,
        ),
        EnvironmentSample(
          at: DateTime.utc(2026, 12, 1, 1),
          insideTempC: null,
          outsideTempC: null,
        ),
        EnvironmentSample(
          at: DateTime.utc(2026, 12, 1, 2),
          insideTempC: null,
          outsideTempC: -2,
        ),
      ];
      expect(nearestEnvironmentIndex(samples, null), 0);
      expect(nearestEnvironmentIndex(samples, DateTime.utc(2026, 12, 1, 1)), 0);
      expect(nextEnvironmentIndex(samples, 0), 2);
      expect(previousEnvironmentIndex(samples, 2), 0);
      expect(previousEnvironmentIndex(samples, 0), isNull);
      expect(nextEnvironmentIndex(samples, 2), isNull);
    });
  });

  group('固件履历纯函数', () {
    test('已完成记录的耗时为结束减开始，进行中与负时长留空', () {
      final completed = dto.FirmwareUpdate.fromJson(
        ownerFirmware(second: true)['items'][0] as Map<String, dynamic>,
      );
      expect(firmwareDuration(completed), const Duration(hours: 1));
      final ongoing = dto.FirmwareUpdate.fromJson(
        ownerFirmware()['items'][0] as Map<String, dynamic>,
      );
      expect(firmwareDuration(ongoing), isNull);
    });

    test('有前驱的进行中记录显示服务端 interval_seconds', () {
      final ongoing = dto.FirmwareUpdate.fromJson(
        ownerFirmware()['items'][0] as Map<String, dynamic>,
      );
      expect(firmwareIntervalKnown(ongoing), isTrue);
      expect(ongoing.intervalSeconds, 82800);
      expect(ongoing.previousCompletedAt, DateTime.utc(2026, 11, 30, 1));
      final noPredecessor = dto.FirmwareUpdate.fromJson(
        ownerFirmware(second: true)['items'][0] as Map<String, dynamic>,
      );
      expect(firmwareIntervalKnown(noPredecessor), isFalse);
    });

    test('没有前驱即使相邻同版本也不猜间隔', () {
      final update = dto.FirmwareUpdate.fromJson({
        ...ownerFirmware(second: true)['items'][0] as Map<String, dynamic>,
        'interval_seconds': 3600,
        'previous_completed_at': null,
      });
      expect(firmwareIntervalKnown(update), isFalse);
    });
  });
}
