/// Firestore REST values <-> Dart values, and the error for a refused call.
library;

class FirestoreException implements Exception {
  const FirestoreException(this.status, this.body, this.what);
  final int status;
  final String body;
  final String what;
  @override
  String toString() => 'Firestore refused $what ($status): $body';
}

/// Converts between Dart values and Firestore REST `Value` JSON.
class FirestoreCodec {
  FirestoreCodec._();

  static Map<String, Object?> encodeFields(Map<String, Object?> data) =>
      {for (final e in data.entries) e.key: encode(e.value)};

  static Map<String, Object?> encode(Object? v) => switch (v) {
        null => {'nullValue': null},
        bool b => {'booleanValue': b},
        int i => {'integerValue': '$i'},
        double d => {'doubleValue': d},
        String s => {'stringValue': s},
        DateTime t => {'timestampValue': t.toUtc().toIso8601String()},
        List l => {
            'arrayValue': {'values': l.map(encode).toList()}
          },
        Map m => {
            'mapValue': {'fields': encodeFields(m.cast<String, Object?>())}
          },
        _ => throw ArgumentError('Cannot store ${v.runtimeType} in Firestore'),
      };

  static Map<String, Object?> decodeFields(Map<String, dynamic>? fields) =>
      {for (final e in (fields ?? const {}).entries) e.key: decode(e.value as Map<String, dynamic>)};

  static Object? decode(Map<String, dynamic> v) {
    if (v.containsKey('stringValue')) return v['stringValue'] as String;
    if (v.containsKey('integerValue')) return int.parse('${v['integerValue']}');
    if (v.containsKey('doubleValue')) return (v['doubleValue'] as num).toDouble();
    if (v.containsKey('booleanValue')) return v['booleanValue'] as bool;
    if (v.containsKey('timestampValue')) {
      return DateTime.parse(v['timestampValue'] as String).toUtc();
    }
    if (v.containsKey('arrayValue')) {
      final values = (v['arrayValue'] as Map<String, dynamic>)['values'] as List?;
      return (values ?? const [])
          .map((e) => decode(e as Map<String, dynamic>))
          .toList();
    }
    if (v.containsKey('mapValue')) {
      return decodeFields(
          (v['mapValue'] as Map<String, dynamic>)['fields'] as Map<String, dynamic>?);
    }
    return null;
  }
}
// Authored by: Moazzam Samoo
