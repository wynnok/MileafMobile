import 'package:flutter_test/flutter_test.dart';
import 'package:mileaf/src/battery_history.dart';
import 'package:mileaf/src/battery_history_chart.dart';
import 'package:mileaf/src/owner_contract.g.dart' as dto;
import 'package:mileaf/src/owner_reads.dart';

const _from = '2026-12-01T00:00:00Z';
const _to = '2026-12-02T00:00:00Z';

Map<String, dynamic> _point(
  String at, {
  num? soc = 60,
  num? usable = 58,
  num? rated = 400,
  num? ideal = 380,
}) => {
  'at': at,
  'source': 'position',
  'source_id': 1,
  'soc_pct': soc,
  'usable_soc_pct': usable,
  'rated_range_km': rated,
  'ideal_range_km': ideal,
};

dto.OwnerResultBatteryHistoryPoint _data({
  List<Map<String, dynamic>>? items,
  Map<String, dynamic>? gaps,
  String status = 'available',
  Map<String, dynamic> coverage = const {},
  Map<String, dynamic> thresholds = const {
    'max_gap_seconds': 300,
    'provisional': true,
  },
}) => dto.OwnerResultBatteryHistoryPoint.fromJson({
  'query': {'from': _from, 'to': _to, 'tz': 'UTC', 'max_points': '480'},
  'as_of': _to,
  'method': 'position-history-v1',
  'status': status,
  'items': items ?? [_point('2026-12-01T01:00:00Z')],
  'gaps': ?gaps,
  'coverage': coverage,
  'thresholds': thresholds,
  'raw_points': 12,
  'output_points': 12,
});

DateTime _at(String iso) => DateTime.parse(iso);

