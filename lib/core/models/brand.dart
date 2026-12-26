/// A way to reach the parlour, which can be added to what it shares.
enum ContactDetail {
  phone('Phone', '📞'),
  address('Address', '📍'),
  instagram('Instagram', '📷'),
  website('Website', '🌐'),
  mapLink('Map Link', '🗺️');

  const ContactDetail(this.label, this.symbol);
  final String label;
  final String symbol;
}

/// How a parlour presents itself. Everything that shows the parlour's name,
/// logo or colours reads it from here; see `SettingsProvider.brand`.
class Brand {
  final String name;
  final String tagline;

  /// The bundled image used as the logo, or null for a neutral icon.
  final String? logoAsset;

  /// Colours as 0xAARRGGBB.
  final int primary;
  final int secondary;
  final int accent;

  final String ownerName;
  final String phone;
  final String address;

  /// With an `@`, such as `@glow.studio`.
  final String instagram;
  final String website;
  final String mapLink;

  /// The details that end every shared message, in the order of
  /// [ContactDetail]. Empty until the user chooses some.
  final Set<ContactDetail> footer;

  const Brand._({
    required this.name,
    required this.tagline,
    required this.logoAsset,
    required this.primary,
    required this.secondary,
    required this.accent,
    required this.ownerName,
    required this.phone,
    required this.address,
    required this.instagram,
    required this.website,
    required this.mapLink,
    required this.footer,
  });

  static const footerKey = 'message_footer';

  static const defaultName = 'My Beauty Parlour';
  static const defaultTagline = 'Beauty & Salon Management';

  factory Brand.fromSettings(Map<String, String> settings) {
    String text(String key, [String fallback = '']) {
      final value = settings[key]?.trim() ?? '';
      return value.isEmpty ? fallback : value;
    }

    return Brand._(
      name: text('parlour_name', defaultName),
      tagline: text('brand_tagline', defaultTagline),
      logoAsset: settings['brand_logo'] == _firstParlourLogo ? _firstParlourAsset : null,
      primary: _color(settings['brand_primary'], 0xFFE91E8C),
      secondary: _color(settings['brand_secondary'], 0xFF9C27B0),
      accent: _color(settings['brand_accent'], 0xFFFFB300),
      ownerName: text('owner_name'),
      phone: text('phone'),
      address: text('address'),
      instagram: text('instagram'),
      website: text('website'),
      mapLink: text('map_link'),
      footer: {
        for (final d in ContactDetail.values)
          if (text(footerKey).split(',').contains(d.name)) d,
      },
    );
  }

  /// What was filled in for [detail]; empty when nothing was.
  String contact(ContactDetail detail) => switch (detail) {
    ContactDetail.phone => phone,
    ContactDetail.address => address,
    ContactDetail.instagram => instagram,
    ContactDetail.website => website,
    ContactDetail.mapLink => mapLink,
  };

  /// One line for each of [details] that is filled in.
  List<String> footerLines(Set<ContactDetail> details) => [
    for (final d in ContactDetail.values)
      if (details.contains(d) && contact(d).isNotEmpty) '${d.symbol} ${contact(d)}',
  ];

  /// [message] followed by the chosen details. One that the message already
  /// has, such as an address typed into its wording, isn't repeated.
  String withFooter(String message) {
    final missing = {for (final d in footer) if (!message.contains(contact(d))) d};
    final lines = footerLines(missing);
    return lines.isEmpty ? message : '${message.trimRight()}\n\n${lines.join('\n')}';
  }

  /// `@name` from a name typed with or without `@`, or a link to the profile.
  /// Null when it can't be an Instagram name.
  static String? instagramName(String text) {
    final match = RegExp(
      r'^(?:(?:https?://)?(?:www\.)?instagram\.com/|@)?([A-Za-z0-9._]{1,30})/?(?:\?.*)?$',
    ).firstMatch(text.trim());
    return match == null ? null : '@${match[1]}';
  }

  static int _color(String? hex, int fallback) {
    final valid = RegExp(r'^[0-9A-Fa-f]{6}$').hasMatch(hex ?? '');
    return valid ? 0xFF000000 | int.parse(hex!, radix: 16) : fallback;
  }

  static const _firstParlourLogo = 'priyanka';
  static const _firstParlourAsset = 'assets/images/logo.png';

  /// The branding that was fixed in the app before schema version 11. Installs
  /// and backups from before then belong to this parlour, and its name may be
  /// stored nowhere else, so these settings are added to them.
  static const firstParlourSettings = {
    'parlour_name': 'Priyanka Beauty Parlour',
    'brand_tagline': 'Beauty & Salon Management',
    'brand_logo': _firstParlourLogo,
    'brand_primary': 'E91E8C',
    'brand_secondary': '9C27B0',
    'brand_accent': 'FFB300',
  };

  /// The first schema version whose settings hold the branding.
  static const sinceSchemaVersion = 11;
}
