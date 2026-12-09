import 'dart:io';
import 'dart:typed_data';

import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdfx/pdfx.dart';

/// OCR lokal (ML Kit Latin). PDF dirender halaman demi halaman menjadi gambar.
class TextRecognitionService {
  final TextRecognizer _recognizer = TextRecognizer(script: TextRecognitionScript.latin);

  Future<String> recognizeImage(String imagePath) async {
    final input = InputImage.fromFilePath(imagePath);
    final result = await _recognizer.processImage(input);
    return result.text;
  }

  Future<String> recognizePdf(Uint8List pdfBytes, {int maxPages = 10}) async {
    final document = await PdfDocument.openData(pdfBytes);
    final directory = await getTemporaryDirectory();
    final output = StringBuffer();
    try {
      final pageCount = document.pagesCount < maxPages ? document.pagesCount : maxPages;
      for (var pageNumber = 1; pageNumber <= pageCount; pageNumber++) {
        final page = await document.getPage(pageNumber);
        try {
          final rendered = await page.render(
            width: page.width * 2,
            height: page.height * 2,
            format: PdfPageImageFormat.png,
                      );
                      if (rendered == null) continue;
                      final imageFile = File('${directory.path}/kk_page_$pageNumber.png');
          await imageFile.writeAsBytes(rendered.bytes, flush: true);
          output.writeln(await recognizeImage(imageFile.path));
          await imageFile.delete();
        } finally {
          await page.close();
        }
      }
      return output.toString();
    } finally {
      await document.close();
    }
  }

  Future<void> dispose() => _recognizer.close();
}
