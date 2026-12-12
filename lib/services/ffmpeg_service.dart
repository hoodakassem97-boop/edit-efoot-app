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
        '-map "[v]" -map "[a]" -c:v libx264 -preset ultrafast -crf 20 -c:a aac "$output"';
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
        '-c:v libx264 -preset ultrafast -crf 20 -c:a aac "$output"';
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
  /// نفس سلسلة فلاتر الألوان، كمتغير عام تقدر تستخدمه على فيديو أو صورة
  static String filterVf(String filterType) {
    switch (filterType) {
      case 'bw':
        return 'hue=s=0,eq=contrast=1.1';
      case 'vintage':
        return 'curves=preset=vintage,eq=saturation=0.8:contrast=1.05';
      case 'warm':
        return 'colorbalance=rs=0.15:gs=0.05:bs=-0.15:rm=0.1:bm=-0.1,eq=saturation=1.1';
      case 'cool':
        return 'colorbalance=rs=-0.12:bs=0.18:rm=-0.08:bm=0.12,eq=saturation=1.05';
      case 'cinematic':
        return 'eq=contrast=1.15:brightness=-0.03:saturation=0.9,'
            'drawbox=y=0:h=ih*0.12:w=iw:color=black@1:t=fill,'
            'drawbox=y=ih*0.88:h=ih*0.12:w=iw:color=black@1:t=fill';
      case 'sepia':
        return 'colorchannelmixer=.393:.769:.189:0:.349:.686:.168:0:.272:.534:.131:0';
      case 'vivid':
        return 'eq=saturation=1.4:contrast=1.1:brightness=0.01';
      case 'glitch':
        // إزاحة قنوات الألوان (أحمر/أزرق) + نويز خفيف لمظهر الجليتش الرقمي
        return 'rgbashift=rh=6:bh=-6:rv=2,noise=alls=12:allf=t+u,eq=contrast=1.08';
      case 'vhs':
        // مظهر شريط VHS قديم: نويز + انخفاض تشبع + خطوط مسح + بهتان لوني
        return 'eq=saturation=0.75:contrast=0.95:brightness=0.02,'
            'noise=alls=18:allf=t,chromashift=cbh=3:crh=-3';
      case 'dream':
        // توهج حالم ناعم
        return 'gblur=sigma=1.2,eq=brightness=0.03:saturation=1.15:contrast=0.95';
      default:
        return 'eq=contrast=1.0';
    }
  }

  static Future<String?> applyFilter({
    required String inputPath,
    required String filterType, // bw | vintage | warm | cool | cinematic | sepia | vivid
  }) async {
    final output = await _newOutputPath('filter_$filterType');
    final vf = filterVf(filterType);
    final cmd = '-y -i "$inputPath" -vf "$vf" -c:v libx264 -preset ultrafast -crf 20 -c:a copy "$output"';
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
        '-map "[v]" -map "[a]" -c:v libx264 -preset ultrafast -crf 20 -c:a aac "$output"';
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
        '-c:v libx264 -preset ultrafast -crf 20 -c:a copy "$output"';
    final ok = await _exec(cmd);
    return ok ? output : null;
  }

  /// تأثير "زووم بنش" — نبضات تكبير سريعة متكررة على الفيديو (شائع في مقاطع الأهداف)
  static Future<String?> zoomPunch({
    required String inputPath,
    double intensity = 0.12, // قوة التكبير (0.05 خفيف - 0.25 قوي)
    double pulsesPerSecond = 1.0,
  }) async {
    final output = await _newOutputPath('zoompunch');
    // ملحوظة: فلتر zoompan مش بيدعم المتغير 't' (الوقت) زي باقي الفلاتر —
    // بيدعم بس 'on' (رقم الفريم في الخرج)، فبنحسب الوقت التقريبي يدويًا = on/fps
    const fps = 30;
    final zoomExpr = "'1+$intensity*abs(sin(2*PI*$pulsesPerSecond*on/$fps))'";
    // zoompan بيتطبق على كل فريم في الفيديو (d=1) مع الحفاظ على نفس أبعاد الفيديو الأصلية (s=iw:ih)
    final cmd = '-y -i "$inputPath" -vf '
        '"zoompan=z=$zoomExpr:x=iw/2-(iw/zoom/2):y=ih/2-(ih/zoom/2):d=1:s=iw:ih:fps=$fps,'
        'eq=contrast=1.05" '
        '-c:v libx264 -preset ultrafast -crf 22 -c:a copy "$output"';
    final ok = await _exec(cmd);
    return ok ? output : null;
  }

  /// تحويل صورة ثابتة لمقطع فيديو قصير بتأثير "كين برنز" (تكبير/تحريك بطيء)
  /// مفيد كمقدمة أو فاصل بين اللقطات — ينتج ملف فيديو ممكن دمجه عبر concatVideos
  static Future<String?> photoToKenBurnsClip({
    required String photoPath,
    double durationSeconds = 3.0,
    String direction = 'zoomIn', // zoomIn | zoomOut | panLeft | panRight
    int outputWidth = 1080,
    int outputHeight = 1920,
    int fps = 30,
  }) async {
    final output = await _newOutputPath('kenburns');
    final frames = (durationSeconds * fps).round();
    String zoomExpr;
    String xExpr = 'iw/2-(iw/zoom/2)';
    String yExpr = 'ih/2-(ih/zoom/2)';
    switch (direction) {
      case 'zoomOut':
        zoomExpr = "'1.3-0.3*min(on/$frames,1)'";
        break;
      case 'panLeft':
        zoomExpr = "'1.15'";
        xExpr = "'iw/2-(iw/zoom/2)-((on/$frames)*iw*0.08)'";
        break;
      case 'panRight':
        zoomExpr = "'1.15'";
        xExpr = "'iw/2-(iw/zoom/2)+((on/$frames)*iw*0.08)'";
        break;
      default: // zoomIn
        zoomExpr = "'1+0.3*min(on/$frames,1)'";
    }
    final cmd = '-y -loop 1 -i "$photoPath" -t $durationSeconds -vf '
        '"scale=$outputWidth*2:$outputHeight*2,'
        'zoompan=z=$zoomExpr:x=$xExpr:y=$yExpr:d=$frames:s=${outputWidth}x$outputHeight:fps=$fps,'
        'format=yuv420p" '
        '-c:v libx264 -preset ultrafast -crf 20 -an "$output"';
    final ok = await _exec(cmd);
    return ok ? output : null;
  }

  /// نص متحرك (دخول/خروج) خلال فترة زمنية محددة — بديل عن النص الثابت
  static Future<String?> addAnimatedText({
    required String inputPath,
    required String text,
    String animation = 'fadeIn', // fadeIn | slideUp | slideDown | typewriter
    String fontColor = 'white',
    int fontSize = 64,
    required double startSeconds,
    required double endSeconds,
  }) async {
    final output = await _newOutputPath('atext');
    final safeText = text.replaceAll("'", r"\'").replaceAll(':', r'\:');
    final dur = (endSeconds - startSeconds).clamp(0.3, 999);
    String drawtext;
    switch (animation) {
      case 'slideUp':
        drawtext = "drawtext=text='$safeText':fontcolor=$fontColor:fontsize=$fontSize:"
            "borderw=3:bordercolor=black:x=(w-text_w)/2:"
            "y='if(lt(t,$startSeconds),h, if(lt(t,${startSeconds + 0.4}), h-((t-$startSeconds)/0.4)*(h/2-text_h/2+150), h/2-text_h/2))':"
            "enable='between(t,$startSeconds,$endSeconds)'";
        break;
      case 'slideDown':
        drawtext = "drawtext=text='$safeText':fontcolor=$fontColor:fontsize=$fontSize:"
            "borderw=3:bordercolor=black:x=(w-text_w)/2:"
            "y='if(lt(t,$startSeconds),-text_h, if(lt(t,${startSeconds + 0.4}), -text_h+((t-$startSeconds)/0.4)*(150), 150))':"
            "enable='between(t,$startSeconds,$endSeconds)'";
        break;
      case 'typewriter':
        drawtext = "drawtext=text='$safeText':fontcolor=$fontColor:fontsize=$fontSize:"
            "borderw=3:bordercolor=black:x=(w-text_w)/2:y=h-th-120:"
            "enable='between(t,$startSeconds,$endSeconds)':"
            "text_shaping=1";
        break;
      default: // fadeIn
        drawtext = "drawtext=text='$safeText':fontcolor=$fontColor:fontsize=$fontSize:"
            "borderw=3:bordercolor=black:x=(w-text_w)/2:y=h-th-120:"
            "alpha='if(lt(t,$startSeconds),0, if(lt(t,${startSeconds + 0.4}), (t-$startSeconds)/0.4, "
            "if(lt(t,$endSeconds), 1, if(lt(t,${endSeconds + 0.4}), 1-((t-$endSeconds)/0.4), 0))))'";
    }
    final cmd = '-y -i "$inputPath" -vf "$drawtext" -c:a copy "$output"';
    final ok = await _exec(cmd);
    return ok ? output : null;
  }

  /// توليد مؤثر صوتي (SFX) محليًا بدون إنترنت باستخدام مولدات FFmpeg الصوتية —
  /// حقوق استخدام حرة بالكامل لأنه مُصنَّع وليس مُسجَّل من مصدر خارجي
  static Future<String?> generateSfx({
    // whoosh | pop | impact | drumroll | click | whistle | crowdCheer |
    // crowdBoo | goalHorn | cardAlert | beep | suspenseRiser
    required String type,
  }) async {
    final dir = await getTemporaryDirectory();
    final ts = DateTime.now().millisecondsSinceEpoch;
    final output = '${dir.path}/footedit_sfx_${type}_$ts.m4a';
    String filterComplex;
    switch (type) {
      case 'whoosh':
        filterComplex = '-f lavfi -i "anoisesrc=d=0.6:c=pink:a=0.8" '
            '-af "afade=t=in:d=0.05,afade=t=out:st=0.4:d=0.2,'
            'asetrate=44100,bandpass=f=1200:width_type=h:w=2000,volume=2.5"';
        break;
      case 'pop':
        filterComplex = '-f lavfi -i "sine=f=600:d=0.12" '
            '-af "afade=t=in:d=0.005,afade=t=out:st=0.05:d=0.07,volume=3"';
        break;
      case 'impact':
        filterComplex = '-f lavfi -i "anoisesrc=d=0.5:c=brown:a=1.0" '
            '-af "afade=t=in:d=0.01,afade=t=out:st=0.1:d=0.4,lowpass=f=300,volume=4"';
        break;
      case 'drumroll':
        filterComplex = '-f lavfi -i "anoisesrc=d=1.2:c=white:a=0.5" '
            '-af "tremolo=f=18:d=0.9,afade=t=in:d=0.05,afade=t=out:st=1.0:d=0.2,volume=2"';
        break;
      case 'whistle':
        // صافرة حكم — نغمة حادة مع اهتزاز سريع (trill) زي الصافرة الحقيقية
        filterComplex = '-f lavfi -i "sine=f=2800:d=0.5" '
            '-af "tremolo=f=25:d=0.6,afade=t=in:d=0.02,afade=t=out:st=0.4:d=0.1,volume=3"';
        break;
      case 'crowdCheer':
        // هتاف وتصفيق جمهور — نويز مُشكَّل بحزمة ترددية واسعة
        filterComplex = '-f lavfi -i "anoisesrc=d=3:c=white:a=0.6" '
            '-af "bandpass=f=1200:width_type=h:w=2400,afade=t=in:d=0.6,afade=t=out:st=2.3:d=0.7,volume=2.2"';
        break;
      case 'crowdBoo':
        // استهجان الجمهور — نويز منخفض مع اهتزاز بطيء
        filterComplex = '-f lavfi -i "anoisesrc=d=2.5:c=brown:a=0.7" '
            '-af "bandpass=f=350:width_type=h:w=500,tremolo=f=3:d=0.4,afade=t=in:d=0.4,afade=t=out:st=2.0:d=0.5,volume=2.5"';
        break;
      case 'goalHorn':
        // بوق هدف — نغمتين متداخلتين باهتزاز زي بوق الاستاد
        filterComplex = '-f lavfi -i "sine=f=300:d=1.2" -f lavfi -i "sine=f=450:d=1.2" '
            '-filter_complex "[0:a]volume=0.6[a0];[1:a]volume=0.5[a1];'
            '[a0][a1]amix=inputs=2:duration=longest,tremolo=f=6:d=0.4,'
            'afade=t=in:d=0.05,afade=t=out:st=1.0:d=0.2,volume=3"';
        break;
      case 'cardAlert':
        // نغمة تنبيه قصيرة لكارت أصفر/أحمر
        filterComplex = '-f lavfi -i "sine=f=200:d=0.35" -f lavfi -i "sine=f=250:d=0.35" '
            '-filter_complex "[0:a]volume=0.6[a0];[1:a]volume=0.6[a1];'
            '[a0][a1]amix=inputs=2:duration=longest,afade=t=in:d=0.01,afade=t=out:st=0.2:d=0.15,volume=3.5"';
        break;
      case 'beep':
        // بيب عدّاد تنازلي
        filterComplex = '-f lavfi -i "sine=f=1000:d=0.15" '
            '-af "afade=t=out:st=0.1:d=0.05,volume=2.5"';
        break;
      case 'suspenseRiser':
        // توتر/تشويق صاعد قبل لحظة حاسمة
        filterComplex = '-f lavfi -i "anoisesrc=d=2:c=pink:a=0.5" '
            '-af "tremolo=f=10:d=0.5,bandpass=f=1800:width_type=h:w=1600,afade=t=in:d=1.8,volume=2.0"';
        break;
      default: // click
        filterComplex = '-f lavfi -i "sine=f=1500:d=0.04" '
            '-af "afade=t=out:st=0.01:d=0.03,volume=2.5"';
    }
    final cmd = '-y $filterComplex -c:a aac "$output"';
    final ok = await _exec(cmd);
    return ok ? output : null;
  }

  /// توليد موسيقى خلفية بسيطة (حرة الاستخدام 100%) محليًا بدون إنترنت —
  /// مكوّنة من نغمات متراكبة حسب المزاج المطلوب، بديل مؤقت لمكتبة موسيقى مرخّصة
  static Future<String?> generateMusic({
    required String mood, // chill | epic | upbeat | dramatic | victory | sad
    double durationSeconds = 20,
  }) async {
    final dir = await getTemporaryDirectory();
    final ts = DateTime.now().millisecondsSinceEpoch;
    final output = '${dir.path}/footedit_music_${mood}_$ts.m4a';
    String filterComplex;
    switch (mood) {
      case 'epic':
        filterComplex = '-f lavfi -i "sine=f=110:d=$durationSeconds" '
            '-f lavfi -i "sine=f=165:d=$durationSeconds" '
            '-f lavfi -i "sine=f=220:d=$durationSeconds" '
            '-filter_complex "[0:a]volume=0.5[a0];[1:a]volume=0.35[a1];[2:a]volume=0.25[a2];'
            '[a0][a1][a2]amix=inputs=3:duration=longest,'
            'tremolo=f=0.5:d=0.3,aecho=0.8:0.7:40:0.3,lowpass=f=4000"';
        break;
      case 'upbeat':
        filterComplex = '-f lavfi -i "sine=f=330:d=$durationSeconds" '
            '-f lavfi -i "sine=f=440:d=$durationSeconds" '
            '-filter_complex "[0:a]volume=0.4[a0];[1:a]volume=0.3[a1];'
            '[a0][a1]amix=inputs=2:duration=longest,'
            'tremolo=f=4:d=0.5,highpass=f=150"';
        break;
      case 'dramatic':
        // توتر درامي منخفض — مناسب قبل لحظة حاسمة أو أثناء إعادة مشاهدة لقطة
        filterComplex = '-f lavfi -i "sine=f=98:d=$durationSeconds" '
            '-f lavfi -i "sine=f=147:d=$durationSeconds" '
            '-filter_complex "[0:a]volume=0.55[a0];[1:a]volume=0.3[a1];'
            '[a0][a1]amix=inputs=2:duration=longest,'
            'tremolo=f=0.3:d=0.4,aecho=0.8:0.8:60:0.35,lowpass=f=3000"';
        break;
      case 'victory':
        // موسيقى انتصار/احتفال — نغمات متصاعدة حيوية لمقاطع الفوز والأهداف
        filterComplex = '-f lavfi -i "sine=f=392:d=$durationSeconds" '
            '-f lavfi -i "sine=f=523:d=$durationSeconds" '
            '-f lavfi -i "sine=f=659:d=$durationSeconds" '
            '-filter_complex "[0:a]volume=0.35[a0];[1:a]volume=0.3[a1];[2:a]volume=0.25[a2];'
            '[a0][a1][a2]amix=inputs=3:duration=longest,'
            'tremolo=f=5:d=0.3,highpass=f=120"';
        break;
      case 'sad':
        // موسيقى حزينة/هادئة — مناسبة لمقاطع الخسارة أو اللحظات العاطفية
        filterComplex = '-f lavfi -i "sine=f=196:d=$durationSeconds" '
            '-f lavfi -i "sine=f=233:d=$durationSeconds" '
            '-filter_complex "[0:a]volume=0.3[a0];[1:a]volume=0.2[a1];'
            '[a0][a1]amix=inputs=2:duration=longest,'
            'aecho=0.8:0.9:90:0.5,lowpass=f=1800"';
        break;
      default: // chill
        filterComplex = '-f lavfi -i "sine=f=220:d=$durationSeconds" '
            '-f lavfi -i "sine=f=277:d=$durationSeconds" '
            '-filter_complex "[0:a]volume=0.3[a0];[1:a]volume=0.2[a1];'
            '[a0][a1]amix=inputs=2:duration=longest,'
            'aecho=0.8:0.7:60:0.4,lowpass=f=2500"';
    }
    final cmd = '-y $filterComplex -c:a aac "$output"';
    final ok = await _exec(cmd);
    return ok ? output : null;
  }

  /// دمج مؤثر صوتي قصير (SFX) مع صوت الفيديو الأصلي في ثانية محددة بالظبط
  static Future<String?> addSfxAt({
    required String inputPath,
    required String sfxPath,
    required double atSeconds,
  }) async {
    final output = await _newOutputPath('sfxmix');
    final delayMs = (atSeconds * 1000).round();
    final cmd = '-y -i "$inputPath" -i "$sfxPath" -filter_complex '
        '"[1:a]adelay=$delayMs|$delayMs[sfx];[0:a][sfx]amix=inputs=2:duration=first:dropout_transition=0[aout]" '
        '-map 0:v -map "[aout]" -c:v copy -c:a aac "$output"';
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
    final cmd = '-y -i "$inputPath" -vf "$vf" -c:v libx264 -preset ultrafast -crf 20 -c:a copy "$output"';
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
        '-c:v libx264 -preset ultrafast -crf 20 -c:a aac "$output"';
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

  // ---------------------------------------------------------------------
  // أدوات معالجة الصور الثابتة (محرر الصور المنفصل عن مونتاج الفيديو)
  // ---------------------------------------------------------------------

  static Future<String> _newImagePath(String suffix, {String ext = 'png'}) async {
    final dir = await getTemporaryDirectory();
    final ts = DateTime.now().millisecondsSinceEpoch;
    return '${dir.path}/footedit_img_${ts}_$suffix.$ext';
  }

  /// تطبيق أي سلسلة فلاتر FFmpeg على صورة ثابتة (مرن: فلاتر، تدوير، نص... إلخ)
  static Future<String?> processImage({
    required String inputPath,
    required String vf,
    String suffix = 'edit',
  }) async {
    final output = await _newImagePath(suffix);
    final cmd = '-y -i "$inputPath" -vf "$vf" "$output"';
    final ok = await _exec(cmd);
    return ok ? output : null;
  }

  /// فلتر لوني على صورة (بيستخدم نفس مكتبة الفلاتر المستخدمة في الفيديو)
  static Future<String?> applyImageFilter({
    required String inputPath,
    required String filterType,
  }) async {
    return processImage(inputPath: inputPath, vf: filterVf(filterType), suffix: 'filter');
  }

  /// تدوير أو قلب صورة
  static Future<String?> rotateOrFlipImage({
    required String inputPath,
    required String mode, // rotate90cw | rotate90ccw | rotate180 | flipH | flipV
  }) async {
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
    return processImage(inputPath: inputPath, vf: vf, suffix: 'rotate');
  }

  /// ضبط السطوع/التباين/التشبع يدويًا على صورة (قيم من -1 إلى 1 تقريبًا، و0 = بدون تغيير)
  static Future<String?> adjustImage({
    required String inputPath,
    double brightness = 0,
    double contrast = 1,
    double saturation = 1,
  }) async {
    final vf = 'eq=brightness=${brightness.toStringAsFixed(2)}:'
        'contrast=${contrast.toStringAsFixed(2)}:'
        'saturation=${saturation.toStringAsFixed(2)}';
    return processImage(inputPath: inputPath, vf: vf, suffix: 'adjust');
  }

  /// إضافة نص فوق صورة
  static Future<String?> addImageText({
    required String inputPath,
    required String text,
    String fontColor = 'white',
    int fontSize = 64,
    String position = 'bottom', // top | center | bottom
  }) async {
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
        yExpr = 'h-th-80';
    }
    final vf = "drawtext=text='$safeText':fontcolor=$fontColor:fontsize=$fontSize:"
        "borderw=3:bordercolor=black:x=(w-text_w)/2:y=$yExpr";
    return processImage(inputPath: inputPath, vf: vf, suffix: 'text');
  }

  /// دمج ستيكر/إيموجي (صورة PNG شفافة) فوق صورة تانية في مكان محدد
  static Future<String?> addImageSticker({
    required String inputPath,
    required String stickerPath,
    String position = 'bottomRight',
    int widthPx = 160,
  }) async {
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
      case 'center':
        xy = 'x=(main_w-overlay_w)/2:y=(main_h-overlay_h)/2';
        break;
      default:
        xy = 'x=main_w-overlay_w-20:y=main_h-overlay_h-20';
    }
    final output = await _newImagePath('sticker');
    final cmd = '-y -i "$inputPath" -i "$stickerPath" -filter_complex '
        '"[1:v]scale=$widthPx:-1[wm];[0:v][wm]overlay=$xy" "$output"';
    final ok = await _exec(cmd);
    return ok ? output : null;
  }
}
