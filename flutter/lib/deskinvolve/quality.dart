/// Starting values. They are tuned later with measurements on real networks.
enum Quality {
  smooth({
    'image_quality': 'custom',
    'custom_image_quality': '50',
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

  static Quality fromImageQuality(String value) => values.firstWhere(
        (q) => q.options['image_quality'] == value,
        orElse: () => Quality.balanced,
      );
}
