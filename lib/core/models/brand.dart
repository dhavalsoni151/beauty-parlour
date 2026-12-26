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
  });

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
    );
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
