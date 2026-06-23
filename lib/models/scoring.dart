import 'dart:math' as math;

class FieldScoringInput {
  const FieldScoringInput({
    required this.scoreTransaccional,
    required this.ingresoPromedioCuenta,
    required this.negocioVerificado,
    required this.antiguedadNegocio,
    required this.tenenciaLocal,
    required this.ventasDiariasRango,
    required this.ratioGastos,
    required this.consistenciaCuenta,
    required this.tieneDeudaInformal,
    required this.participaPandero,
    required this.stockVisible,
    required this.activosHogar,
    required this.caracterResultado,
    required this.montoPropuesto,
    required this.plazoMeses,
  });

  final int scoreTransaccional;
  final double ingresoPromedioCuenta;
  final bool negocioVerificado;
  final String antiguedadNegocio;
  final String tenenciaLocal;
  final String ventasDiariasRango;
  final String ratioGastos;
  final bool consistenciaCuenta;
  final String tieneDeudaInformal;
  final String participaPandero;
  final String stockVisible;
  final String activosHogar;
  final String caracterResultado;
  final double montoPropuesto;
  final int plazoMeses;
}

class FieldScoringResult {
  const FieldScoringResult({
    required this.descalificado,
    required this.motivo,
    required this.ptsF1,
    required this.ptsF2,
    required this.ptsF3,
    required this.ptsF4,
    required this.scoreCampo,
    required this.scoreFinal,
    required this.segmento,
    required this.montoMaximo,
    required this.plazoMaxMeses,
    required this.cuotaEstimada,
    required this.recomendacion,
  });

  final bool descalificado;
  final String motivo;
  final int ptsF1;
  final int ptsF2;
  final int ptsF3;
  final int ptsF4;
  final int scoreCampo;
  final int scoreFinal;
  final String segmento;
  final double montoMaximo;
  final int plazoMaxMeses;
  final double cuotaEstimada;
  final String recomendacion;
}

FieldScoringResult calculateFieldScoring(FieldScoringInput input) {
  if (!input.negocioVerificado) {
    return _disqualified(input, 'Negocio no verificado');
  }
  if (input.caracterResultado == 'veto') {
    return _disqualified(input, 'Veto por caracter del cliente');
  }

  final ptsAntiguedad = switch (input.antiguedadNegocio) {
    'mas_3_anios' => 40,
    '1_a_3_anios' => 20,
    _ => 0,
  };
  final ptsTenencia = switch (input.tenenciaLocal) {
    'propio' => 20,
    'alquilado_con_contrato' => 10,
    _ => 0,
  };
  final ptsVentas = switch (input.ventasDiariasRango) {
    'mas_300' => 45,
    '151_a_300' => 30,
    '50_a_150' => 15,
    _ => 0,
  };
  final ptsGastos = switch (input.ratioGastos) {
    'menos_50pct' => 15,
    '50_a_80pct' => 5,
    _ => 0,
  };
  final ptsDeuda = switch (input.tieneDeudaInformal) {
    'no' => 20,
    'si_menor' => -20,
    'si_significativa' => -50,
    _ => 0,
  };
  final ptsPandero = switch (input.participaPandero) {
    'no' => 20,
    'si_menor_cuota' => 0,
    'si_mayor_cuota' => -20,
    _ => 0,
  };
  final ptsStock = switch (input.stockVisible) {
    'abundante' => 20,
    'moderado' => 10,
    _ => 0,
  };
  final ptsActivos = input.activosHogar == 'al_menos_uno' ? 20 : 0;

  final ptsF1 = ptsAntiguedad + ptsTenencia;
  final ptsF2 = ptsVentas + ptsGastos + (input.consistenciaCuenta ? 0 : -10);
  final ptsF3 = ptsDeuda + ptsPandero;
  final ptsF4 = ptsStock + ptsActivos;
  final scoreCampo = ptsF1 + ptsF2 + ptsF3 + ptsF4;
  final scoreFinal = (input.scoreTransaccional + scoreCampo).clamp(0, 1000).toInt();

  final segment = _segment(scoreFinal);
  final montoMaximo = _maxAmount(segment, input.ingresoPromedioCuenta);
  final plazoMax = _maxMonths(segment);
  final safePlazo = input.plazoMeses.clamp(1, plazoMax == 0 ? 1 : plazoMax).toInt();
  final approvedAmount = input.montoPropuesto.clamp(0, montoMaximo);
  final cuota = estimateCreditPayment(approvedAmount.toDouble(), safePlazo, 60);

  return FieldScoringResult(
    descalificado: segment == 'NO_APLICA',
    motivo: segment == 'NO_APLICA' ? 'Score final insuficiente' : '',
    ptsF1: ptsF1,
    ptsF2: ptsF2,
    ptsF3: ptsF3,
    ptsF4: ptsF4,
    scoreCampo: scoreCampo,
    scoreFinal: scoreFinal,
    segmento: segment,
    montoMaximo: montoMaximo,
    plazoMaxMeses: plazoMax,
    cuotaEstimada: cuota,
    recomendacion: _recommendation(segment, input.montoPropuesto, montoMaximo),
  );
}

