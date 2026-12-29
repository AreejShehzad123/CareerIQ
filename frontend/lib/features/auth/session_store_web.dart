/// Browsers: survives a reload, and is gone when the tab is closed.
import 'dart:html' as html;

String? readSessionValue(String key) => html.window.sessionStorage[key];

void writeSessionValue(String key, String? value) => value == null
    ? html.window.sessionStorage.remove(key)
    : html.window.sessionStorage[key] = value;
