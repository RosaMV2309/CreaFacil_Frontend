import 'package:flutter/material.dart';

import '../../../../core/design_system/cf_components.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/cf_logo.dart';
import '../../domain/catalogo.dart';

/// Tarjeta de un servicio del catálogo [RF-03][RN-01]: portada, nombre y,
/// si existe, «Desde $ X (referencial)».
///
/// Toda la tarjeta es pulsable y el lector de pantalla la anuncia como un
/// botón con el nombre y el precio.
class TarjetaServicio extends StatelessWidget {
  const TarjetaServicio({required this.servicio, this.onTap, super.key});

  final ServicioCatalogo servicio;
  final VoidCallback? onTap;

  static ValueKey<String> clave(String id) => ValueKey('servicio-$id');

  @override
  Widget build(BuildContext context) {
    final tokens = CfTokens.of(context);
    final textos = Theme.of(context).textTheme;
    final precio = servicio.textoPrecio;

    return CfCard(
      key: clave(servicio.id),
      padding: EdgeInsets.zero,
      onTap: onTap,
      semanticLabel: servicio.descripcionAccesible,
      child: ExcludeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AspectRatio(
              aspectRatio: 4 / 3,
              child: PortadaServicio(url: servicio.portadaUrl),
            ),
            Padding(
              padding: EdgeInsets.all(tokens.espacioMd),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    servicio.nombre,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: textos.titleSmall,
                  ),
                  if (precio != null) ...[
                    SizedBox(height: tokens.espacioXs),
                    Text(
                      precio,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: textos.bodyMedium?.copyWith(
                        color: AppColors.complementario,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Portada del servicio con su estado de carga y un marcador con la
/// ilustración del logotipo si no hay foto o no se puede cargar.
class PortadaServicio extends StatelessWidget {
  const PortadaServicio({this.url, super.key});

  final String? url;

  static const claveMarcador = ValueKey('portada-marcador');
  static const claveCargando = ValueKey('portada-cargando');

  @override
  Widget build(BuildContext context) {
    if (url == null) {
      return const _MarcadorPortada(key: claveMarcador);
    }
    return Image.network(
      url!,
      fit: BoxFit.cover,
      // Si el navegador no permite leer la imagen por CORS, se usa un <img>.
      webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
      loadingBuilder: (context, hijo, progreso) => progreso == null
          ? hijo
          : const Stack(
              fit: StackFit.expand,
              children: [
                _MarcadorPortada(),
                Center(child: CfSpinner(key: claveCargando, size: 24)),
              ],
            ),
      errorBuilder: (context, error, pila) =>
          const _MarcadorPortada(key: claveMarcador, rota: true),
    );
  }
}

class _MarcadorPortada extends StatelessWidget {
  const _MarcadorPortada({this.rota = false, super.key});

  /// La foto existía pero no se pudo cargar.
  final bool rota;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: AppColors.secundario.withValues(alpha: 0.45),
      child: Center(
        child: rota
            ? Icon(
                Icons.broken_image_outlined,
                size: 40,
                color: AppColors.texto.withValues(alpha: 0.6),
              )
            : const Opacity(
                opacity: 0.85,
                child: CfLogo(variant: CfLogoVariant.icono, size: 64),
              ),
      ),
    );
  }
}
