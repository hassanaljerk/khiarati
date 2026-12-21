/// Returns a safe display form of an API key: never the full secret. Empty or
/// missing keys are shown as an empty string so the UI can prompt for one.
String maskApiKey(String? key) {
  final String value = (key ?? '').trim();
  if (value.isEmpty) return '';
  if (value.length <= 4) return '••••••••';
  return '••••••••${value.substring(value.length - 4)}';
}
