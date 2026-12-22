import 'package:material_ui/material_ui.dart';

/// Familia de iconos de NUTRIAPP: color por significado, con volumen
/// (degradado, brillo superior, filo claro y halo de su color), coherente
/// con las carpetas de la portada. Son vectoriales: nítidos a cualquier
/// tamaño y con nombre accesible cuando se indica.
typedef Tono = (Color claro, Color oscuro);

const Tono _azul = (Color(0xFF5AA8FF), Color(0xFF1544B8));
const Tono _cian = (Color(0xFF6FE8FF), Color(0xFF0E6FC2));
const Tono _metal = (Color(0xFF9FE6FF), Color(0xFF1B5FD0));
const Tono _verde = (Color(0xFF8CFF6A), Color(0xFF14A05A));
const Tono _turquesa = (Color(0xFF52FFD0), Color(0xFF0D9C86));
const Tono _oro = (Color(0xFFFFDD6E), Color(0xFFE08600));
const Tono _ambar = (Color(0xFFFFC04D), Color(0xFFE26A00));
const Tono _violeta = (Color(0xFFC58BFF), Color(0xFF6A2FD6));
const Tono _magenta = (Color(0xFFFF7AD9), Color(0xFFB0167A));
const Tono _rojo = (Color(0xFFFF8A80), Color(0xFFC62828));
const Tono _naranja = (Color(0xFFFFA65C), Color(0xFFE0450F));
const Tono _ia = (Color(0xFFB98CFF), Color(0xFF1FA8E8));
const Tono _globo = (Color(0xFF55D6FF), Color(0xFF18A957));
const Tono _enlace = (Color(0xFF8CFF6A), Color(0xFFFF8A1C));

final Map<IconData, Tono> _tonos = {
  // Ajustes y sistema
  Icons.settings_rounded: _metal,
  Icons.tune_rounded: _metal,
  Icons.person_rounded: _azul,
  Icons.badge_rounded: _azul,
  Icons.mail_rounded: _cian,
  Icons.track_changes_rounded: _turquesa,
  Icons.shield_rounded: _azul,
  Icons.verified_user_rounded: _verde,
  Icons.lock_rounded: _azul,
  Icons.lock_open_rounded: _azul,
  Icons.logout_rounded: _naranja,
  Icons.palette_rounded: _magenta,
  Icons.contrast_rounded: _violeta,
  Icons.text_fields_rounded: _cian,
  Icons.memory_rounded: _ia,
  Icons.auto_awesome_rounded: _ia,
  Icons.cloud_upload_rounded: _cian,
  Icons.cloud_done_rounded: _cian,
  Icons.cloud_rounded: _cian,
  Icons.restore_rounded: _cian,
  Icons.history_rounded: _cian,
  Icons.link_rounded: _enlace,
  Icons.notifications_rounded: _oro,
  Icons.notifications_none_rounded: _oro,
  Icons.notifications_off_rounded: _oro,
  Icons.language_rounded: _globo,
  Icons.translate_rounded: _globo,
  Icons.place_rounded: _globo,
  Icons.accessibility_new_rounded: _cian,
  Icons.info_rounded: _cian,
  Icons.info_outline_rounded: _cian,
  Icons.system_update_rounded: _verde,
  Icons.security_update_good_rounded: _verde,
  Icons.phone_iphone_rounded: _azul,
  Icons.bug_report_rounded: _naranja,
  // Perfil y evolución
  Icons.monitor_weight_rounded: _cian,
  Icons.straighten_rounded: _cian,
  Icons.accessibility_rounded: _cian,
  Icons.show_chart_rounded: _verde,
  Icons.timeline_rounded: _verde,
  Icons.bar_chart_rounded: _verde,
  Icons.speed_rounded: _turquesa,
  Icons.fitness_center_rounded: _naranja,
  Icons.sports_mma_rounded: _naranja,
  Icons.local_fire_department_rounded: _naranja,
  Icons.water_drop_rounded: _cian,
  Icons.favorite_rounded: _rojo,
  Icons.monitor_heart_rounded: _rojo,
  // Informes clínicos
  Icons.description_rounded: _violeta,
  Icons.summarize_rounded: _violeta,
  Icons.science_rounded: _violeta,
  Icons.biotech_rounded: _violeta,
  Icons.bloodtype_rounded: _rojo,
  Icons.health_and_safety_rounded: _verde,
  Icons.fact_check_rounded: _violeta,
  Icons.upload_file_rounded: _violeta,
  Icons.picture_as_pdf_rounded: _rojo,
  Icons.insert_drive_file_rounded: _violeta,
  Icons.folder_rounded: _violeta,
  Icons.folder_open_rounded: _violeta,
  Icons.history_edu_rounded: _violeta,
  Icons.gpp_maybe_rounded: _ambar,
  Icons.warning_amber_rounded: _ambar,
  // Suplementación
  Icons.medication_rounded: _ambar,
  Icons.medication_liquid_rounded: _ambar,
  Icons.vaccines_rounded: _ambar,
  Icons.spa_rounded: _verde,
  Icons.eco_rounded: _verde,
  Icons.bolt_rounded: _ambar,
  // Dietas y compra
  Icons.restaurant_rounded: _verde,
  Icons.restaurant_menu_rounded: _verde,
  Icons.lunch_dining_rounded: _naranja,
  Icons.local_dining_rounded: _verde,
  Icons.set_meal_rounded: _naranja,
  Icons.egg_rounded: _ambar,
  Icons.no_food_rounded: _rojo,
  Icons.room_service_rounded: _verde,
  Icons.menu_book_rounded: _magenta,
  Icons.bookmark_rounded: _magenta,
  Icons.calendar_month_rounded: _verde,
  Icons.event_available_rounded: _verde,
  Icons.event_repeat_rounded: _verde,
  Icons.schedule_rounded: _oro,
  Icons.shopping_cart_rounded: _azul,
  Icons.shopping_basket_rounded: _azul,
  Icons.local_grocery_store_rounded: _azul,
  Icons.storefront_rounded: _azul,
  Icons.swap_horiz_rounded: _turquesa,
  Icons.layers_rounded: _metal,
};

