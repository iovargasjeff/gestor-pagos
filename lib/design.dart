import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:intl/intl.dart';

const ink = Color(0xff111113),
    secondary = Color(0xff747476),
    muted = Color(0xff96969b),
    chip = Color(0xfff3f3f6),
    line = Color(0xffe8e8eb),
    paidGreen = Color(0xff16a779),
    danger = Color(0xffb51a48);
const w6 = FontWeight.w600, w5 = FontWeight.w500;
const smallShadow = BoxShadow(
  color: Color(0x24000000),
  offset: Offset(0, 2),
  blurRadius: 4,
);
const panelShadow = BoxShadow(
  color: Color(0x20000000),
  offset: Offset(0, 8),
  blurRadius: 26,
);
TextStyle type(
  double size, {
  FontWeight weight = FontWeight.w400,
  Color color = ink,
}) => TextStyle(
  fontSize: size,
  color: color,
  fontWeight: weight,
  fontVariations: [FontVariation('wght', weight.value.toDouble())],
  height: 1.22,
  letterSpacing: -size * (size >= 24 ? .045 : .025),
);
String capital(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
String monthName(DateTime d) => capital(DateFormat.MMMM('es').format(d));
String shortDate(DateTime d, DateTime today) {
  final part = DateFormat('d MMM', 'es').format(d);
  final label = d == today
      ? 'Hoy'
      : d == DateTime(today.year, today.month, today.day + 1)
      ? 'Mañana'
      : capital(DateFormat.EEEE('es').format(d));
  return '$label, $part';
}

Duration ms(int n) => Duration(milliseconds: n);
Duration motion(BuildContext context, int n) =>
    ms(MediaQuery.disableAnimationsOf(context) ? 0 : n);

class Glyph extends StatelessWidget {
  final String name;
  final double size;
  final Color color;
  const Glyph(this.name, {super.key, this.size = 21, this.color = ink});
  @override
  Widget build(BuildContext context) {
    final printed = context
        .dependOnInheritedWidgetOfExactType<PrintedMarks>()
        ?.icons['controls/$name'];
    if (printed != null) {
      return RawImage(
        image: printed,
        width: size,
        height: size,
        color: color,
        colorBlendMode: BlendMode.srcIn,
        filterQuality: FilterQuality.high,
      );
    }
    return SvgPicture.asset(
      'assets/controls/$name.svg',
      width: size,
      height: size,
      theme: SvgTheme(currentColor: color),
      excludeFromSemantics: true,
    );
  }
}

class Brand {
  final String key, name, category;
  final int bg;
  final double scale;
  final int? tint;
  final IconData? icon;
  const Brand(
    this.key,
    this.name,
    this.category,
    this.bg, [
    this.scale = .74,
    this.tint,
    this.icon,
  ]);
}

const brands = [
  Brand('netflix', 'Netflix', 'Streaming', 0xff09090b, 1),
  Brand('spotify', 'Spotify', 'Música', 0xff0c0c0e, .74),
  Brand('youtube', 'YouTube Premium', 'Streaming', 0xffffffff, .67),
  Brand('icloud', 'iCloud+', 'Nube', 0xffffffff, .69, 0xff4695df),
  Brand('disney', 'Disney+', 'Streaming', 0xff142957, .68),
  Brand('chatgpt', 'ChatGPT', 'IA', 0xffffffff, .69),
  Brand('prime', 'Amazon Prime', 'Streaming', 0xff1bc3d4, .75, 0xffffffff),
  Brand('apple-music', 'Apple Music', 'Música', 0xffe20943, .59, 0xffffffff),
  Brand('max', 'HBO Max', 'Streaming', 0xff09090a, .76, 0xffffffff),
  Brand('google-one', 'Google One', 'Nube', 0xffffffff, .73),
  Brand(
    'adobe',
    'Adobe Creative Cloud',
    'Software',
    0xffcf000d,
    .61,
    0xffffffff,
  ),
  Brand(
    'playstation',
    'PlayStation Plus',
    'Juegos',
    0xff157bc7,
    .69,
    0xffffffff,
  ),
  Brand('1password', '1Password', 'Utilidades', 0xff2684df, .65, 0xffffffff),
  Brand('airtable', 'Airtable', 'Productividad', 0xffffffff, .65),
  Brand('apple-tv', 'Apple TV', 'Streaming', 0xff111111, .68, 0xffffffff),
  Brand('audible', 'Audible', 'Lectura', 0xffefa029, .68, 0xffffffff),
  Brand('dropbox', 'Dropbox', 'Nube', 0xff0961fe, .72, 0xffffffff),
  Brand('duolingo', 'Duolingo', 'Educación', 0xff67d600, .72, 0xffffffff),
  Brand('figma', 'Figma', 'Software', 0xff202020, .72),
  Brand('notion', 'Notion', 'Productividad', 0xffffffff, .75),
  Brand('strava', 'Strava', 'Deporte', 0xffed4203, .62, 0xffffffff),
  Brand(
    'paramountplus',
    'Paramount+',
    'Streaming',
    0xff0357ed,
    .82,
    0xffffffff,
  ),
  Brand('vix', 'ViX Premium', 'Streaming', 0xff111111, .78),
  Brand('crunchyroll', 'Crunchyroll', 'Streaming', 0xffff6700, .68, 0xffffffff),
  Brand('hulu', 'Hulu', 'Streaming', 0xff101311, .77, 0xff1ce783),
  Brand('peacock', 'Peacock', 'Streaming', 0xffffffff, .9),
  Brand('mubi', 'MUBI', 'Streaming', 0xff082dba, .76, 0xffffffff),
  Brand('starz', 'STARZ', 'Streaming', 0xff121212, .82, 0xffffffff),
  Brand('plex', 'Plex', 'Streaming', 0xff222426, .75, 0xffeeba2d),
  Brand('twitch', 'Twitch', 'Streaming', 0xff9146ff, .64, 0xffffffff),
  Brand('kick', 'Kick', 'Streaming', 0xff101410, .62, 0xff53fc18),
  Brand('vimeo', 'Vimeo', 'Streaming', 0xff12b2e7, .63, 0xffffffff),
  Brand('dazn', 'DAZN', 'Streaming', 0xff141414, .72, 0xffffffff),
  Brand('espn', 'ESPN', 'Streaming', 0xfffa0020, .8, 0xffffffff),
  Brand('bilibili', 'Bilibili', 'Streaming', 0xff04a9db, .67, 0xffffffff),
  Brand('youtubemusic', 'YouTube Music', 'Música', 0xffffffff, .82, 0xfff9161c),
  Brand('amazonmusic', 'Amazon Music', 'Música', 0xff181631, .78, 0xff25e4fa),
  Brand('tidal', 'TIDAL', 'Música', 0xff101012, .75, 0xffffffff),
  Brand('soundcloud', 'SoundCloud Go+', 'Música', 0xffff6000, .79, 0xffffffff),
  Brand(
    'applepodcasts',
    'Apple Podcasts',
    'Música',
    0xffb347e1,
    .72,
    0xffffffff,
  ),
  Brand('claude', 'Claude', 'IA', 0xffd47554, .71, 0xffffffff),
  Brand('gemini', 'Google Gemini', 'IA', 0xffffffff, .80),
  Brand('perplexity', 'Perplexity', 'IA', 0xffffffff, .72),
  Brand('copilot', 'Microsoft Copilot', 'IA', 0xffffffff, .73),
  Brand('grok', 'Grok', 'IA', 0xff101010, .71, 0xffffffff),
  Brand('midjourney', 'Midjourney', 'IA', 0xffffffff, .77, 0xff111111),
  Brand('deepseek', 'DeepSeek', 'IA', 0xffffffff, .76),
  Brand('mistral', 'Mistral Le Chat', 'IA', 0xffffffff, .74),
  Brand('cursor', 'Cursor', 'IA', 0xff111114, .67, 0xffffffff),
  Brand('lovable', 'Lovable', 'IA', 0xffffffff, .72),
  Brand('githubcopilot', 'GitHub Copilot', 'IA', 0xff14161b, .71, 0xffffffff),
  Brand('elevenlabs', 'ElevenLabs', 'IA', 0xffffffff, .67, 0xff111111),
  Brand('github', 'GitHub', 'Software', 0xff151517, .74, 0xffffffff),
  Brand('discord', 'Discord Nitro', 'Software', 0xff5865f2, .71, 0xffffffff),
  Brand('slack', 'Slack', 'Software', 0xffffffff, .68),
  Brand('zoom', 'Zoom', 'Software', 0xff286df2, .72, 0xffffffff),
  Brand('microsoft', 'Microsoft 365', 'Software', 0xffffffff, .65),
  Brand('microsoft-onedrive', 'OneDrive', 'Nube', 0xffffffff, .74),
  Brand('xbox', 'Xbox Game Pass', 'Juegos', 0xff107c10, .74, 0xffffffff),
  Brand('canva', 'Canva Pro', 'Software', 0xff00afc0, .78, 0xffffffff),
  Brand('steam', 'Steam', 'Juegos', 0xff143760, .72, 0xffffffff),
  Brand('nvidia', 'GeForce NOW', 'Juegos', 0xff121312, .73),
  Brand('coursera', 'Coursera Plus', 'Educación', 0xff0650d5, .73, 0xffffffff),
  Brand('udemy', 'Udemy', 'Educación', 0xffa433f0, .65, 0xffffffff),
  Brand('patreon', 'Patreon', 'Otros', 0xff111111, .63, 0xffffffff),
  Brand('uber', 'Uber One', 'Otros', 0xff101012, .76, 0xffffffff),
  Brand('nordvpn', 'NordVPN', 'Otros', 0xff3864e8, .7, 0xffffffff),
  Brand(
    'agua',
    'Agua',
    'Servicios',
    0xff1685e9,
    .62,
    null,
    Icons.water_drop_rounded,
  ),
  Brand('luz', 'Luz', 'Servicios', 0xffffb524, .71, null, Icons.bolt_rounded),
  Brand(
    'internet',
    'Internet',
    'Servicios',
    0xff5f55d9,
    .65,
    null,
    Icons.wifi_rounded,
  ),
  Brand(
    'celular',
    'Celular',
    'Servicios',
    0xff16a779,
    .64,
    null,
    Icons.smartphone_rounded,
  ),
  Brand(
    'banco',
    'Banco',
    'Bancos',
    0xff17376f,
    .61,
    null,
    Icons.account_balance_rounded,
  ),
  Brand(
    'tarjeta',
    'Tarjeta de crédito',
    'Bancos',
    0xff373841,
    .63,
    null,
    Icons.credit_card_rounded,
  ),
  Brand(
    'casa',
    'Alquiler',
    'Vivienda',
    0xffdd6032,
    .64,
    null,
    Icons.house_rounded,
  ),
  Brand(
    'personal',
    'Otro pago',
    'Otros',
    0xff444456,
    .59,
    null,
    Icons.receipt_long_rounded,
  ),
];
Brand brandOf(String key) =>
    brands.firstWhere((b) => b.key == key, orElse: () => brands.last);

class PrintedMarks extends InheritedWidget {
  final Map<String, ui.Image> icons;
  const PrintedMarks(this.icons, {super.key, required super.child});
  @override
  bool updateShouldNotify(PrintedMarks old) => icons != old.icons;
}

class Mark extends StatelessWidget {
  final String brand;
  final double size, angle;
  final bool sticker;
  const Mark(
    this.brand, {
    super.key,
    this.size = 31,
    this.angle = 0,
    this.sticker = false,
  });
  @override
  Widget build(BuildContext context) {
    final b = brandOf(brand);
    final raster = context
        .dependOnInheritedWidgetOfExactType<PrintedMarks>()
        ?.icons[b.key];
    final r = BorderRadius.circular(size * .265);
    return Transform.rotate(
      angle: angle,
      child: Container(
        width: size,
        height: size,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: Color(b.bg),
          borderRadius: r,
          boxShadow: sticker ? [smallShadow] : null,
        ),
        foregroundDecoration: BoxDecoration(
          borderRadius: r,
          border: Border.all(
            color: sticker ? Colors.white : const Color(0x0d000000),
            width: sticker ? 1 : .7,
          ),
        ),
        alignment: Alignment.center,
        child: b.icon != null
            ? Icon(b.icon, size: size * b.scale, color: Colors.white)
            : SizedBox.square(
                dimension: size * b.scale,
                child: raster != null
                    ? RawImage(
                        image: raster,
                        fit: BoxFit.contain,
                        color: b.tint == null ? null : Color(b.tint!),
                        colorBlendMode: BlendMode.srcIn,
                        filterQuality: FilterQuality.high,
                      )
                    : SvgPicture.asset(
                        'assets/brands/${b.key}.svg',
                        colorFilter: b.tint == null
                            ? null
                            : ColorFilter.mode(Color(b.tint!), BlendMode.srcIn),
                      ),
              ),
      ),
    );
  }
}

