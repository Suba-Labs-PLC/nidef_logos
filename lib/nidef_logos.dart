/// Logos from [nidef.et](https://nidef.et/) for Flutter.
///
/// Draw a mark with `NidefLogos.abayBank.image()`, or pick one from a category
/// with `NidefLogos.finance.abayBank.image()`.
library;

export 'src/generated/nidef_logos.g.dart'
    show
        NidefCultureLogos,
        NidefEducationLogos,
        NidefFinanceLogos,
        NidefGovernmentLogos,
        NidefHealthLogos,
        NidefLogos,
        NidefOtherLogos,
        NidefTechnologyLogos;
export 'src/nidef_logo.dart'
    show
        NidefLogo,
        NidefLogoCategory,
        NidefLogoFile,
        NidefLogoGroup,
        NidefLogoTheme,
        NidefLogoVariant,
        NidefLogoViewBox;
export 'src/nidef_logo_image.dart' show NidefLogoErrorBuilder, NidefLogoImage;
export 'src/nidef_logos_config.dart' show NidefLogosConfig;
