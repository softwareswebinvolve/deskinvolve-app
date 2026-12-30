/// Starting values. They are tuned later with measurements on real networks.
///
/// A custom quality counts twice as a share of the usual data rate: 25 is a half, while balanced is
/// two thirds and best one and a half (`user_image_quality` in `src/server/video_qos.rs`, where a
/// test compares these three).
enum Quality {
  smooth({
    'image_quality': 'custom',
    'custom_image_quality': '25',
    'custom-fps': '18',
  }),
  balanced({
    'image_quality': 'balanced',
    'custom_image_quality': '50',
    'custom-fps': '30',
  }),
  sharp({
    'image_quality': 'best',
    'custom_image_quality': '50',
    'custom-fps': '30',
  });

  const Quality(this.options);

  /// The display options every new connection starts with.
  final Map<String, String> options;

  /// Whether these are exactly the values that "Smooth" had before.
  static bool isOldSmooth(String Function(String key) saved) => {
        ...smooth.options,
        'custom_image_quality': '50'
      }.entries.every((option) => saved(option.key) == option.value);

  static Quality fromImageQuality(String value) => values.firstWhere(
        (q) => q.options['image_quality'] == value,
        orElse: () => Quality.balanced,
      );
}
