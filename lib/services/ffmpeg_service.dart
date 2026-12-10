import 'dart:async';
import 'dart:io';
import 'package:ffmpeg_kit_flutter_new/ffmpeg_kit.dart';
import 'package:ffmpeg_kit_flutter_new/return_code.dart';
import 'package:ffmpeg_kit_flutter_new/statistics.dart';
import 'package:path_provider/path_provider.dart';
import '../models/platform_preset.dart';

/// كل عمليات معالجة الفيديو (قص / تحويل نسبة / نص / دمج) تمر من هنا
/// وهي مجرد واجهة فوق FFmpeg.
class FfmpegService {
  /// آخر لوج خطأ حصل من FFmpeg، بيتعرض للمستخدم لو حصل فشل في أي عملية
  static String? lastErrorLog;

  static Future<String> _newOutputPath(String suffix) async {
    final dir = await getTemporaryDirectory();
    final ts = DateTime.now().millisecondsSinceEpoch;
    return '${dir.path}/footedit_${ts}_$suffix.mp4';
  }

  /// تنفيذ أمر FFmpeg عادي (بدون progress) مع حفظ لوج الخطأ لو فشل
  static Future<bool> _exec(String cmd) async {
    final session = await FFmpegKit.execute(cmd);
    final rc = await session.getReturnCode();
    final ok = ReturnCode.isSuccess(rc);
    if (!ok) {
      lastErrorLog = await session.getAllLogsAsString();
    }
    return ok;
  }

  /// تنفيذ أمر FFmpeg مع تتبع نسبة التقدم (0.0 → 1.0) عن طريق مقارنة
  /// الوقت المُعالَج بالمدة الكلية للفيديو
  static Future<bool> _execWithProgress({
    required String cmd,
    double? totalDurationSeconds,
    void Function(double progress)? onProgress,
  }) async {
    final completer = Completer<bool>();
    await FFmpegKit.executeAsync(
      cmd,
      (session) async {
        final rc = await session.getReturnCode();
        final ok = ReturnCode.isSuccess(rc);
        if (!ok) {
          lastErrorLog = await session.getAllLogsAsString();
        }
        if (!completer.isCompleted) completer.complete(ok);
      },
      null,
      (Statistics stat) {
        if (totalDurationSeconds != null && totalDurationSeconds > 0 && onProgress != null) {
          final seconds = stat.getTime() / 1000.0;
          final p = (seconds / totalDurationSeconds).clamp(0.0, 1.0);
          onProgress(p);
        }
      },
    );
    return completer.future;
  }

  /// قص جزء من الفيديو من ثانية البداية لثانية النهاية
  static Future<String?> trim({
    required String inputPath,
    required double startSeconds,
    required double endSeconds,
    void Function(double progress)? onProgress,
  }) async {
    final output = await _newOutputPath('trim');
    final duration = endSeconds - startSeconds;
    final cmd =
        '-y -i "$inputPath" -ss $startSeconds -t $duration -c:v libx264 -c:a aac "$output"';
    final ok = await _execWithProgress(
      cmd: cmd,
      totalDurationSeconds: duration,
      onProgress: onProgress,
    );
    return ok ? output : null;
  }

