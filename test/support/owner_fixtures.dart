const ownerStart = '2026-12-01T00:00:00Z';
const ownerEnd = '2026-12-02T00:00:00Z';

Map<String, dynamic> ownerMeta({
  Map<String, dynamic> features = const {
    'battery_history': true,
    'activity_timeline': true,
    'environment_history': true,
    'vehicle_observations': true,
    'software_updates': true,
  },
}) => {
  'version': '0.4.0',
  'owner_experience': {
    'contract_version': 'owner-experience-v1',
    'minimum_server_version': '0.4.0',
    'features': features,
  },
};

Map<String, dynamic> ownerResult(
  String method, {
  String status = 'available',
  List<Map<String, dynamic>> items = const [],
  String? cursor,
}) => {
  'query':
      method == 'software-updates-v1' ||
          method == 'latest-position-observation-v1'
      ? {'vehicle_id': 1}
      : {'from': ownerStart, 'to': ownerEnd, 'tz': 'UTC'},
  'as_of': ownerEnd,
  'method': method,
  'status': status,
  'items': items,
  'next_cursor': cursor,
};

Map<String, dynamic> ownerHistory({
  bool environment = false,
  bool truncated = false,
}) => {
  ...ownerResult(
    environment ? 'environment-history-v1' : 'position-history-v1',
    items: [
      for (final (id, at) in [(1, ownerStart), (2, '2026-12-01T01:00:00Z')])
        {
          'at': at,
          'source': 'position',
          'source_id': id,
          if (environment) ...{
            'inside_temp_c': 0,
            'outside_temp_c': -4.5,
          } else ...{
            'soc_pct': 0,
            'usable_soc_pct': null,
            'rated_range_km': 0,
            'ideal_range_km': null,
          },
        },
    ],
  ),
  'raw_points': 2,
  'deduplicated_points': 2,
  'output_points': 2,
  'gaps': {
    'truncated': truncated,
    'items': [
      {'started_at': ownerStart, 'ended_at': '2026-12-01T01:00:00Z'},
      {'started_at': '2026-12-01T01:00:00Z', 'ended_at': ownerEnd},
    ],
  },
};

Map<String, dynamic> ownerLatest() => ownerResult(
  'latest-position-observation-v1',
  items: [
    {
      'source': 'position',
      'source_id': 4,
      'sampled_at': ownerStart,
      'metrics': {
        for (final (name, value, status) in [
          ('inside_temp_c', 0, 'available'),
          ('outside_temp_c', -5, 'available'),
          ('driver_temp_setting_c', 20, 'available'),
          ('tpms_fl_bar', 2.5, 'available'),
          ('tpms_fr_bar', null, 'insufficient_data'),
          ('tpms_rl_bar', null, 'unsupported'),
          ('tpms_rr_bar', 0, 'available'),
        ])
          name: {
            'source': 'position',
            'value': value,
            'sampled_at': ownerStart,
            'unit': name.endsWith('_bar') ? 'bar' : '°C',
            'status': status,
            'coverage': {'candidate': 1, 'valid': value == null ? 0 : 1},
          },
      },
    },
  ],
);

Map<String, dynamic> ownerTimeline({bool second = false}) => ownerResult(
  'activity-timeline-v1',
  cursor: second ? null : 'page+2=',
  items: [
    for (final kind
        in second ? ['charging_session'] : ['state_segment', 'drive'])
      {
        'kind': kind,
        'event_id': '$kind:7',
        'record_id': 7,
        'started_at': '2026-11-30T23:00:00Z',
        'ended_at': second ? null : ownerEnd,
        'intersection_start': ownerStart,
        'intersection_end': ownerEnd,
        'status': second ? 'ongoing' : 'completed',
        'state': kind == 'state_segment' ? 'online' : null,
      },
  ],
);

Map<String, dynamic> ownerFirmware({bool second = false}) => ownerResult(
  'software-updates-v1',
  cursor: second ? null : 'older',
  items: [
    {
      'id': second ? 1 : 2,
      'version': second ? 'same' : null,
      'started_at': second ? '2026-11-30T00:00:00Z' : ownerStart,
      'ended_at': second ? '2026-11-30T01:00:00Z' : null,
      'status': second ? 'completed' : 'ongoing',
      'previous_completed_at': second ? null : '2026-11-30T01:00:00Z',
      'interval_seconds': second ? null : 82800,
      'coverage': {'predecessor_available': !second},
    },
  ],
);
