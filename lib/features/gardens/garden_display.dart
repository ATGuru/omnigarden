import 'models/garden.dart';

/// Garden plant pages used to receive the garden id in the name slot.
/// Prefer the stored garden name whenever the passed label is missing or is
/// just that id.
String gardenDisplayName({
  required String gardenId,
  required String passedName,
  Iterable<Garden> gardens = const [],
}) {
  for (final garden in gardens) {
    if (garden.id == gardenId && garden.name.trim().isNotEmpty) {
      return garden.name.trim();
    }
  }
  final trimmed = passedName.trim();
  if (trimmed.isNotEmpty && trimmed != gardenId) return trimmed;
  return 'Garden';
}
