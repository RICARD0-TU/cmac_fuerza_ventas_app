import 'package:supabase_flutter/supabase_flutter.dart';

class SalesRepository {
  const SalesRepository(this.db);

  final SupabaseClient db;

  Future<Map<String, dynamic>> saveFieldSheetAndSendToCommittee({
    required Map<String, dynamic> asesor,
    required Map<String, dynamic> cliente,
    required Map<String, dynamic> data,
  }) async {
    final ficha = await db.from('fichas_campo').insert({
      'cartera_id': cliente['id'],
      'preaprobado_id': cliente['preaprobado_id'],
      'asesor_id': asesor['id'],
      'cliente_id': cliente['cliente_id'],
      'negocio_verificado': data['negocio_verificado'],
      'antiguedad_negocio': data['antiguedad_negocio'],
      'tenencia_local': data['tenencia_local'],
      'ventas_diarias_rango': data['ventas_diarias_rango'],
      'ratio_gastos': data['ratio_gastos'],
      'consistencia_cuenta': data['consistencia_cuenta'],
      'tiene_deuda_informal': data['tiene_deuda_informal'],
      'participa_pandero': data['participa_pandero'],
      'stock_visible': data['stock_visible'],
      'activos_hogar': data['activos_hogar'],
      'caracter_resultado': data['caracter_resultado'],
      'pts_f1': data['pts_f1'],
      'pts_f2': data['pts_f2'],
      'pts_f3': data['pts_f3'],
      'pts_f4': data['pts_f4'],
      'score_campo': data['score_campo'],
      'score_final': data['score_final'],
      'segmento_resultante': data['segmento_resultante'],
      'monto_maximo': data['monto_maximo'],
      'monto_propuesto': data['monto_propuesto'],
      'plazo_meses': data['plazo_meses'],
      'cuota_estimada': data['cuota_estimada'],
      'recomendacion': data['recomendacion'],
      'descalificado': data['descalificado'],
      'motivo_descalificacion': data['motivo_descalificacion'],
    }).select().single();

    if (cliente['preaprobado_id'] != null) {
      await db.from('creditos_preaprobados').update({
        'estado': data['descalificado'] == true ? 'rechazado' : 'en_comite',
      }).eq('id', cliente['preaprobado_id']);
    }

    final solicitud = await db
        .from('solicitudes_credito')
        .select('id')
        .eq('cliente_id', cliente['cliente_id'])
        .order('created_at', ascending: false)
        .limit(1)
        .maybeSingle();

    if (solicitud != null) {
      await db.from('solicitudes_credito').update({
        'asesor_id': asesor['id'],
        'agencia_id': cliente['agencia_id'] ?? asesor['agencia_id'],
        'ficha_campo_id': ficha['id'],
        'estado': data['descalificado'] == true ? 'rechazado' : 'recibido_comite',
        'monto_solicitado': data['monto_propuesto'],
        'plazo_meses': data['plazo_meses'],
        'cuota_estimada': data['cuota_estimada'],
      }).eq('id', solicitud['id']);
    } else if ((data['monto_propuesto'] ?? 0) > 0 && (data['plazo_meses'] ?? 0) > 0) {
      await db.from('solicitudes_credito').insert({
        'cliente_id': cliente['cliente_id'],
        'asesor_id': asesor['id'],
        'agencia_id': cliente['agencia_id'] ?? asesor['agencia_id'],
        'ficha_campo_id': ficha['id'],
        'canal': 'asesor',
        'tipo_negocio': cliente['tipo_negocio'],
        'nombre_negocio': cliente['nombre_negocio'],
        'monto_solicitado': data['monto_propuesto'],
        'plazo_meses': data['plazo_meses'],
        'destino_credito': 'Originacion en campo',
        'cuota_estimada': data['cuota_estimada'],
        'estado': data['descalificado'] == true ? 'rechazado' : 'recibido_comite',
      });
    }

    return Map<String, dynamic>.from(ficha);
  }

  Future<Map<String, dynamic>> consultBuro({
    required Map<String, dynamic> asesor,
    required Map<String, dynamic> cliente,
  }) async {
    final document = '${cliente['numero_documento'] ?? ''}';
    final blacklist = await db
        .from('lista_negra_crediticia')
        .select()
        .eq('numero_documento', document)
        .eq('activo', true)
        .maybeSingle();

    final isBlocked = blacklist != null;
    final result = await db.from('consultas_buro').insert({
      'asesor_id': asesor['id'],
      'cliente_id': cliente['cliente_id'],
      'dni_consultado': document,
      'calificacion_sbs': cliente['calificacion_sbs'] ?? 'Normal',
      'entidades_con_deuda': 0,
      'deuda_total_pen': 0,
      'mayor_deuda': 0,
      'dias_mayor_mora': 0,
      'en_lista_negra': isBlocked,
      'motivo_bloqueo': isBlocked ? blacklist['motivo'] : null,
      'resultado_json': {
        'fuente': 'Supabase',
        'lista_negra': isBlocked,
        'calificacion_sbs': cliente['calificacion_sbs'] ?? 'Normal',
      },
    }).select().single();

    return Map<String, dynamic>.from(result);
  }
}
