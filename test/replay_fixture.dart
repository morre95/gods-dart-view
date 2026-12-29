Map<String, Object> replayFixture() => {
  'version': 1,
  'source': 'fixture',
  'type': 'replay',
  'id': 'fixture:GDV02',
  'timestamp': DateTime.utc(2026, 1, 1, 2).millisecondsSinceEpoch,
  'revision': 1,
  'extent': [160, 40, -160, 60],
  'truncated': false,
  'rows': [
    for (var i = 0; i < 9; i++)
      [
        DateTime.utc(2026, 1, 1, 0, i * 15).millisecondsSinceEpoch,
        161 + i,
        46,
        10800,
      ],
  ],
};
