import 'dart:io';
import 'package:ffmpeg_kit_flutter_new/ffmpeg_kit.dart';
import 'package:ffmpeg_kit_flutter_new/return_code.dart';
import 'package:path_provider/path_provider.dart';
import '../models/platform_preset.dart';

/// كل عمليات معالجة الفيديو (قص / تحويل نسبة / نص / دمج) تمر من هنا
/// وهي مجرد واجهة فوق FFmpeg.
class FfmpegService {
  static Future<String> _newOutputPath(String suffix) async {
    final dir = await getTemporaryDirectory();
    final ts = DateTime.now().millisecondsSinceEpoch;
    return '${dir.path}/footedit_${ts}_$suffix.mp4';
  }

  /// قص جزء من الفيديو من ثانية البداية لثانية النهاية
  static Future<String?> trim({
    required String inputPath,
    required double startSeconds,
    required double endSeconds,
  }) async {
    final output = await _newOutputPath('trim');
    final duration = endSeconds - startSeconds;
    final cmd =
        '-y -i "$inputPath" -ss $startSeconds -t $duration -c:v libx264 -c:a aac "$output"';
    final session = await FFmpegKit.execute(cmd);
    final rc = await session.getReturnCode();
    return ReturnCode.isSuccess(rc) ? output : null;
  }

  /// تحويل الفيديو لمقاس منصة معينة (عمودي للشورتس / أفقي لليوتيوب الطويل)
  /// مع الحفاظ على المحتوى في المنتصف (crop) بدون تشويه.
  static Future<String?> fitToPlatform({
    required String inputPath,
    required PlatformPreset preset,
  }) async {
    final output = await _newOutputPath('fit_${preset.id}');
    final w = preset.width;
    final h = preset.height;
    final cmd = '-y -i "$inputPath" '
        '-vf "scale=$w:$h:force_original_aspect_ratio=increase,crop=$w:$h,fps=${preset.fps}" '
        '-c:v libx264 -preset veryfast -crf 20 -c:a aac "$output"';
    final session = await FFmpegKit.execute(cmd);
    final rc = await session.getReturnCode();
    return ReturnCode.isSuccess(rc) ? output : null;
  }

  /// إضافة نص فوق الفيديو (عنوان، نتيجة، تعليق)
  static Future<String?> addTextOverlay({
    required String inputPath,
    required String text,
    String fontColor = 'white',
    int fontSize = 56,
    String position = 'bottom', // top | center | bottom
  }) async {
    final output = await _newOutputPath('text');
    final safeText = text.replaceAll("'", r"\'").replaceAll(':', r'\:');
    String yExpr;
    switch (position) {
      case 'top':
        yExpr = '80';
        break;
      case 'center':
        yExpr = '(h-text_h)/2';
        break;
      default:
        yExpr = 'h-th-120';
    }
    final cmd = '-y -i "$inputPath" -vf '
        '"drawtext=text=\'$safeText\':fontcolor=$fontColor:fontsize=$fontSize:'
        'borderw=3:bordercolor=black:x=(w-text_w)/2:y=$yExpr" '
        '-c:a copy "$output"';
    final session = await FFmpegKit.execute(cmd);
    final rc = await session.getReturnCode();
    return ReturnCode.isSuccess(rc) ? output : null;
  }

  /// دمج فيديو مقدمة (intro) أو خاتمة (outro) قصيرة مع الفيديو الأساسي
  static Future<String?> concatVideos(List<String> inputPaths) async {
    final dir = await getTemporaryDirectory();
    final listFile = File('${dir.path}/concat_list.txt');
    final buffer = StringBuffer();
    for (final p in inputPaths) {
      buffer.writeln("file '$p'");
    }
    await listFile.writeAsString(buffer.toString());

    final output = await _newOutputPath('concat');
    final cmd =
        '-y -f concat -safe 0 -i "${listFile.path}" -c:v libx264 -c:a aac "$output"';
    final session = await FFmpegKit.execute(cmd);
    final rc = await session.getReturnCode();
    return ReturnCode.isSuccess(rc) ? output : null;
  }

  /// دمج صورة PNG شفافة (قالب تصميم: إطار / شريط سفلي / بانر هدف) فوق الفيديو
  static Future<String?> overlayImage({
    required String inputPath,
    required String overlayImagePath,
  }) async {
    final output = await _newOutputPath('overlay');
    final cmd = '-y -i "$inputPath" -i "$overlayImagePath" '
        '-filter_complex "[0:v][1:v] overlay=0:0" '
        '-c:a copy "$output"';
    final session = await FFmpegKit.execute(cmd);
    final rc = await session.getReturnCode();
    return ReturnCode.isSuccess(rc) ? output : null;
  }

  /// استخراج الصوت من الفيديو كملف wav (مطلوب لإرساله لخدمة التفريغ الصوتي)
  static Future<String?> extractAudio({required String inputPath}) async {
    final dir = await getTemporaryDirectory();
    final ts = DateTime.now().millisecondsSinceEpoch;
    final output = '${dir.path}/footedit_audio_$ts.wav';
    final cmd = '-y -i "$inputPath" -vn -acodec pcm_s16le -ar 16000 -ac 1 "$output"';
    final session = await FFmpegKit.execute(cmd);
    final rc = await session.getReturnCode();
    return ReturnCode.isSuccess(rc) ? output : null;
  }

  /// دمج ملف ترجمة SRT جاهز فوق الفيديو (بيحتاج نسخة ffmpeg فيها دعم subtitles/libass)
  static Future<String?> burnSubtitles({
    required String inputPath,
    required String srtPath,
  }) async {
    final output = await _newOutputPath('subs');
    // استبدال المسار بصيغة آمنة للفلتر
    final escapedPath = srtPath.replaceAll(r'\', r'\\').replaceAll(':', r'\:');
    final cmd = '-y -i "$inputPath" -vf "subtitles=\'$escapedPath\':force_style='
        "'FontSize=20,PrimaryColour=&HFFFFFF&,OutlineColour=&H000000&,BorderStyle=3'"
        '" -c:a copy "$output"';
    final session = await FFmpegKit.execute(cmd);
    final rc = await session.getReturnCode();
    return ReturnCode.isSuccess(rc) ? output : null;
  }

  /// تصدير نهائي بجودة عالية
  static Future<String?> exportFinal({
    required String inputPath,
    required String fileName,
  }) async {
    final docsDir = await getApplicationDocumentsDirectory();
    final output = '${docsDir.path}/$fileName.mp4';
    final cmd =
        '-y -i "$inputPath" -c:v libx264 -preset slow -crf 18 -c:a aac -b:a 192k "$output"';
    final session = await FFmpegKit.execute(cmd);
    final rc = await session.getReturnCode();
    return ReturnCode.isSuccess(rc) ? output : null;
  }
}
