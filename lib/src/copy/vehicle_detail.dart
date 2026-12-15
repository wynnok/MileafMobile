/// OX-A08 车况详情、最近观测、温度历史与四轮胎压的页面文案。
library;

const pageTitle = '车况详情';
const pageSubtitle = '车辆摘要来自概览，最近观测与温度变化按需读取。';
const refreshTooltip = '刷新车况';
const errorHint = '确认网络与连接正常后重试。';
const retryAction = '重试';
const retryReading = '重试读取车况';
const retryLatest = '重试读取最近观测';
const retryHistory = '重试读取温度历史';
const retainedNote = '已保留上次读到的内容。';

const summaryTitle = '车辆概览';
const odometerLabel = '里程表';
const batteryLabel = '电量';
const rangeLabel = '续航';
const recordTimeLabel = '记录时间';
const recordTimeUnknown = '记录时间未知';
const identityMissing = '车型未记录';
const plateMissing = '车辆标识未记录';
const stateUnknown = '状态未知';
const vinPrefix = 'VIN 尾号';

String stateLabel(String? state) => switch (state) {
  'online' => '在线',
  'asleep' => '休眠',
  'offline' => '离线',
  'charging' => '充电中',
  _ => stateUnknown,
};

String rangeKindLabel(String? kind) => switch (kind) {
  'rated' => '额定续航',
  'ideal' => '理想续航',
  _ => '续航口径未知',
};

String recordTimeLine(String time) => '$recordTimeLabel $time';

const firmwareTitle = '固件';
const firmwareReadFailed = '没能读取固件履历';
const firmwareVersionLabel = '当前版本';
const firmwareVersionMissing = '版本未记录';
const firmwareHistoryEntry = '更新履历';
const firmwareHistoryHint = '查看升级记录、有效耗时与更新间隔';
const firmwareUnsupported = '当前站点暂不支持查看更新履历';

String firmwareInstalled(String time) => '安装于 $time';
String firmwareHistorySemantic(String version) => '固件 $version 的更新履历';

const latestTitle = '最近观测';
const latestDocumented = '最近一次车辆观测';
const latestEmpty = '还没有最近观测';
const latestEmptyHint = '车辆上报位置后，这里会按采样时间显示车内外温度和四轮胎压。';
const latestUnsupported = '当前站点暂不支持最近观测';

String latestSampled(String time) => '采样于 $time';
String latestChecked(String time) => '读取于 $time';

const temperatureTitle = '温度变化';
const temperatureInside = '车内温度';
const temperatureOutside = '车外温度';
const temperatureDriver = '驾驶位设定温度';
const temperatureInsideShort = '车内';
const temperatureOutsideShort = '车外';
const temperatureMissing = '数据不足';
const temperatureUnsupported = '站点未提供';
const temperatureNoValue = '未记录';
const temperatureEmpty = '这段时间没有温度历史';
const temperatureEmptyHint = '换一个时间范围，或稍后刷新。';
const temperatureUnsupportedSection = '当前站点暂不支持温度历史';
const temperatureUnit = '°C';
const temperatureUnitSemantic = '摄氏度';

const windowDay = '近 24 小时';
const windowWeek = '近 7 天';
const chartLabel = '车内与车外温度变化图';
const chartHint = '轻点或拖动曲线查看各时刻温度；可用左右键或读屏调节。';
const legendInside = '车内温度，实线';
const legendOutside = '车外温度，虚线';
const legendGap = '灰色区间为服务端标记的断点';
const gapsUnknownMessage = '服务端没有给出断点范围，无法判断哪些时段缺采，只绘制有读数的时刻。';
const gapsTruncatedMessage = '服务端只返回了部分断点，断点信息可能不完整。';
const singlePointMessage = '这个时段只有一个观测时刻，未连成曲线。';
const axisUnitNote = '车内与车外温度共用同一温标（°C）。';

String samplesLine(int inside, int outside) => '车内 $inside 个读数，车外 $outside 个读数';

String temperatureValue(num value) => '${temperatureNumber(value)}°C';

String temperatureNumber(num value) {
  final rounded = value == value.roundToDouble();
  final text = rounded ? value.round().toString() : value.toStringAsFixed(1);
  return text.replaceFirst('-', '−');
}

String temperatureSemantic(num value) => value < 0
    ? '零下 ${temperatureNumber(-value)} $temperatureUnitSemantic'
    : '${temperatureNumber(value)} $temperatureUnitSemantic';

String temperatureMissingSemantic = '没有读数';

String temperatureReadout({
  required String time,
  String? inside,
  String? outside,
}) {
  final parts = <String>[
    time,
    inside == null ? '$temperatureInside 没有读数' : '$temperatureInside $inside',
    outside == null
        ? '$temperatureOutside 没有读数'
        : '$temperatureOutside $outside',
  ];
  return parts.join('，');
}

String temperatureLine({String? inside, String? outside}) {
  final insideText = inside ?? temperatureNoValue;
  final outsideText = outside ?? temperatureNoValue;
  return '$temperatureInsideShort $insideText，$temperatureOutsideShort $outsideText';
}

const tireTitle = '胎压';
const tireSubtitle = '四轮位置与压力';
const tireFront = '车头';
const tireRear = '车尾';
const tireFrontLeft = '左前轮';
const tireFrontRight = '右前轮';
const tireRearLeft = '左后轮';
const tireRearRight = '右后轮';
const tireEmpty = '还没有胎压读数';
const tireEmptyHint = '最近观测没有提供四轮胎压。';
const tireUnsupported = '当前站点暂不支持四轮胎压';
const tireUnit = 'bar';
const tireUnitNote = '压力单位为 bar，按最近一次观测的四个轮位分别显示。';
const tireNoDiagnosisNote = '只显示原始读数，不根据数值判断异常或漏气。';
const tireRecorded = '记录时间';
const tireNoValue = '无读数';
const tireInsufficient = '数据不足';
const tireNotProvided = '站点未提供';

String tireSemantic({
  required String position,
  required String reading,
  required String time,
}) => '$position，$reading，记录时间 $time';

const noteLatestSource = '最近观测取服务端最近一条位置观测记录，按原始采样时间显示。';
const noteNoBackfill = '某个轮位或温度没有读数时按缺失显示，不回填更早时间的旧值。';
const noteSharedScale = '车内与车外温度使用同一纵轴温标，可直接比较。';
const noteGap = '断点取自服务端的覆盖区间；缺失只断开对应系列，不插值补点。';
const noteTemperatureSource = '温度历史来自位置观测记录，逐时刻保留原采样时间。';
const noteTireSource = '胎压来自最近一次位置观测，按轮位显示原始压力。';

String checkedNote(String time) => '读取于 $time';
const temperatureInsufficient = '温度读数不足';
const temperatureInsufficientHint = '站点记录了观测，但温度字段没有足够的读数。';
const temperatureInsideInsufficientNote = '车内温度读数不足，缺失时刻不连线。';
const temperatureOutsideInsufficientNote = '车外温度读数不足，缺失时刻不连线。';
const temperatureInsideNoRecordsNote = '车内温度没有读数。';
const temperatureOutsideNoRecordsNote = '车外温度没有读数。';
