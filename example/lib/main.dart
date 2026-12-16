import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:nidef_logos/nidef_logos.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final featured = <NidefLogo>[
    NidefLogos.abayBank,
    NidefLogos.commercialBankOfEthiopia,
    NidefLogos.ethiopianAirlines,
    NidefLogos.logo360Ground,
    NidefLogos.subaLabs,
  ];
  await Future.wait<Uint8List>(
    <Future<Uint8List>>[
      for (final logo in featured) logo.bytes(),
      NidefLogos.nidefLogoOnly.bytes(theme: NidefLogoTheme.colour),
      NidefLogos.nidefLogoOnly.bytes(theme: NidefLogoTheme.mono),
      NidefLogos.nidefLogoOnly.bytes(theme: NidefLogoTheme.onDark),
    ],
  );
  runApp(NidefLogosDemo(featured: featured));
}

class NidefLogosDemo extends StatelessWidget {
  const NidefLogosDemo({required this.featured, super.key});

  final List<NidefLogo> featured;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'nidef_logos',
      home: Scaffold(
        appBar: AppBar(title: const Text('nidef.et logos')),
        body: ListView(
          padding: const EdgeInsets.all(24),
          children: <Widget>[
            for (final logo in featured)
              Padding(
                padding: const EdgeInsets.only(bottom: 28),
                child: _LogoRow(logo: logo, theme: null),
              ),
            const SizedBox(height: 8),
            Text(
              NidefLogos.nidefLogoOnly.name,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 12),
            const Wrap(
              spacing: 24,
              runSpacing: 16,
              children: <Widget>[
                _ThemeMark(theme: NidefLogoTheme.colour, caption: 'Colour'),
                _ThemeMark(theme: NidefLogoTheme.mono, caption: 'Mono'),
                _ThemeMark(theme: NidefLogoTheme.onDark, caption: 'On dark'),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _LogoRow extends StatelessWidget {
  const _LogoRow({required this.logo, required this.theme});

  final NidefLogo logo;
  final NidefLogoTheme? theme;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        logo.image(theme: theme, height: 56),
        const SizedBox(width: 16),
        Expanded(
          child:
              Text(logo.name, style: Theme.of(context).textTheme.titleMedium),
        ),
      ],
    );
  }
}

class _ThemeMark extends StatelessWidget {
  const _ThemeMark({required this.theme, required this.caption});

  final NidefLogoTheme theme;
  final String caption;

  @override
  Widget build(BuildContext context) {
    final onDark = theme == NidefLogoTheme.onDark;
    return Column(
      children: <Widget>[
        ColoredBox(
          color: onDark ? const Color(0xFF1C1C1C) : const Color(0xFFF4F1EA),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: NidefLogos.nidefLogoOnly.image(theme: theme, height: 64),
          ),
        ),
        const SizedBox(height: 8),
        Text(caption),
      ],
    );
  }
}