  /// حذف جزء من منتصف الفيديو (مش بس من البداية والنهاية) ولصق الجزء اللي قبله
  /// بالجزء اللي بعده في فيديو واحد متصل
  static Future<String?> removeSegment({
    required String inputPath,
    required double cutStart,
    required double cutEnd,
    required double totalDurationSeconds,
  }) async {
    final output = await _newOutputPath('cutmid');
    final end = totalDurationSeconds;
    final cmd = '-y -i "$inputPath" -filter_complex '
        '"[0:v]trim=start=0:end=$cutStart,setpts=PTS-STARTPTS[v0];'
        '[0:a]atrim=start=0:end=$cutStart,asetpts=PTS-STARTPTS[a0];'
        '[0:v]trim=start=$cutEnd:end=$end,setpts=PTS-STARTPTS[v1];'
        '[0:a]atrim=start=$cutEnd:end=$end,asetpts=PTS-STARTPTS[a1];'
        '[v0][a0][v1][a1]concat=n=2:v=1:a=1[v][a]" '
        '-map "[v]" -map "[a]" -c:v libx264 -preset veryfast -crf 20 -c:a aac "$output"';
    final ok = await _exec(cmd);
    return ok ? output : null;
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
    final ok = await _exec(cmd);
    return ok ? output : null;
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
    final ok = await _exec(cmd);
    return ok ? output : null;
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
    final ok = await _exec(cmd);
    return ok ? output : null;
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
    final ok = await _exec(cmd);
    return ok ? output : null;
  }

  /// إضافة شعار/علامة مائية (صورة) في أحد أركان الفيديو مع التحكم في الشفافية
  static Future<String?> addWatermark({
    required String inputPath,
    required String imagePath,
    String position = 'bottomRight', // topLeft | topRight | bottomLeft | bottomRight
    double opacity = 0.75,
    int widthPx = 140,
  }) async {
    final output = await _newOutputPath('watermark');
    String xy;
    switch (position) {
      case 'topLeft':
        xy = 'x=20:y=20';
        break;
      case 'topRight':
        xy = 'x=main_w-overlay_w-20:y=20';
        break;
      case 'bottomLeft':
        xy = 'x=20:y=main_h-overlay_h-20';
        break;
      default:
        xy = 'x=main_w-overlay_w-20:y=main_h-overlay_h-20';
    }
    final cmd = '-y -i "$inputPath" -i "$imagePath" -filter_complex '
        '"[1:v]scale=$widthPx:-1,format=rgba,colorchannelmixer=aa=$opacity[wm];'
        '[0:v][wm]overlay=$xy" '
        '-c:a copy "$output"';
    final ok = await _exec(cmd);
    return ok ? output : null;
  }

  /// دمج صورة (كارت لاعب/مدرب صممه المستخدم بصورته الخاصة) فوق الفيديو
  /// في فترة زمنية محددة بس (مش طول الفيديو كله زي الواترمارك)
  static Future<String?> addTimedOverlay({
    required String inputPath,
    required String overlayImagePath,
    String position = 'bottomLeft',
    required double startSeconds,
    required double endSeconds,
  }) async {
    final output = await _newOutputPath('card');
    String xy;
    switch (position) {
      case 'topLeft':
        xy = 'x=20:y=20';
        break;
      case 'topRight':
        xy = 'x=main_w-overlay_w-20:y=20';
        break;
      case 'bottomRight':
        xy = 'x=main_w-overlay_w-20:y=main_h-overlay_h-20';
        break;
      default:
        xy = 'x=20:y=main_h-overlay_h-20';
    }
    final cmd = '-y -i "$inputPath" -i "$overlayImagePath" -filter_complex '
        '"[0:v][1:v]overlay=$xy:enable=\'between(t,$startSeconds,$endSeconds)\'" '
        '-c:a copy "$output"';
    final ok = await _exec(cmd);
    return ok ? output : null;
  }

  /// استخراج الصوت من الفيديو كملف wav (مطلوب لإرساله لخدمة التفريغ الصوتي)
  static Future<String?> extractAudio({required String inputPath}) async {
    final dir = await getTemporaryDirectory();
    final ts = DateTime.now().millisecondsSinceEpoch;
    final output = '${dir.path}/footedit_audio_$ts.wav';
    final cmd = '-y -i "$inputPath" -vn -acodec pcm_s16le -ar 16000 -ac 1 "$output"';
    final ok = await _exec(cmd);
    return ok ? output : null;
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
    final ok = await _exec(cmd);
    return ok ? output : null;
  }