/// Tono de un icono según lo que representa (azul por defecto).
Tono tonoDe(IconData icono) =>
    _tonos[icono] ?? (const Color(0xFF2A78E4), const Color(0xFF0A2F73));

/// Icono principal en placa de color con relieve (cabeceras de panel,
/// pestañas y accesos).
class IconoColor extends StatelessWidget {
  const IconoColor(
    this.icono, {
    super.key,
    this.tam = 32,
    this.etiqueta,
    this.tono,
  });

  final IconData icono;
  final double tam;
  final String? etiqueta;
  final Tono? tono;

  @override
  Widget build(BuildContext context) {
    final (claro, oscuro) = tono ?? tonoDe(icono);
    final r = BorderRadius.circular(tam * 0.30);
    final placa = SizedBox(
      width: tam,
      height: tam,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: r,
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [claro, Color.lerp(claro, oscuro, 0.55)!, oscuro],
          ),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.85),
            width: tam >= 30 ? 1.3 : 1,
          ),
          boxShadow: [
            BoxShadow(
              color: claro.withValues(alpha: 0.55),
              blurRadius: tam * 0.28,
            ),
            BoxShadow(
              color: const Color(0x55031522),
              blurRadius: tam * 0.12,
              offset: Offset(0, tam * 0.06),
            ),
          ],
        ),
        child: Stack(
          children: [
            // Brillo superior (relieve de cristal).
            Positioned(
              left: tam * 0.08,
              right: tam * 0.08,
              top: tam * 0.05,
              height: tam * 0.42,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.vertical(
                    top: Radius.circular(tam * 0.26),
                    bottom: Radius.circular(tam * 0.5),
                  ),
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.white.withValues(alpha: 0.55),
                      Colors.white.withValues(alpha: 0),
                    ],
                  ),
                ),
              ),
            ),
            Center(
              child: Icon(
                icono,
                size: tam * 0.58,
                color: Colors.white,
                shadows: [
                  Shadow(
                    color: oscuro.withValues(alpha: 0.9),
                    blurRadius: tam * 0.08,
                    offset: Offset(0, tam * 0.03),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    return etiqueta == null
        ? ExcludeSemantics(child: placa)
        : Semantics(label: etiqueta, image: true, child: placa);
  }
}

/// Icono en línea (filas y fichas) con degradado de su color.
class IconoTono extends StatelessWidget {
  const IconoTono(this.icono, {super.key, this.tam = 22});

  final IconData icono;
  final double tam;

  @override
  Widget build(BuildContext context) {
    final (claro, oscuro) = tonoDe(icono);
    return ExcludeSemantics(
      child: ShaderMask(
        blendMode: BlendMode.srcIn,
        shaderCallback: (b) => LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color.lerp(claro, oscuro, 0.25)!, oscuro],
        ).createShader(b),
        child: Icon(icono, size: tam, color: Colors.white),
      ),
    );
  }
}
