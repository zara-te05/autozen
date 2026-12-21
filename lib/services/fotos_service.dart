import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

/// Toma o elige fotos, las comprime y las copia a la carpeta de documentos de la app,
/// para que no se pierdan cuando el sistema limpie los archivos temporales.
///
/// Todas las fotos se guardan ligeras sin importar de dónde vengan:
/// - Android/iOS: image_picker ya las reduce al tomarlas o elegirlas.
/// - Windows: el selector de archivos entrega el original (3–8 MB de un celular o cámara),
///   así que aquí se reducen a [ladoMaximo] px y se guardan como JPG con calidad [calidad].
class FotosService {
  FotosService._();

  static final ImagePicker _picker = ImagePicker();

  /// Lado mayor de la foto guardada. 1600 px se ve nítido en pantalla y al ampliar daños.
  static const int ladoMaximo = 1600;
  static const int calidad = 75;

  /// Por debajo de este tamaño la foto ya está ligera y se guarda tal cual (evita recomprimir).
  static const int _bytesSinComprimir = 700 * 1024;

  /// image_picker abre la cámara en Android e iOS. En Windows la cámara no está soportada
  /// de fábrica, así que ahí solo se ofrece elegir un archivo.
  static bool get camaraDisponible => Platform.isAndroid || Platform.isIOS;

  /// Devuelve la ruta de la foto guardada, o null si el usuario canceló.
  static Future<String?> obtenerFoto({required bool desdeCamara}) async {
    final XFile? foto = await _picker.pickImage(
      source: desdeCamara ? ImageSource.camera : ImageSource.gallery,
      imageQuality: calidad,
      maxWidth: ladoMaximo.toDouble(),
      maxHeight: ladoMaximo.toDouble(),
    );
    if (foto == null) return null;

    final documentos = await getApplicationDocumentsDirectory();
    final carpeta = Directory('${documentos.path}${Platform.pathSeparator}autozen_fotos');
    if (!await carpeta.exists()) await carpeta.create(recursive: true);
    final base = '${carpeta.path}${Platform.pathSeparator}foto_${DateTime.now().millisecondsSinceEpoch}';

    final original = await foto.readAsBytes();
    if (original.length > _bytesSinComprimir) {
      // En otro hilo: decodificar una foto grande tarda y no debe trabar la pantalla
      final comprimida = await Isolate.run(() => _comprimir(original));
      if (comprimida != null) {
        final destino = '$base.jpg';
        await File(destino).writeAsBytes(comprimida, flush: true);
        return destino;
      }
    }

    // Ya venía ligera, o es un formato que no se pudo leer (p. ej. HEIC): se guarda como llegó
    final punto = foto.name.lastIndexOf('.');
    final extension = punto >= 0 ? foto.name.substring(punto) : '.jpg';
    final destino = '$base$extension';
    await File(destino).writeAsBytes(original, flush: true);
    return destino;
  }

  /// Endereza según la orientación de la cámara (EXIF), reduce al [ladoMaximo] y codifica como JPG.
  /// Devuelve null si no se pudo leer la imagen o si el resultado no es más ligero que el original.
  static Uint8List? _comprimir(Uint8List bytes) {
    try {
      final decodificada = img.decodeImage(bytes);
      if (decodificada == null) return null;

      var imagen = img.bakeOrientation(decodificada);
      if (imagen.width > ladoMaximo || imagen.height > ladoMaximo) {
        imagen = imagen.width >= imagen.height
            ? img.copyResize(imagen, width: ladoMaximo, interpolation: img.Interpolation.average)
            : img.copyResize(imagen, height: ladoMaximo, interpolation: img.Interpolation.average);
      }

      final jpg = img.encodeJpg(imagen, quality: calidad);
      return jpg.length < bytes.length ? jpg : null;
    } catch (_) {
      return null;
    }
  }

  /// Borra el archivo de una foto descartada. Ignora errores (el archivo pudo no existir).
  static Future<void> borrar(String ruta) async {
    try {
      final archivo = File(ruta);
      if (await archivo.exists()) await archivo.delete();
    } catch (_) {}
  }
}
