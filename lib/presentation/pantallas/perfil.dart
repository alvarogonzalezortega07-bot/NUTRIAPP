import 'package:material_ui/material_ui.dart';

import '../../domain/motor/calculadora.dart';
import '../../domain/motor/modelos.dart';
import '../tema/carpetas.dart';
import 'carpeta_pendiente.dart';

/// Fase 1: datos corporales básicos con cálculo visible de IMC, TMB y GET
/// mediante el motor autónomo. La persistencia llega en el siguiente paso.
class PantallaPerfil extends StatefulWidget {
  const PantallaPerfil({super.key});

  @override
  State<PantallaPerfil> createState() => _PantallaPerfilState();
}

class _PantallaPerfilState extends State<PantallaPerfil> {
  static const _calc = CalculadoraNutricional();

  final _peso = TextEditingController();
  final _altura = TextEditingController();
  final _edad = TextEditingController();
  final _mlg = TextEditingController();
  Sexo? _sexo;
  NivelActividad _actividad = NivelActividad.moderado;

  @override
  void dispose() {
    _peso.dispose();
    _altura.dispose();
    _edad.dispose();
    _mlg.dispose();
    super.dispose();
  }

  double? _num(TextEditingController c) =>
      double.tryParse(c.text.trim().replaceAll(',', '.'));

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        const CabeceraCarpeta(
          carpeta: Carpeta.perfil,
          subtitulo: 'Datos básicos y cálculo energético',
        ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _tarjeta(
                titulo: 'DATOS BÁSICOS',
                hijos: [
                  Row(children: [
                    Expanded(
                        child: _campo(_edad, 'Edad', 'años',
                            const Key('campo_edad'))),
                    const SizedBox(width: 10),
                    Expanded(
                      child: DropdownButtonFormField<Sexo>(
                        key: const Key('campo_sexo'),
                        initialValue: _sexo,
                        decoration: const InputDecoration(labelText: 'Sexo'),
                        items: const [
                          DropdownMenuItem(
                              value: Sexo.hombre, child: Text('Hombre')),
                          DropdownMenuItem(
                              value: Sexo.mujer, child: Text('Mujer')),
                        ],
                        onChanged: (v) => setState(() => _sexo = v),
                      ),
                    ),
                  ]),
                  const SizedBox(height: 10),
                  Row(children: [
                    Expanded(
                        child: _campo(_altura, 'Altura', 'cm',
                            const Key('campo_altura'))),
                    const SizedBox(width: 10),
                    Expanded(
                        child: _campo(
                            _peso, 'Peso', 'kg', const Key('campo_peso'))),
                  ]),
                  const SizedBox(height: 10),
                  _campo(_mlg, 'Masa libre de grasa (opcional)', 'kg',
                      const Key('campo_mlg')),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<NivelActividad>(
                    key: const Key('campo_actividad'),
                    initialValue: _actividad,
                    isExpanded: true,
                    decoration:
                        const InputDecoration(labelText: 'Actividad física'),
                    items: [
                      for (final a in NivelActividad.values)
                        DropdownMenuItem(value: a, child: Text(a.etiqueta)),
                    ],
                    onChanged: (v) {
                      if (v != null) setState(() => _actividad = v);
                    },
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _resultados(),
            ],
          ),
        ),
      ],
    );
  }

  Widget _campo(
      TextEditingController c, String etiqueta, String unidad, Key clave) {
    return TextField(
      key: clave,
      controller: c,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: InputDecoration(labelText: etiqueta, suffixText: unidad),
      onChanged: (_) => setState(() {}),
    );
  }

  Widget _tarjeta({required String titulo, required List<Widget> hijos}) {
    return Card(
      color: Colors.white,
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(titulo,
                style: const TextStyle(
                    fontSize: 11.5,
                    letterSpacing: 1.4,
                    fontWeight: FontWeight.w700,
                    color: ColoresApp.textoSecundario)),
            const SizedBox(height: 10),
            ...hijos,
          ],
        ),
      ),
    );
  }

  Widget _resultados() {
    final peso = _num(_peso);
    final altura = _num(_altura);
    final edad = int.tryParse(_edad.text.trim());
    final sexo = _sexo;
    if (peso == null || altura == null || edad == null || sexo == null) {
      return _tarjeta(titulo: 'RESULTADOS', hijos: const [
        Text('Introduce edad, sexo, altura y peso para calcular.',
            key: Key('aviso_faltan_datos')),
      ]);
    }
    final datos = DatosCorporales(
      pesoKg: peso,
      alturaCm: altura,
      edad: edad,
      sexo: sexo,
      masaLibreGrasaKg: _mlg.text.trim().isEmpty ? null : _num(_mlg),
    );
    final tmb = _calc.calcularTmb(datos);
    final valor = tmb.valor;
    if (!tmb.esValido || valor == null) {
      return _tarjeta(titulo: 'RESULTADOS', hijos: [
        for (final e in tmb.errores)
          Text('• ${e.mensaje}',
              style: const TextStyle(color: Color(0xFF9E1F4B))),
      ]);
    }
    final imc = _calc.imc(peso, altura);
    final gastoTotal = _calc.gastoEnergeticoTotal(valor.kcal, _actividad);
    return _tarjeta(titulo: 'RESULTADOS', hijos: [
      _fila('IMC', '${imc.toStringAsFixed(1)} · ${_calc.categoriaImc(imc).etiqueta}',
          const Key('resultado_imc')),
      _fila('Metabolismo basal', '${valor.kcal.round()} kcal',
          const Key('resultado_tmb')),
      _fila('Gasto energético total', '${gastoTotal.round()} kcal',
          const Key('resultado_get')),
      const SizedBox(height: 8),
      Text('Método: ${valor.metodo.nombre}',
          style: const TextStyle(fontWeight: FontWeight.w600)),
      for (final s in valor.supuestos)
        Text('• $s',
            style: const TextStyle(
                fontSize: 12, color: ColoresApp.textoSecundario)),
    ]);
  }

  Widget _fila(String etiqueta, String valor, Key clave) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(child: Text(etiqueta)),
          Text(valor,
              key: clave,
              style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: Carpeta.perfil.colorOscuro)),
        ],
      ),
    );
  }
}
