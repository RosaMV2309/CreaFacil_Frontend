import 'dart:typed_data';

import 'package:creafacil_app/core/network/red.dart';
import 'package:creafacil_app/features/solicitudes/data/selector_imagenes.dart';
import 'package:creafacil_app/features/solicitudes/domain/solicitud.dart';
import 'package:creafacil_app/features/solicitudes/presentation/solicitudes_providers.dart';
import 'package:creafacil_app/features/solicitudes/presentation/widgets/campos_solicitud.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'mis_cotizaciones_falso.dart';
import 'sesion_falsa.dart';

/// Imagen de prueba de [tamano] bytes.
ImagenReferencia imagenPrueba(String nombre, {int tamano = 1024}) =>
    ImagenReferencia(nombre: nombre, bytes: Uint8List(tamano));

/// Solicitud de prueba con la vista de cliente.
Solicitud solicitudPrueba({
  String id = 'sol-1',
  EstadoCotizacion estado = EstadoCotizacion.pendiente,
  String servicio = 'Piñata de números',
  CotizacionCliente? cotizacion,
  List<ImagenSolicitud> imagenes = const [],
  ResumenPedido? pedido,
  DateTime? fechaDeseada,
}) => Solicitud(
  id: id,
  servicioId: 'srv-pinata-numeros',
  servicioNombre: servicio,
  descripcion: 'Piñata del número 5 en tonos rosados',
  fechaDeseada: fechaDeseada ?? DateTime(2026, 12, 20),
  estado: estado,
  totalImagenes: imagenes.length,
  creadaEn: DateTime(2026, 12, 8, 12),
  cotizacion: cotizacion,
  origenCotizacion: cotizacion == null ? null : OrigenCotizacion.calculada,
  imagenes: imagenes,
  pedido: pedido,
);

/// Repositorio de solicitudes en memoria (imita paginación y 404).
class RepositorioSolicitudesFalso implements SolicitudesRepository {
  RepositorioSolicitudesFalso([List<Solicitud>? iniciales])
    : solicitudes = [...?iniciales];

  final List<Solicitud> solicitudes;
  final creadas = <DatosSolicitud>[];
  final llamadas = <String>[];

  /// Si no es `null`, todas las llamadas fallan con este error.
  ApiException? error;

  /// Error solo al crear.
  ApiException? errorAlCrear;

  /// Error solo para la página indicada.
  int? paginaConError;

  @override
  Future<Solicitud> crear(DatosSolicitud datos) async {
    creadas.add(datos);
    if (errorAlCrear != null) {
      throw errorAlCrear!;
    }
    final cot = datos.cotizacion;
    return solicitudPrueba(
      id: 'sol-nueva',
      fechaDeseada: datos.fechaDeseada,
      cotizacion: cot == null
          ? null
          : cotizacionCliente(id: 'cot-nueva', valorCentavos: 1030),
    );
  }

  @override
  Future<PaginaSolicitudes> listar({
    required int pagina,
    int porPagina = 10,
  }) async {
    llamadas.add('listar:$pagina');
    if (error != null) {
      throw error!;
    }
    if (paginaConError == pagina) {
      throw errorApi(500, 'ERROR_INTERNO', 'Error interno del servidor.');
    }
    final datos = solicitudes
        .skip((pagina - 1) * porPagina)
        .take(porPagina)
        .toList();
    return PaginaSolicitudes(
      datos: datos,
      pagina: pagina,
      total: solicitudes.length,
      totalPaginas: (solicitudes.length / porPagina).ceil(),
    );
  }

  @override
  Future<Solicitud> obtener(String id) async {
    llamadas.add('obtener:$id');
    if (error != null) {
      throw error!;
    }
    return solicitudes.firstWhere(
      (s) => s.id == id,
      orElse: () =>
          throw errorApi(404, 'NO_ENCONTRADO', 'La solicitud no existe.'),
    );
  }
}

/// Selector de imágenes sin plugins: devuelve [siguientes] al elegir.
class SelectorImagenesFalso implements SelectorImagenes {
  List<ImagenReferencia> siguientes = [];
  final pedidos = <(OrigenImagen, int)>[];
  bool fallar = false;

  @override
  Future<List<ImagenReferencia>> elegir(
    OrigenImagen origen, {
    int maximo = 5,
  }) async {
    pedidos.add((origen, maximo));
    if (fallar) {
      throw StateError('sin permiso');
    }
    return siguientes;
  }
}

/// Abre el calendario de la fecha deseada, elige el [dia] del mes que se
/// muestra (el de la fecha mínima) y confirma.
Future<void> elegirFecha(WidgetTester tester, String dia) async {
  final boton = find.byKey(CampoFechaDeseada.claveBoton);
  await tester.ensureVisible(boton);
  await tester.pumpAndSettle();
  await tester.tap(boton);
  await tester.pumpAndSettle();
  await tester.tap(
    find.descendant(
      of: find.byType(DatePickerDialog),
      matching: find.text(dia),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(
    find
        .descendant(
          of: find.byType(DatePickerDialog),
          matching: find.byType(TextButton),
        )
        .last,
  );
  await tester.pumpAndSettle();
}

List<Override> solicitudesSimuladas(
  RepositorioSolicitudesFalso repositorio, [
  SelectorImagenes? selector,
]) => [
  solicitudesRepositoryProvider.overrideWithValue(repositorio),
  selectorImagenesProvider.overrideWithValue(
    selector ?? SelectorImagenesFalso(),
  ),
];