void main() {
  group('窗口与请求区间', () {
    test('三个窗口的跨度固定', () {
      expect(BatteryWindow.recentDay.span, const Duration(hours: 24));
      expect(BatteryWindow.recentWeek.span, const Duration(days: 7));
      expect(BatteryWindow.recentMonth.span, const Duration(days: 30));
    });

    test('区间是 now 之前半开窗口，时区随设备', () {
      final now = _at('2026-12-15T10:30:00Z');
      final range = batteryRange(
        now: now,
        window: BatteryWindow.recentWeek,
        timeZone: 'Asia/Shanghai',
      );
      expect(range.to, now);
      expect(range.from, now.subtract(const Duration(days: 7)));
      expect(range.tz, 'Asia/Shanghai');
    });
  });

  group('采样序列只保留真实观测', () {
    test('按窗口裁剪、按时间排序、空值保留为零值不补', () {
      final data = _data(
        items: [
          _point('2026-12-01T05:00:00Z', soc: 0),
          _point('2026-11-30T23:59:00Z', soc: 90),
          _point('2026-12-01T02:00:00Z', soc: null),
          _point('2026-12-01T01:00:00Z', soc: 72),
          _point('2026-12-02T00:00:00Z', soc: 40),
        ],
      );
      final series = batterySeries(
        data,
        metric: BatteryMetric.level,
        from: _at(_from),
        to: _at(_to),
      );
      expect(series.samples.map((s) => s.at).toList(), [
        _at('2026-12-01T01:00:00Z'),
        _at('2026-12-01T02:00:00Z'),
        _at('2026-12-01T05:00:00Z'),
      ]);
      expect(series.samples.map((s) => s.value).toList(), [72, null, 0]);
      expect(series.points, 3);
    });

    test('同一观测时刻重复项只留一个', () {
      final data = _data(
        items: [
          _point('2026-12-01T01:00:00Z', soc: 60),
          _point('2026-12-01T01:00:00Z', soc: 61),
        ],
      );
      final series = batterySeries(
        data,
        metric: BatteryMetric.level,
        from: _at(_from),
        to: _at(_to),
      );
      expect(series.points, 1);
    });

    test('四个字段互不替代', () {
      final data = _data(
        items: [
          _point(
            '2026-12-01T01:00:00Z',
            soc: 61,
            usable: 59,
            rated: 401,
            ideal: 380,
          ),
        ],
      );
      num? valueOf(BatteryMetric metric) => batterySeries(
        data,
        metric: metric,
        from: _at(_from),
        to: _at(_to),
      ).samples.first.value;
      expect(valueOf(BatteryMetric.level), 61);
      expect(valueOf(BatteryMetric.usable), 59);
      expect(valueOf(BatteryMetric.ratedRange), 401);
      expect(valueOf(BatteryMetric.idealRange), 380);
    });

    test('指标口径：单位、小数位与响应字段', () {
      expect(BatteryMetric.level.unit, '%');
      expect(BatteryMetric.level.field, 'soc_pct');
      expect(BatteryMetric.usable.field, 'usable_soc_pct');
      expect(BatteryMetric.ratedRange.unit, 'km');
      expect(BatteryMetric.ratedRange.field, 'rated_range_km');
      expect(BatteryMetric.idealRange.field, 'ideal_range_km');
      expect(BatteryMetric.idealRange.decimals, 0);
    });
  });

  group('断点由服务端 gaps 决定', () {
    List<BatterySample> samples(List<String> times) => [
      for (final t in times) BatterySample(at: _at(t), value: 50),
    ];
    final gaps = OwnerGaps.parse({
      'items': [
        {
          'started_at': '2026-12-01T03:00:00Z',
          'ended_at': '2026-12-01T06:00:00Z',
        },
      ],
      'truncated': false,
    })!;

    test('覆盖段内相邻点连成一段', () {
      final runs = batteryRuns(
        samples(['2026-12-01T01:00:00Z', '2026-12-01T02:00:00Z']),
        gaps,
      );
      expect(runs, hasLength(1));
      expect(runs.single, hasLength(2));
    });

    test('跨过无覆盖区间即断开', () {
      final runs = batteryRuns(
        samples([
          '2026-12-01T02:00:00Z',
          '2026-12-01T07:00:00Z',
          '2026-12-01T08:00:00Z',
        ]),
        gaps,
      );
      expect(runs.map((run) => run.length).toList(), [1, 2]);
    });

    test('点刚好落在断点边界不算跨越', () {
      final late = OwnerGaps.parse({
        'items': [
          {
            'started_at': '2026-12-01T02:00:00Z',
            'ended_at': '2026-12-01T03:00:00Z',
          },
        ],
        'truncated': false,
      })!;
      final runs = batteryRuns(
        samples(['2026-12-01T03:00:00Z', '2026-12-01T04:00:00Z']),
        late,
      );
      expect(runs, hasLength(1));
    });

    test('无断点记录时所有相邻点连通', () {
      final runs = batteryRuns(
        samples(['2026-12-01T01:00:00Z', '2026-12-01T09:00:00Z']),
        OwnerGaps.parse({'items': const [], 'truncated': false}),
      );
      expect(runs.single, hasLength(2));
    });

    test('覆盖未知时只画点，不连线也不按点距推断断采', () {
      final runs = batteryRuns(
        samples(['2026-12-01T01:00:00Z', '2026-12-01T02:00:00Z']),
        null,
      );
      expect(runs.map((run) => run.length).toList(), [1, 1]);
    });

    test('字段为空在那个点断开', () {
      final runs = batteryRuns([
        BatterySample(at: _at('2026-12-01T01:00:00Z'), value: 50),
        BatterySample(at: _at('2026-12-01T02:00:00Z'), value: null),
        BatterySample(at: _at('2026-12-01T03:00:00Z'), value: 40),
      ], OwnerGaps.parse({'items': const [], 'truncated': false}));
      expect(runs.map((run) => run.length).toList(), [1, 1]);
    });

    test('断点被截断时明确标记覆盖不完整', () {
      final data = _data(
        gaps: {
          'items': [
            {
              'started_at': '2026-12-01T03:00:00Z',
              'ended_at': '2026-12-01T06:00:00Z',
            },
          ],
          'truncated': true,
        },
      );
      final series = batterySeries(
        data,
        metric: BatteryMetric.level,
        from: _at(_from),
        to: _at(_to),
      );
      expect(series.truncated, isTrue);
      expect(series.gapsKnown, isTrue);
    });

    test('gaps 缺失表示覆盖未知', () {
      final data = _data();
      final series = batterySeries(
        data,
        metric: BatteryMetric.level,
        from: _at(_from),
        to: _at(_to),
      );
      expect(series.gapsKnown, isFalse);
      expect(series.runs.every((run) => run.length == 1), isTrue);
    });
  });

  group('选点保留同一观测时刻', () {
    final samples = [
      BatterySample(at: _at('2026-12-01T01:00:00Z'), value: 60),
      BatterySample(at: _at('2026-12-01T02:00:00Z'), value: 58),
      BatterySample(at: _at('2026-12-01T03:00:00Z'), value: null),
      BatterySample(at: _at('2026-12-01T04:00:00Z'), value: 55),
    ];

    test('同一时刻精确命中', () {
      expect(nearestSampleIndex(samples, _at('2026-12-01T02:00:00Z')), 1);
    });

    test('换窗口后取最近时刻', () {
      expect(nearestSampleIndex(samples, _at('2026-12-01T03:40:00Z')), 3);
    });

    test('目标越界时落到端点，不回到空值点', () {
      expect(nearestSampleIndex(samples, _at('2026-12-05T00:00:00Z')), 3);
      expect(nearestSampleIndex(samples, _at('2026-11-01T00:00:00Z')), 0);
    });

    test('空序列没有选点', () {
      expect(
        nearestSampleIndex(
          const <BatterySample>[],
          _at('2026-12-01T02:00:00Z'),
        ),
        isNull,
      );
      expect(nearestSampleIndex(samples, null), 3);
    });

    test('步进只在有值的观测点之间移动', () {
      expect(readableIndices(samples), [0, 1, 3]);
      expect(previousReadableIndex(samples, 3), 1);
      expect(previousReadableIndex(samples, 0), isNull);
      expect(nextReadableIndex(samples, 1), 3);
      expect(nextReadableIndex(samples, 3), isNull);
    });
  });

  group('纵轴刻度取整', () {
    BatterySeries seriesOf(
      List<Map<String, dynamic>> items,
      BatteryMetric metric,
    ) => batterySeries(
      _data(items: items),
      metric: metric,
      from: _at(_from),
      to: _at(_to),
    );

    test('百分比留呼吸位后按圆整步长取整', () {
      final series = seriesOf([
        _point('2026-12-01T01:00:00Z', soc: 48),
        _point('2026-12-01T02:00:00Z', soc: 77),
      ], BatteryMetric.level);
      final domain = batteryValueDomain(series);
      expect(domain.low, 40);
      expect(domain.high, 100);
      expect(domain.step, 20);
    });

    test('单点零值不把刻度压成重复的整数', () {
      final series = seriesOf([
        _point('2026-12-01T01:00:00Z', soc: 0, rated: null),
      ], BatteryMetric.level);
      final domain = batteryValueDomain(series);
      expect(domain.low, 0);
      expect(domain.high, 10);
      expect(domain.step, 5);
    });

    test('续航轴中线保留半公里', () {
      final series = seriesOf([
        _point('2026-12-01T01:00:00Z', rated: 300.05),
        _point('2026-12-01T02:00:00Z', rated: 301.15),
      ], BatteryMetric.ratedRange);
      expect(batteryAxisLabels(batteryValueDomain(series)), [
        '302',
        '300.5',
        '299',
      ]);
    });

    test('续航按十公里级步长取整', () {
      final series = seriesOf([
        _point('2026-12-01T01:00:00Z', rated: 380),
        _point('2026-12-01T02:00:00Z', rated: 401),
      ], BatteryMetric.ratedRange);
      final domain = batteryValueDomain(series);
      expect(domain.low, 360);
      expect(domain.high, 420);
      expect(domain.step, 20);
    });
  });

  group('覆盖与状态是两件事', () {
    test('整体可用但某个字段没有记录', () {
      final data = _data(
        coverage: {
          'soc_pct': {'candidate': 12, 'valid': 12, 'status': 'available'},
          'usable_soc_pct': {
            'candidate': 12,
            'valid': 0,
            'status': 'insufficient_data',
          },
        },
      );
      expect(metricCoverageStatus(data, BatteryMetric.level), 'available');
      expect(
        metricCoverageStatus(data, BatteryMetric.usable),
        'insufficient_data',
      );
      expect(metricCoverageStatus(data, BatteryMetric.idealRange), isNull);
    });

    test('未知形状的覆盖信息不当作可用', () {
      final data = _data(coverage: {'soc_pct': 'yes'});
      expect(metricCoverageStatus(data, BatteryMetric.level), isNull);
    });

    test('整体状态各自独立', () {
      for (final status in const [
        'available',
        'no_records',
        'insufficient_data',
        'unsupported',
      ]) {
        final data = _data(status: status);
        expect(batteryState(data), status);
      }
    });

    test('断点阈值取自服务端声明', () {
      final data = _data();
      expect(maxGapSeconds(data), 300);
      final custom = _data(
        thresholds: {'max_gap_seconds': 600, 'provisional': false},
      );
      expect(maxGapSeconds(custom), 600);
    });
  });
}