  /// فلاتر لونية جاهزة (أبيض وأسود، فينتاج، دافئ، بارد، سينمائي، سيبيا، حيوي)
  static Future<String?> applyFilter({
    required String inputPath,
    required String filterType, // bw | vintage | warm | cool | cinematic | sepia | vivid
  }) async {
    final output = await _newOutputPath('filter_$filterType');
    String vf;
    switch (filterType) {
      case 'bw':
        vf = 'hue=s=0,eq=contrast=1.1';
        break;
      case 'vintage':
        vf = 'curves=preset=vintage,eq=saturation=0.8:contrast=1.05';
        break;
      case 'warm':
        vf = 'colorbalance=rs=0.15:gs=0.05:bs=-0.15:rm=0.1:bm=-0.1,eq=saturation=1.1';
        break;
      case 'cool':
        vf = 'colorbalance=rs=-0.12:bs=0.18:rm=-0.08:bm=0.12,eq=saturation=1.05';
        break;
      case 'cinematic':
        vf = 'eq=contrast=1.15:brightness=-0.03:saturation=0.9,'
            'drawbox=y=0:h=ih*0.12:w=iw:color=black@1:t=fill,'
            'drawbox=y=ih*0.88:h=ih*0.12:w=iw:color=black@1:t=fill';
        break;
      case 'sepia':
        vf = 'colorchannelmixer=.393:.769:.189:0:.349:.686:.168:0:.272:.534:.131:0';
        break;
      case 'vivid':
        vf = 'eq=saturation=1.4:contrast=1.1:brightness=0.01';
        break;
      default:
        vf = 'eq=contrast=1.0';
    }
    final cmd = '-y -i "$inputPath" -vf "$vf" -c:v libx264 -preset veryfast -crf 20 -c:a copy "$output"';
    final ok = await _exec(cmd);
    return ok ? output : null;
  }

  /// تغيير سرعة الفيديو (أقل من 1 = سلو موشن، أكبر من 1 = فاست فورورد)
  static Future<String?> changeSpeed({
    required String inputPath,
    required double speedFactor, // مثال: 0.5 = نص سرعة، 2.0 = ضعف السرعة
  }) async {
    final output = await _newOutputPath('speed');
    final ptsFactor = 1 / speedFactor;

    // atempo بيشتغل بس بين 0.5 و 2.0، لو السرعة خارج الرينج بنسلسل أكتر من فلتر
    String atempoChain;
    double remaining = speedFactor;
    final parts = <String>[];
    while (remaining > 2.0) {
      parts.add('atempo=2.0');
      remaining /= 2.0;
    }
    while (remaining < 0.5) {
      parts.add('atempo=0.5');
      remaining /= 0.5;
    }
    parts.add('atempo=${remaining.toStringAsFixed(3)}');
    atempoChain = parts.join(',');

    final cmd = '-y -i "$inputPath" '
        '-filter_complex "[0:v]setpts=${ptsFactor.toStringAsFixed(3)}*PTS[v];[0:a]$atempoChain[a]" '
        '-map "[v]" -map "[a]" -c:v libx264 -preset veryfast -crf 20 -c:a aac "$output"';
    final ok = await _exec(cmd);
    return ok ? output : null;
  }

  /// إضافة موسيقى خلفية مع التحكم في مستوى الصوت ودمجها مع الصوت الأصلي أو استبداله
  static Future<String?> addBackgroundMusic({
    required String inputPath,
    required String musicPath,
    double musicVolume = 0.3,
    bool keepOriginalAudio = true,
  }) async {
    final output = await _newOutputPath('music');
    String cmd;
    if (keepOriginalAudio) {
      cmd = '-y -i "$inputPath" -i "$musicPath" -filter_complex '
          '"[1:a]volume=$musicVolume[m];[0:a][m]amix=inputs=2:duration=first:dropout_transition=2[aout]" '
          '-map 0:v -map "[aout]" -c:v copy -c:a aac "$output"';
    } else {
      cmd = '-y -i "$inputPath" -i "$musicPath" -filter_complex "[1:a]volume=$musicVolume[aout]" '
          '-map 0:v -map "[aout]" -shortest -c:v copy -c:a aac "$output"';
    }
    final ok = await _exec(cmd);
    return ok ? output : null;
  }