class Capsule extends StatelessWidget {
  const Capsule(
    this.text,
    this.onTap, {
    super.key,
    this.dark = false,
    this.icon,
  });
  final String text;
  final VoidCallback? onTap;
  final bool dark;
  final IconData? icon;
  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: onTap,
    style: TextButton.styleFrom(
      backgroundColor: dark ? ink : chip,
      foregroundColor: dark ? Colors.white : secondary,
      minimumSize: Size(0, dark ? 48 : 29),
      padding: EdgeInsets.symmetric(horizontal: dark ? 20 : 11, vertical: 5),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      shape: const StadiumBorder(),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (icon != null) ...[Icon(icon, size: 16), const SizedBox(width: 5)],
        Flexible(
          child: Text(
            text,
            textAlign: TextAlign.center,
            style: type(
              dark ? 15 : 12,
              weight: w6,
              color: dark ? Colors.white : const Color(0xff57575b),
            ),
          ),
        ),
      ],
    ),
  );
}

class RollingAmount extends StatelessWidget {
  final String value;
  final double size;
  const RollingAmount(this.value, {super.key, this.size = 46});
  @override
  Widget build(BuildContext context) => Semantics(
    label: value,
    excludeSemantics: true,
    child: FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < value.length; i++)
            ClipRect(
              key: ValueKey(value.length - i),
              child: AnimatedSwitcher(
                duration: motion(context, 310 + i * 18),
                switchInCurve: Curves.easeInOutCubic,
                switchOutCurve: Curves.easeInOutCubic,
                transitionBuilder: (child, a) => AnimatedBuilder(
                  animation: a,
                  builder: (context, _) => FractionalTranslation(
                    translation: Offset(
                      0,
                      (1 - a.value) *
                          (a.status == AnimationStatus.reverse ? -1 : 1),
                    ),
                    child: Opacity(opacity: a.value, child: child),
                  ),
                ),
                child: Text(
                  value[i],
                  key: ValueKey(value[i]),
                  style: type(size, weight: w6).copyWith(
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ),
        ],
      ),
    ),
  );
}