FieldScoringResult _disqualified(FieldScoringInput input, String reason) {
  return FieldScoringResult(
    descalificado: true,
    motivo: reason,
    ptsF1: 0,
    ptsF2: 0,
    ptsF3: 0,
    ptsF4: 0,
    scoreCampo: 0,
    scoreFinal: input.scoreTransaccional,
    segmento: 'DESCALIFICADO',
    montoMaximo: 0,
    plazoMaxMeses: 0,
    cuotaEstimada: 0,
    recomendacion: 'rechazar',
  );
}

String _segment(int scoreFinal) {
  if (scoreFinal >= 750) return 'PREMIER';
  if (scoreFinal >= 550) return 'ESTANDAR';
  if (scoreFinal >= 350) return 'BASICO';
  return 'NO_APLICA';
}

int _maxMonths(String segment) {
  if (segment == 'PREMIER') return 12;
  if (segment == 'ESTANDAR') return 6;
  if (segment == 'BASICO') return 3;
  return 0;
}

double _maxAmount(String segment, double income) {
  final segmentLimit = switch (segment) {
    'PREMIER' => 5000.0,
    'ESTANDAR' => 2500.0,
    'BASICO' => 1000.0,
    _ => 0.0,
  };
  if (segmentLimit == 0) return 0;
  final incomeLimit = income <= 0 ? segmentLimit : income * 2;
  final months = _maxMonths(segment);
  final factor = _paymentFactor(60, months);
  final quotaLimit = income <= 0 || factor <= 0 ? segmentLimit : (income * .30) / factor;
  return [segmentLimit, incomeLimit, quotaLimit].reduce((a, b) => a < b ? a : b).clamp(0, segmentLimit).toDouble();
}

String _recommendation(String segment, double proposed, double maxAmount) {
  if (segment == 'DESCALIFICADO' || segment == 'NO_APLICA') return 'rechazar';
  if (proposed <= maxAmount) return 'aprobar';
  if (maxAmount > 0) return 'aprobar_monto_reducido';
  return 'elevar_comite';
}

double estimateCreditPayment(double amount, int months, double teaPercent) {
  if (amount <= 0 || months <= 0) return 0;
  final factor = _paymentFactor(teaPercent, months);
  return amount * factor;
}

double _paymentFactor(double teaPercent, int months) {
  if (months <= 0) return 0;
  final tem = math.pow(1 + (teaPercent / 100), 1 / 12).toDouble() - 1;
  if (tem <= 0) return 1 / months;
  final factor = math.pow(1 + tem, months).toDouble();
  return tem * factor / (factor - 1);
}