  /// تقليل ضوضاء الصوت (مفيد لصوت التعليق فوق صوت اللعبة)
  static Future<String?> reduceNoise({required String inputPath}) async {
    final output = await _newOutputPath('denoise');
    final cmd = '-y -i "$inputPath" -af "afftdn=nf=-25" -c:v copy -c:a aac "$output"';
    final ok = await _exec(cmd);
    return ok ? output : null;
  }

  /// تثبيت الصورة (تقليل الاهتزاز) باستخدام فلتر deshake المدمج في FFmpeg
  static Future<String?> stabilize({required String inputPath}) async {
    final output = await _newOutputPath('stabilize');
    final cmd = '-y -i "$inputPath" -vf "deshake" '
        '-c:v libx264 -preset veryfast -crf 20 -c:a copy "$output"';
    final ok = await _exec(cmd);
    return ok ? output : null;
  }

  /// تدوير أو قلب الفيديو
  static Future<String?> rotateOrFlip({
    required String inputPath,
    required String mode, // rotate90cw | rotate90ccw | rotate180 | flipH | flipV
  }) async {
    final output = await _newOutputPath('rotate_$mode');
    String vf;
    switch (mode) {
      case 'rotate90cw':
        vf = 'transpose=1';
        break;
      case 'rotate90ccw':
        vf = 'transpose=2';
        break;
      case 'rotate180':
        vf = 'transpose=2,transpose=2';
        break;
      case 'flipH':
        vf = 'hflip';
        break;
      case 'flipV':
        vf = 'vflip';
        break;
      default:
        vf = 'null';
    }
    final cmd = '-y -i "$inputPath" -vf "$vf" -c:v libx264 -preset veryfast -crf 20 -c:a copy "$output"';
    final ok = await _exec(cmd);
    return ok ? output : null;
  }

  /// تلاشي دخول وخروج (Fade in/out) في الصورة والصوت
  static Future<String?> fadeInOut({
    required String inputPath,
    required double videoDurationSeconds,
    double fadeInSeconds = 1.0,
    double fadeOutSeconds = 1.0,
  }) async {
    final output = await _newOutputPath('fade');
    final fadeOutStart = (videoDurationSeconds - fadeOutSeconds).clamp(0, videoDurationSeconds);
    final vf = 'fade=t=in:st=0:d=$fadeInSeconds,'
        'fade=t=out:st=${fadeOutStart.toStringAsFixed(2)}:d=$fadeOutSeconds';
    final af = 'afade=t=in:st=0:d=$fadeInSeconds,'
        'afade=t=out:st=${fadeOutStart.toStringAsFixed(2)}:d=$fadeOutSeconds';
    final cmd = '-y -i "$inputPath" -vf "$vf" -af "$af" '
        '-c:v libx264 -preset veryfast -crf 20 -c:a aac "$output"';
    final ok = await _exec(cmd);
    return ok ? output : null;
  }

  /// تصدير نهائي بجودة عالية (مع تتبع نسبة التقدم)
  static Future<String?> exportFinal({
    required String inputPath,
    required String fileName,
    double? videoDurationSeconds,
    void Function(double progress)? onProgress,
  }) async {
    final docsDir = await getApplicationDocumentsDirectory();
    final output = '${docsDir.path}/$fileName.mp4';
    final cmd =
        '-y -i "$inputPath" -c:v libx264 -preset slow -crf 18 -c:a aac -b:a 192k "$output"';
    final ok = await _execWithProgress(
      cmd: cmd,
      totalDurationSeconds: videoDurationSeconds,
      onProgress: onProgress,
    );
    return ok ? output : null;
  }
}
