/// Phones: kept in memory, so it is gone when the app is closed.
final Map<String, String> _values = {};

String? readSessionValue(String key) => _values[key];

void writeSessionValue(String key, String? value) =>
    value == null ? _values.remove(key) : _values[key] = value;
