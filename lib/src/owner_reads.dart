import 'api.dart';
import 'copy/terms.dart' show unsupportedPrefix;
import 'owner_contract.g.dart';
import 'session.dart';
import 'workspace.dart';

enum OwnerFeature {
  batteryHistory('battery_history', 'battery-history', 'position-history-v1'),
  activityTimeline(
    'activity_timeline',
    'activity-timeline',
    'activity-timeline-v1',
  ),
  vehicleObservations(
    'vehicle_observations',
    'vehicle-observations/latest',
    'latest-position-observation-v1',
  ),
  environmentHistory(
    'environment_history',
    'environment-history',
    'environment-history-v1',
  ),
  softwareUpdates(
    'software_updates',
    'software-updates',
    'software-updates-v1',
  );

  const OwnerFeature(this.key, this.path, this.method);
  final String key, path, method;
}

/// Parse just the extension. Older sites need not implement the current Meta.
/// Never synthesize a missing contract_version from the schema default.
Set<OwnerFeature> ownerFeatures(Map<String, dynamic> meta) {
  final declaration = meta['owner_experience'];
  if (declaration is! Map ||
      declaration['contract_version'] != 'owner-experience-v1') {
    return const {};
  }
  final flags = declaration['features'];
  if (flags is! Map) return const {};
  return {
    for (final feature in OwnerFeature.values)
      if (flags[feature.key] == true) feature,
  };
}

class OwnerGaps {
  OwnerGaps._(this.items, this.truncated);
  final List<({DateTime start, DateTime end})> items;
  final bool truncated;

  /// Null means unknown coverage. Never infer gaps from downsampled timestamps.
  static OwnerGaps? parse(Map<String, dynamic>? json) {
    if (json == null) return null;
    final items = decodeField<List<dynamic>>(json['items']).map((entry) {
      final gap = object(entry);
      final start = instant(gap['started_at']);
      final end = instant(gap['ended_at']);
      if (!end.isAfter(start)) throw const FormatException('Invalid gap');
      return (start: start, end: end);
    }).toList();
    return OwnerGaps._(items, decodeField<bool>(json['truncated']));
  }
}

class OwnerRange {
  const OwnerRange(this.from, this.to, this.tz);
  final DateTime from, to;
  final String tz;

  Map<String, String> _query(int days) {
    if (!to.isAfter(from) ||
        to.difference(from) > Duration(days: days) ||
        tz.trim().isEmpty) {
      throw ArgumentError('Invalid owner range');
    }
    return {
      'from': from.toUtc().toIso8601String(),
      'to': to.toUtc().toIso8601String(),
      'tz': tz,
    };
  }
}

/// One metadata snapshot per workspace selection. Reopen on revision changes.
class OwnerReads {
  OwnerReads._(
    this._workspace,
    this._session,
    this._vehicle,
    this._revision,
    this._features,
  );
  final VehicleWorkspace _workspace;
  final SiteSession _session;
  final int _vehicle, _revision;
  final Set<OwnerFeature> _features;

  static Future<OwnerReads> open(
    VehicleWorkspace workspace, {
    bool force = false,
  }) async {
    final session = workspace.session.current;
    final vehicle = workspace.selectedId;
    final revision = workspace.revision;
    if (session == null || vehicle == null) throw BusinessCache.superseded;
    final meta = await workspace.cache.get(
      session,
      'meta',
      vehicleScope: vehicle,
      force: force,
    );
    final reads = OwnerReads._(
      workspace,
      session,
      vehicle,
      revision,
      ownerFeatures(meta.body),
    );
    reads._check();
    return reads;
  }

  bool get isCurrent =>
      _workspace.session.isCurrent(_session) &&
      _workspace.selectedId == _vehicle &&
      _workspace.revision == _revision &&
      _workspace.session.vehicles.any((v) => v.id == _vehicle);
  void _check() {
    if (!isCurrent) throw BusinessCache.superseded;
  }

  bool supports(OwnerFeature feature) =>
      isCurrent && _features.contains(feature);

  Future<({T data, DateTime checkedAt})> _get<T>(
    OwnerFeature feature,
    T Function(Map<String, dynamic>) decode,
    Map<String, String> query,
    bool force,
  ) async {
    _check();
    if (!supports(feature)) throw const ApiFailure(unsupportedPrefix);
    final result = await _workspace.cache.get(
      _session,
      'vehicles/$_vehicle/${feature.path}',
      query: query,
      force: force,
    );
    _check();
    final body = result.body;
    final echo = object(body['query']);
    if (body['method'] != feature.method ||
        (body.containsKey('version') && body['version'] != 1)) {
      throw const FormatException('Unexpected owner response');
    }
    if (query.containsKey('from')) {
      final requested = instant(query['to']);
      final asOf = instant(body['as_of']);
      final end = requested.isAfter(asOf) ? asOf : requested;
      if (echo['tz'] != query['tz'] ||
          instant(echo['from']) != instant(query['from']) ||
          instant(echo['to']) != end) {
        throw const FormatException('Unexpected owner range');
      }
    } else if (decodeField<int>(echo['vehicle_id']) != _vehicle) {
      throw const FormatException('Unexpected owner vehicle');
    }
    if (body['status'] == 'available' &&
        decodeField<List<dynamic>>(body['items']).isEmpty) {
      throw const FormatException('Missing available items');
    }
    if (query.containsKey('max_points')) {
      OwnerGaps.parse(body['gaps'] == null ? null : object(body['gaps']));
    }
    return (data: decode(body), checkedAt: result.checkedAt);
  }

  Map<String, String> _history(OwnerRange range, int points) => {
    ...range._query(31),
    'max_points': RangeError.checkValueInInterval(points, 2, 1000).toString(),
  };
  Map<String, String> _page(int limit, String? cursor) => {
    'limit': RangeError.checkValueInInterval(limit, 1, 100).toString(),
    'cursor': ?cursor,
  };

  Future<({OwnerResultBatteryHistoryPoint data, DateTime checkedAt})> battery(
    OwnerRange range, {
    int maxPoints = 480,
    bool force = false,
  }) => _get(
    OwnerFeature.batteryHistory,
    OwnerResultBatteryHistoryPoint.fromJson,
    _history(range, maxPoints),
    force,
  );
  Future<({OwnerResultEnvironmentHistoryPoint data, DateTime checkedAt})>
  environment(OwnerRange range, {int maxPoints = 480, bool force = false}) =>
      _get(
        OwnerFeature.environmentHistory,
        OwnerResultEnvironmentHistoryPoint.fromJson,
        _history(range, maxPoints),
        force,
      );
  Future<({OwnerResultLatestObservation data, DateTime checkedAt})> latest({
    bool force = false,
  }) => _get(
    OwnerFeature.vehicleObservations,
    OwnerResultLatestObservation.fromJson,
    {},
    force,
  );
  Future<({OwnerResultActivityEvent data, DateTime checkedAt})> timeline(
    OwnerRange range, {
    int limit = 20,
    String? cursor,
    bool force = false,
  }) => _get(OwnerFeature.activityTimeline, OwnerResultActivityEvent.fromJson, {
    ...range._query(90),
    ..._page(limit, cursor),
  }, force);
  Future<({OwnerResultFirmwareUpdate data, DateTime checkedAt})> software({
    int limit = 20,
    String? cursor,
    bool force = false,
  }) => _get(
    OwnerFeature.softwareUpdates,
    OwnerResultFirmwareUpdate.fromJson,
    _page(limit, cursor),
    force,
  );
}
